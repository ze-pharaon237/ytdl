import 'dart:async';
import 'dart:io';
import 'package:yt_downloader/exceptions/directory_pick_exception.dart';
import 'package:yt_downloader/exceptions/download_cancelled_exception.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/providers/downloader_provider.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/settings_service.dart';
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

  Future<String?> getDownloadsPath() async {
    downloaderProvider.setStatusCheckDestinationDir();
    return SettingsService.getOrAskdownloadDirectoryPath(
      title: 'Select destination directory',
    );
  }

  /// The destination folder, asked if none is set yet.
  ///
  /// Null when there is none (picker closed, permission refused, picker error):
  /// the caller must then mark the download as cancelled. The step on screen says why.
  Future<String?> chooseDestination() async {
    setStep('Choosing the destination folder');
    final String? downloadsPath;
    try {
      downloadsPath = await getDownloadsPath();
    } on DirectoryPickException catch (e) {
      setStep('No destination folder: ${e.message}');
      LogService.w(logTag, 'Download cancelled, no destination folder: $e');
      return null;
    }
    if (downloadsPath == null || downloadsPath.isEmpty) {
      setStep('No destination folder chosen');
      LogService.i(logTag, 'Download cancelled: no destination folder chosen');
      return null;
    }
    return downloadsPath;
  }

  /// Writes [stream] to `<destination folder>/<title>.mp4`.
  ///
  /// Returns false, without writing anything, when there is no destination
  /// folder (see [chooseDestination]).
  /// If the download fails or is incomplete, the partial file is deleted and
  /// the error is rethrown.
  Future<bool> downloadFile(CommonVideo video, Stream<List<int>> stream, int totalBytes) async {
    final downloadsPath = await chooseDestination();
    if (downloadsPath == null) return false;

    final file = File('$downloadsPath/${sanitizeFileName(video.title)}.mp4');
    IOSink? fileStream;
    try {
      fileStream = file.openWrite();
      downloaderProvider.setLastDownloadPath(file.path);
      LogService.i(logTag, 'Writing "${file.path}" ($totalBytes bytes expected)');
      setStep('Waiting for the first bytes');

      int downloadedBytes = 0;
      await for (var data in stream) {
        throwIfCancelled();
        fileStream.add(data);
        downloadedBytes += data.length;
        downloaderProvider.updateDownloadCounter(downloadedBytes, totalBytes);
      }

      setStep('Saving the file');
      await fileStream.flush();
      await fileStream.close();
      fileStream = null;

      if (totalBytes > 0 && downloadedBytes != totalBytes) {
        throw Exception('Incomplete download: $downloadedBytes of $totalBytes bytes received');
      }
      LogService.i(logTag, 'File saved ($downloadedBytes bytes): "${file.path}"');
      return true;
    } catch (_) {
      await _deletePartialFile(file, fileStream);
      rethrow;
    }
  }

  /// Removes what was written of a failed download, so that no broken video stays in the folder.
  Future<void> _deletePartialFile(File file, IOSink? fileStream) async {
    try {
      await fileStream?.close();
    } catch (_) {
      // The write error itself is reported by the caller.
    }
    try {
      if (await file.exists()) {
        await file.delete();
        LogService.i(logTag, 'Partial file deleted: "${file.path}"');
      }
    } catch (e, stack) {
      LogService.w(logTag, 'Cannot delete the partial file "${file.path}"', error: e, stack: stack);
    }
  }
}
