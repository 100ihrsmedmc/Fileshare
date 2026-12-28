import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/file_utils.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../net/client.dart';
import '../net/discovery.dart';
import '../net/protocol.dart';
import '../net/server.dart';
import '../cable/link.dart';
import '../cable/pair_store.dart';
import '../usb/drive.dart';

class AppPaths {
  AppPaths({required this.supportDir, required this.receivedDir});

  final Directory supportDir;
  final Directory receivedDir;

  File get stateFile =>
      File('${supportDir.path}${Platform.pathSeparator}state.json');
}

/// Thrown when the remote device needs a pairing code before serving data.
class PairingRequired implements Exception {
  PairingRequired(this.peer, this.remote);

  final Peer peer;
  final RemoteInfo remote;

  @override
  String toString() => 'pairing required';
}

class AppController extends ChangeNotifier {
  AppController({
    required this.paths,
    required this.platform,
    this.discoveryEnabled = true,
  });

  final AppPaths paths;
  final DevicePlatform platform;
  final bool discoveryEnabled;

  String _deviceId = '';
  String get deviceId => _deviceId;
  late AppSettings settings;

  TransferServer? _server;
  Discovery? _discovery;
  final Map<String, String> _trusted = {};
  final Map<String, Peer> _pinned = {};
  final List<TransferTask> _tasks = [];
  final List<ReceivedItem> _received = [];
  List<Peer> _peers = const [];
  final Map<String, _Speedometer> _meters = {};

