import 'package:flutter/services.dart';

import 'ptp.dart';

/// A USB device that is plugged into this phone.
class CableDevice {
  const CableDevice({
    required this.id,
    required this.label,
    required this.apple,
    required this.stillImage,
    required this.granted,
  });

  final int id;
  final String label;
  final bool apple;
  final bool stillImage;
  final bool granted;

  static CableDevice? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! int) return null;
    return CableDevice(
      id: id,
      label: (raw['name'] as String?)?.trim().isNotEmpty == true
          ? raw['name'] as String
          : 'USB device',
      apple: raw['apple'] == true,
      stillImage: raw['stillImage'] == true,
      granted: raw['granted'] == true,
    );
  }

  @override
  String toString() => '$label (#$id)';
}

/// Thrown when the platform has no USB host support (iOS, desktop).
class CableUnsupported implements Exception {
  const CableUnsupported();

  @override
  String toString() => 'USB host mode is only available on Android';
}

/// Method channel bridge to the Kotlin side, which owns the raw USB pipe.
class PtpUsb {
  const PtpUsb._();

  static const MethodChannel channel = MethodChannel('fileshare/ptp');

  static Future<List<CableDevice>> devices() async {
    try {
      final raw = await channel.invokeMethod<List<Object?>>('devices');
      return [
        for (final entry in raw ?? const <Object?>[])
          ?CableDevice.fromMap(entry),
      ];
    } on MissingPluginException {
      throw const CableUnsupported();
    }
  }

  static Future<bool> requestPermission(int id) async {
    try {
      return await channel.invokeMethod<bool>('requestPermission', {'id': id}) ?? false;
    } on MissingPluginException {
      throw const CableUnsupported();
    }
  }

  static Future<CableTransport> open(int id, {String mode = 'ptp'}) async {
    try {
      final info = await channel
          .invokeMethod<Map<Object?, Object?>>('open', {'id': id, 'mode': mode});
      return CableTransport(name: (info?['name'] as String?) ?? 'USB device');
    } on MissingPluginException {
      throw const CableUnsupported();
    }
  }
}

/// Bulk-transfer transport over the claimed USB interface.
class CableTransport implements PtpTransport {
  CableTransport({required this.name});

  final String name;
  bool _closed = false;

  @override
  Future<void> write(Uint8List data) async {
    if (_closed) throw PtpException('transport closed');
    final sent = await PtpUsb.channel.invokeMethod<int>('write', {'data': data}) ?? 0;
    if (sent != data.length) {
      throw PtpException('short write: $sent of ${data.length} bytes');
    }
  }

  @override
  Future<Uint8List> read(int length, {int timeoutMs = 2000}) async {
    if (_closed) throw PtpException('transport closed');
    final bytes = await PtpUsb.channel
        .invokeMethod<Uint8List>('read', {'length': length, 'timeout': timeoutMs});
    return bytes ?? Uint8List(0);
  }

  /// Switches the pipe to a TLS session, as lockdown asks after pairing.
  Future<void> startTls() async {
    if (_closed) throw PtpException('transport closed');
    await PtpUsb.channel.invokeMethod<void>('tlsStart');
  }

  /// Drops back to plain framing so another usbmux port can be opened.
  Future<void> stopTls() async {
    if (_closed) return;
    await PtpUsb.channel.invokeMethod<void>('tlsStop');
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await PtpUsb.channel.invokeMethod<void>('close');
    } on MissingPluginException {
      // nothing to release
    }
  }
}
