import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/models.dart';
import 'protocol.dart';

/// Finds other Fileshare devices on the same network using UDP beacons.
/// No internet, no DNS, no cloud — only the local link.
class Discovery {
  Discovery({
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    required this.tcpPort,
  });

  final String deviceId;
  String deviceName;
  final DevicePlatform platform;
  final int tcpPort;

  RawDatagramSocket? _socket;
  Timer? _timer;
  final Map<String, Peer> _peers = {};
  final StreamController<List<Peer>> _controller =
      StreamController<List<Peer>>.broadcast();
  List<InternetAddress> _targets = [InternetAddress('255.255.255.255')];
  int _tick = 0;

  Stream<List<Peer>> get peers => _controller.stream;
  List<Peer> get current => _sorted();

  Future<void> start() async {
    if (_socket != null) return;
    final socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      Proto.beaconPort,
      reuseAddress: true,
    );
    socket.broadcastEnabled = true;
    _socket = socket;
    socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = socket.receive();
      if (datagram != null) _onDatagram(datagram);
    });
    await _refreshTargets();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _pulse());
    _pulse();
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _socket?.close();
    _socket = null;
    _peers.clear();
    if (!_controller.isClosed) _controller.add(const []);
  }

  Future<void> dispose() async {
    await stop();
    await _controller.close();
  }

  void _pulse() {
    _tick++;
    if (_tick % 5 == 1) unawaited(_refreshTargets());
    _announce();
    final before = _peers.length;
    _peers.removeWhere((_, peer) => !peer.isAlive);
    if (_peers.length != before) _emit();
  }

  Future<void> _refreshTargets() async {
    final targets = <String>{'255.255.255.255'};
    try {
      for (final interface in await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      )) {
        for (final address in interface.addresses) {
          final parts = address.address.split('.');
          if (parts.length != 4) continue;
          targets.add('${parts[0]}.${parts[1]}.${parts[2]}.255');
        }
      }
    } catch (_) {}
    _targets = targets.map(InternetAddress.new).toList(growable: false);
  }

  void _announce() {
    final socket = _socket;
    if (socket == null) return;
    final payload = utf8.encode(jsonEncode({
      'app': Proto.appId,
      'v': Proto.version,
      'id': deviceId,
      'name': deviceName,
      'port': tcpPort,
      'platform': platformName(platform),
    }));
    for (final target in _targets) {
      try {
        socket.send(payload, target, Proto.beaconPort);
      } catch (_) {}
    }
    for (final peer in _peers.values) {
      try {
        socket.send(
          payload,
          InternetAddress(peer.address),
          Proto.beaconPort,
        );
      } catch (_) {}
    }
  }

  void _onDatagram(Datagram datagram) {
    Map<String, dynamic> beacon;
    try {
      beacon = jsonDecode(utf8.decode(datagram.data)) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    if (beacon['app'] != Proto.appId) return;
    if ((beacon['v'] as num?)?.toInt() != Proto.version) return;
    final peer = Peer.fromBeacon(beacon, datagram.address.address);
    if (peer.id.isEmpty || peer.id == deviceId || peer.port == 0) return;
    _peers[peer.id] = peer;
    _emit();
  }

  List<Peer> _sorted() {
    final list = _peers.values.toList(growable: false)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  void _emit() {
    if (_controller.isClosed) return;
    _controller.add(_sorted());
  }
}
