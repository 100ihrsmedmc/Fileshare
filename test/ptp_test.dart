import 'dart:io';
import 'dart:typed_data';

import 'package:fileshare/cable/ptp.dart';
import 'package:fileshare/cable/runner.dart';
import 'package:flutter_test/flutter_test.dart';

/// A fake iPhone camera: speaks the same containers a real Still Image device
/// sends, and hands its bytes out a few at a time so the session buffering is
/// exercised too.
class FakePtpDevice implements PtpTransport {
  FakePtpDevice({
    required this.files,
    this.chunkSize = 5,
    this.failHandles = const {},
  });

  /// handle -> (name, format, payload)
  final Map<int, ({String name, int format, Uint8List bytes})> files;
  final int chunkSize;
  final Set<int> failHandles;

  final List<int> _incoming = <int>[];
  final List<int> _outgoing = <int>[];
  bool closed = false;
  int sessionOpened = 0;

  @override
  Future<void> write(Uint8List data) async {
    _incoming.addAll(data);
    while (_incoming.length >= 12) {
      final header = Uint8List.fromList(_incoming.sublist(0, 12));
      final view = ByteData.sublistView(header);
      final length = view.getUint32(0, Endian.little);
      if (_incoming.length < length) return;
      final container = Uint8List.fromList(_incoming.sublist(0, length));
      _incoming.removeRange(0, length);
      _handle(container);
    }
  }

  @override
  Future<Uint8List> read(int length, {int timeoutMs = 2000}) async {
    if (_outgoing.isEmpty) return Uint8List(0);
    final take = length < chunkSize ? length : chunkSize;
    final out = Uint8List.fromList(_outgoing.sublist(0, take));
    _outgoing.removeRange(0, take);
    return out;
  }

  @override
  Future<void> close() async {
    closed = true;
  }

  void _emit(Uint8List bytes) => _outgoing.addAll(bytes);

  void _handle(Uint8List container) {
    final view = ByteData.sublistView(container);
    final code = view.getUint16(6, Endian.little);
    final transactionId = view.getUint32(8, Endian.little);
    final params = <int>[];
    for (var i = 12; i + 4 <= container.length; i += 4) {
      params.add(view.getUint32(i, Endian.little));
    }

    switch (code) {
      case PtpOp.openSession:
        sessionOpened++;
        _emit(PtpCodec.response(PtpRc.ok, transactionId, const []));
      case PtpOp.closeSession:
        _emit(PtpCodec.response(PtpRc.ok, transactionId, const []));
      case PtpOp.getDeviceInfo:
        _emit(PtpCodec.data(code, transactionId, _deviceInfo()));
        _emit(PtpCodec.response(PtpRc.ok, transactionId, const []));
      case PtpOp.getStorageIds:
        _emit(PtpCodec.data(code, transactionId, _u32List(const [0x00010001])));
        _emit(PtpCodec.response(PtpRc.ok, transactionId, const []));
      case PtpOp.getObjectHandles:
        _emit(PtpCodec.data(code, transactionId, _u32List(files.keys.toList())));
        _emit(PtpCodec.response(PtpRc.ok, transactionId, const []));
      case PtpOp.getObjectInfo:
        final handle = params.first;
        final file = files[handle];
        if (file == null) {
          _emit(PtpCodec.response(PtpRc.invalidObjectHandle, transactionId, const []));
          return;
        }
        _emit(PtpCodec.data(code, transactionId, _objectInfo(handle, file)));
        _emit(PtpCodec.response(PtpRc.ok, transactionId, const []));
      case PtpOp.getObject:
        final handle = params.first;
        final file = files[handle];
        if (file == null || failHandles.contains(handle)) {
          _emit(PtpCodec.response(PtpRc.invalidObjectHandle, transactionId, const []));
          return;
        }
        _emit(PtpCodec.data(code, transactionId, file.bytes));
        _emit(PtpCodec.response(PtpRc.ok, transactionId, const []));
      default:
        _emit(PtpCodec.response(PtpRc.operationNotSupported, transactionId, const []));
    }
  }

