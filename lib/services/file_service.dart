import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:open_file/open_file.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:yt_downloader/exceptions/directory_pick_exception.dart';
import 'package:yt_downloader/services/log_service.dart';

class FileService {
  static const _tag = 'Files';

  /// Full access to the shared storage, so that any file of the chosen folder can
  /// be read, written and deleted, whoever created it. Without it, Android only lets
  /// the app touch the files it created itself, and forgets them when the app is
  /// reinstalled. Android 11+: "All files access", granted in a system screen that
  /// opens the first time. Android 10 and below: the storage permission.
  /// Throws [DirectoryPickException] if the access is refused or cannot be asked.
  static Future<void> requestStorageAccess() async {
    PermissionStatus status;
    try {
      status = await Permission.manageExternalStorage.status;
      if (status.isGranted) return;
      LogService.i(_tag, 'Asking for all files access');
      status = await Permission.manageExternalStorage.request();
      // Below Android 11 this access does not exist and is always denied.
      if (!status.isGranted) status = await Permission.storage.request();
    } catch (e, stack) {
      LogService.w(_tag, 'Cannot request the storage access', error: e, stack: stack);
      throw DirectoryPickException('Storage access request failed', e);
    }
    if (!status.isGranted) {
      LogService.w(_tag, 'Storage access not granted ($status)');
      throw DirectoryPickException('All files access refused ($status)');
    }
    LogService.i(_tag, 'Storage access granted');
  }

  /// Asks the user for a folder, after the storage access ([requestStorageAccess]).
  /// Returns null if the picker is closed without a choice.
  /// Throws [DirectoryPickException] if the access is refused or the picker fails.
  static Future<String?> selectDirectoryPath({String? title}) async {
    await requestStorageAccess();
    final String? path;
    try {
      path = await FilePicker.platform.getDirectoryPath(dialogTitle: title ?? 'Select directory');
    } catch (e, stack) {
      LogService.w(_tag, 'Directory picker failed', error: e, stack: stack);
      throw DirectoryPickException('Folder picker failed', e);
    }
    if (path == null || path.isEmpty) LogService.d(_tag, 'Directory picker closed without a choice');
    return path;
  }

  static Future<OpenResult> launchVideo(String path) async {
    final result = await OpenFile.open(path);
    if (result.type != ResultType.done) {
      LogService.w(_tag, 'Cannot open "$path": ${result.type.name} ${result.message}');
    }
    return result;
  }

  static void deleteVideo(String path) {
    final file = File(path);
    if (file.existsSync()) {
      file.deleteSync();
      LogService.i(_tag, 'Deleted "$path"');
    } else {
      throw Exception('File $path does not exist !');
    }
  }

  /// Files of [dirPath] whose name ends with [extension].
  /// Empty if the folder does not exist or cannot be read (the error is logged).
  static Future<List<File>> loadDirectoryContent(String dirPath, String extension) async {
    final dir = Directory(dirPath);
    try {
      if (!await dir.exists()) {
        LogService.w(_tag, 'Folder "$dirPath" does not exist');
        return [];
      }
      return await dir
          .list(followLinks: false)
          .where((entity) => entity is File && entity.path.endsWith(extension))
          .cast<File>()
          .toList();
    } catch (e, stack) {
      LogService.w(_tag, 'Cannot read folder "$dirPath"', error: e, stack: stack);
      return [];
    }
  }

  static Future<FileSystemEntity?> loadFile(String path) async {
    final FileSystemEntity entity = File(path);
    if (!entity.existsSync()) {
      return null;
    }
    return entity;
  }
}
