import 'package:flutter/material.dart';
import 'package:yt_downloader/components/animations/motion.dart';
import 'package:yt_downloader/components/animations/pulse_dot.dart';
import 'package:yt_downloader/components/animations/shimmer.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';

/// Shown during a search: the shape of the result card with a running
/// reflection, and the current step next to a pulsing dot.
class SearchSkeleton extends StatelessWidget {
  final String step;

  const SearchSkeleton({super.key, required this.step});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const PulseDot(),
            const SizedBox(width: 10),
            Expanded(
              child: AnimatedSwitcher(
                duration: Motion.of(context, Motion.medium),
                child: Text(
                  step.isEmpty ? 'Fetching video info…' : step,
                  key: ValueKey(step),
                  style: AppText.muted(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: c.lineFaint),
          ),
          padding: const EdgeInsets.all(12),
          child: const Shimmer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(aspectRatio: 16 / 9, child: SkeletonBox(height: double.infinity, radius: 12)),
                SizedBox(height: 14),
                SkeletonBox(height: 18, width: 260),
                SizedBox(height: 8),
                SkeletonBox(height: 13, width: 160),
                SizedBox(height: 14),
                SkeletonBox(height: 11),
                SizedBox(height: 6),
                SkeletonBox(height: 11, width: 220),
                SizedBox(height: 16),
                Row(children: [
                  SkeletonBox(height: 32, width: 92, radius: AppRadius.chip),
                  SizedBox(width: 8),
                  SkeletonBox(height: 32, width: 92, radius: AppRadius.chip),
                ]),
                SizedBox(height: 14),
                SkeletonBox(height: 52, radius: AppRadius.field),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
