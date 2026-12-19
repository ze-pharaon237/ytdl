import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/log_entry.dart';

/// Application logs: kept in memory for the Logs page and appended to
/// `<app support dir>/logs/app.log` (one JSON object per line) so they
/// survive a restart or a crash.
class LogService {
  static const int maxEntries = 2000;
  static const _tag = 'LogService';

  static final List<LogEntry> _entries = [];
  static final StreamController<void> _changes = StreamController<void>.broadcast();
  static File? _file;
  static Future<void> _pendingWrite = Future.value();
  /// Entries below this level are not recorded (they still go to the debug console).
  static LogLevel minLevel = LogLevel.debug;

  /// All recorded entries, oldest first.
  static List<LogEntry> get entries => List.unmodifiable(_entries);

  /// Emits each time the entries change (asynchronously, never during a build).
  static Stream<void> get changes => _changes.stream;

  /// Loads the log file. Entries logged before this call are kept and written after the loaded ones.
  static Future<void> init({LogLevel minLevel = LogLevel.debug}) async {
    LogService.minLevel = minLevel;
    try {
      final supportDir = await getApplicationSupportDirectory();
      final dir = Directory(p.join(supportDir.path, 'logs'));
      await dir.create(recursive: true);
      final file = File(p.join(dir.path, 'app.log'));

      final loaded = <LogEntry>[];
      if (await file.exists()) {
        final lines = await file.readAsLines(encoding: const Utf8Codec(allowMalformed: true));
        for (final line in lines) {
          if (line.trim().isEmpty) continue;
          try {
            loaded.add(LogEntry.fromJson(jsonDecode(line) as Map<String, dynamic>));
          } catch (_) {
            // Line cut by a crash: skip it.
          }
        }
      }

      if (loaded.length > maxEntries) {
        loaded.removeRange(0, loaded.length - maxEntries);
        await file.writeAsString(loaded.map(_encode).join(), flush: true);
      }

      final early = List.of(_entries);
      _entries
        ..clear()
        ..addAll(loaded)
        ..addAll(early);
      _trimMemory();
      _file = file;
      early.forEach(_append);
    } catch (e, s) {
      developer.log('Cannot open log file, logs are kept in memory only', name: _tag, error: e, stackTrace: s);
    }
    _changes.add(null);
  }

  static void d(String source, String message, {Object? error, StackTrace? stack}) =>
      log(LogLevel.debug, source, message, error: error, stack: stack);

  static void i(String source, String message, {Object? error, StackTrace? stack}) =>
      log(LogLevel.info, source, message, error: error, stack: stack);

  static void w(String source, String message, {Object? error, StackTrace? stack}) =>
      log(LogLevel.warning, source, message, error: error, stack: stack);

  static void e(String source, String message, {Object? error, StackTrace? stack}) =>
      log(LogLevel.error, source, message, error: error, stack: stack);

  static void log(LogLevel level, String source, String message, {Object? error, StackTrace? stack}) {
    developer.log(message, name: source, level: _developerLevel(level), error: error, stackTrace: stack);
    if (level.index < minLevel.index) return;

    final entry = LogEntry(
      time: DateTime.now(),
      level: level,
      source: source,
      message: message,
      error: error?.toString(),
      stackTrace: stack?.toString(),
    );
    _entries.add(entry);
    _trimMemory();
    _append(entry);
    _changes.add(null);
  }

  /// Deletes every entry, in memory and on disk.
  static Future<void> clear() async {
    await _pendingWrite;
    _entries.clear();
    final file = _file;
    if (file != null) {
      try {
        await file.writeAsString('', flush: true);
      } catch (e, s) {
        developer.log('Cannot clear log file', name: _tag, error: e, stackTrace: s);
      }
    }
    _changes.add(null);
  }

  static void _append(LogEntry entry) {
    final file = _file;
    if (file == null) return;
    final line = _encode(entry);
    // Writes are chained so lines never interleave; flush so a crash keeps them.
    _pendingWrite = _pendingWrite
        .then((_) => file.writeAsString(line, mode: FileMode.append, flush: true))
        .catchError((Object e) {
      developer.log('Cannot write log file', name: _tag, error: e);
      return file;
    });
  }

  static String _encode(LogEntry entry) => '${jsonEncode(entry.toJson())}\n';

  static void _trimMemory() {
    if (_entries.length > maxEntries) {
      _entries.removeRange(0, _entries.length - maxEntries);
    }
  }

  // Levels of package:logging, understood by dart:developer.
  static int _developerLevel(LogLevel level) => switch (level) {
        LogLevel.debug => 500,
        LogLevel.info => 800,
        LogLevel.warning => 900,
        LogLevel.error => 1000,
      };
}
