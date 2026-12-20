/// One output line of a running yt-dlp, sent by the Kotlin bridge.
class YtDlpEvent {
  final String processId;
  /// Download progress in percent, -1 before the first progress line.
  final double progress;
  /// Seconds left, -1 when unknown.
  final int eta;
  final String line;

  const YtDlpEvent({required this.processId, required this.progress, required this.eta, required this.line});

  factory YtDlpEvent.fromMap(Map<Object?, Object?> map) => YtDlpEvent(
        processId: map['processId'] as String? ?? '',
        progress: (map['progress'] as num?)?.toDouble() ?? -1,
        eta: (map['eta'] as num?)?.toInt() ?? -1,
        line: map['line'] as String? ?? '',
      );

  /// A "[download]  42.0% of 76.62MiB at 2.00MiB/s ETA 00:20" line.
  bool get isProgressLine => line.startsWith('[download]') && line.contains('%');
}

/// End of a yt-dlp run.
class YtDlpResult {
  final int exitCode;
  final String out;
  final String err;
  final int elapsedMs;

  const YtDlpResult({required this.exitCode, required this.out, required this.err, required this.elapsedMs});

  factory YtDlpResult.fromMap(Map<Object?, Object?> map) => YtDlpResult(
        exitCode: (map['exitCode'] as num?)?.toInt() ?? -1,
        out: map['out'] as String? ?? '',
        err: map['err'] as String? ?? '',
        elapsedMs: (map['elapsedMs'] as num?)?.toInt() ?? 0,
      );
}
