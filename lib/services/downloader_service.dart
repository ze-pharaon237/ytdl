import 'package:tiktok_scraper/tiktok_scraper.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:yt_downloader/features/downloader/downloader.dart';
import 'package:yt_downloader/features/downloader/tiktok/downloader_tiktok_impl.dart';
import 'package:yt_downloader/features/downloader/youtube/downloader_youtube_impl.dart';
import 'package:yt_downloader/features/downloader/ytdlp/downloader_ytdlp_impl.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/models/ytdlp_info.dart';
import 'package:yt_downloader/providers/downloader_provider.dart';
import 'package:yt_downloader/services/log_service.dart';

class DownloaderService {
  static const _tag = 'DownloaderService';

  /// A YouTube video: youtube.com (www, m, music) /watch?…v=, /shorts/, /live/,
  /// /embed/, /v/, or youtu.be/, then the 11-character id. Anything may follow
  /// the id (`?si=…`, `&is=…`). Channels and playlists are not matched.
  static final String _youtubeRegex =
      r'^(https?:\/\/)?((www|m|music)\.)?(youtube\.com\/(watch\?(\S*&)?v=|embed\/|v\/|shorts\/|live\/)|youtu\.be\/)([A-Za-z0-9_-]{11})(?![A-Za-z0-9_-])';
  /// A TikTok video: tiktok.com/@user/video/NUMBER, /t/CODE, /v/NUMBER.html,
  /// or a short link (vm.tiktok.com/CODE, vt.tiktok.com/CODE), with or
  /// without a final "/" and parameters (`?_r=1&_t=…`). Profiles are not matched.
  static final String _tiktokRegex =
      r'^(https?:\/\/)?((www|m|vm|vt)\.)?tiktok\.com\/(@[A-Za-z0-9._-]+\/video\/\d+|t\/[A-Za-z0-9_-]+|v\/\d+(\.html)?|[A-Za-z0-9_-]+)\/?([?#]\S*)?$';

  /// Adds "https://" when the link has no scheme ("vm.tiktok.com/…"): the
  /// downloaders need a full URL (Dio fails with "No host specified in URI").
  static String _withScheme(String link) =>
      RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*:\/\/').hasMatch(link) ? link : 'https://$link';

  static Downloader? _ofLink(String link, DownloaderProvider provider) {
    if (RegExp(_youtubeRegex).hasMatch(link)) {
      return YtDlpDownloader(provider, site: 'YouTube');
    } else if (RegExp(_tiktokRegex).hasMatch(link)) {
      // TikTok stays on the WebView: yt-dlp could not resolve vm.tiktok.com on the phone.
      return TiktokDownloader(provider);
    }
    return null;
  }

  static Future<CommonVideo> find(String typedLink, DownloaderProvider provider) async {
    final link = _withScheme(typedLink.trim());
    try {
      final downloader = _ofLink(link, provider);
      if (downloader == null) {
        LogService.w(_tag, 'No downloader matches link "$link"');
        provider.setStatusFailed();
        throw UnimplementedError('Enable to find downloader for link: "$link"');
      } else {
        LogService.i(_tag, 'Searching "$link" with ${downloader.runtimeType}');
        provider.init();
        return await downloader.getMetadata(link);
      }
    } catch (e) {
      rethrow;
    }
  }

  static Future<void> download(DownloaderProvider provider) async {
    if (provider.lastVideo == null) {
      LogService.w(_tag, 'Download requested but no video was found before');
      throw Exception("No video found in provider");
    }
    final source = provider.lastVideo!.source;
    // YouTube gives a YtDlpInfo. The Video branch (old YouTube code) is no
    // longer reached: it stays until yt-dlp is validated, then it is removed.
    if (source is YtDlpInfo) {
      await YtDlpDownloader(provider, site: 'YouTube').download();
    } else if (provider.lastVideo!.source is Video) {
      await YoutubeDownloader(provider).download();
    } else if (provider.lastVideo!.source is TiktokVideo) {
      await TiktokDownloader(provider).download();
    } else {
      LogService.w(_tag, 'No downloader for video type ${provider.lastVideo!.source.runtimeType}');
      throw UnimplementedError(
          'Enable to find downloader for video type: "${provider.lastVideo!.source.runtimeType}"');
    }
  }
}
