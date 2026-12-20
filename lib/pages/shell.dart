import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:yt_downloader/components/app_snack_bar.dart';
import 'package:yt_downloader/components/glow_nav_bar.dart';
import 'package:yt_downloader/components/ytdlp_sheet.dart';
import 'package:yt_downloader/pages/download.dart';
import 'package:yt_downloader/pages/library.dart';
import 'package:yt_downloader/pages/settings.dart';
import 'package:yt_downloader/providers/library_provider.dart';
import 'package:yt_downloader/providers/navigation_provider.dart';
import 'package:yt_downloader/services/ytdlp_release_service.dart';

/// The three tabs (Download, Library, Settings) and the bottom bar.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  static const _items = [
    GlowNavItem(Icons.download_outlined, Icons.download_rounded, 'Download'),
    GlowNavItem(Icons.video_library_outlined, Icons.video_library_rounded, 'Library'),
    GlowNavItem(Icons.settings_outlined, Icons.settings_rounded, 'Settings'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkYtDlpUpdate());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// A video shared to the app (ShareActivity, another Flutter engine) may
  /// have been added to library.json meanwhile, or videos moved into the folder.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) context.read<LibraryProvider>().refresh(ask: false);
  }

  /// Once per launch: says when a newer yt-dlp is out. An old one fails on
  /// YouTube (HTTP 403). Nothing is installed without the user.
  Future<void> _checkYtDlpUpdate() async {
    final update = await YtDlpReleaseService.availableUpdate();
    if (update == null || !mounted) return;
    AppSnackBar.show(
      context,
      'yt-dlp ${update.latest.version} is available (installed: ${update.installed})',
      duration: const Duration(seconds: 10),
      actionLabel: 'Update',
      onAction: () => YtDlpSheet.show(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final navigation = context.watch<NavigationProvider>();
    final dark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: PopScope(
        // Back on another tab goes to Download first.
        canPop: navigation.tab == AppTab.download,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) navigation.goTo(AppTab.download);
        },
        child: Scaffold(
          extendBody: true,
          body: IndexedStack(
            index: navigation.tab.index,
            children: const [DownloadPage(), LibraryPage(), SettingsPage()],
          ),
          bottomNavigationBar: GlowNavBar(
            items: _items,
            current: navigation.tab.index,
            onSelected: (i) => navigation.goTo(AppTab.values[i]),
          ),
        ),
      ),
    );
  }
}
