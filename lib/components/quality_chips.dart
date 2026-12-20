import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yt_downloader/components/animations/motion.dart';
import 'package:yt_downloader/models/video_quality.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';
import 'package:yt_downloader/utils/tools.dart';

/// One chip per resolution ("1080p · 80 MB"); the chosen one glows.
class QualityChips extends StatelessWidget {
  final List<VideoQuality> qualities;
  final int? selected;
  final ValueChanged<int>? onSelected;

  const QualityChips({super.key, required this.qualities, required this.selected, this.onSelected});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final q in qualities)
          _Chip(
            quality: q,
            selected: q.height == selected,
            onTap: onSelected == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onSelected!(q.height);
                  },
            colors: c,
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final VideoQuality quality;
  final bool selected;
  final VoidCallback? onTap;
  final AppColors colors;

  const _Chip({required this.quality, required this.selected, required this.onTap, required this.colors});

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return AnimatedContainer(
      duration: Motion.of(context, Motion.fast),
      decoration: BoxDecoration(
        color: selected ? c.accent.withValues(alpha: 0.14) : c.surface,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        border: Border.all(color: selected ? c.accent : c.line),
        boxShadow: selected ? c.glow() : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                  text: quality.label,
                  style: AppText.font(AppFonts.body, 13, FontWeight.w700, selected ? c.accent : c.text),
                ),
                if (quality.size != null)
                  TextSpan(
                    text: ' · ${formatSize(quality.size!)}',
                    style: AppText.font(AppFonts.mono, 12, FontWeight.w400, c.textMuted),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
