import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:yt_downloader/exceptions/download_cancelled_exception.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/providers/downloader_provider.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/media_store_service.dart';
import 'package:yt_downloader/utils/tools.dart';

abstract class Downloader {
  final DownloaderProvider downloaderProvider;

  Downloader(this.downloaderProvider);

  /// Source name used in the logs.
  String get logTag;

  Future<CommonVideo> getMetadata(String link);

  /// Resolution actually downloaded ("1080p"), empty when the site gives no choice.
  String quality = '';

  /// Shows [step] on screen under the status, and logs it.
  /// The last step stays visible when the download fails or gets stuck.
  void setStep(String step) {
    downloaderProvider.setStatusDetail(step);
    LogService.d(logTag, 'Step: $step');
  }

  Future<void> download();

  bool _cancelled = false;

  /// True once [cancel] was called.
  bool get isCancelled => _cancelled;

  /// Stops the running download: [download] then ends with the status
  /// cancelled, and the partial file is deleted.
  Future<void> cancel() async {
    if (_cancelled) return;
    _cancelled = true;
    LogService.i(logTag, 'Cancel requested');
    setStep('Cancelling');
    await onCancel();
  }

  /// Stops what is running right now (yt-dlp process, WebView, HTTP request).
  Future<void> onCancel();

  /// Throws [DownloadCancelledException] once [cancel] was called: checked
  /// between two steps, so that nothing new starts after a cancel.
  void throwIfCancelled() {
    if (_cancelled) throw const DownloadCancelledException();
  }

  /// True if [error] comes from a cancel, whatever stopped the download.
  bool endedByCancel(Object error) => _cancelled || error is DownloadCancelledException;

  /// Longest file name kept from the title (Android allows 255 bytes).
  static const int _maxFileNameLength = 120;

  /// File name of [video], without extension: the cleaned title, else its id.
  static String fileNameOf(CommonVideo video) {
    var name = sanitizeFileName(video.title);
    if (name.length > _maxFileNameLength) name = name.substring(0, _maxFileNameLength).trim();
    return name.isEmpty ? sanitizeFileName(video.id) : name;
  }

  /// A new empty folder in the app cache for one download: the pieces stay
  /// there, only the finished video reaches Movies/YT Downloader.
  static Future<Directory> createWorkDir(String id) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/downloads/$id');
    await dir.create(recursive: true);
    return dir;
  }

  static Future<void> deleteWorkDir(Directory? dir, String logTag) async {
    if (dir == null) return;
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e, stack) {
      LogService.w(logTag, 'Cannot delete the temporary folder "${dir.path}"', error: e, stack: stack);
    }
  }

  /// Saves the finished [file] (in the cache) to Movies/YT Downloader as `<name>.mp4`.
  Future<void> publish(File file, String name) async {
    throwIfCancelled();
    setStep('Saving to ${MediaStoreService.folder}');
    final saved = await MediaStoreService.publish(file, '$name.mp4');
    downloaderProvider.setLastDownload(saved.path, uri: saved.uri, size: saved.size);
  }

  /// Writes [stream] to the cache, then saves it to Movies/YT Downloader.
  /// If the download fails or is incomplete, nothing is saved and the error is rethrown.
  Future<void> downloadFile(CommonVideo video, Stream<List<int>> stream, int totalBytes) async {
    final workDir = await createWorkDir('${DateTime.now().microsecondsSinceEpoch}');
    final name = fileNameOf(video);
    final file = File('${workDir.path}/$name.mp4');
    IOSink? fileStream;
    try {
      fileStream = file.openWrite();
      LogService.i(logTag, 'Writing "${file.path}" ($totalBytes bytes expected)');
      setStep('Waiting for the first bytes');

      int downloadedBytes = 0;
      await for (var data in stream) {
        throwIfCancelled();
        fileStream.add(data);
        downloadedBytes += data.length;
        downloaderProvider.updateDownloadCounter(downloadedBytes, totalBytes);
      }

      await fileStream.flush();
      await fileStream.close();
      fileStream = null;

      if (totalBytes > 0 && downloadedBytes != totalBytes) {
        throw Exception('Incomplete download: $downloadedBytes of $totalBytes bytes received');
      }
      LogService.i(logTag, 'File downloaded ($downloadedBytes bytes)');
      await publish(file, name);
    } finally {
      try {
        await fileStream?.close();
      } catch (_) {
        // The write error itself is reported by the caller.
      }
      await deleteWorkDir(workDir, logTag);
    }
  }
}
