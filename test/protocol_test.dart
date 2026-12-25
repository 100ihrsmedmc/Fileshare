import 'package:fileshare/net/protocol.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('safeFileName', () {
    test('keeps ordinary names', () {
      expect(safeFileName('holiday photo.jpg'), 'holiday photo.jpg');
    });

    test('strips directory traversal', () {
      expect(safeFileName('../../etc/passwd'), 'passwd');
      expect(safeFileName(r'C:\Windows\evil.dll'), 'evil.dll');
    });

    test('falls back for empty or dot names', () {
      expect(safeFileName(''), 'file');
      expect(safeFileName('..'), 'file');
      expect(safeFileName('/'), 'file');
    });

    test('truncates long names but keeps the extension', () {
      final result = safeFileName('${'a' * 300}.tar.gz');
      expect(result.length, lessThanOrEqualTo(180));
      expect(result.endsWith('.gz'), isTrue);
    });
  });

  group('file name encoding', () {
    test('round-trips unicode names', () {
      const name = 'صورة العائلة ٢٠٢٦ ✓.png';
      expect(decodeFileName(encodeFileName(name)), name);
    });

    test('survives garbage input', () {
      expect(decodeFileName('not base64 !!'), 'file');
    });
  });

  group('JoinLink', () {
    test('round-trips through encode/tryParse', () {
      const link = JoinLink(
        host: '192.168.43.1',
        port: 45213,
        code: '246813',
        deviceName: 'Android phone',
      );
      final parsed = JoinLink.tryParse(link.encode());
      expect(parsed, isNotNull);
      expect(parsed!.host, '192.168.43.1');
      expect(parsed.port, 45213);
      expect(parsed.code, '246813');
      expect(parsed.deviceName, 'Android phone');
    });

    test('accepts a hand typed host:port:code string', () {
      final parsed = JoinLink.tryParse('10.0.0.5:45213:246813');
      expect(parsed?.host, '10.0.0.5');
      expect(parsed?.port, 45213);
      expect(parsed?.code, '246813');
    });

    test('rejects unrelated payloads', () {
      expect(JoinLink.tryParse('https://example.com'), isNull);
      expect(JoinLink.tryParse(''), isNull);
      expect(JoinLink.tryParse('fileshare://join?h=1.2.3.4'), isNull);
    });
  });

  group('pairing code', () {
    test('is six digits without ambiguous characters', () {
      for (var i = 0; i < 200; i++) {
        final code = randomPairingCode();
        expect(code.length, 6);
        expect(RegExp(r'^[2-9]{6}$').hasMatch(code), isTrue);
      }
    });
  });

  test('ids are validated before touching the disk', () {
    expect(isValidId(randomHex(8)), isTrue);
    expect(isValidId('../../oops'), isFalse);
    expect(isValidId('short'), isFalse);
  });

  test('hosts are sanitised', () {
    expect(sanitizeHost(' 192.168.1.7 '), '192.168.1.7');
    expect(sanitizeHost('localhost'), 'localhost');
    expect(sanitizeHost('http://evil.com'), isNull);
    expect(sanitizeHost(''), isNull);
  });
}
