import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yt_downloader/components/animations/motion.dart';
import 'package:yt_downloader/components/animations/pulse_dot.dart';
import 'package:yt_downloader/components/animations/shimmer.dart';
import 'package:yt_downloader/components/duration_badge.dart';
import 'package:yt_downloader/components/morph_button.dart';
import 'package:yt_downloader/components/quality_chips.dart';
import 'package:yt_downloader/components/site_badge.dart';
import 'package:yt_downloader/components/video_thumbnail.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/ytdlp_info.dart';
import 'package:yt_downloader/providers/downloader_provider.dart';
import 'package:yt_downloader/providers/library_provider.dart';
import 'package:yt_downloader/services/downloader_service.dart';
import 'package:yt_downloader/services/file_service.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/share_service.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';

/// What "Share → YT Downloader" shows, over the app that shared: a bottom
/// panel that finds the video, lets the quality be picked, and downloads it.
/// It stays open during the download (nothing runs in the background).
class SharePanelPage extends StatefulWidget {
  const SharePanelPage({super.key});

  @override
  State<SharePanelPage> createState() => _SharePanelPageState();
}

class _SharePanelPageState extends State<SharePanelPage> {
  static const _tag = 'Share';

  /// Shared text without a known link (shown to say why nothing happens).
  String? _noLink;
  String? _link;
  String? _searchError;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    ShareService.listen(_onShared);
    ShareService.sharedText().then(_onShared);
    WidgetsBinding.instance.addPostFrameCallback((_) => setState(() => _visible = true));
  }

  void _onShared(String? text) {
    final provider = context.read<DownloaderProvider>();
    if (provider.isLoading) return; // a download is running: keep it
    final link = text == null ? null : DownloaderService.findLink(text);
    LogService.i(_tag, 'Shared: "${text ?? ''}"');
    setState(() {
      _link = link;
      _noLink = link == null ? (text ?? '') : null;
      _searchError = null;
    });
    if (link != null) _search(link);
  }

  Future<void> _search(String link) async {
    final provider = context.read<DownloaderProvider>();
    setState(() => _searchError = null);
    try {
      await DownloaderService.search(link, provider);
    } catch (e, stack) {
      LogService.e(_tag, 'Search failed for "$link"', error: e, stack: stack);
      if (mounted) setState(() => _searchError = e.toString().split('\n').first);
    }
  }

  Future<void> _download() async {
    try {
      await DownloaderService.download(context.read<DownloaderProvider>(), context.read<LibraryProvider>());
    } catch (e, stack) {
      // Shown by the button (failed) and the step under it.
      LogService.e(_tag, 'Download failed', error: e, stack: stack);
    }
  }

  bool _busy(DownloaderProvider p) => p.isLoading || p.status == DownloaderStatus.searching;

  Future<void> _close() async {
    if (_busy(context.read<DownloaderProvider>())) return;
    setState(() => _visible = false);
    await Future.delayed(Motion.of(context, Motion.medium));
    await ShareService.close();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final provider = context.watch<DownloaderProvider>();
    final busy = _busy(provider);
    final duration = Motion.of(context, Motion.medium);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _close(),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: _close,
                child: AnimatedContainer(
                  duration: duration,
                  color: Colors.black.withValues(alpha: _visible ? 0.25 : 0),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: AnimatedSlide(
                offset: _visible ? Offset.zero : const Offset(0, 1),
                duration: duration,
                curve: Curves.easeOutCubic,
                // Translucent and blurred: the app that shared shows through.
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: c.card.withValues(alpha: 0.72),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
                        border: Border(top: BorderSide(color: c.line)),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: Container(
                                  width: 36,
                                  height: 4,
                                  decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(99)),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Text('YT DOWNLOADER', style: AppText.label(context)),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'Close',
                                    onPressed: busy ? null : _close,
                                    icon: Icon(Icons.close_rounded, color: c.textMuted),
                                  ),
                                ],
                              ),
                              AnimatedSize(
                                duration: duration,
                                alignment: Alignment.topCenter,
                                child: _content(context, provider),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, DownloaderProvider provider) {
    final c = AppColors.of(context);
    if (_noLink != null) {
      return _message(
        context,
        icon: Icons.link_off_rounded,
        color: c.error,
        text: 'No YouTube or TikTok video link in what was shared.',
        detail: _noLink!,
      );
    }
    if (_link == null) return const SizedBox(height: 60);
    if (_searchError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _message(context, icon: Icons.error_outline, color: c.error, text: 'Video not found', detail: _searchError!),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => _search(_link!), child: const Text('Try again')),
        ],
      );
    }
    final video = provider.lastVideo;
    if (provider.status == DownloaderStatus.searching || video == null) return _searching(context, provider);
    return _found(context, provider, video);
  }

  Widget _message(BuildContext context,
      {required IconData icon, required Color color, required String text, required String detail}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text, style: Theme.of(context).textTheme.titleSmall),
              if (detail.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(detail, style: AppText.muted(context, size: 12), maxLines: 3, overflow: TextOverflow.ellipsis),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _searching(BuildContext context, DownloaderProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Shimmer(
          child: Row(
            children: [
              SkeletonBox(width: 128, height: 72, radius: 10),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(height: 14),
                    SizedBox(height: 8),
                    SkeletonBox(height: 14, width: 120),
                    SizedBox(height: 8),
                    SkeletonBox(height: 11, width: 80),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const PulseDot(),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                provider.statusDetail.isEmpty ? 'Fetching video info…' : provider.statusDetail,
                style: AppText.muted(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _found(BuildContext context, DownloaderProvider provider, CommonVideo video) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final status = provider.status;
    final info = video.source;
    final qualities = info is YtDlpInfo ? info.qualities : const [];
    final existing = context.select<LibraryProvider, bool>((l) => l.findDownloaded(video.site, video.id) != null);
    final running = provider.isLoading;
    final MorphState state = switch (status) {
      DownloaderStatus.complete => MorphState.done,
      DownloaderStatus.failed => MorphState.failed,
      DownloaderStatus.downloading => provider.progress > 0 ? MorphState.progress : MorphState.preparing,
      DownloaderStatus.getVideo => MorphState.preparing,
      _ => running ? MorphState.preparing : MorphState.ready,
    };
    final height = provider.selectedHeight;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 128,
                height: 72,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VideoThumbnail(url: video.thumbnail, iconSize: 24),
                    Positioned(right: 4, bottom: 4, child: DurationBadge(seconds: video.durationSeconds)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(video.title, style: theme.textTheme.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      SiteBadge(site: video.site),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(video.author,
                            style: AppText.muted(context, size: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (existing && state == MorphState.ready) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.check_circle_outline, size: 18, color: c.success),
              const SizedBox(width: 8),
              Text('Already in your library', style: AppText.muted(context)),
            ],
          ),
        ],
        if (qualities.isNotEmpty) ...[
          const SizedBox(height: 14),
          QualityChips(
            qualities: [...qualities],
            selected: height,
            onSelected: running || state == MorphState.done ? null : provider.selectHeight,
          ),
        ],
        if (state == MorphState.failed && provider.statusDetail.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            provider.statusDetail.contains('403')
                ? 'HTTP 403: yt-dlp may be too old, update it in the app settings'
                : 'Stopped at: ${provider.statusDetail}',
            style: AppText.font(AppFonts.body, 12, FontWeight.w500, c.error),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        const SizedBox(height: 14),
        MorphButton(
          state: state,
          label: '${existing ? 'Download again' : 'Download'}${height == null ? '' : ' ${height}p'}',
          progress: provider.progress,
          detail: provider.partLabel.isNotEmpty ? provider.partLabel : provider.statusDetail,
          onPressed: state == MorphState.done ? () => FileService.launchVideo(provider.lastDownloadPath) : _download,
          onCancel: provider.canCancel ? provider.cancel : null,
        ),
        if (state == MorphState.done) ...[
          const SizedBox(height: 8),
          Text('Tap to play · saved in your library',
              textAlign: TextAlign.center, style: AppText.muted(context, size: 12)),
        ],
      ],
    );
  }
}
