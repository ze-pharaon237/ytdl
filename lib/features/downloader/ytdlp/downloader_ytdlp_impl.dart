import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:yt_downloader/features/downloader/downloader.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/ytdlp_info.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/ytdlp_service.dart';
import 'package:yt_downloader/utils/tools.dart';

/// Downloads with yt-dlp (YouTube, TikTok…). [site] only names the source in
/// the logs and on screen.
class YtDlpDownloader extends Downloader {
  final String site;

  YtDlpDownloader(super.downloaderProvider, {required this.site});

  /// Best quality up to 1080p, H.264 + AAC preferred (read by every player and
  /// by the thumbnail maker), video and sound merged by ffmpeg into an MP4.
  /// [height]: the chosen resolution, the best one up to it is taken.
  static List<String> _formatOptions(int height) => [
        '--format', 'bv*+ba/b',
        '--format-sort', 'res:$height,vcodec:h264,acodec:m4a',
        '--merge-output-format', 'mp4',
        '--remux-video', 'mp4',
        // Cover image inside the MP4, shown by the gallery and the players.
        '--embed-thumbnail',
        '--convert-thumbnails', 'jpg',
      ];

  /// Longest file name kept from the title (Android allows 255 bytes).
  static const int _maxFileNameLength = 120;

  /// Up to this age, the info of the search is given back to yt-dlp
  /// (`--load-info-json`) instead of the link: the download starts at once,
  /// without solving YouTube's JS challenges again (~10 s with QuickJS).
  /// Older, its stream URLs may have expired (~6 h): the link is used.
  static const Duration _maxInfoAge = Duration(hours: 5);

  /// Id of the running yt-dlp process, for [onCancel].
  String? _processId;

  @override
  String get logTag => site;

  @override
  Future<void> onCancel() async {
    final id = _processId;
    if (id == null) return; // not started yet: download() checks isCancelled before starting it
    try {
      await YtDlpService.cancel(id);
    } catch (e, stack) {
      LogService.w(logTag, 'Cannot stop yt-dlp ($id)', error: e, stack: stack);
    }
  }

  @override
  Future<CommonVideo<YtDlpInfo>> getMetadata(String link) async {
    try {
      downloaderProvider.setStatusSearching();
      setStep('Fetching video info…');
      final info = await YtDlpService.getInfo(link, onLine: (line) {
        final step = _searchStep(line);
        if (step != null && step != downloaderProvider.statusDetail) setStep(step);
      });
      LogService.i(logTag, 'Found "${info.title}" (id ${info.id}, ${info.duration} s, extractor ${info.extractor})');
      downloaderProvider.setStatusSearchingComplete();
      return CommonVideo<YtDlpInfo>(
        id: info.id,
        site: VideoSite.youtube,
        title: info.title.isEmpty ? info.id : info.title,
        author: info.uploader,
        description: info.description,
        thumbnail: info.thumbnail,
        downloadUrl: info.webpageUrl.isEmpty ? link : info.webpageUrl,
        durationSeconds: info.duration,
        publishedAt: info.uploadDate ?? DateTime.now(),
        sourceUrl: link,
        source: info,
      );
    } catch (e, stack) {
      LogService.e(logTag, 'Metadata fetch failed for "$link"', error: e, stack: stack);
      downloaderProvider.setStatusFailed();
      rethrow;
    }
  }

  /// What a line printed by yt-dlp during the search means for the user; null: nothing new.
  static String? _searchStep(String line) {
    final l = line.toLowerCase();
    if (l.contains('jsc') || l.contains('challenge') || l.contains('player')) return 'Solving YouTube challenge…';
    if (l.contains('m3u8') || l.contains('format')) return 'Reading formats…';
    if (l.contains('webpage') || l.contains('api json')) return 'Fetching video info…';
    return null;
  }

