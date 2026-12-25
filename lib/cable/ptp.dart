/// PTP — Picture Transfer Protocol, PIMA 15740.
///
/// An iPhone plugged into a USB host enumerates as a Still Image device, so an
/// Android phone can pull photos and videos off it over the cable with no
/// pairing, no jailbreak and no computer in the middle.
///
/// The transport is injected so the protocol can be exercised without hardware.
library;

import 'dart:typed_data';

class PtpOp {
  static const int openSession = 0x1002;
  static const int closeSession = 0x1003;
  static const int getDeviceInfo = 0x1004;
  static const int getStorageIds = 0x1005;
  static const int getObjectHandles = 0x1007;
  static const int getObjectInfo = 0x1008;
  static const int getObject = 0x1009;
}

class PtpRc {
  static const int ok = 0x2001;
  static const int generalError = 0x2002;
  static const int sessionNotOpen = 0x2003;
  static const int operationNotSupported = 0x2005;
  static const int invalidObjectHandle = 0x2009;
  static const int sessionAlreadyOpen = 0x201E;
}

class PtpContainerType {
  static const int command = 1;
  static const int data = 2;
  static const int response = 3;
  static const int event = 4;
}

class PtpFormat {
  static const int association = 0x3001;
  static const int jpeg = 0x3801;
  static const int gif = 0x3807;
  static const int heic = 0x3808;
  static const int png = 0x380B;
  static const int mov = 0x300D;
  static const int mp4 = 0x300B;
  static const int dng = 0x3811;

  /// PTP format code to file extension, for the formats an iPhone hands out.
  static const Map<int, String> extensions = {
    jpeg: 'jpg',
    heic: 'heic',
    png: 'png',
    gif: 'gif',
    mov: 'mov',
    mp4: 'mp4',
    dng: 'dng',
    0x3802: 'jpg',
    0x3803: 'jpg',
  };
}

/// Byte pipe to the device: bulk transfers on Android, a fake in tests.
abstract class PtpTransport {
  Future<void> write(Uint8List data);

  /// Returns at least one byte unless the device went away; may return less
  /// than [length].
  Future<Uint8List> read(int length, {int timeoutMs = 2000});

  Future<void> close();
}

class PtpException implements Exception {
  PtpException(this.message, [this.code]);

  final String message;
  final int? code;

  @override
  String toString() =>
      code == null ? message : '$message (0x${code!.toRadixString(16)})';
}

class PtpObject {
  const PtpObject({
    required this.handle,
    required this.format,
    required this.size,
    required this.name,
    this.storageId = 0,
    this.capturedAt,
  });

  final int handle;
  final int format;
  final int size;
  final String name;
  final int storageId;
  final DateTime? capturedAt;

  static const Set<String> _mediaExtensions = {
    '.jpg',
    '.jpeg',
    '.heic',
    '.png',
    '.gif',
    '.mov',
    '.mp4',
    '.m4v',
    '.dng',
  };

  bool get isFolder => format == PtpFormat.association;

  String get extension {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot).toLowerCase();
  }

  bool get isMedia =>
      !isFolder &&
      (PtpFormat.extensions.containsKey(format) || _mediaExtensions.contains(extension));

  String get safeName {
    final cleaned = name.replaceAll(RegExp(r'[/\\\u0000]'), '_').trim();
    if (cleaned.isNotEmpty) return cleaned;
    return 'IMG_$handle.${PtpFormat.extensions[format] ?? 'bin'}';
  }

  @override
  String toString() => 'PtpObject($handle, $name, $size)';
}

class PtpDeviceInfo {
  const PtpDeviceInfo({
    required this.manufacturer,
    required this.model,
    required this.version,
    required this.serial,
  });

  final String manufacturer;
  final String model;
  final String version;
  final String serial;

  bool get looksLikeApple =>
      manufacturer.toLowerCase().contains('apple') ||
      model.toLowerCase().contains('iphone');

  @override
  String toString() => '$manufacturer $model'.trim();
}

class PtpResponse {
  const PtpResponse(this.code, this.params, this.data);

  final int code;
  final List<int> params;
  final Uint8List? data;
}

/// Builds the byte layout of PTP containers.
class PtpCodec {
  static Uint8List command(int code, int transactionId, List<int> params) =>
      _container(PtpContainerType.command, code, transactionId, params, null);

  static Uint8List data(int code, int transactionId, List<int> payload) =>
      _container(PtpContainerType.data, code, transactionId, const [], payload);

  static Uint8List response(int code, int transactionId, List<int> params) =>
      _container(PtpContainerType.response, code, transactionId, params, null);

