import 'dart:io';

import 'package:fileshare/app.dart';
import 'package:fileshare/core/models.dart';
import 'package:fileshare/state/controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('send, receive and settings screens render and switch language',
      (tester) async {
    late Directory root;
    late AppController controller;

    // Real file system work has to run outside the fake async zone.
    await tester.runAsync(() async {
      root = await Directory.systemTemp.createTemp('fileshare_widget');
      controller = AppController(
        paths: AppPaths(
          supportDir: Directory('${root.path}/support'),
          receivedDir: Directory('${root.path}/received'),
        ),
        platform: DevicePlatform.ios,
        discoveryEnabled: false,
      );
      await controller.init();
    });
    addTearDown(() => root.delete(recursive: true));
    addTearDown(controller.dispose);

    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(FileshareApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 60));

    expect(find.text('iPhone over the cable'), findsOneWidget);

    await tester.tap(find.text('USB').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Why a drive?'), findsOneWidget);

    await tester.tap(find.text('Send').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Nearby devices'), findsOneWidget);

    await tester.tap(find.text('Receive').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Switch), findsWidgets);
    expect(
      find.textContaining(controller.pairingCode.substring(0, 3)),
      findsWidgets,
    );

    await tester.tap(find.text('Settings').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Device name'), findsWidgets);

    await tester.tap(find.text('Arabic'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('الإعدادات'), findsWidgets);
    expect(controller.settings.arabic, isTrue);

    // Every tab has to lay out cleanly in RTL too; an overflow fails the test.
    for (final label in ['كيبل', 'واير', 'إرسال', 'استقبال', 'السجل', 'الإعدادات']) {
      await tester.tap(find.text(label).last);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    }
  });
}
