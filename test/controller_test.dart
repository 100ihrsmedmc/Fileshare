import 'dart:io';
import 'dart:math';

import 'package:fileshare/core/models.dart';
import 'package:fileshare/state/controller.dart';
import 'package:flutter_test/flutter_test.dart';

Future<AppController> bootDevice(String name, {Directory? root}) async {
  root ??= await Directory.systemTemp.createTemp('fileshare_$name');
  final controller = AppController(
    paths: AppPaths(
      supportDir: Directory('${root.path}/support'),
      receivedDir: Directory('${root.path}/received'),
    ),
    platform: DevicePlatform.android,
    discoveryEnabled: false,
  );
  await controller.init();
  await controller.stopReceiving();
  await controller.startReceiving(preferredPort: 0);
  return controller;
}

void main() {
  test('two devices move a file without any internet', () async {
    final sender = await bootDevice('sender');
    final receiver = await bootDevice('receiver');
    addTearDown(sender.dispose);
    addTearDown(receiver.dispose);

    final root = await Directory.systemTemp.createTemp('fileshare_payload');
    addTearDown(() => root.delete(recursive: true));
    final random = Random(4);
    final bytes = List<int>.generate(900 * 1024, (_) => random.nextInt(256));
    final source = File('${root.path}/clip.mov')..writeAsBytesSync(bytes);

    final peer = Peer(
      id: receiver.deviceId,
      name: 'Receiver',
      address: '127.0.0.1',
      port: receiver.port,
      platform: DevicePlatform.android,
      lastSeen: DateTime.now(),
    );

    // First contact: the receiver wants its pairing code.
    await expectLater(
      sender.sendPathsTo(peer, [source.path]),
      throwsA(isA<PairingRequired>()),
    );
    expect(receiver.received, isEmpty);

    final ok = await sender.sendPathsTo(
      peer,
      [source.path],
      code: receiver.pairingCode,
    );
    expect(ok, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(receiver.received, hasLength(1));
    final item = receiver.received.first;
    expect(item.name, 'clip.mov');
    expect(item.size, bytes.length);
    expect(File(item.path).readAsBytesSync(), bytes);

    expect(sender.transfers, hasLength(1));
    expect(sender.transfers.first.status, TransferStatus.done);
    expect(sender.transfers.first.transferred, bytes.length);

    // The code is remembered, so the next transfer needs no interaction.
    final again = await sender.sendPathsTo(peer, [source.path]);
    expect(again, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(receiver.received, hasLength(2));
    expect(receiver.received.first.name, 'clip (1).mov');
  });

  test('staged files are exposed to the peer and can be pulled', () async {
    final sender = await bootDevice('sender2');
    final receiver = await bootDevice('receiver2');
    addTearDown(sender.dispose);
    addTearDown(receiver.dispose);

    final root = await Directory.systemTemp.createTemp('fileshare_stage');
    addTearDown(() => root.delete(recursive: true));
    final file = File('${root.path}/notes.txt')
      ..writeAsStringSync('hello fileshare');
    sender.stageFiles([file]);
    expect(sender.stagedFiles, hasLength(1));

    final peer = Peer(
      id: sender.deviceId,
      name: 'Sender',
      address: '127.0.0.1',
      port: sender.port,
      platform: DevicePlatform.android,
      lastSeen: DateTime.now(),
    );

    final remote = await receiver.browse(peer, code: sender.pairingCode);
    expect(remote, hasLength(1));
    expect(remote.single.name, 'notes.txt');

    final saved =
        await receiver.pullFile(peer, remote.single, code: sender.pairingCode);
    expect(saved, isNotNull);
    expect(File(saved!.path).readAsStringSync(), 'hello fileshare');
    expect(receiver.received.single.from, 'Sender');
  });

  test('the browser link points at this device and carries the code', () async {
    final device = await bootDevice('web');
    addTearDown(device.dispose);
    final uri = await device.buildWebUri();
    if (uri != null) {
      expect(uri.scheme, 'http');
      expect(uri.port, device.port);
      expect(uri.fragment, device.pairingCode);
      expect(uri.path, '');
    }
  });

  test('settings and received files survive a restart', () async {
    final root = await Directory.systemTemp.createTemp('fileshare_persist');
    addTearDown(() => root.delete(recursive: true));
    final first = await bootDevice('persist', root: root);
    await first.setDeviceName('Kitchen phone');
    await first.setArabic(true);
    first.dispose();

    final second = await bootDevice('persist', root: root);
    addTearDown(second.dispose);
    expect(second.settings.deviceName, 'Kitchen phone');
    expect(second.settings.arabic, isTrue);
    expect(second.strings.tabSend, 'إرسال');
  });
}
