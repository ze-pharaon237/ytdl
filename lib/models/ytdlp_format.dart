/// One format of the `formats` list of `yt-dlp --dump-json`.
class YtDlpFormat {
  final String id;
  /// Null for sound only.
  final int? height;
  /// "none" for sound only.
  final String vcodec;
  /// "none" for video only.
  final String acodec;
  final String ext;
  /// Exact size, else yt-dlp's estimate; null when unknown.
  final int? size;

  const YtDlpFormat({
    required this.id,
    required this.height,
    required this.vcodec,
    required this.acodec,
    required this.ext,
    required this.size,
  });

  factory YtDlpFormat.fromJson(Map<String, dynamic> json) => YtDlpFormat(
        id: json['format_id']?.toString() ?? '',
        height: (json['height'] as num?)?.toInt(),
        vcodec: json['vcodec'] as String? ?? 'none',
        acodec: json['acodec'] as String? ?? 'none',
        ext: json['ext'] as String? ?? '',
        size: ((json['filesize'] ?? json['filesize_approx']) as num?)?.toInt(),
      );

  bool get hasVideo => vcodec != 'none' && height != null;
  bool get hasAudio => acodec != 'none';
  bool get isH264 => vcodec.startsWith('avc1') || vcodec.startsWith('h264');
  bool get isM4a => ext == 'm4a' || acodec.startsWith('mp4a');
}
