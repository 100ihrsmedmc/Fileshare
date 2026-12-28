import 'dart:convert';
import 'dart:io';

import 'link.dart';

/// The pair record the iPhone hands out, kept next to the app settings so the
/// Trust prompt only appears once.
class FilePairingStore implements PairingStore {
  FilePairingStore(this.file);

  final File file;

  @override
  Future<Map<String, dynamic>?> read() async {
    if (!await file.exists()) return null;
    try {
      final decoded = jsonDecode(await file.readAsString());
      return decoded is Map ? decoded.cast<String, dynamic>() : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(Map<String, dynamic> record) async {
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(record));
  }

  @override
  Future<void> clear() async {
    if (await file.exists()) await file.delete();
  }
}
