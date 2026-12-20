import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/utils/tools.dart';

/// A video found by a search, whatever its site. [T] is what the site's
/// downloader needs to download it (yt-dlp info, TikTok video…).
class CommonVideo<T> {
  final String id;
  final VideoSite site;
  final String title;
  final String author;
  final String description;
  final String thumbnail;
  final String downloadUrl;
  /// In seconds, 0 when unknown.
  final int durationSeconds;
  final DateTime publishedAt;
  /// The link the user gave.
  final String sourceUrl;
  final T source;

  const CommonVideo({
    required this.id,
    required this.site,
    required this.title,
    required this.author,
    required this.description,
    required this.thumbnail,
    required this.downloadUrl,
    required this.durationSeconds,
    required this.publishedAt,
    required this.sourceUrl,
    required this.source,
  });

  String get duration => formatDuration(durationSeconds);
  String get updateDate => formatDate(publishedAt);
}
