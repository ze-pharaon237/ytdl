import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:provider/provider.dart';
import 'package:yt_downloader/providers/downloader_provider.dart';
import 'package:yt_downloader/pages/home.dart';
import 'package:yt_downloader/providers/library_provider.dart';
import 'package:yt_downloader/providers/log_provider.dart';
import 'package:yt_downloader/providers/video_provider.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/settings_service.dart';
import 'package:yt_downloader/services/ytdlp_service.dart';

void main() async {
  // enable inAppWebView
  WidgetsFlutterBinding.ensureInitialized();

  await LogService.init(minLevel: await SettingsService.getMinLogLevel());
  _catchUncaughtErrors();
  LogService.i('App', 'App started');

  // Unpacks Python and ffmpeg for yt-dlp in the background (a few seconds the
  // first time), so that the first search does not wait for it.
  if (defaultTargetPlatform == TargetPlatform.android) unawaited(YtDlpService.init());

  // enable inspection
  if (kDebugMode && defaultTargetPlatform == TargetPlatform.android) {
    await InAppWebViewController.setWebContentsDebuggingEnabled(true);
  }

  runApp(const MyApp());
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
        ChangeNotifierProvider(create: (_) => VideoProvider()),
        ChangeNotifierProvider(create: (_) => LibraryProvider()),
        ChangeNotifierProvider(create: (_) => LogProvider()),
      ],
      child: MaterialApp(
        title: 'YT Downloader',
        theme: ThemeData.dark(
          useMaterial3: true,
        ),
        home: const HomePage(),
      ),
    );
  }
}
