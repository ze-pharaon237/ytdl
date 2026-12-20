import 'package:flutter/material.dart';
import 'package:yt_downloader/components/app_bar_menu.dart';
import 'package:yt_downloader/components/form.dart';
import 'package:yt_downloader/components/video_data.dart';
import 'package:yt_downloader/components/videos_list.dart';
import 'package:yt_downloader/components/ytdlp_update_dialog.dart';
import 'package:yt_downloader/services/ytdlp_release_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkYtDlpUpdate());
  }

  /// Once per launch: says when a newer yt-dlp is out. An old one fails on
  /// YouTube (HTTP 403). Nothing is installed without the user.
  Future<void> _checkYtDlpUpdate() async {
    final update = await YtDlpReleaseService.availableUpdate();
    if (update == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 10),
        content: Text(
          'yt-dlp ${update.latest.version} (${update.latest.channel.label.toLowerCase()}) is available, '
          'installed: ${update.installed}. An old yt-dlp can fail on YouTube.',
        ),
        action: SnackBarAction(
          label: 'Update',
          onPressed: () => showDialog<String>(
            context: context,
            barrierDismissible: false,
            builder: (_) => const YtDlpUpdateDialog(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context); // Get the current theme

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300.0,
            floating: true,
            flexibleSpace: FlexibleSpaceBar(
                title: Text(
                  'YT Downloader',
                  style: TextStyle(color: theme.colorScheme.primaryFixedDim), // Dynamic text color
                ),
                background: Image.asset('assets/images/header.png', fit: BoxFit.cover)),
            actions: [AppBarMenuWidget()],
          ),
          SliverToBoxAdapter(child: FormWidget()),
          SliverToBoxAdapter(child: VideoDataWidget()),
          VideosListWidget(),
          SliverPadding(padding: const EdgeInsets.only(top: 25)),
        ],
      ),
    );
  }
}
