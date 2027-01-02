import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'afc.dart';
import 'identity.dart';
import 'lockdown.dart';
import 'plist.dart';
import 'ptp.dart';
import 'usbmux.dart';

/// Where the pair record lives between runs.
abstract class PairingStore {
  Future<Map<String, dynamic>?> read();
  Future<void> write(Map<String, dynamic> record);
  Future<void> clear();
}

class MemoryPairingStore implements PairingStore {
  MemoryPairingStore([this.record]);

  Map<String, dynamic>? record;

  @override
  Future<Map<String, dynamic>?> read() async => record;

  @override
  Future<void> write(Map<String, dynamic> record) async => this.record = record;

  @override
  Future<void> clear() async => record = null;
}

class CableException implements Exception {
  CableException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A paired, authenticated cable session with an iPhone.
///
/// Photos come out over PTP without any of this; this lane adds the Apple
/// lockdown handshake so the app can also read and write the files the iPhone
/// exposes to a computer: the app's own Documents folder and the media folders.
class CableLink {
  CableLink._({
    required this.mux,
    required this.hostId,
    required this.systemBuid,
    required this.startTls,
    required this.stopTls,
  });

  final Usbmux mux;
  final String hostId;
  final String systemBuid;
  final Future<void> Function() startTls;
  final Future<void> Function() stopTls;
  String? deviceName;
  String? productVersion;

  static Future<CableLink> open({
    required PtpTransport pipe,
    required Future<void> Function() startTls,
    required Future<void> Function() stopTls,
    PairingStore? store,
    void Function(String stage)? onStage,
  }) async {
    final mux = Usbmux(pipe);
    final link = CableLink._(
      mux: mux,
      hostId: _uuid(),
      systemBuid: _uuid(),
      startTls: startTls,
      stopTls: stopTls,
    );

    onStage?.call('usbmux');
    try {
      await mux.handshake();
    } on UsbmuxException {
      mux.wrapData = true;
      await mux.handshake();
    }

    onStage?.call('lockdown');
    for (var attempt = 0; ; attempt++) {
      try {
        await mux.connect(Lockdown.port);
        break;
      } on UsbmuxException {
        if (attempt >= 2) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
    }
    final lockdown = Lockdown(mux);
    final type = await lockdown.queryType();
    if (type == null) throw CableException('the iPhone did not answer lockdown');

    link.deviceName = (await lockdown.getValue('DeviceName'))?.toString();
    link.productVersion = (await lockdown.getValue('ProductVersion'))?.toString();

    var record = await store?.read();

    Future<void> pairNow() async {
      final request = {
        'HostID': link.hostId,
        'SystemBUID': link.systemBuid,
        'HostCertificate': HostIdentity.certificate,
        'HostPrivateKey': HostIdentity.privateKey,
      };
      // iOS answers PairingDialogResponsePending while the Trust sheet is up;
      // the same request has to be sent again until the user taps Trust.
      final deadline = DateTime.now().add(const Duration(seconds: 120));
      Map<String, dynamic> reply;
      while (true) {
        onStage?.call('pair');
        try {
          reply = await lockdown.pair(request);
          break;
        } on LockdownException catch (error) {
          if (error.isTrustPending && DateTime.now().isBefore(deadline)) {
            onStage?.call('trust');
            await Future<void>.delayed(const Duration(seconds: 1));
            continue;
          }
          rethrow;
        }
      }
      record = <String, dynamic>{
        'HostID': link.hostId,
        'SystemBUID': link.systemBuid,
        'HostCertificate': HostIdentity.certificateBase64,
        'HostPrivateKey': HostIdentity.privateKeyBase64,
        'DeviceCertificate': _base64(reply['DeviceCertificate']),
        'RootCertificate': _base64(reply['RootCertificate']),
        'EscrowBag': _base64(reply['EscrowBag']),
      };
      await store?.write(record!);
    }

    if (record == null) await pairNow();

    onStage?.call('session');
    bool secure;
    try {
      secure = await lockdown.startSession((record!['HostID'] as String?) ?? link.hostId);
    } on LockdownException catch (error) {
      // A record left behind by a reset or a newer iOS is refused; drop it and
      // pair again instead of failing the whole transfer.
      if (error.isStalePairing) {
        await store?.clear();
        await pairNow();
        secure = await lockdown.startSession((record!['HostID'] as String?) ?? link.hostId);
      } else {
        rethrow;
      }
    }
    if (secure) await startTls();
    return link;
  }

  /// Opens one of the file services the iPhone exposes.
  Future<Afc> service(String name) async {
    final lockdown = Lockdown(mux);
    final target = await lockdown.startService(name);
    await stopTls();
    await mux.connect(target.port);
    if (target.ssl) await startTls();
    return Afc(mux);
  }

  /// Everything the Files app can see inside this app on the iPhone.
  Future<({Afc afc, String root})> appDocuments({
    String appId = 'dev.ihrsmed.fileshare',
  }) async {
    final afc = await service('com.apple.mobile.house_arrest');
    await mux.writeData(Plist.encodeXml({
      'Command': 'VendDocuments',
      'AppID': appId,
    }));
    final raw = await mux.readData();
    final reply = Plist.decode(Uint8List.fromList(raw));
    if (reply is! Map || reply['Status'] != 'Success') {
      final error = reply is Map ? reply['Error'] : null;
      throw CableException('the iPhone refused the app folder: ${error ?? 'unknown'}');
    }
    return (afc: afc, root: '/');
  }

  /// The media area, where a computer sees DCIM.
  Future<({Afc afc, String root})> mediaArea() async {
    final afc = await service('com.apple.afc');
    return (afc: afc, root: '/DCIM');
  }

  Future<void> close() => mux.pipe.close();

  static String? _base64(Object? value) {
    if (value is Uint8List) return base64Encode(value);
    if (value is String) return value;
    return null;
  }

  static String _uuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0F) | 0x40;
    bytes[8] = (bytes[8] & 0x3F) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
