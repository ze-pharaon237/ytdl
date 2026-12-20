import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/ytdlp_event.dart';
import 'package:yt_downloader/models/ytdlp_info.dart';
import 'package:yt_downloader/services/log_service.dart';

/// Runs yt-dlp through the Kotlin bridge (android/.../ytdlp/YtDlpBridge.kt).
///
/// Errors come as [PlatformException]: code `YTDLP` (message = yt-dlp's error
/// output) or `CANCELLED` (see [isCancelled]).
class YtDlpService {
  static const _tag = 'yt-dlp';
  static const _methods = MethodChannel('ytdl/ytdlp');
  static const _events = EventChannel('ytdl/ytdlp/events');

  static Stream<YtDlpEvent>? _eventStream;

  /// Lines of every run started with a process id. Broadcast: the bridge has a single listener.
  static Stream<YtDlpEvent> get _allEvents => _eventStream ??= _events
      .receiveBroadcastStream()
      .map((event) => YtDlpEvent.fromMap(event as Map<Object?, Object?>))
      .asBroadcastStream();

  static bool isCancelled(Object error) => error is PlatformException && error.code == 'CANCELLED';

  /// Unpacks Python and ffmpeg. Done by any other call when needed: calling it
  /// at start-up only saves that time (a few seconds the first time) later.
  static Future<void> init() async {
    final watch = Stopwatch()..start();
    try {
      await _methods.invokeMethod<void>('init');
      LogService.d(_tag, 'Ready in ${watch.elapsedMilliseconds} ms');
    } catch (e, stack) {
      LogService.e(_tag, 'Initialisation failed', error: e, stack: stack);
    }
  }

  /// Installed yt-dlp version, as `yt-dlp --version` prints it.
  static Future<String> version() async {
    final result = await execute(['--version']);
    return result.out.trim();
  }

  /// Video info of [url] (`--dump-json`), without downloading it.
  /// [onLine] gets each line yt-dlp prints meanwhile (what it is doing).
  static Future<YtDlpInfo> getInfo(String url, {void Function(String line)? onLine}) async {
    final result = await execute(
      ['--dump-json', '--no-playlist'],
      url: url,
      processId: onLine == null ? null : 'info-${DateTime.now().microsecondsSinceEpoch}',
      onEvent: onLine == null ? null : (event) => onLine(event.line.trim()),
    );
    if (result.err.trim().isNotEmpty) LogService.d(_tag, 'getInfo stderr: ${result.err.trim()}');
    LogService.d(_tag, 'getInfo done in ${result.elapsedMs} ms');
    // One JSON object per line; the first one is the video.
    final firstLine = const LineSplitter().convert(result.out).firstWhere((l) => l.trim().startsWith('{'));
    return YtDlpInfo.fromJson(jsonDecode(firstLine) as Map<String, dynamic>, rawJson: firstLine);
  }

  /// Runs yt-dlp with [options] on [url].
  ///
  /// With a [processId], each output line (stdout and stderr) goes to [onEvent]
  /// as it comes, and the run can be stopped by [cancel].
  static Future<YtDlpResult> execute(
    List<String> options, {
    String? url,
    String? processId,
    void Function(YtDlpEvent event)? onEvent,
  }) async {
    StreamSubscription<YtDlpEvent>? subscription;
    if (processId != null && onEvent != null) {
      // Listened before the run starts, so that no line is lost.
      subscription = _allEvents.where((e) => e.processId == processId).listen(onEvent);
    }
    try {
      final result = await _methods.invokeMapMethod<Object?, Object?>('execute', {
        'options': options,
        'url': url,
        'processId': processId,
      });
      return YtDlpResult.fromMap(result ?? const {});
    } finally {
      await subscription?.cancel();
    }
  }

  /// Stops the run of [processId]. Its [execute] then fails as cancelled.
  static Future<bool> cancel(String processId) async =>
      await _methods.invokeMethod<bool>('cancel', {'processId': processId}) ?? false;

  /// Installs the latest yt-dlp of [channel]. Returns "DONE" or "ALREADY_UP_TO_DATE".
  static Future<String> update(YtDlpChannel channel) async {
    LogService.i(_tag, 'Installing the latest ${channel.label} version');
    final status = await _methods.invokeMethod<String>('update', {'channel': channel.name}) ?? 'UNKNOWN';
    LogService.i(_tag, 'Install of the ${channel.label} version: $status');
    return status;
  }
}
