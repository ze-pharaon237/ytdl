import 'package:flutter/material.dart';
import 'package:yt_downloader/components/animations/motion.dart';
import 'package:yt_downloader/components/duration_badge.dart';
import 'package:yt_downloader/components/site_badge.dart';
import 'package:yt_downloader/components/video_thumbnail.dart';
import 'package:yt_downloader/models/video_record.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';
import 'package:yt_downloader/utils/tools.dart';

/// A video of the library grid: 16:10 thumbnail with its duration, title on
/// 2 lines, size · site. In selection mode a check box grows in the corner
/// and the chosen tiles glow.
class LibraryTile extends StatelessWidget {
  final VideoRecord record;
  final bool isNew;
  final bool selecting;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const LibraryTile({
    super.key,
    required this.record,
    required this.isNew,
    required this.selecting,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final duration = Motion.of(context, Motion.fast);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: duration,
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? c.accent : c.lineFaint, width: selected ? 1.4 : 1),
          boxShadow: selected ? c.glow() : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VideoThumbnail(localPath: record.thumbnailPath, url: record.thumbnailUrl),
                  Positioned(right: 6, bottom: 6, child: DurationBadge(seconds: record.duration)),
                  if (isNew)
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: c.accent,
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: c.glow(),
                        ),
                        child: Text('NEW', style: AppText.font(AppFonts.body, 10, FontWeight.w800, c.onAccent)),
                      ),
                    ),
                  if (selecting)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: AnimatedScale(
                        duration: duration,
                        scale: selected ? 1.15 : 1,
                        child: AnimatedContainer(
                          duration: duration,
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: selected ? c.accent : Colors.black.withValues(alpha: 0.45),
                            shape: BoxShape.circle,
                            border: Border.all(color: selected ? c.accent : Colors.white70, width: 1.5),
                          ),
                          child: selected ? Icon(Icons.check_rounded, size: 15, color: c.onAccent) : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.title,
                    style: theme.textTheme.titleSmall?.copyWith(fontSize: 13, height: 1.25),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(formatSize(record.size), style: AppText.mono(context, size: 11, color: c.textMuted)),
                      Text(' · ', style: AppText.muted(context, size: 11)),
                      Text(
                        record.site.label,
                        style: AppText.font(AppFonts.body, 11, FontWeight.w600, SiteBadge.colorOf(context, record.site)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
