import 'dart:convert';
import 'dart:typed_data';

import 'usbmux.dart';

class AfcException implements Exception {
  AfcException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AfcEntry {
  const AfcEntry({required this.name, required this.size, required this.isDir});

  final String name;
  final int size;
  final bool isDir;

  @override
  String toString() => name;
}

/// Apple File Conduit: the service that lists and moves files on the device.
class Afc {
  Afc(this.mux);

  final Usbmux mux;

  static const int opData = 0x02;
  static const int opReadDir = 0x03;
  static const int opReadFile = 0x04;
  static const int opWriteFile = 0x05;
  static const int opSeek = 0x06;
  static const int opTruncate = 0x07;
  static const int opRemove = 0x08;
  static const int opMakeDir = 0x09;
  static const int opFileInfo = 0x0A;
  static const int opDeviceInfo = 0x0B;
  static const int opFileOpen = 0x0D;
  static const int opFileOpenResult = 0x0E;
  static const int opFileClose = 0x14;

  static const int modeReadOnly = 1;
  static const int modeWriteOnly = 3;

  static final Uint8List _magic = ascii.encode('CFA6LPAA');

  int _packet = 0;

  Future<Uint8List> listDir(String path) async {
    final reply = await _call(opReadDir, _cstring(path));
    return reply;
  }

  Future<List<AfcEntry>> entries(String path) async =>
      parseDir(await listDir(path));

  Future<Map<String, String>> info(String path) async =>
      parseInfo(await _call(opFileInfo, _cstring(path)));

  Future<int> open(String path, {int mode = modeReadOnly}) async {
    final payload = Uint8List(_cstring(path).length + 8);
    payload.setRange(0, payload.length - 8, _cstring(path));
    ByteData.sublistView(payload).setUint64(payload.length - 8, mode, Endian.little);
    final reply = await _call(opFileOpen, payload);
    if (reply.length < 8) throw AfcException('no handle for $path');
    return ByteData.sublistView(reply).getUint64(0, Endian.little);
  }

  /// The device may answer with data packets, then a status packet; both are
  /// accepted so the same code works across iOS versions.
  Future<Uint8List> read(int handle, int length) async {
    final payload = Uint8List(16);
    final view = ByteData.sublistView(payload);
    view.setUint64(0, handle, Endian.little);
    view.setUint64(8, length, Endian.little);
    await _send(opReadFile, payload);

    final out = BytesBuilder(copy: false);
    while (true) {
      final reply = await mux.readData();
      final packet = _parse(reply);
      if (packet.operation == opData) {
        out.add(packet.body);
        if (out.length >= length) break;
        continue;
      }
      final status = packet.body.length >= 8
          ? ByteData.sublistView(packet.body).getUint64(0, Endian.little)
          : 0;
      if (status != 0) throw AfcException('AFC read status $status');
      if (packet.body.length > 8) {
        out.add(Uint8List.sublistView(packet.body, 8));
      }
      break;
    }
    return out.takeBytes();
  }

  Future<void> write(int handle, Uint8List data) async {
    final payload = Uint8List(8 + data.length);
    ByteData.sublistView(payload).setUint64(0, handle, Endian.little);
    payload.setRange(8, payload.length, data);
    await _call(opWriteFile, payload);
  }

  Future<void> closeFile(int handle) async {
    final payload = Uint8List(8);
    ByteData.sublistView(payload).setUint64(0, handle, Endian.little);
    await _call(opFileClose, payload);
  }

  Future<void> truncate(String path, [int size = 0]) async {
    final payload = Uint8List(_cstring(path).length + 8);
    payload.setRange(0, payload.length - 8, _cstring(path));
    ByteData.sublistView(payload).setUint64(payload.length - 8, size, Endian.little);
    await _call(opTruncate, payload);
  }

  Future<void> mkdir(String path) async => _call(opMakeDir, _cstring(path));

  Future<void> remove(String path) async => _call(opRemove, _cstring(path));

  Future<void> push(String path, List<int> bytes, {int chunkSize = 256 * 1024}) async {
    await mkdir(_parentOf(path));
    final handle = await open(path, mode: modeWriteOnly);
    try {
      await truncate(path);
      for (var offset = 0; offset < bytes.length; offset += chunkSize) {
        final end = (offset + chunkSize < bytes.length) ? offset + chunkSize : bytes.length;
        await write(handle, Uint8List.fromList(bytes.sublist(offset, end)));
      }
      if (bytes.isEmpty) await write(handle, Uint8List(0));
    } finally {
      await closeFile(handle);
    }
  }

