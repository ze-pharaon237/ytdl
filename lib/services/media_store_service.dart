import 'dart:io';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:yt_downloader/models/published_video.dart';
import 'package:yt_downloader/services/log_service.dart';

/// Saves and deletes the videos through MediaStore (Kotlin bridge
/// android/.../media/MediaBridge.kt), in Movies/YT Downloader: the gallery
/// sees them and no "all files" access is needed.
class MediaStoreService {
  static const _tag = 'MediaStore';
  static const _channel = MethodChannel('ytdl/media');

  /// Where the videos go, as the user sees it.
  static const folder = 'Movies/YT Downloader';

  static int? _sdkInt;

  /// Android 9 and below have no MediaStore folders: the storage permission is asked.
  static Future<void> _ensureAccess() async {
    _sdkInt ??= await _channel.invokeMethod<int>('sdkInt');
    if ((_sdkInt ?? 99) >= 29) return;
    final status = await Permission.storage.request();
    if (!status.isGranted) throw Exception('Storage permission refused ($status)');
  }

  /// Copies [file] into the folder as [name] (the copy in the cache is left to the caller).
  static Future<PublishedVideo> publish(File file, String name) async {
    await _ensureAccess();
    final map = await _channel.invokeMapMethod<Object?, Object?>('publish', {'path': file.path, 'name': name});
    final video = PublishedVideo.fromMap(map ?? const {});
    LogService.i(_tag, 'Saved "${video.path}" (${video.size} bytes, ${video.uri})');
    return video;
  }

  /// Deletes the videos of [uris]. Android may ask the user first (videos the
  /// app did not create). False when it was refused.
  static Future<bool> delete(List<String> uris) async {
    if (uris.isEmpty) return true;
    final done = await _channel.invokeMethod<bool>('delete', {'uris': uris}) ?? false;
    LogService.i(_tag, done ? 'Deleted ${uris.length} videos' : 'Deletion of ${uris.length} videos refused');
    return done;
  }
}
