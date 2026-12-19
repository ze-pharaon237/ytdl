import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/services/file_service.dart';
import 'package:yt_downloader/services/local_storage_service.dart';
import 'package:yt_downloader/services/log_service.dart';

class SettingsService {
  static const _tag = 'Settings';

  // ignore: non_constant_identifier_names
  static final settingsKey_downloadDirPath = 'settings_downloadDirPath';
  // ignore: non_constant_identifier_names
  static final settingsKey_minLogLevel = 'settings_minLogLevel';

  static Future<String?> getDownloadDirectoryPath() async {
    return await LocalStorageService.getInstance()
        .loadString(settingsKey_downloadDirPath);
  }

  static Future<String?> askdownloadDirectoryPath({String? title}) async {
    var path = await FileService.selectDirectoryPath(title: title);
    if (path != null && path.isNotEmpty) {
      await setDownloadDirectoryPath(path);
    }
    return path;
  }

  static Future<String?> getOrAskdownloadDirectoryPath({String? title}) async {
    var path = await getDownloadDirectoryPath();
    if (path == null || path.isEmpty) {
      LogService.i(_tag, 'No download directory set, asking the user');
      return askdownloadDirectoryPath(title: title);
    }
    // Folder chosen before the access was needed, or access lost after a reinstall.
    await FileService.requestStorageAccess();
    return path;
  }

  static Future<void> setDownloadDirectoryPath(String path) async {
    await LocalStorageService.getInstance()
        .saveString(settingsKey_downloadDirPath, path);
    LogService.i(_tag, 'Download directory set to "$path"');
  }

  static Future<LogLevel> getMinLogLevel() async {
    final name = await LocalStorageService.getInstance().loadString(settingsKey_minLogLevel);
    return LogLevel.fromName(name);
  }

  static Future<void> setMinLogLevel(LogLevel level) async {
    await LocalStorageService.getInstance().saveString(settingsKey_minLogLevel, level.name);
    LogService.minLevel = level;
    LogService.i(_tag, 'Minimum log level set to ${level.label}');
  }
}
