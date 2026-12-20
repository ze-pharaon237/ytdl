import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/settings_service.dart';
import 'package:yt_downloader/theme/app_colors.dart';

/// Theme mode, header image, and the accent color taken from it.
class ThemeProvider with ChangeNotifier {
  static const _tag = 'Theme';
  static const defaultHeader = 'assets/images/header.png';

  ThemeMode _mode = ThemeMode.dark;
  bool _colorsFromHeader = false;
  bool _tintFromHeader = false;
  String? _headerPath;
  Color? _headerAccentDark;
  Color? _headerAccentLight;

  ThemeProvider() {
    _init();
  }

  ThemeMode get mode => _mode;
  bool get colorsFromHeader => _colorsFromHeader;
  /// Dark theme: backgrounds and cards in the hue of the header image.
  bool get tintFromHeader => _tintFromHeader;
  bool get hasCustomHeader => _headerPath != null;

  ImageProvider get headerImage =>
      _headerPath == null ? const AssetImage(defaultHeader) : FileImage(File(_headerPath!)) as ImageProvider;

  AppColors colors(Brightness brightness) {
    final base = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
    final accent = brightness == Brightness.dark ? _headerAccentDark : _headerAccentLight;
    var colors = _colorsFromHeader && accent != null ? base.withAccent(accent) : base;
    if (_tintFromHeader && brightness == Brightness.dark && _headerAccentDark != null) {
      colors = colors.tintedWith(_headerAccentDark!);
    }
    return colors;
  }

  Future<void> _init() async {
    _mode = await SettingsService.getThemeMode();
    _colorsFromHeader = await SettingsService.getColorsFromHeader();
    _tintFromHeader = await SettingsService.getTintFromHeader();
    _headerPath = await SettingsService.getHeaderImagePath();
    if (_headerPath != null && !await File(_headerPath!).exists()) {
      LogService.w(_tag, 'Header image gone, back to the default one: "$_headerPath"');
      _headerPath = null;
    }
    notifyListeners();
    if (_usesHeaderColors) {
      await _readHeaderColors();
      notifyListeners();
    }
  }

  bool get _usesHeaderColors => _colorsFromHeader || _tintFromHeader;

  Future<void> setMode(ThemeMode mode) async {
    _mode = mode;
    notifyListeners();
    await SettingsService.setThemeMode(mode);
  }

  Future<void> setColorsFromHeader(bool value) async {
    _colorsFromHeader = value;
    if (value && _headerAccentDark == null) await _readHeaderColors();
    notifyListeners();
    await SettingsService.setColorsFromHeader(value);
  }

  Future<void> setTintFromHeader(bool value) async {
    _tintFromHeader = value;
    if (value && _headerAccentDark == null) await _readHeaderColors();
    notifyListeners();
    await SettingsService.setTintFromHeader(value);
  }

  /// Uses the image [bytes] (PNG, already cropped) as the header. Null: back to the default one.
  Future<void> setHeader(List<int>? bytes) async {
    final old = _headerPath;
    String? path;
    if (bytes != null) {
      final dir = await getApplicationSupportDirectory();
      // A new name each time: Flutter caches images by path.
      path = p.join(dir.path, 'header_${DateTime.now().millisecondsSinceEpoch}.png');
      await File(path).writeAsBytes(bytes, flush: true);
    }
    _headerPath = path;
    _headerAccentDark = _headerAccentLight = null;
    await SettingsService.setHeaderImagePath(path);
    if (_usesHeaderColors) await _readHeaderColors();
    notifyListeners();
    if (old != null) {
      try {
        await File(old).delete();
      } catch (e) {
        LogService.w(_tag, 'Cannot delete the old header image "$old"', error: e);
      }
    }
  }

  Future<void> _readHeaderColors() async {
    try {
      final dark = await ColorScheme.fromImageProvider(provider: headerImage, brightness: Brightness.dark);
      final light = await ColorScheme.fromImageProvider(provider: headerImage, brightness: Brightness.light);
      _headerAccentDark = dark.primary;
      _headerAccentLight = light.primary;
    } catch (e, stack) {
      LogService.w(_tag, 'Cannot read the colors of the header image', error: e, stack: stack);
    }
  }
}
