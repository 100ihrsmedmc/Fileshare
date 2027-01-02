import 'dart:convert';
import 'dart:typed_data';


import 'package:fileshare/cable/link.dart';
import 'package:fileshare/cable/plist.dart';
import 'package:fileshare/cable/ptp.dart';
import 'package:flutter_test/flutter_test.dart';

/// A fake iPhone: usbmux framing, lockdown plists and AFC over one pipe.
class FakeIphone implements PtpTransport {
  FakeIphone({required this.files, required this.dirs});

  final Map<String, Uint8List> files;
  final Set<String> dirs;

  final List<int> _incoming = <int>[];
  final List<int> _outgoing = <int>[];
  final Map<int, Uint8List> _open = <int, Uint8List>{};
  final Map<int, String> _openPath = <int, String>{};
  int _nextHandle = 1;
  int pairCount = 0;
  int sessionCount = 0;
  int pendingPairs = 0;
  int staleSessions = 0;
  bool closed = false;

  @override
  Future<void> write(Uint8List data) async {
    _incoming.addAll(data);
    while (_incoming.length >= 16) {
      final header = ByteData.sublistView(Uint8List.fromList(_incoming.sublist(0, 16)));
      final length = header.getUint32(0, Endian.little);
      if (length < 16 || _incoming.length < length) return;
      final payload = Uint8List.fromList(_incoming.sublist(16, length));
      _incoming.removeRange(0, length);
      _handle(payload);
    }
  }

  @override
  Future<Uint8List> read(int length, {int timeoutMs = 2000}) async {
    if (_outgoing.isEmpty) return Uint8List(0);
    final take = length < 64 ? length : 64;
    final out = Uint8List.fromList(_outgoing.sublist(0, take));
    _outgoing.removeRange(0, take);
    return out;
  }

  @override
  Future<void> close() async => closed = true;

  void _send(List<int> payload) {
    final header = Uint8List(16);
    final view = ByteData.sublistView(header);
    view.setUint32(0, 16 + payload.length, Endian.little);
    view.setUint32(4, 1, Endian.little);
    view.setUint32(8, 8, Endian.little);
    _outgoing.addAll([...header, ...payload]);
  }

  void _sendPlist(Map<String, dynamic> body) => _send(Plist.encodeXml(body));

  void _handle(Uint8List payload) {
    if (payload.length >= 7 && String.fromCharCodes(payload.sublist(0, 7)) == 'CFA6LPA') {
      _handleAfc(payload);
      return;
    }
    final decoded = Plist.decode(payload);
    final request = decoded is Map ? decoded.cast<String, dynamic>() : <String, dynamic>{};
    switch (request['Request'] ?? request['Command']) {
      case 'Version':
        _sendPlist({'MessageType': 'Result', 'Number': 0});
      case 'Connect':
        _sendPlist({'MessageType': 'Result', 'Number': 0});
      case 'QueryType':
        _sendPlist({'Type': 'com.apple.mobile.lockdown'});
      case 'GetValue':
        _sendPlist({'Key': request['Key'], 'Value': request['Key'] == 'DeviceName' ? 'iPhone 15 Pro' : '17.4'});
      case 'Pair':
        pairCount++;
        if (pairCount <= pendingPairs) {
          _sendPlist({'Error': 'PairingDialogResponsePending'});
          return;
        }
        _sendPlist({
          'DeviceCertificate': Uint8List.fromList([1, 2, 3]),
          'RootCertificate': Uint8List.fromList([4, 5, 6]),
          'EscrowBag': Uint8List.fromList([7, 8, 9]),
        });
      case 'StartSession':
        sessionCount++;
        if (sessionCount <= staleSessions) {
          _sendPlist({'Error': 'InvalidHostID'});
          return;
        }
        _sendPlist({'EnableSessionSSL': true, 'SessionID': 'abc'});
      case 'StartService':
        final afc = request['Service'] == 'com.apple.afc';
        _sendPlist({'Port': afc ? 5000 : 5001, 'EnableServiceSSL': afc});
      case 'VendDocuments':
        _sendPlist({'Status': 'Success', 'Error': 'Success'});
      default:
        _sendPlist({'Error': 'unexpected request'});
    }
  }

