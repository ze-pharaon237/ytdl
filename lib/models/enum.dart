enum DownloaderStatus {
  pending('', 0),
  searching('Searching...', 1),
  searchingComplete('Searching complete', 2),
  getVideo("Get Video", 4),
  downloading('Downloading...', 5),
  complete('Download complete!', 6),
  failed('Download failed!', 6),
  cancelled('Download cancelled', 6);

  final String message;
  final int weight;

  const DownloaderStatus(this.message, this.weight);
}

enum LogLevel {
  debug('DEBUG'),
  info('INFO'),
  warning('WARNING'),
  error('ERROR');

  final String label;

  const LogLevel(this.label);

  static LogLevel fromName(String? name, {LogLevel fallback = LogLevel.debug}) =>
      LogLevel.values.asNameMap()[name] ?? fallback;
}

/// Release channels of yt-dlp that can be installed from Settings.
enum YtDlpChannel {
  stable('Stable', 'yt-dlp/yt-dlp'),
  nightly('Nightly', 'yt-dlp/yt-dlp-nightly-builds');

  final String label;
  /// GitHub repository holding the releases of the channel.
  final String repository;

  const YtDlpChannel(this.label, this.repository);
}

/// Where a video comes from.
enum VideoSite {
  youtube('YouTube'),
  tiktok('TikTok'),
  /// Found in the folder without a library entry (moved there by hand): the site is unknown.
  other('Other');

  final String label;

  const VideoSite(this.label);

  static VideoSite fromName(String? name) => VideoSite.values.asNameMap()[name] ?? VideoSite.youtube;
}

/// Outcome of a download kept in the library.
enum RecordState { ok, failed }
