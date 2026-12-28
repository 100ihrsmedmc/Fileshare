import 'dart:convert';
import 'dart:typed_data';

import 'plist.dart';
import 'ptp.dart';

/// usbmux: the multiplexer an iPhone speaks over USB. One bulk pipe carries
/// framed messages; the lockdown service lives behind a port on it.
class MuxMessage {
  const MuxMessage(this.type, this.tag, this.payload);

  final int type;
  final int tag;
  final Uint8List payload;

  static const int plist = 8;
  static const int result = 1;
  static const int connect = 2;

  Map<String, dynamic>? get plistBody {
    if (payload.isEmpty) return null;
    final head = payload.sublist(0, payload.length < 8 ? payload.length : 8);
    final text = String.fromCharCodes(head);
    if (!text.startsWith('bplist') && !text.startsWith('<')) return null;
    final decoded = Plist.decode(payload);
    return decoded is Map ? decoded.cast<String, dynamic>() : null;
  }
}

class UsbmuxException implements Exception {
  UsbmuxException(this.message);

  final String message;

  @override
  String toString() => message;
}

class Usbmux {
  Usbmux(this.pipe, {this.wrapData = false});

  final PtpTransport pipe;

  /// Some iPhone firmware expects data messages wrapped in a plist with a
  /// `Payload` key instead of raw bytes; [handshake] flips this when the first
  /// plain form is ignored.
  bool wrapData;

  int _tag = 0;
  final List<int> _buffer = <int>[];

  Future<Map<String, dynamic>> handshake() async {
    final reply = await _request({
      'MessageType': 'Version',
      'ProgName': 'Fileshare',
      'ClientVersionString': 'fileshare-2.0',
      'kLibUSBMuxVersion': 3,
    });
    return reply;
  }

  /// Opens the given device port (lockdown is 62078).
  Future<void> connect(int port) async {
    final reply = await _request({
      'MessageType': 'Connect',
      'ProgName': 'Fileshare',
      'ClientVersionString': 'fileshare-2.0',
      'DeviceID': 0,
      'PortNumber': ((port & 0xFF) << 8) | ((port >> 8) & 0xFF),
    });
    final number = reply['Number'];
    if (number is int && number != 0) {
      throw UsbmuxException('the iPhone refused the port (code $number)');
    }
  }

  Future<Uint8List> readData() async {
    while (true) {
      final message = await readMessage();
      final body = message.plistBody;
      if (body == null) return message.payload;
      final type = body['MessageType'];
      if (type == 'Result') {
        final number = body['Number'];
        if (number is int && number != 0) {
          throw UsbmuxException('usbmux error $number');
        }
        continue;
      }
      final payload = body['Payload'];
      if (payload is Uint8List) return payload;
      if (payload is List<int>) return Uint8List.fromList(payload);
      // A plain dictionary is the answer of whichever service is on the port.
      if (!body.containsKey('MessageType')) return message.payload;
    }
  }

  Future<void> writeData(Uint8List data) async {
    if (!wrapData) {
      await _writeFrame(MuxMessage.plist, _nextTag(), data);
      return;
    }
    await _writeFrame(
      MuxMessage.plist,
      _nextTag(),
      Plist.encodeXml({
        'MessageType': 'Plist',
        'ProgName': 'Fileshare',
        'ClientVersionString': 'fileshare-2.0',
        'Payload': data,
      }),
    );
  }

  Future<Map<String, dynamic>> _request(Map<String, dynamic> body) async {
    await _writeFrame(MuxMessage.plist, _nextTag(), Plist.encodeXml(body));
    while (true) {
      final message = await readMessage();
      final decoded = message.plistBody;
      if (decoded == null) continue;
      if (decoded['MessageType'] == 'Result' || decoded.containsKey('Number')) {
        return decoded;
      }
      if (decoded['MessageType'] != 'Version') return decoded;
    }
  }

  int _nextTag() {
    _tag = (_tag + 1) & 0xFFFFFFFF;
    return _tag;
  }

  Future<void> _writeFrame(int type, int tag, List<int> payload) async {
    final header = Uint8List(16);
    final view = ByteData.sublistView(header);
    view.setUint32(0, 16 + payload.length, Endian.little);
    view.setUint32(4, 1, Endian.little);
    view.setUint32(8, type, Endian.little);
    view.setUint32(12, tag, Endian.little);
    await pipe.write(Uint8List.fromList([...header, ...payload]));
  }

  Future<MuxMessage> readMessage() async {
    final header = await _readExact(16);
    final view = ByteData.sublistView(header);
    final length = view.getUint32(0, Endian.little);
    final type = view.getUint32(8, Endian.little);
    final tag = view.getUint32(12, Endian.little);
    if (length < 16 || length > 512 * 1024 * 1024) {
      throw UsbmuxException('bad usbmux frame length $length');
    }
    final payload = length > 16 ? await _readExact(length - 16) : Uint8List(0);
    return MuxMessage(type, tag, payload);
  }

  Future<Uint8List> _readExact(int length) async {
    while (_buffer.length < length) {
      final chunk = await pipe.read(length - _buffer.length);
      if (chunk.isEmpty) throw UsbmuxException('the iPhone stopped responding');
      _buffer.addAll(chunk);
    }
    final out = Uint8List.fromList(_buffer.sublist(0, length));
    _buffer.removeRange(0, length);
    return out;
  }

  static Uint8List frameForTest(int type, int tag, List<int> payload) {
    final header = Uint8List(16);
    final view = ByteData.sublistView(header);
    view.setUint32(0, 16 + payload.length, Endian.little);
    view.setUint32(4, 1, Endian.little);
    view.setUint32(8, type, Endian.little);
    view.setUint32(12, tag, Endian.little);
    return Uint8List.fromList([...header, ...payload]);
  }

  static Uint8List xmlForTest(Map<String, dynamic> body) => Plist.encodeXml(body);

  static String describe(Uint8List payload) => latin1.decode(payload, allowInvalid: true);
}