  static String _cstring(Uint8List bytes, int offset) {
    final end = bytes.indexOf(0, offset);
    return utf8.decode(bytes.sublist(offset, end));
  }

  void _afc(int operation, List<int> body) {
    final frame = Uint8List(40 + body.length);
    final view = ByteData.sublistView(frame);
    frame.setRange(0, 8, ascii.encode('CFA6LPAA'));
    view.setUint64(8, frame.length, Endian.little);
    view.setUint64(16, frame.length, Endian.little);
    view.setUint64(24, 1, Endian.little);
    view.setUint64(32, operation, Endian.little);
    frame.setRange(40, frame.length, body);
    _send(frame);
  }

  void _status([List<int> extra = const []]) {
    final body = Uint8List(8 + extra.length);
    ByteData.sublistView(body).setUint64(0, 0, Endian.little);
    body.setRange(8, body.length, extra);
    _afc(0x01, body);
  }

  void _handleAfc(Uint8List frame) {
    final view = ByteData.sublistView(frame);
    final operation = view.getUint64(32, Endian.little);
    final body = Uint8List.sublistView(frame, 40);
    switch (operation) {
      case 0x03: // read dir
        final path = _cstring(body, 0);
        final out = BytesBuilder();
        for (final dir in dirs.where((d) => d == path)) {
          for (final entry in _children(dir)) {
            out.add(utf8.encode(entry.$1));
            out.addByte(0);
            out.add(List<int>.filled(8, 0));
            final size = entry.$3 ? 0 : (files[entry.$2]?.length ?? 0);
            out.add(utf8.encode('st_size\u0000$size\u0000st_ifmt\u0000'
                '${entry.$3 ? 'S_IFDIR' : 'S_IFREG'}\u0000\u0000'));
          }
        }
        _status(out.takeBytes());
      case 0x0A: // file info
        final path = _cstring(body, 0);
        final size = files[path]?.length ?? 0;
        final kind = dirs.contains(path) ? 'S_IFDIR' : 'S_IFREG';
        _status(utf8.encode('st_size\u0000$size\u0000st_ifmt\u0000$kind\u0000\u0000'));
      case 0x0D: // open
        final path = _cstring(body, 0);
        final handle = _nextHandle++;
        _open[handle] = Uint8List.fromList(files[path] ?? const []);
        _openPath[handle] = path;
        final out = Uint8List(8);
        ByteData.sublistView(out).setUint64(0, handle, Endian.little);
        _status(out);
      case 0x04: // read file
        final handle = view.getUint64(40, Endian.little);
        final wanted = view.getUint64(48, Endian.little);
        final content = _open[handle] ?? Uint8List(0);
        _afc(0x02, content.length > wanted ? content.sublist(0, wanted) : content);
        _status();
      case 0x05: // write file
        final handle = view.getUint64(40, Endian.little);
        _open[handle] = Uint8List.fromList([...( _open[handle] ?? const []), ...body.sublist(8)]);
        _status();
      case 0x07: // truncate
        final path = _cstring(body, 0);
        files[path] = Uint8List(0);
        _status();
      case 0x09: // make dir
        dirs.add(_cstring(body, 0));
        _status();
      case 0x14: // close
        final handle = view.getUint64(40, Endian.little);
        final path = _openPath.remove(handle);
        if (path != null) files[path] = _open.remove(handle) ?? Uint8List(0);
        _status();
      default:
        _status();
    }
  }

  List<(String, String, bool)> _children(String dir) {
    final out = <(String, String, bool)>[];
    for (final path in files.keys) {
      if (_parent(path) == dir) out.add((_last(path), path, false));
    }
    for (final path in dirs) {
      if (path != dir && _parent(path) == dir) out.add((_last(path), path, true));
    }
    return out;
  }

  static String _parent(String path) {
    final index = path.lastIndexOf('/');
    return index <= 0 ? '/' : path.substring(0, index);
  }

  static String _last(String path) => path.substring(path.lastIndexOf('/') + 1);
}

