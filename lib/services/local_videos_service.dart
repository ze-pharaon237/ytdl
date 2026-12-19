import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart';
import 'package:get_thumbnail_video/index.dart';
import 'package:get_thumbnail_video/video_thumbnail.dart';
import 'package:path_provider/path_provider.dart';
import 'package:yt_downloader/services/file_service.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/settings_service.dart';
import 'package:yt_downloader/utils/tools.dart';

class LocalVideoService {
  static const _tag = 'Videos';

  /// Videos whose thumbnail could not be made: not retried until the app restarts.
  static final _failedThumbnails = <String>{};

  /// Thumbnails are made one at a time, so that a long list does not freeze the app.
  static Future<void> _thumbnailQueue = Future.value();

  static Future<List<FileSystemEntity>> loadFromFolder() async {
    final dirPath = await SettingsService.getDownloadDirectoryPath();
    if (dirPath == null || dirPath.isEmpty) return [];
    return FileService.loadDirectoryContent(dirPath, '.mp4');
  }

  /// Folder of the thumbnails of the videos of [dirPath]: in the app's private
  /// cache (no permission needed, never shown in the videos folder), one
  /// sub-folder per videos folder. Android may empty it: they are made again.
  static Future<Directory> _thumbnailDir(String dirPath) async {
    final cache = await getApplicationCacheDirectory();
    return Directory('${cache.path}/thumbnails/${sanitizeFileName(dirPath)}');
  }

  /// Thumbnail of a video, made once into the cache (see [_thumbnailDir]).
  /// Null if no folder is set or the thumbnail cannot be made (the error is logged).
  static Future<File?> getVideoThumbnail(FileSystemEntity entity) async {
    if (_failedThumbnails.contains(entity.path)) return null;
    try {
      final downloadPath = await SettingsService.getDownloadDirectoryPath();
      if (downloadPath == null || downloadPath.isEmpty) return null;

      final thumbnailDir = await _thumbnailDir(downloadPath);
      final thumbnail = File('${thumbnailDir.path}/${sanitizeFileName(basename(entity.path))}.png');
      if (await thumbnail.exists()) return thumbnail;
      return await _enqueue(() => _saveVideoThumbnail(entity, thumbnail));
    } catch (e, stack) {
      _failedThumbnails.add(entity.path);
      LogService.w(_tag, 'Cannot make the thumbnail of "${entity.path}"', error: e, stack: stack);
      return null;
    }
  }

  /// Deletes the thumbnails whose video is gone. Errors are logged, never thrown.
  static Future<void> cleanThumbnails() async {
    final dirPath = await SettingsService.getDownloadDirectoryPath();
    if (dirPath == null || dirPath.isEmpty) return;
    final thumbnailDir = await _thumbnailDir(dirPath);
    if (!await thumbnailDir.exists()) return;

    for (final file in await FileService.loadDirectoryContent(thumbnailDir.path, '.png')) {
      try {
        final filename = basename(file.path);
        final videoName = '$dirPath/${filename.substring(0, filename.lastIndexOf('.png'))}';
        if (!await File(videoName).exists()) {
          await file.delete();
        }
      } catch (e, stack) {
        LogService.w(_tag, 'Cannot clean the thumbnail "${file.path}"', error: e, stack: stack);
      }
    }
  }

  static Future<T> _enqueue<T>(Future<T> Function() task) {
    final result = _thumbnailQueue.then((_) => task());
    _thumbnailQueue = result.then((_) {}, onError: (_) {});
    return result;
  }

  static Future<File> _saveVideoThumbnail(FileSystemEntity entity, File thumbnail) async {
    // Another item may have made it while this one was waiting in the queue.
    if (await thumbnail.exists()) return thumbnail;
    await thumbnail.parent.create(recursive: true);
    final Uint8List bytes = await VideoThumbnail.thumbnailData(
        video: entity.path, imageFormat: ImageFormat.PNG, maxWidth: 100, maxHeight: 100, quality: 50);
    if (bytes.isEmpty) throw Exception('Empty thumbnail');
    await thumbnail.writeAsBytes(bytes, flush: true);
    return thumbnail;
  }
}
