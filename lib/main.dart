import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:provider/provider.dart';
import 'package:yt_downloader/providers/downloader_provider.dart';
import 'package:yt_downloader/pages/share_panel.dart';
import 'package:yt_downloader/pages/shell.dart';
import 'package:yt_downloader/providers/library_provider.dart';
import 'package:yt_downloader/providers/log_provider.dart';
import 'package:yt_downloader/providers/navigation_provider.dart';
import 'package:yt_downloader/providers/theme_provider.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/settings_service.dart';
import 'package:yt_downloader/services/ytdlp_service.dart';
import 'package:yt_downloader/theme/app_theme.dart';

void main() async {
  await _start();
  // enable inspection
  if (kDebugMode && defaultTargetPlatform == TargetPlatform.android) {
    await InAppWebViewController.setWebContentsDebuggingEnabled(true);
  }
  runApp(const MyApp());
}

/// Entry point of ShareActivity ("Share → YT Downloader" from another app):
/// only the bottom panel, over the app that shared.
@pragma('vm:entry-point')
void shareMain() async {
  await _start();
  runApp(const ShareApp());
}

/// What both entry points need before the first frame.
Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();

  await LogService.init(minLevel: await SettingsService.getMinLogLevel());
  _catchUncaughtErrors();
  LogService.i('App', 'App started');

  // Unpacks Python and ffmpeg for yt-dlp in the background (a few seconds the
  // first time), so that the first search does not wait for it.
  if (defaultTargetPlatform == TargetPlatform.android) unawaited(YtDlpService.init());

  // Draws behind the status and navigation bars (the header goes up to the top).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
}

/// Records errors nobody caught, so they can be read in the Logs page after a crash.
void _catchUncaughtErrors() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    final where = details.context?.toDescription();
    LogService.e(
      'Flutter',
      where == null ? details.exceptionAsString() : '${details.exceptionAsString()}\n($where)',
      stack: details.stack,
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    LogService.e('Uncaught', error.toString(), stack: stack);
    return true;
  };
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => DownloaderProvider()),
        ChangeNotifierProvider(create: (_) => LibraryProvider()),
        ChangeNotifierProvider(create: (_) => LogProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => NavigationProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) => MaterialApp(
          title: 'YT Downloader',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(theme.colors(Brightness.light), Brightness.light),
          darkTheme: AppTheme.build(theme.colors(Brightness.dark), Brightness.dark),
          themeMode: theme.mode,
          home: const Shell(),
        ),
      ),
    );
  }
}

/// The share panel (see [shareMain]): same theme and library as the app.
class ShareApp extends StatelessWidget {
  const ShareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => DownloaderProvider()),
        ChangeNotifierProvider(create: (_) => LibraryProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) => MaterialApp(
          title: 'YT Downloader',
          debugShowCheckedModeBanner: false,
          color: Colors.transparent,
          theme: AppTheme.build(theme.colors(Brightness.light), Brightness.light),
          darkTheme: AppTheme.build(theme.colors(Brightness.dark), Brightness.dark),
          themeMode: theme.mode,
          home: const SharePanelPage(),
        ),
      ),
    );
  }
}
