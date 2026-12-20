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
        rawJson: rawJson,
        fetchedAt: DateTime.now(),
      );

  /// `timestamp` (seconds) when there is one, else `upload_date` ("YYYYMMDD").
  static DateTime? _parseDate(Map<String, dynamic> json) {
    final timestamp = json['timestamp'] as num?;
    if (timestamp != null) return DateTime.fromMillisecondsSinceEpoch(timestamp.toInt() * 1000);
    final date = json['upload_date'] as String?;
    if (date == null || date.length != 8) return null;
    return DateTime.tryParse('${date.substring(0, 4)}-${date.substring(4, 6)}-${date.substring(6)}');
  }
}
