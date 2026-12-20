import 'dart:io';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:yt_downloader/models/media_video.dart';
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

  /// Reading the videos the app did not create (moved into the folder by
  /// hand) needs the "Videos" permission. [ask]: shows Android's request if
  /// not granted yet; else only checks. False when not granted.
  static Future<bool> readAccess({required bool ask}) async {
    _sdkInt ??= await _channel.invokeMethod<int>('sdkInt');
    final permission = (_sdkInt ?? 0) >= 33 ? Permission.videos : Permission.storage;
    var status = await permission.status;
    if (!status.isGranted && !status.isLimited && ask) {
      status = await permission.request();
      LogService.i(_tag, 'Videos access: $status');
    }
    return status.isGranted || status.isLimited;
  }

  /// True when Android will not show the request any more (refused for good):
  /// it must be allowed in the app's settings.
  static Future<bool> readAccessBlocked() async {
    final permission = (_sdkInt ?? 0) >= 33 ? Permission.videos : Permission.storage;
    return (await permission.status).isPermanentlyDenied;
  }

  /// Opens the app's page of Android's settings (to allow a refused permission).
  static Future<void> openSettings() => openAppSettings();

  /// The videos of the folder: all of them with the "Videos" permission,
  /// else only those the app saved.
  static Future<List<MediaVideo>> list() async {
    final list = await _channel.invokeListMethod<Object?>('list') ?? const [];
    return [for (final item in list) MediaVideo.fromMap(item as Map<Object?, Object?>)];
  }

  /// Writes a JPEG thumbnail of [video] to [output]. False when Android cannot make one.
  static Future<bool> thumbnail(MediaVideo video, String output) async {
    try {
      return await _channel.invokeMethod<bool>('thumbnail', {'uri': video.uri, 'path': video.path, 'output': output}) ??
          false;
    } catch (e) {
      LogService.w(_tag, 'No thumbnail for "${video.name}": $e');
      return false;
    }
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
