import 'package:yt_downloader/models/enum.dart';

/// One download kept in the library (library.json), successful or failed.
class VideoRecord {
  /// Unique key of the entry (several entries may share a [videoId]).
  final String key;
  final String videoId;
  final VideoSite site;
  /// The link the user gave, for "Retry" and "already downloaded".
  final String link;
  final String title;
  final String channel;
  /// In seconds, 0 when unknown.
  final int duration;
  final DateTime downloadedAt;
  /// Path of the video file; empty for a failed download.
  final String filePath;
  /// MediaStore URI of the file (content://…), empty when unknown.
  final String contentUri;
  /// In bytes, 0 when unknown.
  final int size;
  /// "1080p", or empty when the site gives no choice.
  final String quality;
  /// Remote thumbnail (YouTube, TikTok).
  final String thumbnailUrl;
  /// Copy of the thumbnail in the app's private folder, empty until saved.
  final String thumbnailPath;
  final RecordState state;
  /// Why the download failed; empty when it worked.
  final String error;

  const VideoRecord({
    required this.key,
    required this.videoId,
    required this.site,
    required this.link,
    required this.title,
    required this.channel,
    required this.duration,
    required this.downloadedAt,
    required this.filePath,
    this.contentUri = '',
    required this.size,
    required this.quality,
    required this.thumbnailUrl,
    this.thumbnailPath = '',
    required this.state,
    this.error = '',
  });

  bool get isOk => state == RecordState.ok;

  VideoRecord copyWith({String? thumbnailPath, String? filePath, String? contentUri, int? size}) => VideoRecord(
        key: key,
        videoId: videoId,
        site: site,
        link: link,
        title: title,
        channel: channel,
        duration: duration,
        downloadedAt: downloadedAt,
        filePath: filePath ?? this.filePath,
        contentUri: contentUri ?? this.contentUri,
        size: size ?? this.size,
        quality: quality,
        thumbnailUrl: thumbnailUrl,
        thumbnailPath: thumbnailPath ?? this.thumbnailPath,
        state: state,
        error: error,
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'videoId': videoId,
        'site': site.name,
        'link': link,
        'title': title,
        'channel': channel,
        'duration': duration,
        'downloadedAt': downloadedAt.toIso8601String(),
        'filePath': filePath,
        'contentUri': contentUri,
        'size': size,
        'quality': quality,
        'thumbnailUrl': thumbnailUrl,
        'thumbnailPath': thumbnailPath,
        'state': state.name,
        'error': error,
      };

  factory VideoRecord.fromJson(Map<String, dynamic> json) => VideoRecord(
        key: json['key'] as String? ?? '',
        videoId: json['videoId'] as String? ?? '',
        site: VideoSite.fromName(json['site'] as String?),
        link: json['link'] as String? ?? '',
        title: json['title'] as String? ?? '',
        channel: json['channel'] as String? ?? '',
        duration: (json['duration'] as num?)?.toInt() ?? 0,
        downloadedAt: DateTime.tryParse(json['downloadedAt'] as String? ?? '') ?? DateTime.now(),
        filePath: json['filePath'] as String? ?? '',
        contentUri: json['contentUri'] as String? ?? '',
        size: (json['size'] as num?)?.toInt() ?? 0,
        quality: json['quality'] as String? ?? '',
        thumbnailUrl: json['thumbnailUrl'] as String? ?? '',
        thumbnailPath: json['thumbnailPath'] as String? ?? '',
        state: RecordState.values.asNameMap()[json['state']] ?? RecordState.failed,
        error: json['error'] as String? ?? '',
      );
}