  static Uint8List _container(
    int type,
    int code,
    int transactionId,
    List<int> params,
    List<int>? payload,
  ) {
    final body = payload?.length ?? params.length * 4;
    final out = Uint8List(12 + body);
    final view = ByteData.sublistView(out);
    view.setUint32(0, out.length, Endian.little);
    view.setUint16(4, type, Endian.little);
    view.setUint16(6, code, Endian.little);
    view.setUint32(8, transactionId, Endian.little);
    for (var i = 0; i < params.length; i++) {
      view.setUint32(12 + i * 4, params[i], Endian.little);
    }
    if (payload != null) out.setRange(12, out.length, payload);
    return out;
  }

  /// PTP strings are UTF-16LE with a NUL terminator, prefixed by a byte count.
  static Uint8List ptpString(String value) {
    final units = <int>[];
    for (final unit in value.codeUnits) {
      units
        ..add(unit & 0xFF)
        ..add((unit >> 8) & 0xFF);
    }
    units
      ..add(0)
      ..add(0);
    return Uint8List.fromList([units.length, ...units]);
  }
}

/// Sequential reader over a PTP payload.
class PtpReader {
  PtpReader(this._bytes);

  final Uint8List _bytes;
  int _offset = 0;

  int get remaining => _bytes.length - _offset;

  int u8() {
    if (remaining < 1) throw PtpException('truncated payload');
    return _bytes[_offset++];
  }

  int u16() {
    if (remaining < 2) throw PtpException('truncated payload');
    final value = _bytes[_offset] | (_bytes[_offset + 1] << 8);
    _offset += 2;
    return value;
  }

  int u32() {
    if (remaining < 4) throw PtpException('truncated payload');
    final value = _bytes[_offset] |
        (_bytes[_offset + 1] << 8) |
        (_bytes[_offset + 2] << 16) |
        (_bytes[_offset + 3] << 24);
    _offset += 4;
    return value & 0xFFFFFFFF;
  }

  List<int> u32Array() {
    final count = u32();
    return [for (var i = 0; i < count; i++) u32()];
  }

  Uint8List raw(int length) {
    if (remaining < length) throw PtpException('truncated payload');
    final slice = Uint8List.sublistView(_bytes, _offset, _offset + length);
    _offset += length;
    return slice;
  }

  String ptpString() {
    final length = u8();
    if (length == 0) return '';
    final raw = this.raw(length);
    final units = <int>[];
    for (var i = 0; i + 1 < raw.length; i += 2) {
      final unit = raw[i] | (raw[i + 1] << 8);
      if (unit == 0) break;
      units.add(unit);
    }
    return String.fromCharCodes(units);
  }
}

class PtpSession {
  PtpSession(this.transport);

  final PtpTransport transport;

  final List<int> _pending = <int>[];
  int _transactionId = 0;
  bool _open = false;

  bool get isOpen => _open;

  Future<PtpDeviceInfo> open() async {
    await _transact(PtpOp.openSession, const [1]);
    _open = true;
    final response = await _transact(PtpOp.getDeviceInfo, const [], expectData: true);
    return PtpSession.parseDeviceInfo(response.data!);
  }

  Future<void> close() async {
    if (_open) {
      try {
        await _transact(PtpOp.closeSession, const []);
      } on PtpException {
        // the device may have dropped the session already
      }
      _open = false;
    }
    await transport.close();
  }

  Future<List<int>> storageIds() async {
    final response = await _transact(PtpOp.getStorageIds, const [], expectData: true);
    return PtpReader(response.data!).u32Array();
  }

  Future<List<int>> objectHandles(int storageId, {int parent = 0xFFFFFFFF}) async {
    final response = await _transact(
      PtpOp.getObjectHandles,
      [storageId, 0, parent],
      expectData: true,
    );
    final data = response.data;
    if (data == null || data.length < 4) return const [];
    return PtpReader(data).u32Array();
  }

  Future<PtpObject> objectInfo(int handle) async {
    final response = await _transact(PtpOp.getObjectInfo, [handle], expectData: true);
    return PtpSession.parseObjectInfo(handle, response.data!);
  }

  /// Every media object on the device; folders are skipped.
  Future<List<PtpObject>> mediaObjects({void Function(int done, int total)? onProgress}) async {
    final storages = await storageIds();
    final objects = <PtpObject>[];
    for (final storage in storages) {
      final handles = await objectHandles(storage);
      for (var i = 0; i < handles.length; i++) {
        onProgress?.call(i + 1, handles.length);
        try {
          final object = await objectInfo(handles[i]);
          if (object.isMedia) objects.add(object);
        } on PtpException {
          // one unreadable handle must not stop the whole import
        }
      }
    }
    objects.sort((a, b) => a.name.compareTo(b.name));
    return objects;
  }

