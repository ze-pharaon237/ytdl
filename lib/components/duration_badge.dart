import 'package:flutter/material.dart';
import 'package:yt_downloader/theme/app_theme.dart';
import 'package:yt_downloader/utils/tools.dart';

/// "3:41" on a dark pill, at the bottom right of a thumbnail.
class DurationBadge extends StatelessWidget {
  final int seconds;

  const DurationBadge({super.key, required this.seconds});

  @override
  Widget build(BuildContext context) {
    if (seconds <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(6)),
      child: Text(formatClock(seconds), style: AppText.font(AppFonts.mono, 11, FontWeight.w600, Colors.white)),
    );
  }
}