  static Uint8List _u32List(List<int> values) {
    final out = Uint8List(4 + values.length * 4);
    final view = ByteData.sublistView(out);
    view.setUint32(0, values.length, Endian.little);
    for (var i = 0; i < values.length; i++) {
      view.setUint32(4 + i * 4, values[i], Endian.little);
    }
    return out;
  }

  static Uint8List _deviceInfo() {
    final builder = BytesBuilder();
    void u16(int value) => builder.add([value & 0xFF, (value >> 8) & 0xFF]);
    void u32(int value) => builder.add([
          value & 0xFF,
          (value >> 8) & 0xFF,
          (value >> 16) & 0xFF,
          (value >> 24) & 0xFF,
        ]);
    void emptyArray() => u32(0);
    u16(100); // standard version
    u32(6); // vendor extension id
    u16(100); // vendor extension version
    builder.add(PtpCodec.ptpString('microsoft.com: 1.0;'));
    u16(0); // functional mode
    emptyArray(); // operations
    emptyArray(); // events
    emptyArray(); // properties
    emptyArray(); // capture formats
    emptyArray(); // image formats
    builder.add(PtpCodec.ptpString('Apple Inc.'));
    builder.add(PtpCodec.ptpString('iPhone 15'));
    builder.add(PtpCodec.ptpString('17.4'));
    builder.add(PtpCodec.ptpString('F2LX00000000'));
    return builder.toBytes();
  }

  static Uint8List _objectInfo(
    int handle,
    ({String name, int format, Uint8List bytes}) file,
  ) {
    final builder = BytesBuilder();
    void u16(int value) => builder.add([value & 0xFF, (value >> 8) & 0xFF]);
    void u32(int value) => builder.add([
          value & 0xFF,
          (value >> 8) & 0xFF,
          (value >> 16) & 0xFF,
          (value >> 24) & 0xFF,
        ]);
    u32(0x00010001); // storage id
    u16(file.format);
    u16(0); // protection
    u32(file.bytes.length);
    u16(0); // thumbnail format
    u32(0); // thumbnail size
    u32(0); // thumbnail width
    u32(0); // thumbnail height
    u32(4032); // image width
    u32(3024); // image height
    u32(8); // bit depth
    u32(0); // parent
    u16(file.format == PtpFormat.association ? 1 : 0); // association type
    u32(0); // association description
    u32(handle); // sequence number
    builder.add(PtpCodec.ptpString(file.name));
    builder.add(PtpCodec.ptpString('20260101T101010'));
    builder.add(PtpCodec.ptpString(''));
    builder.add(PtpCodec.ptpString(''));
    return builder.toBytes();
  }
}

