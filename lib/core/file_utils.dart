import 'dart:io';

import '../net/protocol.dart';

String baseName(String path) {
  final parts = path.split(Platform.pathSeparator);
  return parts.isEmpty ? path : parts.last;
}

/// Returns a path inside [dir] that does not collide with an existing file.
Future<File> uniqueFile(Directory dir, String rawName) async {
  final name = safeFileName(rawName);
  var candidate = File('${dir.path}${Platform.pathSeparator}$name');
  if (!await candidate.exists()) return candidate;
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final ext = dot > 0 ? name.substring(dot) : '';
  for (var i = 1; i < 1000; i++) {
    candidate = File('${dir.path}${Platform.pathSeparator}$stem ($i)$ext');
    if (!await candidate.exists()) return candidate;
  }
  return File(
    '${dir.path}${Platform.pathSeparator}$stem-${DateTime.now().millisecondsSinceEpoch}$ext',
  );
}
