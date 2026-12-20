import 'package:tiktok_scraper/tiktok_scraper.dart';
import 'package:yt_downloader/features/downloader/downloader.dart';
import 'package:yt_downloader/features/downloader/tiktok/downloader_tiktok_impl.dart';
import 'package:yt_downloader/features/downloader/ytdlp/downloader_ytdlp_impl.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/video_record.dart';
import 'package:yt_downloader/models/ytdlp_info.dart';
import 'package:yt_downloader/providers/downloader_provider.dart';
import 'package:yt_downloader/providers/library_provider.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/settings_service.dart';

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

  /// The site of [typedLink], null when it is not a video link the app knows.
  static VideoSite? siteOf(String typedLink) {
    final link = _withScheme(typedLink.trim());
    if (RegExp(_youtubeRegex).hasMatch(link)) return VideoSite.youtube;
    if (RegExp(_tiktokRegex).hasMatch(link)) return VideoSite.tiktok;
    return null;
  }

  /// The first YouTube or TikTok link found in [text] (shared text often has words around it).
  static String? findLink(String text) {
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isNotEmpty && siteOf(word) != null) return word;
    }
    return null;
  }

  static Downloader? _ofLink(String link, DownloaderProvider provider) {
    if (RegExp(_youtubeRegex).hasMatch(link)) {
      return YtDlpDownloader(provider, site: 'YouTube');
    } else if (RegExp(_tiktokRegex).hasMatch(link)) {
      // TikTok stays on the WebView: yt-dlp could not resolve vm.tiktok.com on the phone.
      return TiktokDownloader(provider);
    }
    return null;
  }

  /// Searches [link] and keeps the video in [provider], with the default quality chosen.
  static Future<CommonVideo> search(String link, DownloaderProvider provider) async {
    final video = await find(link, provider);
    provider.setLastVideo(video);
    provider.selectHeight(await defaultHeight(video));
    return video;
  }

  /// The best quality up to the one chosen in Settings (else the lowest one).
  /// Null when the site gives no choice.
  static Future<int?> defaultHeight(CommonVideo video) async {
    final info = video.source;
    if (info is! YtDlpInfo) return null;
    final qualities = info.qualities;
    if (qualities.isEmpty) return null;
    final max = await SettingsService.getDefaultQuality();
    for (final q in qualities) {
      if (q.height <= max) return q.height;
    }
    return qualities.last.height;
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

  /// Downloads the video of the last search, then adds the outcome to
  /// [library] (a cancelled download is not kept).
  static Future<void> download(DownloaderProvider provider, LibraryProvider library) async {
    if (provider.lastVideo == null) {
      LogService.w(_tag, 'Download requested but no video was found before');
      throw Exception("No video found in provider");
    }
    final video = provider.lastVideo!;
    final source = video.source;
    final Downloader downloader;
    if (source is YtDlpInfo) {
      downloader = YtDlpDownloader(provider, site: 'YouTube');
    } else if (source is TiktokVideo) {
      downloader = TiktokDownloader(provider);
    } else {
      LogService.w(_tag, 'No downloader for video type ${source.runtimeType}');
      throw UnimplementedError('Enable to find downloader for video type: "${source.runtimeType}"');
    }
    provider.setCancelAction(downloader.cancel);
    Object? failure;
    try {
      await downloader.download();
    } catch (e) {
      failure = e;
      rethrow;
    } finally {
      provider.setCancelAction(null);
      await _addToLibrary(video, provider, library, downloader.quality, failure);
    }
  }

  static Future<void> _addToLibrary(
    CommonVideo video,
    DownloaderProvider provider,
    LibraryProvider library,
    String quality,
    Object? failure,
  ) async {
    try {
      final ok = provider.status == DownloaderStatus.complete;
      if (!ok && provider.status != DownloaderStatus.failed) return; // cancelled
      final path = ok ? provider.lastDownloadPath : '';
      await library.add(VideoRecord(
        key: '${DateTime.now().microsecondsSinceEpoch}',
        videoId: video.id,
        site: video.site,
        link: video.sourceUrl,
        title: video.title,
        channel: video.author,
        duration: video.durationSeconds,
        downloadedAt: DateTime.now(),
        filePath: path,
        contentUri: ok ? provider.lastContentUri : '',
        size: ok ? provider.lastDownloadSize : 0,
        quality: quality,
        thumbnailUrl: video.thumbnail,
        state: ok ? RecordState.ok : RecordState.failed,
        error: ok ? '' : (provider.statusDetail.isNotEmpty ? provider.statusDetail : '$failure'),
      ));
    } catch (e, stack) {
      LogService.e(_tag, 'Cannot add "${video.title}" to the library', error: e, stack: stack);
    }
  }
}
