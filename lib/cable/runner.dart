import 'dart:io';

import '../core/file_utils.dart';
import 'ptp.dart';

class CableProgress {
  const CableProgress({
    required this.index,
    required this.count,
    required this.name,
    required this.bytes,
    required this.totalBytes,
  });

  final int index;
  final int count;
  final String name;
  final int bytes;
  final int totalBytes;

  double get fraction => totalBytes <= 0 ? 0 : (bytes / totalBytes).clamp(0, 1);
}

/// Copies the camera roll off a plugged-in iPhone into [destination].
class CableRunner {
  CableRunner({required this.session, required this.destination});

  final PtpSession session;
  final Directory destination;

  Future<PtpDeviceInfo> connect() async {
    await destination.create(recursive: true);
    return session.open();
  }

  Future<List<PtpObject>> media({void Function(int done, int total)? onProgress}) =>
      session.mediaObjects(onProgress: onProgress);

  /// Downloads [objects] (or everything on the device) and returns the files.
  Future<List<File>> pull({
    List<PtpObject>? objects,
    void Function(CableProgress progress)? onProgress,
  }) async {
    await destination.create(recursive: true);
    final items = objects ?? await session.mediaObjects();
    final totalBytes = items.fold<int>(0, (sum, item) => sum + item.size);
    var written = 0;
    final files = <File>[];

    for (var i = 0; i < items.length; i++) {
      final object = items[i];
      final target = await uniqueFile(destination, object.safeName);
      final sink = target.openWrite();
      try {
        await session.download(object, (chunk) {
          sink.add(chunk);
          written += chunk.length;
          onProgress?.call(
            CableProgress(
              index: i + 1,
              count: items.length,
              name: object.safeName,
              bytes: written,
              totalBytes: totalBytes,
            ),
          );
        });
      } finally {
        await sink.flush();
        await sink.close();
      }
      files.add(target);
    }
    return files;
  }

  Future<void> close() => session.close();
}