  Future<Uint8List> pull(String path, {int chunkSize = 256 * 1024}) async {
    final handle = await open(path);
    final out = BytesBuilder(copy: false);
    try {
      while (true) {
        final chunk = await read(handle, chunkSize);
        if (chunk.isEmpty) break;
        out.add(chunk);
        if (chunk.length < chunkSize) break;
      }
    } finally {
      await closeFile(handle);
    }
    return out.takeBytes();
  }

  Future<Uint8List> _call(int op, List<int> payload) async {
    await _send(op, payload);
    final reply = await mux.readData();
    final packet = _parse(reply);
    if (packet.operation == opReadFile || packet.operation == opData) return packet.body;
    final status = packet.body.length >= 8
        ? ByteData.sublistView(packet.body).getUint64(0, Endian.little)
        : 0;
    if (status != 0) throw AfcException('AFC status $status on op $op');
    return packet.body.length > 8 ? Uint8List.sublistView(packet.body, 8) : Uint8List(0);
  }

  Future<void> _send(int op, List<int> payload) async {
    _packet++;
    final length = 40 + payload.length;
    final frame = Uint8List(length);
    final view = ByteData.sublistView(frame);
    frame.setRange(0, 8, _magic);
    view.setUint64(8, length, Endian.little);
    view.setUint64(16, length, Endian.little);
    view.setUint64(24, _packet, Endian.little);
    view.setUint64(32, op, Endian.little);
    frame.setRange(40, length, payload);
    await mux.writeData(frame);
  }

  static ({int operation, Uint8List body}) _parse(Uint8List reply) {
    if (reply.length < 40) throw AfcException('short AFC reply');
    final header = ByteData.sublistView(reply, 0, 40);
    final total = header.getUint64(8, Endian.little);
    if (total < 40 || total > reply.length) throw AfcException('bad AFC length $total');
    return (
      operation: header.getUint64(32, Endian.little),
      body: Uint8List.sublistView(reply, 40, total),
    );
  }

  static List<int> _cstring(String value) => [...utf8.encode(value), 0];

  static String _parentOf(String path) {
    final index = path.lastIndexOf('/');
    if (index <= 0) return '/';
    return path.substring(0, index);
  }

  /// ReadDir payload: a name, eight bytes of type, then key/value strings.
  static List<AfcEntry> parseDir(Uint8List data) {
    final entries = <AfcEntry>[];
    var i = 0;
    while (i < data.length) {
      final name = _readString(data, i);
      if (name == null) break;
      i = name.next;
      if (i + 8 > data.length) break;
      final type = ByteData.sublistView(data).getUint64(i, Endian.little);
      final looksLikeDict = i + 9 < data.length &&
          data[i + 8] >= 0x20 &&
          data[i + 8] < 0x7F;
      i += 8;
      var size = 0;
      var isDir = type == 1;
      if (looksLikeDict) {
        final dict = <String, String>{};
        while (i < data.length) {
          final key = _readString(data, i);
          if (key == null || key.value.isEmpty) {
            i = key == null ? data.length : key.next;
            break;
          }
          i = key.next;
          final value = _readString(data, i);
          i = value?.next ?? data.length;
          dict[key.value] = value?.value ?? '';
        }
        final stSize = dict['st_size'];
        if (stSize != null) size = int.tryParse(stSize) ?? 0;
        final stIfmt = dict['st_ifmt'];
        isDir = stIfmt == 'S_IFDIR';
      }
      entries.add(AfcEntry(name: name.value, size: size, isDir: isDir));
      if (name.value.isEmpty) break;
    }
    return entries.where((entry) => entry.name.isNotEmpty).toList();
  }

  /// GetFileInfo payload: key/value strings, or the older 40 byte struct.
  static Map<String, String> parseInfo(Uint8List data) {
    final dict = <String, String>{};
    if (data.length >= 40 && data.isNotEmpty && data[0] < 0x20) {
      final view = ByteData.sublistView(data);
      dict['st_size'] = '${view.getUint64(16, Endian.little)}';
      dict['st_ifmt'] = view.getUint64(0, Endian.little) == 1
          ? 'S_IFDIR'
          : 'S_IFREG';
      return dict;
    }
    var i = 0;
    while (i < data.length) {
      final key = _readString(data, i);
      if (key == null || key.value.isEmpty) break;
      i = key.next;
      final value = _readString(data, i);
      i = value?.next ?? data.length;
      dict[key.value] = value?.value ?? '';
    }
    return dict;
  }

  static ({String value, int next})? _readString(Uint8List data, int start) {
    final end = data.indexOf(0, start);
    if (end < 0) return null;
    return (value: utf8.decode(data.sublist(start, end), allowMalformed: true), next: end + 1);
  }
}
