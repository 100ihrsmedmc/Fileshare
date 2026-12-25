import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import '../core/file_utils.dart';
import '../core/models.dart';
import 'protocol.dart';

class TransferException implements Exception {
  TransferException(this.message, [this.status]);

  final String message;
  final int? status;

  @override
  String toString() => message;
}

class TransferCanceled implements Exception {
  @override
  String toString() => 'canceled';
}

/// Talks to one remote [TransferServer].
class TransferClient {
  TransferClient({required this.host, required this.port, HttpClient? httpClient})
      : _client = httpClient ??
            (HttpClient()..connectionTimeout = const Duration(seconds: 12));

  final String host;
  final int port;
  final HttpClient _client;
  String? token;

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri(scheme: 'http', host: host, port: port, path: path, queryParameters: query);

  void _authorize(HttpClientRequest request) {
    final value = token;
    if (value != null) request.headers.set(Proto.hToken, value);
  }

  Future<RemoteInfo> info() async {
    final request = await _client.getUrl(_uri(Proto.pathInfo));
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw TransferException('info failed', response.statusCode);
    }
    return RemoteInfo.fromJson(jsonDecode(body) as Map<String, dynamic>);
  }

  Future<void> unlock(String code) async {
    final request = await _client.postUrl(_uri(Proto.pathUnlock))
      ..headers.contentType = ContentType.json;
    request.add(utf8.encode(jsonEncode({'code': code})));
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw TransferException('pairing code rejected', response.statusCode);
    }
    token = (jsonDecode(body) as Map<String, dynamic>)['token'] as String?;
  }

  Future<List<SharedItem>> outbox() async {
    final request = await _client.getUrl(_uri(Proto.pathOutbox));
    _authorize(request);
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw TransferException('outbox failed', response.statusCode);
    }
    final decoded = jsonDecode(body) as Map<String, dynamic>;
    final files = (decoded['files'] as List<dynamic>? ?? const []);
    return files
        .map((item) => SharedItem.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<int> remoteReceived(String id) async {
    final request = await _client.headUrl(_uri(Proto.pathUpload, {'id': id}));
    _authorize(request);
    final response = await request.close();
    await response.drain<void>();
    if (response.statusCode != HttpStatus.ok) return 0;
    return int.tryParse(response.headers.value(Proto.hReceived) ?? '') ?? 0;
  }

  Future<void> upload({
    required File file,
    required String name,
    String? id,
    void Function(int transferred)? onProgress,
    bool Function()? isCanceled,
  }) async {
    final fileId = id ?? randomHex(8);
    final total = await file.length();
    var offset = await remoteReceived(fileId);
    if (offset > total) offset = 0;
    onProgress?.call(offset);
    final raf = await file.open();
    var sent = false;
    try {
      // Empty files still need one request, otherwise nothing ever lands.
      while (offset < total || (!sent && total == 0)) {
        if (isCanceled?.call() ?? false) throw TransferCanceled();
        final length = math.min(Proto.chunkSize, total - offset);
        await raf.setPosition(offset);
        final chunk = await raf.read(length);
        final request = await _client.postUrl(_uri(Proto.pathUpload, {'id': fileId}));
        _authorize(request);
        request.headers
          ..set(Proto.hId, fileId)
          ..set(Proto.hName, encodeFileName(name))
          ..set(Proto.hOffset, '$offset')
          ..set(Proto.hTotal, '$total')
          ..contentLength = chunk.length;
        request.add(chunk);
        final response = await request.close();
        final body = await response.transform(utf8.decoder).join();
        if (response.statusCode == HttpStatus.conflict) {
          offset = int.tryParse(response.headers.value(Proto.hReceived) ?? '') ?? 0;
          continue;
        }
        if (response.statusCode != HttpStatus.ok) {
          throw TransferException('upload failed', response.statusCode);
        }
        final decoded = jsonDecode(body) as Map<String, dynamic>;
        offset = (decoded['received'] as num?)?.toInt() ?? offset + length;
        onProgress?.call(offset);
        if (decoded['done'] == true) return;
        sent = true;
      }
    } finally {
      await raf.close();
    }
  }

  Future<File> download({
    required SharedItem item,
    required Directory dir,
    void Function(int received)? onProgress,
    bool Function()? isCanceled,
  }) async {
    await dir.create(recursive: true);
    final target = await uniqueFile(dir, item.name);
    final part = File('${target.path}.part');
    final request = await _client.getUrl(_uri(Proto.pathDownload, {'id': item.id}));
    _authorize(request);
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw TransferException('download failed', response.statusCode);
    }
    final sink = part.openWrite();
    var received = 0;
    var closed = false;
    try {
      await for (final chunk in response) {
        if (isCanceled?.call() ?? false) {
          await sink.close();
          closed = true;
          await part.delete();
          throw TransferCanceled();
        }
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received);
      }
      await sink.flush();
    } finally {
      if (!closed) await sink.close();
    }
    final expected = response.contentLength;
    if (expected > 0 && received != expected) {
      await part.delete();
      throw TransferException('incomplete download');
    }
    await part.rename(target.path);
    return target;
  }

  void close() => _client.close(force: true);
}
