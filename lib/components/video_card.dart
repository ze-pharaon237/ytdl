import 'package:flutter/material.dart';
import 'package:yt_downloader/components/animations/motion.dart';
import 'package:yt_downloader/components/duration_badge.dart';
import 'package:yt_downloader/components/site_badge.dart';
import 'package:yt_downloader/components/video_thumbnail.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';
import 'package:yt_downloader/utils/tools.dart';

/// The video found by a search: 16:9 thumbnail (duration, site), title,
/// channel · duration, description folded on 3 lines, then [footer]
/// (quality chips, main button).
class VideoCard extends StatelessWidget {
  final CommonVideo video;
  final Widget footer;
  final VoidCallback? onClose;

  const VideoCard({super.key, required this.video, required this.footer, this.onClose});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final meta = [
      if (video.author.isNotEmpty) video.author,
      if (video.durationSeconds > 0) formatClock(video.durationSeconds),
    ].join(' · ');

    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.lineFaint),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VideoThumbnail(url: video.thumbnail, iconSize: 40),
                  Positioned(left: 8, top: 8, child: SiteBadge(site: video.site, overImage: true)),
                  Positioned(right: 8, bottom: 8, child: DurationBadge(seconds: video.durationSeconds)),
                  if (onClose != null)
                    Positioned(
                      right: 4,
                      top: 4,
                      child: IconButton(
                        tooltip: 'Close',
                        style: IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: 0.5)),
                        icon: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                        onPressed: onClose,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(video.title, style: theme.textTheme.titleLarge, maxLines: 3, overflow: TextOverflow.ellipsis),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(meta, style: AppText.muted(context)),
          ],
          if (video.description.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            _Description(text: video.description.trim()),
          ],
          const SizedBox(height: 14),
          footer,
        ],
      ),
    );
  }
}

/// Folded on 3 lines, with Show more / Show less when it is longer.
class _Description extends StatefulWidget {
  final String text;

  const _Description({required this.text});

  @override
  State<_Description> createState() => _DescriptionState();
}

class _DescriptionState extends State<_Description> {
  static const _lines = 3;
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = AppText.font(AppFonts.body, 13, FontWeight.w400, c.textDescription, height: 1.4);
    return LayoutBuilder(builder: (context, constraints) {
      final painter = TextPainter(
        text: TextSpan(text: widget.text, style: style),
        maxLines: _lines,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: constraints.maxWidth);
      final long = painter.didExceedMaxLines;
      painter.dispose();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSize(
            duration: Motion.of(context, Motion.medium),
            alignment: Alignment.topCenter,
            child: Text(
              widget.text,
              style: style,
              maxLines: _open ? null : _lines,
              overflow: _open ? TextOverflow.visible : TextOverflow.ellipsis,
            ),
          ),
          if (long)
            GestureDetector(
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _open ? 'Show less' : 'Show more',
                  style: AppText.font(AppFonts.body, 13, FontWeight.w600, c.accent),
                ),
              ),
            ),
        ],
      );
    });
  }
}
