String formatBytes(num bytes) {
  final value = bytes.toDouble();
  if (value < 1024) return '${value.toStringAsFixed(0)} B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var size = value / 1024;
  var unit = 0;
  while (size >= 1024 && unit < units.length - 1) {
    size /= 1024;
    unit++;
  }
  final digits = size >= 100 ? 0 : (size >= 10 ? 1 : 2);
  return '${size.toStringAsFixed(digits)} ${units[unit]}';
}

String formatSpeed(double bytesPerSecond) {
  if (bytesPerSecond <= 0) return '—';
  return '${formatBytes(bytesPerSecond)}/s';
}

String formatDuration(Duration duration) {
  if (duration.inSeconds < 1) return '<1s';
  if (duration.inHours > 0) {
    return '${duration.inHours}h ${duration.inMinutes.remainder(60)}m';
  }
  if (duration.inMinutes > 0) {
    return '${duration.inMinutes}m ${duration.inSeconds.remainder(60)}s';
  }
  return '${duration.inSeconds}s';
}

String formatClock(DateTime time) {
  final h = time.hour.toString().padLeft(2, '0');
  final m = time.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

String formatDay(DateTime time, {required bool arabic}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(time.year, time.month, time.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return arabic ? 'اليوم' : 'Today';
  if (diff == 1) return arabic ? 'أمس' : 'Yesterday';
  final month = time.month.toString().padLeft(2, '0');
  final dayOfMonth = time.day.toString().padLeft(2, '0');
  return '$dayOfMonth/$month/${time.year}';
}

String initialOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '?';
  return trimmed.substring(0, 1).toUpperCase();
}
