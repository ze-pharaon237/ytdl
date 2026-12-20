import 'package:yt_downloader/models/video_quality.dart';
import 'package:yt_downloader/models/ytdlp_format.dart';

/// What the app keeps of the JSON of `yt-dlp --dump-json` for one video.
class YtDlpInfo {
  final String id;
  final String title;
  final String uploader;
  final String description;
  final String thumbnail;
  /// In seconds, 0 when unknown.
  final int duration;
  final DateTime? uploadDate;
  /// Name of the yt-dlp extractor: "youtube", "TikTok"…
  final String extractor;
  final String webpageUrl;
  final List<YtDlpFormat> formats;
  /// The whole JSON line, given back to yt-dlp by `--load-info-json` so that
  /// the download does not ask YouTube (and solve its JS challenges) again.
  final String rawJson;
  /// When yt-dlp gave this info. The stream URLs inside expire after ~6 h.
  final DateTime fetchedAt;

  const YtDlpInfo({
    required this.id,
    required this.title,
    required this.uploader,
    required this.description,
    required this.thumbnail,
    required this.duration,
    required this.uploadDate,
    required this.extractor,
    required this.webpageUrl,
    this.formats = const [],
    required this.rawJson,
    required this.fetchedAt,
  });

  factory YtDlpInfo.fromJson(Map<String, dynamic> json, {required String rawJson}) => YtDlpInfo(
        id: json['id']?.toString() ?? '',
        title: json['title'] as String? ?? json['fulltitle'] as String? ?? '',
        uploader: json['uploader'] as String? ?? json['channel'] as String? ?? '',
        description: json['description'] as String? ?? '',
        thumbnail: json['thumbnail'] as String? ?? '',
        duration: (json['duration'] as num?)?.round() ?? 0,
        uploadDate: _parseDate(json),
        extractor: json['extractor_key'] as String? ?? json['extractor'] as String? ?? '',
        webpageUrl: json['webpage_url'] as String? ?? '',
        formats: [
          for (final f in (json['formats'] as List<dynamic>? ?? const []))
            if (f is Map<String, dynamic>) YtDlpFormat.fromJson(f),
        ],
        rawJson: rawJson,
        fetchedAt: DateTime.now(),
      );

  /// Highest resolution offered: the app keeps H.264, which YouTube serves up to 1080p.
  static const int maxHeight = 1080;

  YtDlpFormat? formatById(String id) {
    for (final f in formats) {
      if (f.id == id) return f;
    }
    return null;
  }

  /// One entry per resolution up to [maxHeight], highest first, with the size
  /// of what yt-dlp will most likely pick: H.264 video if there is one, plus
  /// the best m4a sound.
  List<VideoQuality> get qualities {
    final audio = _largest(formats.where((f) => f.hasAudio && !f.hasVideo && f.isM4a)) ??
        _largest(formats.where((f) => f.hasAudio && !f.hasVideo));
    final heights = {
      for (final f in formats)
        if (f.hasVideo && f.height! <= maxHeight) f.height!,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    return [
      for (final h in heights) _quality(h, audio),
    ];
  }

  VideoQuality _quality(int height, YtDlpFormat? audio) {
    final atHeight = formats.where((f) => f.hasVideo && f.height == height);
    final video = _largest(atHeight.where((f) => f.isH264)) ?? _largest(atHeight);
    if (video == null || video.size == null) return VideoQuality(height, null);
    final audioSize = video.hasAudio ? 0 : (audio?.size ?? 0);
    return VideoQuality(height, video.size! + audioSize);
  }

  static YtDlpFormat? _largest(Iterable<YtDlpFormat> list) {
    YtDlpFormat? best;
    for (final f in list) {
      if (best == null || (f.size ?? 0) > (best.size ?? 0)) best = f;
    }
    return best;
  }

  /// `timestamp` (seconds) when there is one, else `upload_date` ("YYYYMMDD").
  static DateTime? _parseDate(Map<String, dynamic> json) {
    final timestamp = json['timestamp'] as num?;
    if (timestamp != null) return DateTime.fromMillisecondsSinceEpoch(timestamp.toInt() * 1000);
    final date = json['upload_date'] as String?;
    if (date == null || date.length != 8) return null;
    return DateTime.tryParse('${date.substring(0, 4)}-${date.substring(4, 6)}-${date.substring(6)}');
  }
}
