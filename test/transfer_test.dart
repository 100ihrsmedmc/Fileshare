import 'dart:io';
import 'dart:math';

import 'package:fileshare/core/models.dart';
import 'package:fileshare/net/client.dart';
import 'package:fileshare/net/protocol.dart';
import 'package:fileshare/net/server.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> randomBytes(int length, [int seed = 7]) {
  final random = Random(seed);
  return List<int>.generate(length, (_) => random.nextInt(256));
}

void main() {
  late Directory root;
  late Directory inbox;
  late Directory uploads;
  late TransferServer server;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('fileshare_transfer');
    inbox = Directory('${root.path}/inbox')..createSync(recursive: true);
    uploads = Directory('${root.path}/uploads')..createSync(recursive: true);
    server = TransferServer(
      deviceId: 'a1b2c3d4',
      deviceName: 'Test Phone',
      platform: DevicePlatform.android,
      inboxDir: inbox,
      pairingCode: '123456',
    );
    await server.start(preferredPort: 0);
  });

  tearDown(() async {
    await server.dispose();
    await root.delete(recursive: true);
  });

  TransferClient newClient() =>
      TransferClient(host: '127.0.0.1', port: server.port);

  test('info is readable before pairing', () async {
    final client = newClient();
    addTearDown(client.close);
    final info = await client.info();
    expect(info.deviceId, 'a1b2c3d4');
    expect(info.name, 'Test Phone');
    expect(info.platform, DevicePlatform.android);
    expect(info.codeRequired, isTrue);
  });

  test('outbox is refused without a pairing code', () async {
    final client = newClient();
    addTearDown(client.close);
    await expectLater(
      client.outbox(),
      throwsA(isA<TransferException>()
          .having((e) => e.status, 'status', HttpStatus.unauthorized)),
    );
  });

  test('a wrong pairing code is rejected', () async {
    final client = newClient();
    addTearDown(client.close);
    await expectLater(
      client.unlock('999999'),
      throwsA(isA<TransferException>()
          .having((e) => e.status, 'status', HttpStatus.forbidden)),
    );
  });

  test('a file can be uploaded and lands byte for byte', () async {
    final bytes = randomBytes(700 * 1024 + 123);
    final source = File('${uploads.path}/payload.bin')
      ..writeAsBytesSync(bytes);
    final client = newClient();
    addTearDown(client.close);
    await client.unlock('123456');

    var highest = 0;
    await client.upload(
      file: source,
      name: 'payload.bin',
      onProgress: (transferred) {
        if (transferred > highest) highest = transferred;
      },
    );

    final received = File('${inbox.path}/payload.bin');
    expect(received.existsSync(), isTrue);
    expect(received.readAsBytesSync(), bytes);
    expect(highest, bytes.length);
  });

  test('an interrupted upload resumes instead of restarting', () async {
    final bytes = randomBytes(1200 * 1024, 11);
    final source = File('${uploads.path}/big.bin')..writeAsBytesSync(bytes);
    final client = newClient();
    addTearDown(client.close);
    await client.unlock('123456');

    const fileId = 'deadbeefcafe0001';
    var sent = 0;
    await expectLater(
      client.upload(
        file: source,
        name: 'big.bin',
        id: fileId,
        onProgress: (transferred) => sent = transferred,
        isCanceled: () => sent >= Proto.chunkSize,
      ),
      throwsA(isA<TransferCanceled>()),
    );

    final part = File('${inbox.path}/.$fileId.part');
    expect(part.existsSync(), isTrue);
    final partialLength = part.lengthSync();
    expect(partialLength, greaterThan(0));
    expect(partialLength, lessThan(bytes.length));

    expect(await client.remoteReceived(fileId), partialLength);

    await client.upload(file: source, name: 'big.bin', id: fileId);

    final received = File('${inbox.path}/big.bin');
    expect(received.existsSync(), isTrue);
    expect(received.lengthSync(), bytes.length);
    expect(received.readAsBytesSync(), bytes);
    expect(part.existsSync(), isFalse);
  });

  test('hostile file names stay inside the inbox', () async {
    final source = File('${uploads.path}/evil.bin')
      ..writeAsBytesSync(randomBytes(2048));
    final client = newClient();
    addTearDown(client.close);
    await client.unlock('123456');
    await client.upload(file: source, name: '../../escape.bin');

    expect(File('${inbox.path}/escape.bin').existsSync(), isTrue);
    expect(File('${root.path}/escape.bin').existsSync(), isFalse);
  });

  test('a shared file can be pulled by another device', () async {
    final bytes = randomBytes(300 * 1024, 3);
    final shared = File('${uploads.path}/report.pdf')..writeAsBytesSync(bytes);
    server.addToOutbox(shared);

    final client = newClient();
    addTearDown(client.close);
    await client.unlock('123456');

    final outbox = await client.outbox();
    expect(outbox, hasLength(1));
    expect(outbox.single.name, 'report.pdf');
    expect(outbox.single.size, bytes.length);

    final downloads = Directory('${root.path}/downloads');
    final file = await client.download(item: outbox.single, dir: downloads);
    expect(file.path, endsWith('report.pdf'));
    expect(file.readAsBytesSync(), bytes);
  });

  test('upload progress events reach the server listener', () async {
    final started = <String>[];
    final finished = <String>[];
    final subscription = server.events.listen((event) {
      if (event is IncomingStarted) started.add(event.name);
      if (event is IncomingFinished) finished.add(event.item.name);
    });
    addTearDown(subscription.cancel);

    final source = File('${uploads.path}/photo.jpg')
      ..writeAsBytesSync(randomBytes(256 * 1024));
    final client = newClient();
    addTearDown(client.close);
    await client.unlock('123456');
    await client.upload(file: source, name: 'photo.jpg');
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(started, ['photo.jpg']);
    expect(finished, ['photo.jpg']);
  });

  test('the pairing code can be rotated, dropping old tokens', () async {
    final client = newClient();
    addTearDown(client.close);
    await client.unlock('123456');
    expect(await client.outbox(), isEmpty);

    server.rotateCode();
    await expectLater(client.outbox(), throwsA(isA<TransferException>()));
  });
}