  @override
  Future<void> download() async {
    final video = downloaderProvider.lastVideo!;
    final processId = 'dl-${DateTime.now().millisecondsSinceEpoch}';
    Directory? tempDir;
    File? output;
    final errorLines = <String>[];
    var parts = 1;
    var part = 0;

    try {
      downloaderProvider.init();
      downloaderProvider.setLastVideo(video);
      downloaderProvider.startLoading();

      final destination = await chooseDestination();
      if (destination == null) {
        downloaderProvider.stopLoading();
        downloaderProvider.setStatusCancelled();
        return;
      }
      throwIfCancelled();

      // Pieces (.part, .f137.mp4…) stay in the app cache: only the final file
      // reaches the destination folder, and a failure leaves nothing there.
      tempDir = Directory('${(await getTemporaryDirectory()).path}/ytdlp/$processId');
      await tempDir.create(recursive: true);

      final height = downloaderProvider.selectedHeight ?? YtDlpInfo.maxHeight;
      final fileName = _fileName(video);
      final file = output = File('$destination/$fileName.mp4');
      downloaderProvider.setStatusGetVideo();
      setStep('$site: starting yt-dlp');
      LogService.i(logTag, 'Downloading "${video.title}" (id ${video.id}) to "${file.path}"');
      final source = await _source(video, tempDir);

      throwIfCancelled();
      _processId = processId;
      final result = await YtDlpService.execute(
        [
          ..._formatOptions(height),
          '--newline',
          '--no-playlist',
          '--no-mtime',
          '--force-overwrites',
          '--paths', 'home:$destination',
          '--paths', 'temp:${tempDir.path}',
          '--output', '${fileName.replaceAll('%', '%%')}.%(ext)s',
          ...source.options,
        ],
        url: source.url,
        processId: processId,
        onEvent: (event) {
          final line = event.line.trim();
          if (line.isEmpty) return;
          if (event.isProgressLine && event.progress >= 0) {
            final left = event.eta >= 0 ? ', ${formatDuration(event.eta)} left' : '';
            final of = parts > 1 ? ' (part ${part.clamp(1, parts)}/$parts)' : '';
            downloaderProvider.updateDownloadProgress(
                event.progress, 'Downloading$of: ${event.progress.toStringAsFixed(1)} %$left');
            return;
          }
          // "[info] <id>: Downloading 1 format(s): 137+140" → 2 parts.
          final formats = RegExp(r'Downloading \d+ format\(s\): (\S+)').firstMatch(line);
          if (formats != null) {
            final ids = formats.group(1)!.split('+');
            parts = ids.length;
            final info = video.source;
            final height = info is YtDlpInfo ? info.formatById(ids.first)?.height : null;
            if (height != null) quality = '${height}p';
          }
          if (line.startsWith('[download] Destination:')) {
            part++;
            downloaderProvider.setPartLabel(_partLabel(part, parts));
          }
          if (line.startsWith('ERROR:')) errorLines.add(line);
          if (line.startsWith('[EmbedThumbnail]') || line.startsWith('[ThumbnailsConvertor]')) {
            downloaderProvider.setPartLabel('adding the thumbnail');
            setStep('Adding the thumbnail');
          } else if (line.startsWith('[Merger]')) {
            downloaderProvider.setPartLabel('merging video and sound');
            setStep('Merging video and sound');
          } else {
            setStep(line);
          }
        },
      );
      LogService.d(logTag, 'yt-dlp ended with code ${result.exitCode} in ${result.elapsedMs} ms');

      if (!await file.exists()) {
        throw Exception('yt-dlp ended without error, but "${file.path}" is missing');
      }
      downloaderProvider.setLastDownloadPath(file.path);
      downloaderProvider.stopLoading();
      downloaderProvider.setStatusComplete();
      LogService.i(logTag, 'Download complete: "${file.path}" (${await file.length()} bytes)');
    } catch (e, stack) {
      downloaderProvider.stopLoading();
      if (YtDlpService.isCancelled(e) || endedByCancel(e)) {
        LogService.i(logTag, 'Download cancelled: "${video.title}"');
        downloaderProvider.setStatusCancelled();
        return;
      }
      if (errorLines.isNotEmpty && errorLines.every((l) => l.toLowerCase().contains('thumbnail')) &&
          output != null &&
          await output.exists()) {
        // Only the cover image failed: the video itself is fine, keep it.
        LogService.w(logTag, 'Thumbnail not embedded, video kept: ${errorLines.join('\n')}');
        downloaderProvider.setLastDownloadPath(output.path);
        downloaderProvider.setStatusComplete();
        return;
      }
      final reason = errorLines.isNotEmpty ? errorLines.join('\n') : e.toString();
      if (errorLines.any((l) => l.contains('HTTP Error 403'))) {
        // What an outdated yt-dlp gets from YouTube (seen with the bundled 2025.11.12).
        setStep('HTTP 403: yt-dlp may be too old, update it in Settings');
      } else if (errorLines.isNotEmpty) {
        setStep(errorLines.last);
      }
      LogService.e(logTag, 'Download failed for "${video.title}" (id ${video.id}): $reason', error: e, stack: stack);
      downloaderProvider.setStatusFailed();
      rethrow;
    } finally {
      _processId = null;
      await _deleteTempDir(tempDir);
    }
  }

  /// "video 1/2 · 1080p", "audio 2/2", or "1080p" for a single file.
  String _partLabel(int part, int parts) {
    if (parts < 2) return quality;
    final kind = part == 1 ? 'video' : (part == 2 && parts == 2 ? 'audio' : 'part');
    final label = '$kind ${part.clamp(1, parts)}/$parts';
    return part == 1 && quality.isNotEmpty ? '$label · $quality' : label;
  }

  /// What yt-dlp starts from: the info of the search, written to [tempDir], or the link.
  Future<({String? url, List<String> options})> _source(CommonVideo video, Directory tempDir) async {
    final info = video.source;
    if (info is YtDlpInfo && info.rawJson.isNotEmpty) {
      final age = DateTime.now().difference(info.fetchedAt);
      if (age < _maxInfoAge) {
        final file = File('${tempDir.path}/info.json');
        await file.writeAsString(info.rawJson);
        LogService.d(logTag, 'Starting from the info of the search (${age.inMinutes} min old)');
        return (url: null, options: ['--load-info-json', file.path]);
      }
      LogService.d(logTag, 'Info of the search too old (${age.inMinutes} min): starting from the link');
    }
    return (url: video.sourceUrl, options: const <String>[]);
  }

  /// File name without extension: the cleaned title, else the video id.
  String _fileName(CommonVideo video) {
    var name = sanitizeFileName(video.title);
    if (name.length > _maxFileNameLength) name = name.substring(0, _maxFileNameLength).trim();
    return name.isEmpty ? sanitizeFileName(video.id) : name;
  }

  Future<void> _deleteTempDir(Directory? dir) async {
    if (dir == null) return;
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e, stack) {
      LogService.w(logTag, 'Cannot delete the temporary folder "${dir.path}"', error: e, stack: stack);
    }
  }
}
