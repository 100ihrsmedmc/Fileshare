import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/file_utils.dart';
import '../core/models.dart';
import 'protocol.dart';
import 'web_ui.dart';

sealed class ServerEvent {
  const ServerEvent();
}

class IncomingStarted extends ServerEvent {
  const IncomingStarted({
    required this.id,
    required this.name,
    required this.size,
    required this.from,
  });

  final String id;
  final String name;
  final int size;
  final String from;
}

class IncomingProgress extends ServerEvent {
  const IncomingProgress(this.id, this.received);

  final String id;
  final int received;
}

class IncomingFinished extends ServerEvent {
  const IncomingFinished(this.item);

  final ReceivedItem item;
}

class IncomingFailed extends ServerEvent {
  const IncomingFailed(this.id, this.message);

  final String id;
  final String message;
}

/// Serves the local inbox/outbox over HTTP. Everything stays on the LAN.
class TransferServer {
  TransferServer({
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    required this.inboxDir,
    String? pairingCode,
  }) : pairingCode = pairingCode ?? randomPairingCode();

  final String deviceId;
  String deviceName;
  final DevicePlatform platform;
  final Directory inboxDir;
  String pairingCode;

  HttpServer? _http;
  final Set<String> _tokens = {};
  final List<SharedItem> _outbox = [];
  final Set<String> _announced = {};
  final StreamController<ServerEvent> _events =
      StreamController<ServerEvent>.broadcast();

  Stream<ServerEvent> get events => _events.stream;
  bool get isRunning => _http != null;
  int get port => _http?.port ?? 0;
  List<SharedItem> get outbox => List.unmodifiable(_outbox);

  Future<int> start({int preferredPort = Proto.defaultPort, int attempts = 12}) async {
    if (_http != null) return port;
    await inboxDir.create(recursive: true);
    Object? lastError;
    for (var i = 0; i < attempts; i++) {
      final candidate = preferredPort + i;
      if (candidate > 65535) break;
      try {
        _http = await HttpServer.bind(InternetAddress.anyIPv4, candidate);
        break;
      } on SocketException catch (error) {
        lastError = error;
      }
    }
    final server = _http;
    if (server == null) {
      throw StateError('Could not open a port: $lastError');
    }
    server.autoCompress = false;
    server.listen(_handle, onError: (Object _) {});
    return server.port;
  }

  Future<void> stop() async {
    final server = _http;
    _http = null;
    _tokens.clear();
    if (server != null) await server.close(force: true);
  }

  void rotateCode() {
    pairingCode = randomPairingCode();
    _tokens.clear();
  }

  SharedItem addToOutbox(File file) {
    final existing =
        _outbox.where((item) => item.path == file.path).toList(growable: false);
    if (existing.isNotEmpty) return existing.first;
    final item = SharedItem(
      id: randomHex(8),
      name: baseName(file.path),
      size: file.lengthSync(),
      path: file.path,
    );
    _outbox.add(item);
    return item;
  }

  void removeFromOutbox(String id) {
    _outbox.removeWhere((item) => item.id == id);
  }

  void clearOutbox() => _outbox.clear();

