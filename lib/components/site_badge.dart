import 'package:flutter/material.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';

/// "YouTube" / "TikTok" pill, in the color of the site.
class SiteBadge extends StatelessWidget {
  final VideoSite site;
  /// On a thumbnail: dark background so that it reads on any image.
  final bool overImage;

  const SiteBadge({super.key, required this.site, this.overImage = false});

  static Color colorOf(BuildContext context, VideoSite site) {
    final c = AppColors.of(context);
    return switch (site) {
      VideoSite.youtube => c.youtube,
      VideoSite.tiktok => c.tiktok,
      VideoSite.other => c.textMuted,
    };
  }

  @override
  Widget build(BuildContext context) {
    final color = colorOf(context, site);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: overImage ? Colors.black.withValues(alpha: 0.6) : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(site.label, style: AppText.font(AppFonts.body, 11, FontWeight.w700, color)),
    );
  }
}
