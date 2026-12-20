import 'package:yt_downloader/models/enum.dart';

/// Latest yt-dlp release of a channel, as GitHub gives it.
class YtDlpRelease {
  final YtDlpChannel channel;
  /// Same form as `yt-dlp --version`: "2026.12.12", or "2026.12.19.233012" for a nightly.
  final String version;
  final DateTime? publishedAt;

  const YtDlpRelease({required this.channel, required this.version, required this.publishedAt});

  factory YtDlpRelease.fromJson(YtDlpChannel channel, Map<String, dynamic> json) => YtDlpRelease(
        channel: channel,
        version: json['tag_name'] as String? ?? '',
        publishedAt: DateTime.tryParse(json['published_at'] as String? ?? ''),
      );

  /// Channel of an installed version: nightly versions have a 4th part, the time ("2026.12.19.233012").
  static YtDlpChannel channelOf(String version) =>
      version.split('.').length > 3 ? YtDlpChannel.nightly : YtDlpChannel.stable;

  /// Negative when [a] is older than [b], 0 when equal. Compares the numbers part by part.
  static int compareVersions(String a, String b) {
    final pa = a.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final pb = b.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    for (var i = 0; i < pa.length || i < pb.length; i++) {
      final diff = (i < pa.length ? pa[i] : 0) - (i < pb.length ? pb[i] : 0);
      if (diff != 0) return diff;
    }
    return 0;
  }
}
