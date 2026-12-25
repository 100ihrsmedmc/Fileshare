import 'dart:io';

import '../core/file_utils.dart';
import '../core/models.dart';
import '../net/protocol.dart';

/// The cable workflow: files travel on a USB stick or an external SSD.
///
/// Neither operating system lets an app present the phone as a USB disk — iOS
/// exposes no device-mode API at all and Android mass storage needs root — so
/// the drive plays that role: the sender writes onto it, the cable and the
/// drive move to the other phone, and that phone imports from it.
class DriveBridge {
  const DriveBridge({required this.inboxDir, this.label = 'USB'});

  final Directory inboxDir;

  /// Shown in the history entry, so the user knows where the file came from.
  final String label;

  /// Folder created next to the copied files so the other phone can spot them.
  static const String folderName = 'Fileshare';

  /// Copies [paths] into the inbox and returns what actually landed.
  ///
  /// Files that are already in the inbox with the same name and size are
  /// skipped, so running the import twice does not duplicate anything.
  Future<List<ReceivedItem>> importAll(Iterable<String> paths) async {
    await inboxDir.create(recursive: true);
    final seen = <String>{
      for (final entity in inboxDir.listSync())
        if (entity is File) '${baseName(entity.path)}|${entity.lengthSync()}',
    };
    final landed = <ReceivedItem>[];
    for (final path in paths) {
      final source = File(path);
      if (!await source.exists()) continue;
      final size = await source.length();
      if (seen.contains('${baseName(path)}|$size')) continue;
      final target = await uniqueFile(inboxDir, baseName(path));
      await source.copy(target.path);
      seen.add('${baseName(target.path)}|$size');
      landed.add(
        ReceivedItem(
          id: randomHex(8),
          name: baseName(target.path),
          size: size,
          path: target.path,
          from: label,
          at: DateTime.now(),
        ),
      );
    }
    return landed;
  }
}