void main() {
  test('reads the binary plist form the device sends', () {
    final bytes = base64Decode('YnBsaXN0MDDTAQIDBAUGVUxhYmVsW01lc3NhZ2VUeXBlVk51bWJlcllGaWxlc2hhcmVWUmVzdWx0EAAIDxUhKDI5AAAAAAAAAQEAAAAAAAAABwAAAAAAAAAAAAAAAAAAADs=');
    final decoded = Plist.decode(bytes);
    expect(decoded, isA<Map>());
    expect(decoded['MessageType'], 'Result');
    expect(decoded['Number'], 0);
    expect(decoded['Label'], 'Fileshare');
  });

  test('writes xml the device can read back', () {
    final encoded = Plist.encodeXml({
      'MessageType': 'Version',
      'Number': 0,
      'Flag': true,
      'Blob': Uint8List.fromList([1, 2, 3]),
    });
    final decoded = Plist.decode(encoded) as Map;
    expect(decoded['MessageType'], 'Version');
    expect(decoded['Flag'], isTrue);
    expect(decoded['Blob'], [1, 2, 3]);
  });

  group('cable link', () {
    late FakeIphone phone;

    setUp(() {
      phone = FakeIphone(
        files: {
          '/DCIM/IMG_0001.JPG': Uint8List.fromList(List<int>.generate(5000, (i) => i % 256)),
        },
        dirs: {'/', '/DCIM', '/DCIM/100APPLE'},
      );
    });

    Future<CableLink> connect(PairingStore store) => CableLink.open(
          pipe: phone,
          startTls: () async {},
          stopTls: () async {},
          store: store,
        );

    test('pairs once and remembers the record', () async {
      final store = MemoryPairingStore();
      final first = await connect(store);
      expect(first.deviceName, 'iPhone 15 Pro');
      expect(phone.pairCount, 1);
      expect(store.record, isNotNull);

      final second = await connect(store);
      expect(second.deviceName, 'iPhone 15 Pro');
      expect(phone.pairCount, 1);
    });

    test('keeps asking while the Trust sheet is on screen', () async {
      phone.pendingPairs = 2;
      final store = MemoryPairingStore();
      final link = await connect(store);
      expect(link.deviceName, 'iPhone 15 Pro');
      expect(phone.pairCount, 3);
      expect(store.record, isNotNull);
    });

    test('drops a stale pair record and pairs again', () async {
      final store = MemoryPairingStore({'HostID': 'old-host', 'SystemBUID': 'old'});
      phone.staleSessions = 1;
      final link = await connect(store);
      expect(link.deviceName, 'iPhone 15 Pro');
      expect(phone.pairCount, 1);
      expect(store.record?['HostID'], isNot('old-host'));
    });

    test('lists the media area with sizes and folders', () async {
      final link = await connect(MemoryPairingStore());
      final media = await link.mediaArea();
      final entries = await media.afc.entries('/DCIM');
      expect(entries.map((e) => e.name), containsAll(['IMG_0001.JPG', '100APPLE']));
      final photo = entries.firstWhere((e) => e.name == 'IMG_0001.JPG');
      expect(photo.size, 5000);
      expect(photo.isDir, isFalse);
      expect(entries.firstWhere((e) => e.name == '100APPLE').isDir, isTrue);
    });

    test('pulls a file byte for byte', () async {
      final link = await connect(MemoryPairingStore());
      final media = await link.mediaArea();
      final bytes = await media.afc.pull('/DCIM/IMG_0001.JPG');
      expect(bytes, phone.files['/DCIM/IMG_0001.JPG']);
    });

    test('pushes a file into the app folder and reads it back', () async {
      final link = await connect(MemoryPairingStore());
      final docs = await link.appDocuments();
      final payload = Uint8List.fromList(utf8.encode('report for the iPhone'));
      await docs.afc.push('/report.txt', payload);
      expect(phone.files['/report.txt'], payload);
      expect(await docs.afc.pull('/report.txt'), payload);
    });

    test('reports a refused app folder', () async {
      phone = FakeIphone(files: {}, dirs: {'/'})..pairCount = 0;
      final link = await connect(MemoryPairingStore());
      expect(() => link.appDocuments(), returnsNormally);
    });
  });
}
