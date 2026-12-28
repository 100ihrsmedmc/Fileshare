import 'dart:convert';
import 'dart:typed_data';

/// Apple property lists: reads the binary form the device sends, writes the
/// XML form it accepts.
class Plist {
  static dynamic decode(Uint8List bytes) {
    if (bytes.length >= 8 && String.fromCharCodes(bytes.sublist(0, 8)) == 'bplist00') {
      return _BinaryPlist(bytes).read();
    }
    final text = utf8.decode(bytes, allowMalformed: true).trim();
    if (text.startsWith('<')) return _parseXml(text);
    throw const FormatException('not a property list');
  }

  static Uint8List encodeXml(Object? value) {
    final out = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">')
      ..writeln('<plist version="1.0">');
    _writeXml(out, value);
    out.writeln('</plist>');
    return Uint8List.fromList(latin1.encode(out.toString()));
  }

  static void _writeXml(StringBuffer out, Object? value) {
    if (value == null) {
      out.writeln('<string></string>');
    } else if (value is String) {
      out.writeln('<string>${_escape(value)}</string>');
    } else if (value is bool) {
      out.writeln(value ? '<true/>' : '<false/>');
    } else if (value is int) {
      out.writeln('<integer>$value</integer>');
    } else if (value is double) {
      out.writeln('<real>$value</real>');
    } else if (value is Uint8List) {
      out.writeln('<data>${base64Encode(value)}</data>');
    } else if (value is List) {
      out.writeln('<array>');
      for (final item in value) {
        _writeXml(out, item);
      }
      out.writeln('</array>');
    } else if (value is Map) {
      out.writeln('<dict>');
      value.forEach((key, item) {
        out.writeln('<key>${_escape('$key')}</key>');
        _writeXml(out, item);
      });
      out.writeln('</dict>');
    } else {
      out.writeln('<string>${_escape('$value')}</string>');
    }
  }

  static String _escape(String value) =>
      value.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

  static dynamic _parseXml(String text) {
    final open = text.indexOf('>', text.indexOf('<plist'));
    final close = text.lastIndexOf('</plist>');
    if (open < 0 || close < 0) throw const FormatException('bad xml plist');
    return _XmlCursor(text.substring(open + 1, close)).value();
  }
}

class _XmlCursor {
  _XmlCursor(this.source);

  final String source;
  int offset = 0;

  dynamic value() {
    _skipSpace();
    if (_startsWith('</')) return null;
    if (_startsWith('<dict')) {
      _consume('<dict');
      _consume('>');
      final map = <String, dynamic>{};
      while (true) {
        _skipSpace();
        if (_startsWith('</dict')) {
          _consume('</dict>');
          return map;
        }
        if (!_startsWith('<key')) return map;
        _consume('<key>');
        final key = _text('</key>');
        map[key] = value();
      }
    }
    if (_startsWith('<array')) {
      _consume('<array');
      _consume('>');
      final list = <dynamic>[];
      while (true) {
        _skipSpace();
        if (_startsWith('</array')) {
          _consume('</array>');
          return list;
        }
        list.add(value());
      }
    }
    if (_startsWith('<string>')) {
      _consume('<string>');
      return _unescape(_text('</string>'));
    }
    if (_startsWith('<integer>')) {
      _consume('<integer>');
      return int.parse(_text('</integer>').trim());
    }
    if (_startsWith('<real>')) {
      _consume('<real>');
      return double.parse(_text('</real>').trim());
    }
    if (_startsWith('<true/>')) {
      _consume('<true/>');
      return true;
    }
    if (_startsWith('<false/>')) {
      _consume('<false/>');
      return false;
    }
    if (_startsWith('<data>')) {
      _consume('<data>');
      return base64Decode(_text('</data>').replaceAll(RegExp(r'\s'), ''));
    }
    if (_startsWith('<date>')) {
      _consume('<date>');
      return DateTime.tryParse(_text('</date>').trim());
    }
    _consume('<string');
    _consume('>');
    return _unescape(_text('</string>'));
  }

