import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'core/models.dart';
import 'state/controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0B1117),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final supportDir = await getApplicationSupportDirectory();
  final receivedDir = await _resolveReceivedDir(supportDir);
  final controller = AppController(
    paths: AppPaths(supportDir: supportDir, receivedDir: receivedDir),
    platform: Platform.isIOS ? DevicePlatform.ios : DevicePlatform.android,
  );
  await controller.init();
  runApp(FileshareApp(controller: controller));
}

/// Android: app-specific external storage (reachable over USB/MTP).
/// iOS: the app Documents folder, exposed to the Files app and Finder.
Future<Directory> _resolveReceivedDir(Directory supportDir) async {
  Directory base;
  if (Platform.isAndroid) {
    base = await getExternalStorageDirectory() ?? supportDir;
  } else {
    base = await getApplicationDocumentsDirectory();
  }
  final dir = Directory('${base.path}${Platform.pathSeparator}Fileshare');
  if (!dir.existsSync()) dir.createSync(recursive: true);
  return dir;
}
