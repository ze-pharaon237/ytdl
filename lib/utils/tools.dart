String formatDuration(int seconds) {
  int minutes = seconds ~/ 60;
  int remainingSeconds = seconds % 60;
  
  String formattedMinutes = minutes.toString().padLeft(2, '0');
  String formattedSeconds = remainingSeconds.toString().padLeft(2, '0');

  return "$formattedMinutes:$formattedSeconds min";
}

String formatDate(DateTime date) {
  return "${date.day.toString().padLeft(2, '0')}/"
         "${date.month.toString().padLeft(2, '0')}/"
         "${date.year} "
         "${date.hour.toString().padLeft(2, '0')}:"
         "${date.minute.toString().padLeft(2, '0')}:"
         "${date.second.toString().padLeft(2, '0')}";
}

String sanitizeFileName(String fileName) {
  // Liste des caractères interdits
  final RegExp invalidChars = RegExp(r'[<>:"/\\|?*]');
  
  // Remplacement des caractères interdits par un tiret
  fileName = fileName.replaceAll(invalidChars, '-');
  
  // Suppression des espaces inutiles et normalisation
  fileName = fileName.trim().replaceAll(RegExp(r'\s+'), ' ');

  return fileName;
}
/// "3:41", or "1:02:05" past an hour.
String formatClock(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = (seconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// "640 KB", "80 MB", "1.2 GB" (1 MB = 1024 × 1024 bytes).
String formatSize(int bytes) {
  const kb = 1024, mb = kb * 1024, gb = mb * 1024;
  if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
  if (bytes >= mb) return '${(bytes / mb).round()} MB';
  return '${(bytes / kb).ceil()} KB';
}
