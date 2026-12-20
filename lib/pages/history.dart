import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yt_downloader/components/animations/fade_slide_in.dart';
import 'package:yt_downloader/components/empty_state.dart';
import 'package:yt_downloader/components/site_badge.dart';
import 'package:yt_downloader/components/video_thumbnail.dart';
import 'package:yt_downloader/models/video_record.dart';
import 'package:yt_downloader/providers/library_provider.dart';
import 'package:yt_downloader/providers/navigation_provider.dart';
import 'package:yt_downloader/services/file_service.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';
import 'package:yt_downloader/utils/tools.dart';

/// Every download, failures included, newest first. A failure can be retried
/// (searched again in the Download tab) or removed.
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final history = context.watch<LibraryProvider>().history;
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: history.isEmpty
          ? const Center(child: EmptyState(title: 'No downloads yet', hint: 'They will be listed here'))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: history.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) => FadeSlideIn(
                key: ValueKey(history[i].key),
                delay: FadeSlideIn.cascade(i),
                child: _HistoryItem(record: history[i]),
              ),
            ),
    );
  }
}

class _HistoryItem extends StatelessWidget {
  final VideoRecord record;

  const _HistoryItem({required this.record});

  void _retry(BuildContext context) {
    context.read<NavigationProvider>().search(record.link);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final ok = record.isOk;
    final when = formatDate(record.downloadedAt).substring(0, 16);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ok ? c.lineFaint : c.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 96,
              height: 60,
              child: VideoThumbnail(localPath: record.thumbnailPath, url: record.thumbnailUrl, iconSize: 22),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(record.title, style: theme.textTheme.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Row(
                  children: [
                    SiteBadge(site: record.site),
                    const SizedBox(width: 8),
                    Text(when, style: AppText.mono(context, size: 11, color: c.textMuted)),
                  ],
                ),
                const SizedBox(height: 6),
                if (ok)
                  Text(
                    [if (record.quality.isNotEmpty) record.quality, formatSize(record.size)].join(' · '),
                    style: AppText.font(AppFonts.body, 12, FontWeight.w600, c.success),
                  )
                else
                  Text(
                    record.error.isEmpty ? 'Failed' : 'Failed: ${record.error}',
                    style: AppText.font(AppFonts.body, 12, FontWeight.w500, c.error),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          Column(
            children: [
              if (ok)
                IconButton(
                  tooltip: 'Play',
                  icon: const Icon(Icons.play_arrow_rounded),
                  onPressed: () => FileService.launchVideo(record.filePath),
                )
              else ...[
                IconButton(
                  tooltip: 'Retry',
                  icon: Icon(Icons.refresh_rounded, color: c.accent),
                  onPressed: record.link.isEmpty ? null : () => _retry(context),
                ),
                IconButton(
                  tooltip: 'Remove',
                  icon: Icon(Icons.delete_outline_rounded, color: c.textMuted),
                  onPressed: () => context.read<LibraryProvider>().deleteHidden([record.key]),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
