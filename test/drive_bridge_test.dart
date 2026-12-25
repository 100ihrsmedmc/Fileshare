import 'dart:io';

import 'package:fileshare/usb/drive.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late Directory inbox;
  late DriveBridge bridge;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('fileshare_drive');
    inbox = Directory('${root.path}/inbox')..createSync(recursive: true);
    bridge = DriveBridge(inboxDir: inbox);
  });

  tearDown(() => root.delete(recursive: true));

  File sourceFile(String name, [String content = 'hello']) =>
      File('${root.path}/$name')..writeAsStringSync(content);

  test('importing copies into the inbox and reports the source', () async {
    final file = sourceFile('movie.mp4', 'movie-bytes');

    final landed = await bridge.importAll([file.path]);

    expect(landed, hasLength(1));
    expect(landed.single.name, 'movie.mp4');
    expect(landed.single.size, 'movie-bytes'.length);
    expect(landed.single.from, 'USB');
    expect(File(landed.single.path).readAsStringSync(), 'movie-bytes');
    expect(File(landed.single.path).parent.path, inbox.path);
    expect(file.existsSync(), isTrue, reason: 'the drive copy stays intact');
  });

  test('importing twice does not duplicate the same file', () async {
    final file = sourceFile('song.mp3', 'music');
    expect(await bridge.importAll([file.path]), hasLength(1));
    expect(await bridge.importAll([file.path]), isEmpty);
    expect(inbox.listSync().whereType<File>(), hasLength(1));
  });

  test('two different files with the same name both land', () async {
    final first = sourceFile('clip.mov', 'short');
    final second = File('${root.path}/nested/clip.mov')
      ..createSync(recursive: true)
      ..writeAsStringSync('a much longer clip');

    final landed = await bridge.importAll([first.path, second.path]);

    expect(landed, hasLength(2));
    expect(landed.map((item) => item.name), containsAll(['clip.mov', 'clip (1).mov']));
    expect(File('${inbox.path}/clip.mov').readAsStringSync(), 'short');
    expect(File('${inbox.path}/clip (1).mov').readAsStringSync(), 'a much longer clip');
  });

  test('missing paths and empty selections are ignored', () async {
    expect(await bridge.importAll([]), isEmpty);
    expect(await bridge.importAll(['${root.path}/nope.bin']), isEmpty);
  });

  test('an empty file still imports', () async {
    final file = sourceFile('empty.txt', '');
    final landed = await bridge.importAll([file.path]);
    expect(landed, hasLength(1));
    expect(File(landed.single.path).lengthSync(), 0);
  });
}
