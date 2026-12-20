import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:tiktok_scraper/tiktok_scraper.dart';
import 'package:yt_downloader/exceptions/download_cancelled_exception.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/features/downloader/downloader.dart';
import 'package:yt_downloader/services/log_service.dart';

/// TikTok: the page is opened in a headless WebView, which loads the video;
/// its URL is caught, then the video is fetched with the WebView's cookies.
class TiktokDownloader extends Downloader {
  static const tiktokCookieDomain = 'https://www.tiktok.com';

  /// How long the page has to load the video before giving up.
  static const Duration _urlTimeout = Duration(seconds: 10);

  final CookieManager _cookieManager = CookieManager.instance();
  HeadlessInAppWebView? _webView;
  Completer<String>? _videoUrl;
  HttpClient? _client;

  TiktokDownloader(super.downloaderProvider);

  @override
  String get logTag => 'TikTok';

  @override
  Future<CommonVideo<TiktokVideo>> getMetadata(String link) async {
    try {
      downloaderProvider.setStatusSearching();
      setStep('TikTok: fetching the video info');
      LogService.d(logTag, 'Fetching metadata of "$link"');
      final video = await TiktokScraper.getVideoInfo(link);
      LogService.i(logTag, 'Found video ${video.id} by @${video.author.username} (${video.downloadUrls.length} download urls)');
      downloaderProvider.setStatusSearchingComplete();
      return CommonVideo<TiktokVideo>(
          id: video.id,
          site: VideoSite.tiktok,
          title: video.id,
          author: video.author.username,
          description: video.description,
          thumbnail: video.thumbnail,
          downloadUrl: video.downloadUrls[0],
          durationSeconds: (video.duration / 10).toInt(),
          publishedAt: DateTime.fromMillisecondsSinceEpoch(int.parse(video.createTime) * 1000),
          sourceUrl: link,
          source: video);
    } catch (e) {
      downloaderProvider.setStatusFailed();
      rethrow;
    }
  }

  /// Ends when the file is saved, the download failed (rethrown) or was cancelled.
  @override
  Future<void> download() async {
    final video = downloaderProvider.lastVideo!;
    downloaderProvider.init();
    downloaderProvider.setLastVideo(video);
    downloaderProvider.startLoading();
    downloaderProvider.setStatusGetVideo();
    LogService.i(logTag, 'Downloading video ${video.id}');

    try {
      final url = await _findVideoUrl(video.sourceUrl);
      throwIfCancelled();
      final saved = await _fetchVideo(video, url);
      downloaderProvider.stopLoading();
      if (!saved) {
        downloaderProvider.setStatusCancelled();
        return;
      }
      downloaderProvider.setStatusComplete();
      LogService.i(logTag, 'Download complete: video ${video.id}');
    } catch (e, stack) {
      downloaderProvider.stopLoading();
      if (endedByCancel(e)) {
        LogService.i(logTag, 'Download cancelled: video ${video.id}');
        downloaderProvider.setStatusCancelled();
        return;
      }
      LogService.e(logTag, 'Download failed: video ${video.id}', error: e, stack: stack);
      downloaderProvider.setStatusFailed();
      rethrow;
    }
  }

  @override
  Future<void> onCancel() async {
    final url = _videoUrl;
    if (url != null && !url.isCompleted) url.completeError(const DownloadCancelledException());
    // Breaks the running request: the read loop of downloadFile then fails.
    _client?.close(force: true);
  }

  /// Opens the page in a headless WebView and returns the URL of the video it loads.
  Future<String> _findVideoUrl(String pageUrl) async {
    final found = _videoUrl = Completer<String>();
    // A cancel may fail it before it is awaited: not an uncaught error.
    found.future.ignore();
    setStep('TikTok: loading the page in the WebView');
    LogService.d(logTag, 'Opening $pageUrl in a headless WebView');
    _webView = HeadlessInAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(pageUrl)),
      initialSettings: InAppWebViewSettings(
        isInspectable: kDebugMode,
        preferredContentMode: UserPreferredContentMode.DESKTOP,
      ),
      onLoadResource: (controller, resource) {
        final url = resource.url?.rawValue;
        if (url != null && url.contains('webapp-prime.tiktok') && !found.isCompleted) {
          LogService.d(logTag, 'Video url found: $url');
          setStep('TikTok: video url found');
          found.complete(url);
        }
      },
    );
    try {
      await _webView!.run();
      return await found.future.timeout(_urlTimeout, onTimeout: () {
        setStep('TikTok: video url not found in the page after ${_urlTimeout.inSeconds} s');
        throw TimeoutException('Video url not found in the page', _urlTimeout);
      });
    } finally {
      await _webView?.dispose();
      _webView = null;
    }
  }

  /// Fetches [downloadUrl] with the cookies of the WebView, into the destination folder.
  /// False when there is no destination folder.
  Future<bool> _fetchVideo(CommonVideo video, String downloadUrl) async {
    final url = Uri.parse(downloadUrl);
    final client = _client = HttpClient();
    try {
      final request = await client.getUrl(url);

      final cookies = (await _cookieManager.getCookies(url: WebUri(tiktokCookieDomain)))
          .map((co) => '${co.name}=${co.value}')
          .join('; ');
      // Cookie values are secrets: never log them.
      LogService.d(logTag, 'Sending ${cookies.isEmpty ? 0 : cookies.split('; ').length} cookies');

      request.headers.set(HttpHeaders.cookieHeader, cookies);
      request.headers.set(HttpHeaders.userAgentHeader, "Mozilla/5.0 (Windows NT 10.0; Win64; x64)...");
      request.headers.set(HttpHeaders.refererHeader, "https://www.tiktok.com/");

      setStep('TikTok: requesting the video');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw Exception('request fail with code ${response.statusCode}');
      }
      setStep('TikTok: video request accepted (HTTP 200)');
      final totalBytes = response.contentLength;
      LogService.d(logTag, 'HTTP 200, content length: $totalBytes');

      downloaderProvider.setStatusDownloading();
      return await downloadFile(video, response, totalBytes);
    } finally {
      client.close();
      _client = null;
    }
  }
}