  Future<void> dispose() async {
    await stop();
    await _events.close();
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      request.response.headers.set('cache-control', 'no-store');
      final path = request.uri.path;
      if (path == Proto.pathInfo) return await _handleInfo(request);
      if (path == Proto.pathUnlock) return await _handleUnlock(request);
      if (path == '/' || path == '/index.html') {
        await _drain(request);
        return await _handleWebPage(request);
      }
      if (!_isAuthorized(request)) {
        await _drain(request);
        return await _json(request, HttpStatus.unauthorized, {'error': 'unauthorized'});
      }
      switch (path) {
        case Proto.pathOutbox:
          return await _json(request, HttpStatus.ok, {
            'files': _outbox.map((item) => item.toJson()).toList(),
          });
        case Proto.pathUpload:
          return await _handleUpload(request);
        case Proto.pathDownload:
          return await _handleDownload(request);
        default:
          await _drain(request);
          return await _json(request, HttpStatus.notFound, {'error': 'not found'});
      }
    } catch (_) {
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      } catch (_) {}
    }
  }

  bool _isAuthorized(HttpRequest request) {
    final token = request.headers.value(Proto.hToken) ??
        request.uri.queryParameters['token'];
    if (token != null && _tokens.contains(token)) return true;
    final code = request.headers.value(Proto.hCode) ??
        request.uri.queryParameters['code'];
    return code != null && code == pairingCode;
  }

  Future<void> _handleWebPage(HttpRequest request) async {
    final response = request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.html
      ..write(buildWebUi(deviceName: deviceName, appVersion: 'v${Proto.version}'));
    await response.close();
  }

  Future<void> _handleInfo(HttpRequest request) async {
    await _drain(request);
    await _json(request, HttpStatus.ok, {
      'app': Proto.appId,
      'v': Proto.version,
      'id': deviceId,
      'name': deviceName,
      'platform': platformName(platform),
      'codeRequired': true,
    });
  }

  Future<void> _handleUnlock(HttpRequest request) async {
    final body = await utf8.decoder.bind(request).join();
    String? code;
    try {
      code = (jsonDecode(body) as Map<String, dynamic>)['code'] as String?;
    } catch (_) {
      code = null;
    }
    if (code == null || code != pairingCode) {
      return await _json(request, HttpStatus.forbidden, {'error': 'wrong code'});
    }
    final token = randomHex(16);
    _tokens.add(token);
    return await _json(request, HttpStatus.ok, {'token': token});
  }

  Future<void> _handleDownload(HttpRequest request) async {
    final id = request.uri.queryParameters['id'] ?? '';
    final item = _outbox.where((entry) => entry.id == id).firstOrNull;
    if (item == null) {
      return await _json(request, HttpStatus.notFound, {'error': 'unknown id'});
    }
    final file = File(item.path);
    if (!await file.exists()) {
      return await _json(request, HttpStatus.gone, {'error': 'file missing'});
    }
    final stat = await file.stat();
    final response = request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.binary
      ..headers.set(Proto.hName, encodeFileName(item.name))
      ..headers.contentLength = stat.size;
    await response.addStream(file.openRead());
    await response.close();
  }

  Future<void> _handleUpload(HttpRequest request) async {
    if (request.method == 'HEAD') {
      final queryId = request.uri.queryParameters['id'] ?? '';
      if (!isValidId(queryId)) {
        return await _json(request, HttpStatus.badRequest, {'error': 'bad id'});
      }
      final partFile =
          File('${inboxDir.path}${Platform.pathSeparator}.$queryId.part');
      final current = await partFile.exists() ? await partFile.length() : 0;
      request.response.headers.set(Proto.hReceived, '$current');
      return await _json(request, HttpStatus.ok, {'received': current});
    }
    final id = request.headers.value(Proto.hId) ?? '';
    final encodedName = request.headers.value(Proto.hName);
    final offset =
        int.tryParse(request.headers.value(Proto.hOffset) ?? '') ?? -1;
    final total = int.tryParse(request.headers.value(Proto.hTotal) ?? '') ?? -1;
    if (!isValidId(id) || encodedName == null || offset < 0 || total < 0) {
      await _drain(request);
      return await _json(request, HttpStatus.badRequest, {'error': 'bad headers'});
    }
    final name = safeFileName(decodeFileName(encodedName));
    final part = File('${inboxDir.path}${Platform.pathSeparator}.$id.part');
    final current = await part.exists() ? await part.length() : 0;
    if (current != offset) {
      request.response.headers.set(Proto.hReceived, '$current');
      await _drain(request);
      return await _json(
        request,
        HttpStatus.conflict,
        {'received': current, 'done': false},
      );
    }
    if (_announced.add(id)) {
      _events.add(IncomingStarted(
        id: id,
        name: name,
        size: total,
        from: request.connectionInfo?.remoteAddress.address ?? '',
      ));
    }
    final sink = part.openWrite(mode: FileMode.append);
    var written = offset;
    var lastEmit = 0;
    try {
      await for (final chunk in request) {
        sink.add(chunk);
        written += chunk.length;
        if (written - lastEmit >= 256 * 1024) {
          lastEmit = written;
          _events.add(IncomingProgress(id, written));
        }
      }
      await sink.flush();
    } catch (error) {
      _announced.remove(id);
      _events.add(IncomingFailed(id, '$error'));
      rethrow;
    } finally {
      await sink.close();
    }
    if (written >= total) {
      final target = await uniqueFile(inboxDir, name);
      await part.rename(target.path);
      _announced.remove(id);
      final stat = await target.stat();
      _events.add(IncomingFinished(ReceivedItem(
        id: id,
        name: baseName(target.path),
        size: stat.size,
        path: target.path,
        from: request.connectionInfo?.remoteAddress.address ?? '',
        at: DateTime.now(),
      )));
      return await _json(
        request,
        HttpStatus.ok,
        {'received': written, 'done': true, 'name': baseName(target.path)},
      );
    }
    _events.add(IncomingProgress(id, written));
    return await _json(
      request,
      HttpStatus.ok,
      {'received': written, 'done': false},
    );
  }

  Future<void> _json(
    HttpRequest request,
    int status,
    Map<String, dynamic> body,
  ) async {
    final response = request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await response.close();
  }

  Future<void> _drain(HttpRequest request) async {
    try {
      await request.drain<void>();
    } catch (_) {}
  }
}
