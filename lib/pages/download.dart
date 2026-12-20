import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_sharing_intent/flutter_sharing_intent.dart';
import 'package:flutter_sharing_intent/model/sharing_file.dart';
import 'package:provider/provider.dart';
import 'package:yt_downloader/components/animations/fade_slide_in.dart';
import 'package:yt_downloader/components/animations/motion.dart';
import 'package:yt_downloader/components/app_header.dart';
import 'package:yt_downloader/components/app_snack_bar.dart';
import 'package:yt_downloader/components/empty_state.dart';
import 'package:yt_downloader/components/link_field.dart';
import 'package:yt_downloader/components/morph_button.dart';
import 'package:yt_downloader/components/quality_chips.dart';
import 'package:yt_downloader/components/search_skeleton.dart';
import 'package:yt_downloader/components/site_badge.dart';
import 'package:yt_downloader/components/video_card.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/ytdlp_info.dart';
import 'package:yt_downloader/providers/downloader_provider.dart';
import 'package:yt_downloader/providers/library_provider.dart';
import 'package:yt_downloader/providers/navigation_provider.dart';
import 'package:yt_downloader/services/downloader_service.dart';
import 'package:yt_downloader/services/file_service.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/settings_service.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';

/// Download tab: link field, search, result card with the qualities and the
/// main button (progress, Cancel, Saved).
class DownloadPage extends StatefulWidget {
  const DownloadPage({super.key});

  @override
  State<DownloadPage> createState() => _DownloadPageState();
}

class _DownloadPageState extends State<DownloadPage> {
  static const _tag = 'Download';

  final _link = TextEditingController();
  StreamSubscription<List<SharedFile>>? _shared;
  NavigationProvider? _navigation;
  /// A YouTube or TikTok link found in the clipboard when the app opened.
  String? _clipboardLink;

  @override
  void initState() {
    super.initState();
    _shared = FlutterSharingIntent.instance.getMediaStream().listen(_onShared);
    FlutterSharingIntent.instance.getInitialSharing().then(_onShared);
    // Android only gives the clipboard to the app in front, once it is drawn.
    WidgetsBinding.instance.addPostFrameCallback((_) => _readClipboard());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final navigation = context.read<NavigationProvider>();
    if (navigation != _navigation) {
      _navigation?.removeListener(_onNavigation);
      _navigation = navigation..addListener(_onNavigation);
    }
  }

  @override
  void dispose() {
    _shared?.cancel();
    _navigation?.removeListener(_onNavigation);
    _link.dispose();
    super.dispose();
  }

  void _onShared(List<SharedFile> files) {
    final text = files.isEmpty ? null : files.first.value?.trim();
    if (text == null || text.isEmpty) return;
    LogService.i(_tag, 'Received shared content: "$text"');
    final link = DownloaderService.findLink(text) ?? text;
    _link.text = link;
    _search(link);
  }

  void _onNavigation() {
    final link = _navigation?.takePendingLink();
    if (link == null) return;
    _link.text = link;
    _search(link);
  }

  Future<void> _readClipboard() async {
    try {
      final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      final link = text == null ? null : DownloaderService.findLink(text);
      if (link != null && mounted && _link.text.isEmpty) setState(() => _clipboardLink = link);
    } catch (e) {
      LogService.d(_tag, 'Cannot read the clipboard: $e');
    }
  }

  static bool _busy(DownloaderProvider p) => p.isLoading || p.status == DownloaderStatus.searching;

  Future<void> _search(String link) async {
    final provider = context.read<DownloaderProvider>();
    if (_busy(provider)) {
      LogService.d(_tag, 'Search of "$link" ignored: a search or download is running');
      return;
    }
    setState(() => _clipboardLink = null);
    try {
      final video = await DownloaderService.find(link, provider);
      provider.setLastVideo(video);
      provider.selectHeight(await _defaultHeight(video));
    } catch (e, stack) {
      LogService.e(_tag, 'Search failed for "$link"', error: e, stack: stack);
      if (mounted) AppSnackBar.show(context, 'Video not found: ${_short(e)}', kind: SnackKind.error);
    }
  }

  /// The best quality up to the one chosen in Settings (else the lowest one).
  static Future<int?> _defaultHeight(CommonVideo video) async {
    final info = video.source;
    if (info is! YtDlpInfo) return null;
    final qualities = info.qualities;
    if (qualities.isEmpty) return null;
    final max = await SettingsService.getDefaultQuality();
    for (final q in qualities) {
      if (q.height <= max) return q.height;
    }
    return qualities.last.height;
  }

  Future<void> _download() async {
    final provider = context.read<DownloaderProvider>();
    final library = context.read<LibraryProvider>();
    final navigation = context.read<NavigationProvider>();
    try {
      await DownloaderService.download(provider, library);
      if (!mounted) return;
      if (provider.status == DownloaderStatus.complete) {
        AppSnackBar.show(
          context,
          'Saved to ${_folderName(provider.lastDownloadPath)}',
          kind: SnackKind.success,
          actionLabel: 'Library',
          onAction: () => navigation.goTo(AppTab.library),
        );
      }
    } catch (e, stack) {
      LogService.e(_tag, 'Download failed', error: e, stack: stack);
      if (!mounted) return;
      final tooOld = provider.statusDetail.contains('403');
      AppSnackBar.show(
        context,
        tooOld ? 'HTTP 403: yt-dlp may be too old' : 'Download failed: ${_short(e)}',
        kind: SnackKind.error,
        actionLabel: tooOld ? 'Settings' : null,
        onAction: tooOld ? () => navigation.goTo(AppTab.settings) : null,
      );
    }
  }