  bool _ready = false;
  bool _receiving = false;
  String? _primaryAddress;
  String? _lastError;
  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);

  bool get isReady => _ready;
  bool get isReceiving => _receiving;
  int get port => _server?.port ?? 0;
  String get pairingCode => _server?.pairingCode ?? '••••••';
  String? get primaryAddress => _primaryAddress;
  String? get lastError => _lastError;
  Strings get strings => Strings(settings.arabic);
  bool get arabic => settings.arabic;

  List<Peer> get peers => List.unmodifiable(_peers);
  List<TransferTask> get transfers => List.unmodifiable(_tasks);
  List<TransferTask> get activeTransfers =>
      List.unmodifiable(_tasks.where((task) => task.isActive));
  List<TransferTask> get finishedTransfers =>
      List.unmodifiable(_tasks.where((task) => !task.isActive));
  List<ReceivedItem> get received => List.unmodifiable(_received);
  List<SharedItem> get stagedFiles =>
      List.unmodifiable(_server?.outbox ?? const <SharedItem>[]);

  Future<void> init() async {
    await paths.supportDir.create(recursive: true);
    await paths.receivedDir.create(recursive: true);
    _loadState();
    _server = TransferServer(
      deviceId: _deviceId,
      deviceName: settings.deviceName,
      platform: platform,
      inboxDir: paths.receivedDir,
    );
    _server!.events.listen(_onServerEvent);
    await _refreshPrimaryAddress();
    await startReceiving();
    _ready = true;
    _notify();
  }

  // ---------------------------------------------------------------- lifecycle

  Future<void> startReceiving({int? preferredPort}) async {
    final server = _server;
    if (server == null) return;
    try {
      await server.start(preferredPort: preferredPort ?? settings.port);
      settings.port = server.port;
      _receiving = true;
      _lastError = null;
      await _restartDiscovery();
    } catch (error) {
      _receiving = false;
      _lastError = '$error';
    }
    _notify();
  }

  Future<void> stopReceiving() async {
    await _discovery?.stop();
    _discovery = null;
    await _server?.stop();
    _receiving = false;
    _peers = const [];
    _notify();
  }

  Future<void> toggleReceiving() async {
    if (_receiving) {
      await stopReceiving();
    } else {
      await startReceiving();
    }
  }

  Future<void> _restartDiscovery() async {
    await _discovery?.dispose();
    _discovery = null;
    if (!discoveryEnabled || !_receiving) return;
    final discovery = Discovery(
      deviceId: _deviceId,
      deviceName: settings.deviceName,
      platform: platform,
      tcpPort: port,
    );
    discovery.peers.listen((list) {
      _peers = _mergePeers(list);
      _notify();
    });
    try {
      await discovery.start();
      _discovery = discovery;
    } catch (error) {
      _lastError = '$error';
    }
  }

  List<Peer> _mergePeers(List<Peer> discovered) {
    final byId = <String, Peer>{for (final peer in discovered) peer.id: peer};
    for (final pinned in _pinned.values) {
      byId.putIfAbsent(pinned.id, () => pinned);
    }
    final list = byId.values.toList(growable: false)
      ..sort((a, b) {
        if (a.isAlive != b.isAlive) return a.isAlive ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return list;
  }

  Future<void> _refreshPrimaryAddress() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      String? best;
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          final ip = address.address;
          if (ip.startsWith('169.254')) continue;
          if (ip.startsWith('192.168.') ||
              ip.startsWith('10.') ||
              ip.startsWith('172.')) {
            best = ip;
            break;
          }
          best ??= ip;
        }
        if (best != null && (best.startsWith('192.168.') || best.startsWith('10.'))) {
          break;
        }
      }
      _primaryAddress = best;
    } catch (_) {}
  }

  Future<JoinLink?> buildJoinLink() async {
    await _refreshPrimaryAddress();
    final host = _primaryAddress;
    if (host == null) return null;
    return JoinLink(
      host: host,
      port: port,
      code: pairingCode,
      deviceName: settings.deviceName,
    );
  }

  DriveBridge get drive => DriveBridge(inboxDir: paths.receivedDir);

  /// Pair record for the iPhone cable session, written once per device.
  PairingStore get pairing => FilePairingStore(
        File('${paths.supportDir.path}${Platform.pathSeparator}iphone_pair.json'),
      );

  /// Cable workflow: files pulled off an iPhone over USB.
  DriveBridge get cable => DriveBridge(inboxDir: paths.receivedDir, label: 'iPhone');

  Future<int> importFromCable(List<String> paths) async {
    final landed = await cable.importAll(paths);
    if (landed.isEmpty) return 0;
    _received.insertAll(0, landed);
    await _save();
    _notify();
    return landed.length;
  }

  /// Cable workflow: bring files in from a USB stick or SSD.
  Future<int> importFromDrive(List<String> paths) async {
    final landed = await drive.importAll(paths);
    if (landed.isEmpty) return 0;
    _received.insertAll(0, landed);
    await _save();
    _notify();
    return landed.length;
  }

  /// Link for Safari/Chrome on another phone. The code rides in the fragment so
  /// it never reaches the server as part of a request.
  Future<Uri?> buildWebUri() async {
    await _refreshPrimaryAddress();
    final host = _primaryAddress;
    if (host == null) return null;
    return Uri(
      scheme: 'http',
      host: host,
      port: port,
      fragment: pairingCode,
    );
  }

  // ------------------------------------------------------------------ staging

  void stageFiles(List<File> files) {
    final server = _server;
    if (server == null) return;
    for (final file in files) {
      if (!file.existsSync()) continue;
      server.addToOutbox(file);
    }
    _notify();
  }

  void unstage(String id) {
    _server?.removeFromOutbox(id);
    _notify();
  }

  void clearStaged() {
    _server?.clearOutbox();
    _notify();
  }

  // ------------------------------------------------------------------ dialing

  Future<TransferClient> _openClient(
    Peer peer, {
    String? code,
    bool remember = true,
  }) async {
    final client = TransferClient(host: peer.address, port: peer.port);
    RemoteInfo info;
    try {
      info = await client.info();
    } catch (error) {
      client.close();
      throw TransferException('${strings.cannotReach} ($error)');
    }
    final candidate = code ?? _trusted[peer.id] ?? _trusted[info.deviceId];
    if (candidate != null) {
      try {
        await client.unlock(candidate);
        if (remember && settings.rememberPeers) {
          _trusted[peer.id] = candidate;
          unawaited(_save());
        }
        return client;
      } catch (_) {
        // Stale code — fall through and ask the user again.
      }
    }
    client.close();
    throw PairingRequired(peer, info);
  }

  Future<Peer> connectManually({
    required String host,
    required int port,
    String? code,
    bool remember = true,
  }) async {
    final cleanHost = sanitizeHost(host);
    if (cleanHost == null || port <= 0 || port > 65535) {
      throw TransferException('bad address');
    }
    final client = TransferClient(host: cleanHost, port: port);
    try {
      final info = await client.info();
      if (code != null && code.isNotEmpty) {
        await client.unlock(code);
      }
      final peer = Peer(
        id: info.deviceId,
        name: info.name,
        address: cleanHost,
        port: port,
        platform: info.platform,
        lastSeen: DateTime.now(),
      );
      if (remember && settings.rememberPeers) {
        if (code != null && code.isNotEmpty) _trusted[peer.id] = code;
        _pinned[peer.id] = peer;
        _peers = _mergePeers(_peers);
        unawaited(_save());
      }
      _notify();
      return peer;
    } finally {
      client.close();
    }
  }

  // ------------------------------------------------------------------ sending

  Future<void> sendStagedTo(Peer peer, {String? code}) async {
    final paths = stagedFiles.map((item) => item.path).toList(growable: false);
    if (paths.isEmpty) return;
    final ok = await sendPathsTo(peer, paths, code: code);
    if (ok) clearStaged();
  }

  Future<bool> sendPathsTo(Peer peer, List<String> paths, {String? code}) async {
    final client = await _openClient(peer, code: code);
    var allSucceeded = true;
    try {
      for (final path in paths) {
        allSucceeded = await _sendOne(client, peer, path) && allSucceeded;
      }
    } finally {
      client.close();
    }
    return allSucceeded;
  }

  Future<bool> _sendOne(TransferClient client, Peer peer, String path) async {
    final file = File(path);
    var size = 0;
    try {
      size = await file.length();
    } catch (_) {}
    final task = TransferTask(
      id: randomHex(8),
      peerName: peer.name,
      fileName: baseName(path),
      size: size,
      direction: TransferDirection.outgoing,
      status: TransferStatus.running,
    );
    _tasks.insert(0, task);
    _notify();
    final meter = _Speedometer();
    try {
      await client.upload(
        file: file,
        name: baseName(path),
        onProgress: (sent) {
          task.transferred = sent;
          task.bytesPerSecond = meter.rate(sent);
          _notifyThrottled();
        },
        isCanceled: () => task.status == TransferStatus.canceled,
      );
      task.status = TransferStatus.done;
      task.transferred = size;
      return true;
    } on TransferCanceled {
      task.status = TransferStatus.canceled;
      return false;
    } catch (error) {
      task.status = TransferStatus.failed;
      task.error = '$error';
      return false;
    } finally {
      task.bytesPerSecond = 0;
      _tasks.sort((a, b) => b.startedAt.compareTo(a.startedAt));
      _notify();
      unawaited(_save());
    }
  }

  Future<List<SharedItem>> browse(Peer peer, {String? code}) async {
    final client = await _openClient(peer, code: code);
    try {
      return await client.outbox();
    } finally {
      client.close();
    }
  }

  Future<ReceivedItem?> pullFile(
    Peer peer,
    SharedItem item, {
    String? code,
  }) async {
    final client = await _openClient(peer, code: code);
    final task = TransferTask(
      id: randomHex(8),
      peerName: peer.name,
      fileName: item.name,
      size: item.size,
      direction: TransferDirection.incoming,
      status: TransferStatus.running,
    );
    _tasks.insert(0, task);
    _notify();
    final meter = _Speedometer();
    try {
      final file = await client.download(
        item: item,
        dir: paths.receivedDir,
        onProgress: (received) {
          task.transferred = received;
          task.bytesPerSecond = meter.rate(received);
          _notifyThrottled();
        },
        isCanceled: () => task.status == TransferStatus.canceled,
      );
      final stat = await file.stat();
      final received = ReceivedItem(
        id: task.id,
        name: baseName(file.path),
        size: stat.size,
        path: file.path,
        from: peer.name,
        at: DateTime.now(),
      );
      _received.insert(0, received);
      task.status = TransferStatus.done;
      task.transferred = stat.size;
      await _save();
      return received;
    } on TransferCanceled {
      task.status = TransferStatus.canceled;
      return null;
    } catch (error) {
      task.status = TransferStatus.failed;
      task.error = '$error';
      return null;
    } finally {
      client.close();
      task.bytesPerSecond = 0;
      _notify();
    }
  }

  void cancel(TransferTask task) {
    if (!task.isActive) return;
    task.status = TransferStatus.canceled;
    _notify();
  }

  // ---------------------------------------------------------------- receiving

  void _onServerEvent(ServerEvent event) {
    switch (event) {
      case IncomingStarted():
        _tasks.insert(
          0,
          TransferTask(
            id: event.id,
            peerName: event.from.isEmpty ? '—' : event.from,
            fileName: event.name,
            size: event.size,
            direction: TransferDirection.incoming,
            status: TransferStatus.running,
          ),
        );
        _notify();
      case IncomingProgress():
        final task = _taskById(event.id);
        if (task != null) {
          task.transferred = event.received;
          task.bytesPerSecond = _meters
              .putIfAbsent(event.id, _Speedometer.new)
              .rate(event.received);
          _notifyThrottled();
        }
      case IncomingFinished():
        final task = _taskById(event.item.id);
        if (task != null) {
          task.status = TransferStatus.done;
          task.transferred = event.item.size;
          task.bytesPerSecond = 0;
        }
        _meters.remove(event.item.id);
        _received.insert(0, event.item);
        _notify();
        unawaited(_save());
      case IncomingFailed():
        final task = _taskById(event.id);
        if (task != null) {
          task.status = TransferStatus.failed;
          task.error = event.message;
        }
        _notify();
    }
  }

  TransferTask? _taskById(String id) {
    for (final task in _tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  // ------------------------------------------------------------------ library

  Future<void> deleteReceived(ReceivedItem item) async {
    _received.removeWhere((entry) => entry.id == item.id);
    try {
      final file = File(item.path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
    await _save();
    _notify();
  }

  Future<void> clearReceived() async {
    for (final item in List<ReceivedItem>.of(_received)) {
      try {
        final file = File(item.path);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
    _received.clear();
    await _save();
    _notify();
  }

  Future<void> clearHistory() async {
    _tasks.removeWhere((task) => !task.isActive);
    await _save();
    _notify();
  }

  // ----------------------------------------------------------------- settings

  Future<void> setDeviceName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    settings.deviceName = trimmed;
    _server?.deviceName = trimmed;
    _discovery?.deviceName = trimmed;
    _notify();
    await _save();
  }

  Future<void> setArabic(bool value) async {
    settings.arabic = value;
    _notify();
    await _save();
  }

  Future<void> setRememberPeers(bool value) async {
    settings.rememberPeers = value;
    if (!value) _trusted.clear();
    _notify();
    await _save();
  }

  Future<void> setPort(int value) async {
    if (value <= 1024 || value > 65000) return;
    settings.port = value;
    if (_receiving) {
      await _server?.stop();
      await startReceiving(preferredPort: value);
    } else {
      _notify();
      await _save();
    }
  }

  void rotatePairingCode() {
    _server?.rotateCode();
    _notify();
  }

  // --------------------------------------------------------------- persistence

  void _loadState() {
    Map<String, dynamic> raw = const {};
    try {
      if (paths.stateFile.existsSync()) {
        raw = jsonDecode(paths.stateFile.readAsStringSync()) as Map<String, dynamic>;
      }
    } catch (_) {
      raw = const {};
    }
    _deviceId = (raw['deviceId'] as String?) ?? randomHex(8);
    final settingsJson = raw['settings'];
    settings = settingsJson is Map<String, dynamic>
        ? AppSettings.fromJson(settingsJson)
        : AppSettings(deviceName: _defaultName());
    final history = raw['history'];
    if (history is List) {
      for (final entry in history) {
        if (entry is Map<String, dynamic>) {
          _tasks.add(TransferTask.fromJson(entry));
        }
      }
    }
    final received = raw['received'];
    if (received is List) {
      for (final entry in received) {
        if (entry is Map<String, dynamic>) {
          final item = ReceivedItem.fromJson(entry);
          if (File(item.path).existsSync()) _received.add(item);
        }
      }
    }
    final trusted = raw['trusted'];
    if (trusted is Map) {
      trusted.forEach((key, value) {
        if (key is String && value is String) _trusted[key] = value;
      });
    }
    final pinned = raw['pinned'];
    if (pinned is List) {
      for (final entry in pinned) {
        if (entry is Map<String, dynamic>) {
          final peer = Peer(
            id: (entry['id'] as String?) ?? '',
            name: (entry['name'] as String?) ?? 'Device',
            address: (entry['address'] as String?) ?? '',
            port: (entry['port'] as num?)?.toInt() ?? 0,
            platform: platformFromName(entry['platform'] as String?),
            lastSeen: DateTime.fromMillisecondsSinceEpoch(0),
          );
          if (peer.id.isNotEmpty && peer.address.isNotEmpty) {
            _pinned[peer.id] = peer;
          }
        }
      }
    }
  }

  String _defaultName() {
    final suffix = randomHex(2).toUpperCase();
    return platform == DevicePlatform.ios ? 'iPhone $suffix' : 'Android $suffix';
  }

  Future<void> _save() async {
    final data = <String, dynamic>{
      'deviceId': _deviceId,
      'settings': settings.toJson(),
      'history': _tasks
          .where((task) => !task.isActive)
          .take(80)
          .map((task) => task.toJson())
          .toList(),
      'received': _received.take(200).map((item) => item.toJson()).toList(),
      'trusted': _trusted,
      'pinned': _pinned.values
          .map((peer) => {
                'id': peer.id,
                'name': peer.name,
                'address': peer.address,
                'port': peer.port,
                'platform': platformName(peer.platform),
              })
          .toList(),
    };
    try {
      await paths.stateFile
          .writeAsString(jsonEncode(data), flush: true);
    } catch (_) {}
  }

  void _notify() {
    _lastNotify = DateTime.now();
    notifyListeners();
  }

  void _notifyThrottled() {
    final now = DateTime.now();
    if (now.difference(_lastNotify).inMilliseconds < 100) return;
    _notify();
  }

  @override
  void dispose() {
    unawaited(_discovery?.dispose());
    unawaited(_server?.dispose());
    super.dispose();
  }
}

class _Speedometer {
  int _lastBytes = 0;
  DateTime _lastAt = DateTime.now();
  double _rate = 0;

  double rate(int bytes) {
    final now = DateTime.now();
    final seconds = now.difference(_lastAt).inMicroseconds / 1000000;
    if (seconds >= 0.2) {
      final instant = (bytes - _lastBytes) / seconds;
      _rate = _rate == 0 ? instant : _rate * 0.65 + instant * 0.35;
      _lastBytes = bytes;
      _lastAt = now;
    }
    return _rate;
  }
}