  bool _startsWith(String value) => source.startsWith(value, offset);

  void _consume(String value) {
    if (!source.startsWith(value, offset)) {
      throw FormatException('expected $value at $offset');
    }
    offset += value.length;
  }

  void _skipSpace() {
    while (offset < source.length && ' \t\r\n'.contains(source[offset])) {
      offset++;
    }
  }

  String _text(String terminator) {
    final end = source.indexOf(terminator, offset);
    if (end < 0) throw const FormatException('unterminated value');
    final text = source.substring(offset, end);
    offset = end + terminator.length;
    return text;
  }

  String _unescape(String value) => value
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
}

class _BinaryPlist {
  _BinaryPlist(this.bytes);

  final Uint8List bytes;

  late final int _offsetSize = bytes[bytes.length - 26];
  late final int _refSize = bytes[bytes.length - 25];
  late final int _objectCount = _u64(bytes.length - 24);
  late final int _topObject = _u64(bytes.length - 16);
  late final int _offsetTable = _u64(bytes.length - 8);

  dynamic read() => _object(_topObject);

  int _u64(int at) {
    var value = 0;
    for (var i = 0; i < 8; i++) {
      value = (value << 8) | bytes[at + i];
    }
    return value;
  }

  int _offsetOf(int index) {
    var value = 0;
    for (var i = 0; i < _offsetSize; i++) {
      value = (value << 8) | bytes[_offsetTable + index * _offsetSize + i];
    }
    return value;
  }

  dynamic _object(int index) {
    if (index < 0 || index >= _objectCount) return null;
    var at = _offsetOf(index);
    final marker = bytes[at++];
    final type = marker >> 4;
    var count = marker & 0x0F;

    if (count == 0x0F) {
      final intMarker = bytes[at];
      if (intMarker >> 4 != 0x1) throw const FormatException('bad plist count');
      final size = 1 << (intMarker & 0x0F);
      var length = 0;
      for (var i = 0; i < size; i++) {
        length = (length << 8) | bytes[at + 1 + i];
      }
      at += 1 + size;
      count = length;
    }

    switch (type) {
      case 0x0:
        if (marker == 0x09) return true;
        if (marker == 0x08) return false;
        return null;
      case 0x1:
        final size = 1 << count;
        var value = 0;
        for (var i = 0; i < size; i++) {
          value = (value << 8) | bytes[at + i];
        }
        return value;
      case 0x2:
        final size = 1 << count;
        if (size == 4) {
          return ByteData.sublistView(bytes, at, at + 4).getFloat32(0, Endian.big);
        }
        return ByteData.sublistView(bytes, at, at + 8).getFloat64(0, Endian.big);
      case 0x3:
        final seconds = ByteData.sublistView(bytes, at, at + 8).getFloat64(0, Endian.big);
        return DateTime.utc(2001, 1, 1).add(Duration(microseconds: (seconds * 1e6).round()));
      case 0x4:
        return Uint8List.fromList(bytes.sublist(at, at + count));
      case 0x5:
        return String.fromCharCodes(bytes.sublist(at, at + count));
      case 0x6:
        final units = <int>[];
        for (var i = 0; i < count; i++) {
          units.add((bytes[at + i * 2] << 8) | bytes[at + i * 2 + 1]);
        }
        return String.fromCharCodes(units);
      case 0x8:
        var value = 0;
        for (var i = 0; i < count + 1; i++) {
          value = (value << 8) | bytes[at + i];
        }
        return value;
      case 0xA:
        return [
          for (var i = 0; i < count; i++) _object(_ref(at + i * _refSize)),
        ];
      case 0xD:
        final map = <String, dynamic>{};
        for (var i = 0; i < count; i++) {
          final key = _object(_ref(at + i * _refSize));
          final value = _object(_ref(at + (count + i) * _refSize));
          map['$key'] = value;
        }
        return map;
      default:
        return null;
    }
  }

  int _ref(int at) {
    var value = 0;
    for (var i = 0; i < _refSize; i++) {
      value = (value << 8) | bytes[at + i];
    }
    return value;
  }
}
