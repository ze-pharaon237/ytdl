import 'package:flutter/material.dart';
import 'package:yt_downloader/components/animations/motion.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';
import 'package:yt_downloader/utils/tools.dart';

/// Space used by the videos: total, a bar split YouTube (accent) / TikTok
/// (turquoise), and the legend.
class StorageBar extends StatelessWidget {
  final int youtube;
  final int tiktok;

  const StorageBar({super.key, required this.youtube, required this.tiktok});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final total = youtube + tiktok;
    final duration = Motion.of(context, Motion.slow);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.lineFaint),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('SPACE USED', style: AppText.label(context)),
              const Spacer(),
              Text(formatSize(total), style: AppText.mono(context, size: 14, weight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 8,
              child: LayoutBuilder(builder: (context, constraints) {
                final w = constraints.maxWidth;
                final yt = total == 0 ? 0.0 : w * youtube / total;
                final tt = total == 0 ? 0.0 : w * tiktok / total;
                return Stack(
                  children: [
                    Container(color: c.surface),
                    AnimatedContainer(duration: duration, width: yt, color: c.accent),
                    AnimatedPositioned(
                      duration: duration,
                      left: yt,
                      width: tt,
                      top: 0,
                      bottom: 0,
                      child: Container(color: c.tiktok),
                    ),
                  ],
                );
              }),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _Legend(color: c.accent, label: 'YouTube', size: youtube),
              const SizedBox(width: 18),
              _Legend(color: c.tiktok, label: 'TikTok', size: tiktok),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  final int size;

  const _Legend({required this.color, required this.label, required this.size});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('$label ', style: AppText.muted(context, size: 12)),
          Text(formatSize(size), style: AppText.mono(context, size: 12)),
        ],
      );
}