  /// Streams one object; returns the number of bytes written to [sink].
  Future<int> download(PtpObject object, void Function(Uint8List chunk) sink) async {
    _transactionId = (_transactionId + 1) & 0xFFFFFFFF;
    await transport.write(PtpCodec.command(PtpOp.getObject, _transactionId, [object.handle]));

    final header = await _readExact(12);
    final view = ByteData.sublistView(header);
    final length = view.getUint32(0, Endian.little);
    final type = view.getUint16(4, Endian.little);
    if (type != PtpContainerType.data) {
      throw PtpException('expected a data phase, got container $type');
    }
    var remaining = length - 12;
    var total = 0;
    const chunkSize = 256 * 1024;
    while (remaining > 0) {
      final want = remaining < chunkSize ? remaining : chunkSize;
      final chunk = await _readExact(want);
      remaining -= chunk.length;
      total += chunk.length;
      sink(chunk);
    }
    final response = await _readContainer();
    if (response.code != PtpRc.ok) {
      throw PtpException('the device refused the download', response.code);
    }
    return total;
  }

  Future<PtpResponse> _transact(
    int operation,
    List<int> params, {
    bool expectData = false,
  }) async {
    _transactionId = (_transactionId + 1) & 0xFFFFFFFF;
    await transport.write(PtpCodec.command(operation, _transactionId, params));
    final response = await _readContainer();
    if (response.code != PtpRc.ok && response.code != PtpRc.sessionAlreadyOpen) {
      throw PtpException(
        'operation 0x${operation.toRadixString(16)} failed',
        response.code,
      );
    }
    if (expectData && response.data == null) {
      throw PtpException(
        'operation 0x${operation.toRadixString(16)} returned no data',
        response.code,
      );
    }
    return response;
  }

  /// Reads containers until the response phase, keeping any data payload.
  Future<PtpResponse> _readContainer() async {
    Uint8List? data;
    while (true) {
      final header = await _readExact(12);
      final view = ByteData.sublistView(header);
      final length = view.getUint32(0, Endian.little);
      final type = view.getUint16(4, Endian.little);
      final code = view.getUint16(6, Endian.little);
      final body = length > 12 ? await _readExact(length - 12) : Uint8List(0);
      if (type == PtpContainerType.data) {
        data = body;
        continue;
      }
      if (type == PtpContainerType.event) continue;
      if (type != PtpContainerType.response) {
        throw PtpException('unexpected container type $type');
      }
      final params = <int>[];
      final bodyView = ByteData.sublistView(body);
      for (var i = 0; i + 4 <= body.length; i += 4) {
        params.add(bodyView.getUint32(i, Endian.little));
      }
      return PtpResponse(code, params, data);
    }
  }

  Future<Uint8List> _readExact(int length) async {
    while (_pending.length < length) {
      final chunk = await transport.read(length - _pending.length);
      if (chunk.isEmpty) {
        throw PtpException('the device stopped sending (wanted $length bytes)');
      }
      _pending.addAll(chunk);
    }
    final out = Uint8List.fromList(_pending.sublist(0, length));
    _pending.removeRange(0, length);
    return out;
  }

  static PtpDeviceInfo parseDeviceInfo(Uint8List payload) {
    final reader = PtpReader(payload);
    reader.u16(); // standard version
    reader.u32(); // vendor extension id
    reader.u16(); // vendor extension version
    reader.ptpString(); // vendor extension description
    reader.u16(); // functional mode
    reader.u32Array(); // operations supported
    reader.u32Array(); // events supported
    reader.u32Array(); // device properties supported
    reader.u32Array(); // capture formats
    reader.u32Array(); // image formats
    final manufacturer = reader.ptpString();
    final model = reader.ptpString();
    final version = reader.ptpString();
    final serial = reader.remaining > 0 ? reader.ptpString() : '';
    return PtpDeviceInfo(
      manufacturer: manufacturer,
      model: model,
      version: version,
      serial: serial,
    );
  }

  static PtpObject parseObjectInfo(int handle, Uint8List payload) {
    final reader = PtpReader(payload);
    final storageId = reader.u32();
    final format = reader.u16();
    reader.u16(); // protection status
    final size = reader.u32();
    reader.u16(); // thumbnail format
    reader.u32(); // thumbnail size
    reader.u32(); // thumbnail width
    reader.u32(); // thumbnail height
    reader.u32(); // image width
    reader.u32(); // image height
    reader.u32(); // image bit depth
    reader.u32(); // parent object
    reader.u16(); // association type
    reader.u32(); // association description
    reader.u32(); // sequence number
    final name = reader.ptpString();
    final captured = reader.ptpString();
    return PtpObject(
      handle: handle,
      format: format,
      size: size,
      name: name,
      storageId: storageId,
      capturedAt: _parsePtpDate(captured),
    );
  }

  static DateTime? _parsePtpDate(String value) {
    if (value.length < 15) return null;
    try {
      return DateTime.parse(value.trim());
    } on FormatException {
      return null;
    }
  }
}
