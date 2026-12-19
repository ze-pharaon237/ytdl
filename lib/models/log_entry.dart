import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/utils/tools.dart';

class LogEntry {
  final DateTime time;
  final LogLevel level;
  final String source;
  final String message;
  final String? error;
  final String? stackTrace;

  const LogEntry({
    required this.time,
    required this.level,
    required this.source,
    required this.message,
    this.error,
    this.stackTrace,
  });

  /// First line of the message, used in the list.
  String get summary => message.split('\n').first;

  bool get hasDetails => error != null || stackTrace != null || message.contains('\n');

  /// Whole entry as text, shown in the detail dialog and copied to the clipboard.
  String get fullText {
    final buffer = StringBuffer('[${formatDate(time)}] ${level.label} $source\n\n$message');
    if (error != null) buffer.write('\n\nError:\n$error');
    if (stackTrace != null) buffer.write('\n\nStack trace:\n$stackTrace');
    return buffer.toString();
  }

  Map<String, dynamic> toJson() => {
        't': time.toIso8601String(),
        'l': level.name,
        's': source,
        'm': message,
        if (error != null) 'e': error,
        if (stackTrace != null) 'st': stackTrace,
      };

  factory LogEntry.fromJson(Map<String, dynamic> json) => LogEntry(
        time: DateTime.parse(json['t'] as String),
        level: LogLevel.fromName(json['l'] as String?, fallback: LogLevel.info),
        source: json['s'] as String? ?? '',
        message: json['m'] as String? ?? '',
        error: json['e'] as String?,
        stackTrace: json['st'] as String?,
      );
}
