import 'dart:io';

import 'package:fileshare/core/file_utils.dart';
import 'package:fileshare/core/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatBytes uses readable units', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(999), '999 B');
    expect(formatBytes(1024), '1.00 KB');
    expect(formatBytes(1536), '1.50 KB');
    expect(formatBytes(5 * 1024 * 1024), '5.00 MB');
    expect(formatBytes(1024 * 1024 * 1024), '1.00 GB');
  });

  test('formatSpeed handles idle transfers', () {
    expect(formatSpeed(0), '—');
    expect(formatSpeed(2048), '2.00 KB/s');
  });

  test('formatDuration stays short and readable', () {
    expect(formatDuration(const Duration(milliseconds: 400)), '<1s');
    expect(formatDuration(const Duration(seconds: 45)), '45s');
    expect(formatDuration(const Duration(seconds: 90)), '1m 30s');
    expect(formatDuration(const Duration(hours: 1, minutes: 5)), '1h 5m');
  });

  test('formatDay labels today and yesterday', () {
    final now = DateTime.now();
    expect(formatDay(now, arabic: false), 'Today');
    expect(
      formatDay(now.subtract(const Duration(days: 1)), arabic: false),
      'Yesterday',
    );
    expect(
      formatDay(now.subtract(const Duration(days: 1)), arabic: true),
      'أمس',
    );
    expect(
      formatDay(DateTime(2020, 3, 4), arabic: false),
      '04/03/2020',
    );
  });

  test('initialOf never returns an empty label', () {
    expect(initialOf('iPhone 12'), 'I');
    expect(initialOf('  '), '?');
  });

  test('uniqueFile avoids overwriting', () async {
    final dir = await Directory.systemTemp.createTemp('fileshare_names');
    addTearDown(() => dir.delete(recursive: true));
    File('${dir.path}/a.txt').writeAsStringSync('one');
    final second = await uniqueFile(dir, 'a.txt');
    expect(second.path, endsWith('a (1).txt'));
  });
}