void main() {
  group('containers', () {
    test('a command carries length, type, code, transaction and params', () {
      final bytes = PtpCodec.command(PtpOp.getObjectInfo, 7, [42]);
      final view = ByteData.sublistView(bytes);
      expect(bytes.length, 16);
      expect(view.getUint32(0, Endian.little), 16);
      expect(view.getUint16(4, Endian.little), PtpContainerType.command);
      expect(view.getUint16(6, Endian.little), PtpOp.getObjectInfo);
      expect(view.getUint32(8, Endian.little), 7);
      expect(view.getUint32(12, Endian.little), 42);
    });

    test('a data container stores the payload after the header', () {
      final bytes = PtpCodec.data(PtpOp.getObject, 2, [1, 2, 3]);
      expect(bytes.length, 15);
      expect(bytes.sublist(12), [1, 2, 3]);
    });

    test('strings are UTF-16LE with a terminator', () {
      final bytes = PtpCodec.ptpString('AB');
      expect(bytes[0], 6);
      expect(bytes.sublist(1), [65, 0, 66, 0, 0, 0]);
    });
  });

  group('payload parsing', () {
    test('device info exposes the model', () {
      final info = PtpSession.parseDeviceInfo(FakePtpDevice._deviceInfo());
      expect(info.manufacturer, 'Apple Inc.');
      expect(info.model, 'iPhone 15');
      expect(info.looksLikeApple, isTrue);
    });

    test('object info exposes name, size and format', () {
      final payload = FakePtpDevice._objectInfo(9, (
        name: 'IMG_0001.HEIC',
        format: PtpFormat.heic,
        bytes: Uint8List.fromList([1, 2, 3, 4]),
      ));
      final object = PtpSession.parseObjectInfo(9, payload);
      expect(object.name, 'IMG_0001.HEIC');
      expect(object.size, 4);
      expect(object.format, PtpFormat.heic);
      expect(object.isMedia, isTrue);
      expect(object.isFolder, isFalse);
    });
  });

  group('session', () {
    test('opens, lists media and downloads exact bytes', () async {
      final photo = Uint8List.fromList(List<int>.generate(3000, (i) => i % 251));
      final video = Uint8List.fromList(List<int>.generate(900, (i) => (i * 7) % 253));
      final device = FakePtpDevice(
        files: {
          1: (name: 'IMG_0001.HEIC', format: PtpFormat.heic, bytes: photo),
          2: (name: 'IMG_0002.MOV', format: PtpFormat.mov, bytes: video),
          3: (name: 'DCIM', format: PtpFormat.association, bytes: Uint8List(0)),
          4: (name: 'notes.txt', format: 0x3004, bytes: Uint8List.fromList([9, 9])),
        },
      );
      final session = PtpSession(device);
      final info = await session.open();
      expect(info.model, 'iPhone 15');
      expect(device.sessionOpened, 1);

      final objects = await session.mediaObjects();
      expect(objects.map((o) => o.name), ['IMG_0001.HEIC', 'IMG_0002.MOV']);

      final collected = <int>[];
      final written = await session.download(objects.first, collected.addAll);
      expect(written, photo.length);
      expect(collected, photo);
      await session.close();
      expect(device.closed, isTrue);
    });

    test('a device error surfaces as a PtpException', () async {
      final device = FakePtpDevice(
        files: {
          1: (
            name: 'IMG_0001.JPG',
            format: PtpFormat.jpeg,
            bytes: Uint8List.fromList([1])
          ),
        },
        failHandles: {1},
      );
      final session = PtpSession(device);
      await session.open();
      final objects = await session.mediaObjects();
      expect(
        () => session.download(objects.first, (_) {}),
        throwsA(isA<PtpException>()),
      );
    });

    test('unreadable handles do not abort the listing', () async {
      final device = FakePtpDevice(
        files: {
          1: (
            name: 'IMG_0001.JPG',
            format: PtpFormat.jpeg,
            bytes: Uint8List.fromList([1, 2])
          ),
        },
      );
      final session = PtpSession(device);
      await session.open();
      // ask for a handle the device does not know
      device.files.remove(1);
      expect(await session.mediaObjects(), isEmpty);
    });
  });

  group('runner', () {
    test('copies every media file into the destination folder', () async {
      final root = await Directory.systemTemp.createTemp('fileshare-cable-');
      addTearDown(() => root.delete(recursive: true));
      final photo = Uint8List.fromList(List<int>.generate(1200, (i) => i % 256));
      final device = FakePtpDevice(
        files: {
          1: (name: 'IMG_0001.JPG', format: PtpFormat.jpeg, bytes: photo),
          2: (name: 'IMG_0002.JPG', format: PtpFormat.jpeg, bytes: photo),
        },
      );
      final destination = Directory('${root.path}/inbox');
      final runner = CableRunner(session: PtpSession(device), destination: destination);

      final info = await runner.connect();
      expect(info.model, 'iPhone 15');
      final progress = <CableProgress>[];
      final files = await runner.pull(onProgress: progress.add);

      expect(files.map((f) => f.uri.pathSegments.last), ['IMG_0001.JPG', 'IMG_0002.JPG']);
      expect(await files.first.readAsBytes(), photo);
      expect(progress.last.index, 2);
      expect(progress.last.fraction, closeTo(1, 1e-9));
      await runner.close();
    });
  });
}
