import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yt_downloader/components/animations/motion.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';

class GlowNavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const GlowNavItem(this.icon, this.selectedIcon, this.label);
}

/// Bottom tab bar: translucent blurred background, the current tab in
/// accent with a glowing pill behind its icon.
class GlowNavBar extends StatelessWidget {
  final List<GlowNavItem> items;
  final int current;
  final ValueChanged<int> onSelected;

  const GlowNavBar({super.key, required this.items, required this.current, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final duration = Motion.of(context, Motion.medium);
    final bottom = MediaQuery.paddingOf(context).bottom;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: EdgeInsets.only(top: 8, bottom: 8 + bottom),
          decoration: BoxDecoration(
            color: c.background.withValues(alpha: 0.72),
            border: Border(top: BorderSide(color: c.lineFaint)),
          ),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: InkResponse(
                    onTap: () {
                      if (i != current) HapticFeedback.selectionClick();
                      onSelected(i);
                    },
                    radius: 40,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: duration,
                          curve: Curves.easeOutCubic,
                          width: i == current ? 60 : 40,
                          height: 30,
                          decoration: BoxDecoration(
                            color: i == current ? c.accent.withValues(alpha: 0.18) : Colors.transparent,
                            borderRadius: BorderRadius.circular(99),
                            boxShadow: i == current ? c.glow() : null,
                          ),
                          child: Icon(
                            i == current ? items[i].selectedIcon : items[i].icon,
                            size: 22,
                            color: i == current ? c.accent : c.textMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        AnimatedDefaultTextStyle(
                          duration: duration,
                          style: AppText.font(
                            AppFonts.body,
                            12,
                            i == current ? FontWeight.w700 : FontWeight.w500,
                            i == current ? c.accent : c.textMuted,
                          ),
                          child: Text(items[i].label),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
