import 'package:flutter/material.dart';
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

  static const _keyThemeMode = 'settings_themeMode';
  static const _keyColorsFromHeader = 'settings_colorsFromHeader';
  static const _keyHeaderImage = 'settings_headerImage';
  static const _keyDefaultQuality = 'settings_defaultQuality';

  /// Highest resolution chosen by default (the best one up to it is picked).
  static const defaultQualityChoices = [1080, 720, 480, 360];

  static Future<String?> _load(String key) => LocalStorageService.getInstance().loadString(key);

  static Future<void> _save(String key, String value) async {
    await LocalStorageService.getInstance().saveString(key, value);
    LogService.i(_tag, '$key set to "$value"');
  }

  static Future<ThemeMode> getThemeMode() async =>
      ThemeMode.values.asNameMap()[await _load(_keyThemeMode)] ?? ThemeMode.dark;

  static Future<void> setThemeMode(ThemeMode mode) => _save(_keyThemeMode, mode.name);

  static Future<bool> getColorsFromHeader() async => await _load(_keyColorsFromHeader) == 'true';

  static Future<void> setColorsFromHeader(bool value) => _save(_keyColorsFromHeader, '$value');

  /// Header image picked by the user (copy in the private folder); null for the default one.
  static Future<String?> getHeaderImagePath() async {
    final path = await _load(_keyHeaderImage);
    return path == null || path.isEmpty ? null : path;
  }

  static Future<void> setHeaderImagePath(String? path) => _save(_keyHeaderImage, path ?? '');

  static Future<int> getDefaultQuality() async => int.tryParse(await _load(_keyDefaultQuality) ?? '') ?? 1080;

  static Future<void> setDefaultQuality(int height) => _save(_keyDefaultQuality, '$height');
}
