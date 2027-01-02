import 'dart:typed_data';

import 'plist.dart';
import 'usbmux.dart';

class LockdownException implements Exception {
  LockdownException(this.code);

  /// The `Error` string the device sends, for example
  /// `PairingDialogResponsePending` while the Trust sheet is on screen.
  final String code;

  bool get isTrustPending => code == 'PairingDialogResponsePending';
  bool get isStalePairing => code == 'InvalidHostID' || code == 'PairingDialogResponsePending';

  @override
  String toString() => code;
}

/// The lockdown service. It authenticates this phone to the iPhone once, then
/// hands out ports for the services that can move files.
class Lockdown {
  Lockdown(this.mux);

  final Usbmux mux;

  static const int port = 62078;

  Future<String?> queryType() async {
    final reply = await send({'Request': 'QueryType'});
    return reply['Type'] as String?;
  }

  Future<dynamic> getValue(String key) async {
    final reply = await send({'Request': 'GetValue', 'Key': key});
    return reply['Value'];
  }

  /// Trades host credentials for a pair record the iPhone keeps.
  Future<Map<String, dynamic>> pair(Map<String, dynamic> record) async {
    final reply = await send({
      'Request': 'Pair',
      'PairRecord': record,
      'PairingOptions': {'ExtendedPairingErrors': true},
    });
    return reply;
  }

  Future<bool> startSession(String hostId) async {
    final reply = await send({'Request': 'StartSession', 'HostID': hostId});
    return reply['EnableSessionSSL'] == true;
  }

  Future<ServicePort> startService(String service) async {
    final reply = await send({'Request': 'StartService', 'Service': service});
    final value = reply['Port'];
    if (value is! int) throw LockdownException('no port for $service');
    return ServicePort(port: value, ssl: reply['EnableServiceSSL'] == true);
  }

  Future<Map<String, dynamic>> send(Map<String, dynamic> body) async {
    final request = <String, dynamic>{'Label': 'Fileshare', ...body};
    await mux.writeData(Plist.encodeXml(request));
    final raw = await mux.readData();
    final decoded = Plist.decode(Uint8List.fromList(raw));
    if (decoded is! Map) throw LockdownException('unexpected lockdown reply');
    final reply = decoded.cast<String, dynamic>();
    final error = reply['Error'];
    if (error != null) throw LockdownException('$error');
    return reply;
  }
}

class ServicePort {
  const ServicePort({required this.port, required this.ssl});

  final int port;
  final bool ssl;
}
