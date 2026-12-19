import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yt_downloader/pages/logs.dart';
import 'package:yt_downloader/pages/settings.dart';
import 'package:yt_downloader/providers/video_provider.dart';

class AppBarMenuWidget extends StatelessWidget {
  const AppBarMenuWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton(
      itemBuilder: (context) => [
        PopupMenuItem<AsyncCallback>(
          value: () => Provider.of<VideoProvider>(context, listen: false).reloadVideos(),
          child: const Text('Refresh list'),
        ),
        PopupMenuItem<AsyncCallback>(
          value: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsPage())),
          child: const Text('Settings'),
        ),
        PopupMenuItem<AsyncCallback>(
          value: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LogsPage())),
          child: const Text('Logs'),
        ),
      ],
      onSelected: (fn) => fn(),
    );
  }
}
