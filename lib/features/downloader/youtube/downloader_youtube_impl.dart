import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/features/downloader/downloader.dart';
import 'package:yt_downloader/features/downloader/youtube/youtube_clients.dart';
import 'package:yt_downloader/features/downloader/youtube/youtube_js_solver.dart';
import 'package:yt_downloader/services/log_service.dart';

class YoutubeDownloader extends Downloader {
  /// Used for the metadata only: the download uses its own instance, with a JS solver.
  final YoutubeExplode _yt = YoutubeExplode();

  YoutubeDownloader(super.downloaderProvider);

  @override
  String get logTag => 'YouTube';

  @override
  Future<CommonVideo<Video>> getMetadata(String link) async {
    try {
      downloaderProvider.setStatusSearching();
      setStep('YouTube: fetching the video info');
      LogService.d(logTag, 'Fetching metadata of "$link"');
      final parsedId = VideoId.parseVideoId(link);
      LogService.d(logTag, parsedId == null ? 'No video id found in "$link"' : 'Parsed video id: $parsedId');
      final video = await _yt.videos.get(link);
      LogService.i(logTag, 'Found "${video.title}" (id ${video.id}, ${video.duration})');
      LogService.d(
          logTag,
          'Metadata: author "${video.author}", channel ${video.channelId}, uploaded ${video.uploadDate}, '
          'duration ${video.duration}, live ${video.isLive}, url ${video.url}, '
          'thumbnail ${video.thumbnails.standardResUrl}');
      downloaderProvider.setStatusSearchingComplete();
      return CommonVideo<Video>(
          id: video.id.value,
          title: video.title,
          author: video.author,
          description: video.description,
          thumbnail: video.thumbnails.standardResUrl,
          downloadUrl: video.url,
          updateDate: video.uploadDate ?? DateTime.now(),
          duration: video.duration?.inSeconds ?? 0,
          sourceUrl: link,
          source: video);
    } catch (e, stack) {
      LogService.e(logTag, 'Metadata fetch failed for "$link"', error: e, stack: stack);
      downloaderProvider.setStatusFailed();
      rethrow;
    }
  }

  @override
  Future<void> download() async {
    final metadata = downloaderProvider.lastVideo!;
    final yt = YoutubeExplode(jsSolver: YoutubeJsSolver(onStep: setStep));
    try {
      downloaderProvider.init();
      downloaderProvider.setLastVideo(metadata);
      downloaderProvider.startLoading();

      downloaderProvider.setStatusGetVideo();
      LogService.i(logTag, 'Downloading "${metadata.title}" (id ${metadata.id})');
      final streamInfo = await _findMuxedStream(yt, metadata.id);
      final description = 'itag ${streamInfo.tag}, ${streamInfo.qualityLabel}, ${streamInfo.size}';
      setStep('YouTube: stream found ($description)');
      LogService.i(logTag, 'Selected stream: $streamInfo, $description, ${streamInfo.bitrate}');
      LogService.d(logTag, 'Selected stream url: ${streamInfo.url}');
      int totalBytes = streamInfo.size.totalBytes.toInt();
      LogService.d(logTag, 'Opening stream itag ${streamInfo.tag}');
      var stream = yt.videos.streamsClient.get(streamInfo);

      downloaderProvider.setStatusDownloading();
      final saved = await downloadFile(metadata, stream, totalBytes);
      downloaderProvider.stopLoading();
      if (!saved) {
        downloaderProvider.setStatusCancelled();
        return;
      }
      downloaderProvider.setStatusComplete();
      LogService.i(logTag, 'Download complete: "${metadata.title}"');
    } catch (e, stack) {
      LogService.e(logTag, 'Download failed for "${metadata.title}" (id ${metadata.id})', error: e, stack: stack);
      downloaderProvider.stopLoading();
      downloaderProvider.setStatusFailed();
      rethrow;
    } finally {
      // Also disposes the JS solver and its WebView.
      yt.close();
    }
  }

  /// Asks each client of [YoutubeClients.forDownload] in turn for the streams,
  /// and returns the best muxed one (video + audio in one file) of the first
  /// client that has one.
  Future<MuxedStreamInfo> _findMuxedStream(YoutubeExplode yt, String videoId) async {
    Object? lastError;
    for (final (name, client) in YoutubeClients.forDownload) {
      setStep('YouTube: getting the streams (client $name)');
      try {
        final manifest = await yt.videos.streamsClient.getManifest(videoId, ytClients: [client]);
        LogService.i(
            logTag,
            'Manifest ($name): ${manifest.muxed.length} muxed, ${manifest.videoOnly.length} video-only, '
            '${manifest.audioOnly.length} audio-only, ${manifest.hls.length} HLS streams');
        _logStreams('muxed', manifest.muxed);
        _logStreams('video-only', manifest.videoOnly);
        _logStreams('audio-only', manifest.audioOnly);
        if (manifest.muxed.isNotEmpty) return manifest.muxed.withHighestBitrate();
        LogService.w(logTag, 'No muxed stream (video + audio) from client $name');
      } catch (e, stack) {
        lastError = e;
        LogService.w(logTag, 'Client $name failed to get the streams', error: e, stack: stack);
      }
    }
    throw lastError ?? Exception('No muxed stream (video + audio) available for $videoId');
  }

  /// One debug line per stream of the manifest, to see what YoutubeExplode returned.
  void _logStreams(String kind, Iterable<StreamInfo> streams) {
    for (final s in streams) {
      LogService.d(
          logTag,
          'Stream $kind: itag ${s.tag}, ${s.container.name}, ${s.qualityLabel}, '
          'codec ${s.codec.mimeType}, ${s.bitrate}, ${s.size}');
    }
  }
}
