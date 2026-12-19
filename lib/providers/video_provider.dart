import 'dart:io';

import 'package:flutter/material.dart';
import 'package:yt_downloader/exceptions/directory_pick_exception.dart';
import 'package:yt_downloader/services/file_service.dart';
import 'package:yt_downloader/services/local_videos_service.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/settings_service.dart';

class VideoProvider with ChangeNotifier {
  List<FileSystemEntity> _videos = [];

  List<FileSystemEntity> get videos => _videos;

  VideoProvider() {
    _init();
  }

  /// Asks for the storage access at startup when a folder is already set:
  /// without it the thumbnails cannot be made nor the videos deleted.
  /// A refusal is only logged, the list is loaded anyway.
  Future<void> _init() async {
    final dirPath = await SettingsService.getDownloadDirectoryPath();
    if (dirPath != null && dirPath.isNotEmpty) {
      try {
        await FileService.requestStorageAccess();
      } on DirectoryPickException catch (e) {
        LogService.w('Videos', 'No storage access, some files of the folder may be unreachable: $e');
      }
    }
    await reloadVideos();
  }

  Future<void> reloadVideos() async {
    // Separate try blocks: a cleaning error must not prevent loading the list.
    try {
      await LocalVideoService.cleanThumbnails();
    } catch (e, stack) {
      LogService.w('Videos', 'Cannot clean the thumbnails', error: e, stack: stack);
    }
    try {
      _videos = await LocalVideoService.loadFromFolder();
      LogService.d('Videos', 'Video list reloaded: ${_videos.length} videos');
    } catch (e, stack) {
      LogService.e('Videos', 'Cannot load the video list', error: e, stack: stack);
    }
    notifyListeners();
  }
}
