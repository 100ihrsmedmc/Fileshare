import 'dart:convert';
import 'dart:math';

/// Wire contract shared by the Fileshare server and client.
class Proto {
  const Proto._();

  static const String appId = 'fileshare';
  static const int version = 1;
  static const int defaultPort = 45213;
  static const int beaconPort = 45214;
  static const int chunkSize = 512 * 1024;

  static const String hCode = 'x-fileshare-code';
  static const String hToken = 'x-fileshare-token';
  static const String hName = 'x-fileshare-name';
  static const String hId = 'x-fileshare-id';
  static const String hOffset = 'x-fileshare-offset';
  static const String hTotal = 'x-fileshare-total';
  static const String hReceived = 'x-fileshare-received';

  static const String pathInfo = '/api/v1/info';
  static const String pathUnlock = '/api/v1/unlock';
  static const String pathOutbox = '/api/v1/outbox';
  static const String pathUpload = '/api/v1/upload';
  static const String pathDownload = '/api/v1/download';
}

final Random _rng = Random.secure();

String randomHex(int byteCount) {
  final buffer = StringBuffer();
  for (var i = 0; i < byteCount; i++) {
    buffer.write(_rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// Six digits, no ambiguous characters, readable across a room.
String randomPairingCode() {
  const digits = '23456789';
  return List.generate(6, (_) => digits[_rng.nextInt(digits.length)]).join();
}

final RegExp _idPattern = RegExp(r'^[a-f0-9]{6,64}$');

bool isValidId(String value) => _idPattern.hasMatch(value);

String encodeFileName(String name) => base64Url.encode(utf8.encode(name));

String decodeFileName(String value) {
  try {
    return utf8.decode(base64Url.decode(base64Url.normalize(value)));
  } catch (_) {
    return 'file';
  }
}

/// Keeps incoming names inside the inbox directory and readable on disk.
String safeFileName(String raw) {
  var name = raw.split(RegExp(r'[/\\]')).last;
  name = name.replaceAll(RegExp(r'[\x00-\x1f]'), '').trim();
  if (name.isEmpty || name == '.' || name == '..') return 'file';
  if (name.length > 180) {
    final dot = name.lastIndexOf('.');
    final ext = dot > 0 && name.length - dot <= 12 ? name.substring(dot) : '';
    name = name.substring(0, 180 - ext.length) + ext;
  }
  return name;
}

class JoinLink {
  const JoinLink({
    required this.host,
    required this.port,
    required this.code,
    this.deviceName,
  });

  final String host;
  final int port;
  final String code;
  final String? deviceName;

  String encode() {
    final query = <String, String>{
      'h': host,
      'p': '$port',
      'c': code,
      if (deviceName != null && deviceName!.isNotEmpty) 'n': deviceName!,
    };
    return Uri(scheme: 'fileshare', host: 'join', queryParameters: query)
        .toString();
  }

  static JoinLink? tryParse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    Uri? uri;
    final direct = Uri.tryParse(trimmed);
    if (direct != null && direct.scheme == 'fileshare') {
      uri = direct;
    } else {
      // Tolerate a bare "host:port:code" string typed by hand.
      final parts = trimmed.split(RegExp(r'[\s:,]+'));
      if (parts.length >= 3) {
        final port = int.tryParse(parts[1]);
        if (port != null) {
          return JoinLink(host: parts[0], port: port, code: parts[2]);
        }
      }
      return null;
    }
    final params = uri.queryParameters;
    final port = int.tryParse(params['p'] ?? '');
    final host = params['h'];
    final code = params['c'];
    if (host == null || host.isEmpty || port == null || code == null) {
      return null;
    }
    if (params['t'] == 'f') return JoinLink(host: host, port: port, code: code);
    return JoinLink(
      host: host,
      port: port,
      code: code,
      deviceName: params['n'],
    );
  }
}

/// Rejects ugrades the raw value of an IPv4/host string before dialling.
String? sanitizeHost(String raw) {
  final host = raw.trim();
  if (host.isEmpty || host.length > 253) return null;
  if (!RegExp(r'^[A-Za-z0-9\.\-:]+$').hasMatch(host)) return null;
  return host;
}
