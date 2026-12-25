// Runs the transfer server without the UI so the browser page can be tried
// from a laptop or a phone that has no Fileshare installed.
//
//   dart run tool/web_demo.dart [port]
//
// Then open http://<this-ip>:<port>/#123456 (the code is 123456).
import 'dart:io';

import 'package:fileshare/core/models.dart';
import 'package:fileshare/net/server.dart';

Future<void> main(List<String> args) async {
  final port = args.isEmpty ? 12000 : int.parse(args.first);
  final root = Directory.systemTemp.createTempSync('fileshare_demo');
  final inbox = Directory('${root.path}${Platform.pathSeparator}inbox')
    ..createSync(recursive: true);
  final server = TransferServer(
    deviceId: 'demo0001',
    deviceName: 'Demo Phone',
    platform: DevicePlatform.android,
    inboxDir: inbox,
    pairingCode: '123456',
  );
  await server.start(preferredPort: port);

  final sample = File('${root.path}${Platform.pathSeparator}welcome.txt')
    ..writeAsStringSync(
      'Fileshare works without an app on the other phone.\n'
      'Open this server in Safari, type 123456, and send or grab files.\n',
    );
  server.addToOutbox(sample);

  server.events.listen((event) {
    switch (event) {
      case IncomingStarted():
        stdout.writeln('start ${event.name} (${event.size} bytes)');
      case IncomingFinished():
        stdout.writeln('saved ${event.item.path} (${event.item.size} bytes)');
      case IncomingFailed():
        stdout.writeln('failed ${event.id}: ${event.message}');
      case IncomingProgress():
        break;
    }
  });

  stdout
    ..writeln('listening on port ${server.port}')
    ..writeln('page: http://<this-ip>:${server.port}/#123456')
    ..writeln('inbox: ${inbox.path}');
}
