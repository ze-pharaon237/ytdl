import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/ytdlp_release.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/ytdlp_service.dart';

/// Latest yt-dlp versions, read from the GitHub API (the same releases that
/// the bridge installs). Without a token GitHub allows 60 calls an hour.
class YtDlpReleaseService {
  static const _tag = 'yt-dlp';

  static Future<YtDlpRelease> latest(YtDlpChannel channel) async {
    final url = Uri.parse('https://api.github.com/repos/${channel.repository}/releases/latest');
    try {
      final response = await http.get(url, headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw Exception('GitHub answered ${response.statusCode} for $url');
      }
      final release = YtDlpRelease.fromJson(channel, jsonDecode(response.body) as Map<String, dynamic>);
      LogService.d(_tag, 'Latest ${channel.label}: ${release.version}');
      return release;
    } catch (e, stack) {
      LogService.w(_tag, 'Cannot read the latest ${channel.label} version', error: e, stack: stack);
      rethrow;
    }
  }

  /// The latest release of the channel of the installed yt-dlp, when it is
  /// newer than the installed one. Null when up to date, or when a version
  /// cannot be read (logged): it is only a hint.
  static Future<({String installed, YtDlpRelease latest})?> availableUpdate() async {
    try {
      final installed = await YtDlpService.version();
      final latest = await YtDlpReleaseService.latest(YtDlpRelease.channelOf(installed));
      if (YtDlpRelease.compareVersions(installed, latest.version) < 0) {
        LogService.i(_tag, 'Update available: ${latest.version} (${latest.channel.label}), installed $installed');
        return (installed: installed, latest: latest);
      }
      LogService.d(_tag, 'Installed $installed is the latest ${latest.channel.label} version');
    } catch (e, stack) {
      LogService.w(_tag, 'Cannot check for a yt-dlp update', error: e, stack: stack);
    }
    return null;
  }
}
