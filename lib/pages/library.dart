import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:yt_downloader/components/animations/fade_slide_in.dart';
import 'package:yt_downloader/components/animations/motion.dart';
import 'package:yt_downloader/components/app_header.dart';
import 'package:yt_downloader/components/app_snack_bar.dart';
import 'package:yt_downloader/components/empty_state.dart';
import 'package:yt_downloader/components/library_tile.dart';
import 'package:yt_downloader/components/storage_bar.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/video_record.dart';
import 'package:yt_downloader/pages/history.dart';
import 'package:yt_downloader/providers/library_provider.dart';
import 'package:yt_downloader/services/file_service.dart';
import 'package:yt_downloader/services/media_store_service.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';

enum _Sort { newest, largest, name }

/// Library tab: search, filter by site, sort, space used, grid of videos,
/// selection (share, delete with Undo).
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final _query = TextEditingController();
  final _refreshKey = GlobalKey<RefreshIndicatorState>();
  VideoSite? _site;
  _Sort _sort = _Sort.newest;
  bool _selecting = false;
  final Set<String> _selected = {};

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<VideoRecord> _visible(List<VideoRecord> videos) {
    final q = _query.text.trim().toLowerCase();
    final list = videos.where((r) {
      if (_site != null && r.site != _site) return false;
      return q.isEmpty || r.title.toLowerCase().contains(q) || r.channel.toLowerCase().contains(q);
    }).toList();
    switch (_sort) {
      case _Sort.newest:
        break; // the library is already newest first
      case _Sort.largest:
        list.sort((a, b) => b.size.compareTo(a.size));
      case _Sort.name:
        list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    }
    return list;
  }

  /// Reads the library again and adds the videos moved into the folder by hand.
  Future<void> _refresh() async {
    final result = await context.read<LibraryProvider>().refresh(ask: true);
    if (!mounted) return;
    if (!result.allowed) {
      final blocked = await MediaStoreService.readAccessBlocked();
      if (!mounted) return;
      AppSnackBar.show(
        context,
        'Allow access to videos to see the ones moved into ${MediaStoreService.folder}',
        actionLabel: blocked ? 'Settings' : null,
        onAction: blocked ? MediaStoreService.openSettings : null,
        duration: const Duration(seconds: 6),
      );
      return;
    }
    AppSnackBar.show(
      context,
      switch (result.added) {
        0 => 'Library up to date',
        1 => '1 video added',
        final n => '$n videos added',
      },
      kind: SnackKind.success,
    );
  }

  void _toggle(VideoRecord record) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_selected.remove(record.key)) _selected.add(record.key);
      if (_selected.isEmpty) _selecting = false;
    });
  }

  void _startSelecting([VideoRecord? record]) {
    HapticFeedback.mediumImpact();
    setState(() {
      _selecting = true;
      if (record != null) _selected.add(record.key);
    });
  }

  void _stopSelecting() => setState(() {
        _selecting = false;
        _selected.clear();
      });

  Future<void> _share(List<VideoRecord> videos) async {
    final files = [
      for (final r in videos)
        if (_selected.contains(r.key)) XFile(r.filePath),
    ];
    if (files.isEmpty) return;
    await SharePlus.instance.share(ShareParams(files: files));
  }

  void _delete() {
    final library = context.read<LibraryProvider>();
    final keys = _selected.toList();
    if (keys.isEmpty) return;
    library.hide(keys);
    _stopSelecting();
    final snack = AppSnackBar.show(
      context,
      keys.length == 1 ? 'Video deleted' : '${keys.length} videos deleted',
      actionLabel: 'Undo',
      onAction: () => library.restore(keys),
      duration: const Duration(seconds: 5),
    );
    snack.closed.then((reason) {
      if (reason != SnackBarClosedReason.action) library.deleteHidden(keys);
    });
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final videos = library.videos;
    final visible = _visible(videos);
    final c = AppColors.of(context);

    return Stack(
      children: [
        RefreshIndicator(
          key: _refreshKey,
          onRefresh: _refresh,
          // Below the status bar, over the header.
          edgeOffset: MediaQuery.paddingOf(context).top,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: AppHeader(
                  title: 'Library',
                  compact: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Refresh',
                        icon: const Icon(Icons.refresh_rounded),
                        onPressed: () => _refreshKey.currentState?.show(),
                      ),
                      IconButton(
                        tooltip: 'History',
                        icon: const Icon(Icons.history_rounded),
                        onPressed: () =>
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HistoryPage())),
                      ),
                    ],
                  ),
                ),
              ),
              if (!library.loaded)
                const SliverToBoxAdapter(
                    child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())))
              else if (videos.isEmpty)
                const SliverToBoxAdapter(child: EmptyState(title: 'No videos yet', hint: 'Paste a link to start'))
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  sliver: SliverToBoxAdapter(child: _toolbar(context, videos.length)),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: StorageBar(
                      youtube: library.sizeOf(VideoSite.youtube),
                      tiktok: library.sizeOf(VideoSite.tiktok),
                      other: library.sizeOf(VideoSite.other),
                    ),
                  ),
                ),
                if (visible.isEmpty)
                  const SliverToBoxAdapter(
                      child: EmptyState(title: 'Nothing matches', hint: 'Try another search or filter'))
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.88,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final r = visible[i];
                          return FadeSlideIn(
                            key: ValueKey(r.key),
                            delay: FadeSlideIn.cascade(i),
                            child: LibraryTile(
                              record: r,
                              isNew: r.key == library.newestKey,
                              selecting: _selecting,
                              selected: _selected.contains(r.key),
                              onTap: _selecting ? () => _toggle(r) : () => FileService.launchVideo(r.filePath),
                              onLongPress: _selecting ? () => _toggle(r) : () => _startSelecting(r),
                            ),
                          );
                        },
                        childCount: visible.length,
                      ),
                    ),
                  ),
              ],
              const SliverPadding(padding: EdgeInsets.only(bottom: 120)),
            ],
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          // The bottom padding already counts the tab bar (Scaffold.extendBody).
          bottom: 12 + MediaQuery.paddingOf(context).bottom,
          child: AnimatedSlide(
            offset: _selecting ? Offset.zero : const Offset(0, 2),
            duration: Motion.of(context, Motion.medium),
            curve: Curves.easeOutCubic,
            child: _selectionBar(context, c, videos),
          ),
        ),
      ],
    );
  }

  Widget _toolbar(BuildContext context, int count) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('$count ${count == 1 ? 'video' : 'videos'}', style: theme.textTheme.titleMedium),
            const Spacer(),
            TextButton(
              onPressed: _selecting ? _stopSelecting : () => _startSelecting(),
              child: Text(_selecting ? 'Done' : 'Select'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _query,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search the library',
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: _query.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => setState(_query.clear),
                  ),
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final site in [
              null,
              VideoSite.youtube,
              VideoSite.tiktok,
              if (context.read<LibraryProvider>().hasOther) VideoSite.other,
            ]) ...[
              ChoiceChip(
                label: Text(site?.label ?? 'All'),
                selected: _site == site,
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() => _site = site);
                },
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        SegmentedButton<_Sort>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: _Sort.newest, label: Text('Newest')),
            ButtonSegment(value: _Sort.largest, label: Text('Largest')),
            ButtonSegment(value: _Sort.name, label: Text('A–Z')),
          ],
          selected: {_sort},
          onSelectionChanged: (s) => setState(() => _sort = s.first),
        ),
      ],
    );
  }

  Widget _selectionBar(BuildContext context, AppColors c, List<VideoRecord> videos) {
    final n = _selected.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(color: c.accent.withValues(alpha: 0.6)),
        boxShadow: c.glow(),
      ),
      child: Row(
        children: [
          Expanded(child: Text('$n selected', style: Theme.of(context).textTheme.titleSmall)),
          TextButton.icon(
            onPressed: n == 0 ? null : () => _share(videos),
            icon: const Icon(Icons.share_rounded, size: 18),
            label: const Text('Share'),
          ),
          TextButton.icon(
            onPressed: n == 0 ? null : _delete,
            style: TextButton.styleFrom(foregroundColor: c.error),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete'),
          ),
          IconButton(tooltip: 'Cancel', icon: const Icon(Icons.close_rounded), onPressed: _stopSelecting),
        ],
      ),
    );
  }
}
