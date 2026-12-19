import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:tiktok_scraper/tiktok_scraper.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/features/downloader/downloader.dart';
import 'package:yt_downloader/services/log_service.dart';

class TiktokDownloader extends Downloader {
  late HeadlessInAppWebView? headlessWebView;
  CookieManager cookieManager = CookieManager.instance();
  static final tiktokCookieDomain = 'https://www.tiktok.com';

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
          title: video.id,
          author: video.author.username,
          description: video.description,
          thumbnail: video.thumbnail,
          downloadUrl: video.downloadUrls[0],
          duration: (video.duration / 10).toInt(),
          updateDate: DateTime.fromMillisecondsSinceEpoch(int.parse(video.createTime) * 1000),
          sourceUrl: link,
          source: video);
    } catch (e) {
      downloaderProvider.setStatusFailed();
      rethrow;
    }
  }

  @override
  Future<void> download() async {
    final video = downloaderProvider.lastVideo;
    downloaderProvider.init();
    downloaderProvider.setLastVideo(video!);
    downloaderProvider.startLoading();
    downloaderProvider.setStatusGetVideo();
    LogService.i(logTag, 'Downloading video ${video.id}');
    setStep('TikTok: creating the WebView');
    await _createHeadlessWebView(downloaderProvider.lastVideo!.sourceUrl);
    setStep('TikTok: loading the page in the WebView');
    LogService.d(logTag, 'Opening ${video.sourceUrl} in a headless WebView');
    await headlessWebView?.run();

    Timer(Duration(seconds: 10), () async {
      if (headlessWebView != null && headlessWebView!.isRunning()) {
        LogService.w(logTag, 'Video url not found after 10 s, stopping the WebView');
        _abortDownload();
      }
    });
  }

  void _abortDownload() {
    downloaderProvider.stopLoading();
    setStep('TikTok: video url not found in the page after 10 s');
    downloaderProvider.setStatusFailed();
    headlessWebView?.dispose();
  }

  Future<void> _createHeadlessWebView(String url) async {
    headlessWebView = HeadlessInAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(url)),
      initialSettings: InAppWebViewSettings(
        isInspectable: kDebugMode,
        preferredContentMode: UserPreferredContentMode.DESKTOP,
      ),
      onLoadResource: (controller, resource) async {
        if (resource.url != null && resource.url!.rawValue.contains("webapp-prime.tiktok")) {
          final downloadUrl = resource.url!.rawValue;
          LogService.d(logTag, 'Video url found: $downloadUrl');
          setStep('TikTok: video url found');

          headlessWebView?.dispose();
          _fetchVideo(downloadUrl);
        } 
      },
    );
  }

  void _fetchVideo(String downloadUrl) async {
    final url = Uri.parse(downloadUrl);
    HttpClient client = HttpClient();
    downloaderProvider.setStatusGetVideo();

    try {
      final request = await client.getUrl(url);

      final cookies = (await cookieManager.getCookies(url: WebUri(tiktokCookieDomain)))
        .map((co) => '${co.name}=${co.value}')
        .join('; ');
      // Cookie values are secrets: never log them.
      LogService.d(logTag, 'Sending ${cookies.isEmpty ? 0 : cookies.split('; ').length} cookies');

      request.headers.set(HttpHeaders.cookieHeader, cookies);
      request.headers.set(HttpHeaders.userAgentHeader, "Mozilla/5.0 (Windows NT 10.0; Win64; x64)...");
      request.headers.set(HttpHeaders.refererHeader, "https://www.tiktok.com/");

      setStep('TikTok: requesting the video');
      final response = await request.close();

      if (response.statusCode == HttpStatus.ok) {
        setStep('TikTok: video request accepted (HTTP 200)');
        final totalBytes = response.contentLength;
        LogService.d(logTag, 'HTTP 200, content length: $totalBytes');

        Stream<List<int>> stream = response.asBroadcastStream();

        downloaderProvider.setStatusDownloading();
        final saved = await downloadFile(downloaderProvider.lastVideo!, stream, totalBytes);
        downloaderProvider.stopLoading();
        if (!saved) {
          downloaderProvider.setStatusCancelled();
          return;
        }
        downloaderProvider.setStatusComplete();
        LogService.i(logTag, 'Download complete: video ${downloaderProvider.lastVideo!.id}');
      } else {
        throw Exception('request fail with code ${response.statusCode}');
      }
    } catch (e, stack) {
      // Nobody awaits this method: log the error here instead of rethrowing it.
      LogService.e(logTag, 'Download failed ($downloadUrl)', error: e, stack: stack);
      downloaderProvider.stopLoading();
      downloaderProvider.setStatusFailed();
    } finally {
      client.close();
    }
  }
}