  static String _folderName(String path) {
    final parts = path.split('/')..removeLast();
    return parts.length >= 2 ? '${parts[parts.length - 2]}/${parts.last}' : parts.join('/');
  }

  static String _short(Object e) {
    final text = e.toString().split('\n').first;
    return text.length > 120 ? '${text.substring(0, 120)}…' : text;
  }

  void _close(DownloaderProvider provider) {
    provider.init();
    _link.clear();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DownloaderProvider>();
    final busy = _busy(provider);

    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(
          child: AppHeader(title: 'YT Downloader', subtitle: 'YouTube & TikTok, offline'),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          sliver: SliverToBoxAdapter(
            child: LinkField(
              controller: _link,
              busy: busy,
              onSearch: _search,
            ),
          ),
        ),
        if (_clipboardLink != null && !busy && provider.lastVideo == null)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            sliver: SliverToBoxAdapter(child: _clipboardSuggestion(context)),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 120),
          sliver: SliverToBoxAdapter(
            child: AnimatedSwitcher(
              duration: Motion.of(context, Motion.medium),
              child: _content(context, provider),
            ),
          ),
        ),
      ],
    );
  }

  Widget _clipboardSuggestion(BuildContext context) {
    final c = AppColors.of(context);
    final site = DownloaderService.siteOf(_clipboardLink!);
    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(AppRadius.field),
          border: Border.all(color: c.lineFaint),
        ),
        child: Row(
          children: [
            Icon(Icons.content_paste_rounded, size: 18, color: c.textMuted),
            const SizedBox(width: 10),
            if (site != null) ...[SiteBadge(site: site), const SizedBox(width: 8)],
            Expanded(
              child: Text(
                _clipboardLink!.replaceFirst(RegExp(r'^https?://(www\.)?'), ''),
                style: AppText.mono(context, size: 12, color: c.textMuted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () {
                final link = _clipboardLink!;
                _link.text = link;
                _search(link);
              },
              child: const Text('Use'),
            ),
            IconButton(
              tooltip: 'Dismiss',
              icon: Icon(Icons.close_rounded, size: 18, color: c.textMuted),
              onPressed: () => setState(() => _clipboardLink = null),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, DownloaderProvider provider) {
    final c = AppColors.of(context);
    if (provider.status == DownloaderStatus.searching) {
      return SearchSkeleton(key: const ValueKey('search'), step: provider.statusDetail);
    }
    final video = provider.lastVideo;
    if (video != null) {
      return FadeSlideIn(
        key: ValueKey('video-${video.site.name}-${video.id}'),
        child: VideoCard(
          video: video,
          onClose: provider.isLoading ? null : () => _close(provider),
          footer: _footer(context, provider, video),
        ),
      );
    }
    if (provider.status == DownloaderStatus.failed) {
      return Container(
        key: const ValueKey('failed'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.errorBackground,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: c.error.withValues(alpha: 0.5)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, color: c.error),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                provider.statusDetail.isEmpty
                    ? 'Nothing found for this link.'
                    : 'Stopped at: ${provider.statusDetail}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }
    return const EmptyState(
      key: ValueKey('empty'),
      title: 'Ready when you are',
      hint: 'Paste a YouTube or TikTok link, or share one from the app',
    );
  }

  Widget _footer(BuildContext context, DownloaderProvider provider, CommonVideo video) {
    final c = AppColors.of(context);
    final status = provider.status;
    final info = video.source;
    final qualities = info is YtDlpInfo ? info.qualities : const [];
    final running = provider.isLoading;
    final existing = context.select<LibraryProvider, bool>((l) => l.findDownloaded(video.site, video.id) != null);

    final MorphState state = switch (status) {
      DownloaderStatus.complete => MorphState.done,
      DownloaderStatus.failed => MorphState.failed,
      DownloaderStatus.downloading => provider.progress > 0 ? MorphState.progress : MorphState.preparing,
      DownloaderStatus.checkDestinationDir || DownloaderStatus.getVideo => MorphState.preparing,
      _ => running ? MorphState.preparing : MorphState.ready,
    };
    final height = provider.selectedHeight;
    final label = '${existing ? 'Download again' : 'Download'}${height == null ? '' : ' ${height}p'}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (existing && state == MorphState.ready) ...[
          Row(
            children: [
              Icon(Icons.check_circle_outline, size: 18, color: c.success),
              const SizedBox(width: 8),
              Expanded(child: Text('Already in your library', style: AppText.muted(context))),
              TextButton(
                onPressed: () => context.read<NavigationProvider>().goTo(AppTab.library),
                child: const Text('Library'),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        if (qualities.isNotEmpty) ...[
          QualityChips(
            qualities: [...qualities],
            selected: height,
            onSelected: running || state == MorphState.done ? null : provider.selectHeight,
          ),
          const SizedBox(height: 14),
        ],
        if (state == MorphState.failed && provider.statusDetail.isNotEmpty) ...[
          Text(
            'Stopped at: ${provider.statusDetail}',
            style: AppText.font(AppFonts.body, 12, FontWeight.w500, c.error),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
        ],
        if (status == DownloaderStatus.cancelled) ...[
          Text('Download cancelled', style: AppText.muted(context, size: 12)),
          const SizedBox(height: 10),
        ],
        MorphButton(
          state: state,
          label: label,
          progress: provider.progress,
          detail: provider.partLabel.isNotEmpty ? provider.partLabel : provider.statusDetail,
          onPressed: state == MorphState.done
              ? () => FileService.launchVideo(provider.lastDownloadPath)
              : _download,
          onCancel: provider.canCancel ? provider.cancel : null,
        ),
      ],
    );
  }
}
