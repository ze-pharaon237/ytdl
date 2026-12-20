import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yt_downloader/providers/theme_provider.dart';
import 'package:yt_downloader/theme/app_colors.dart';

/// Header image fading into the background, with a title.
/// Full (Download tab): 196 px, "YT Downloader" + subtitle.
/// Compact (Library, Settings): 112 px, blurred and darker, with the page title.
class AppHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool compact;
  final Widget? trailing;

  const AppHeader({super.key, required this.title, this.subtitle, this.compact = false, this.trailing});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final image = context.select<ThemeProvider, ImageProvider>((t) => t.headerImage);
    final height = compact ? 112.0 : 196.0;
    final top = MediaQuery.paddingOf(context).top;

    Widget picture = Image(image: image, fit: BoxFit.cover, gaplessPlayback: true);
    if (compact) {
      picture = ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6), child: picture);
    }

    return SizedBox(
      height: height + top,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(child: picture),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  c.background.withValues(alpha: compact ? 0.55 : 0.05),
                  c.background.withValues(alpha: compact ? 0.75 : 0.35),
                  c.background,
                ],
                stops: const [0, 0.55, 1],
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: compact ? 12 : 18,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: compact ? theme.textTheme.headlineSmall : theme.textTheme.headlineMedium),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: theme.textTheme.bodyMedium?.copyWith(color: c.textMuted)),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
