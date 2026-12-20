import 'package:flutter/material.dart';
import 'package:yt_downloader/theme/app_colors.dart';

enum SnackKind { info, success, error }

/// Floating message at the bottom, rounded, with a border in the color of its kind.
class AppSnackBar {
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason> show(
    BuildContext context,
    String message, {
    SnackKind kind = SnackKind.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    final c = AppColors.of(context);
    final color = switch (kind) {
      SnackKind.info => c.accent,
      SnackKind.success => c.success,
      SnackKind.error => c.error,
    };
    final icon = switch (kind) {
      SnackKind.info => Icons.info_outline,
      SnackKind.success => Icons.check_circle_outline,
      SnackKind.error => Icons.error_outline,
    };
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    return messenger.showSnackBar(
      SnackBar(
        duration: duration,
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color.withValues(alpha: 0.7)),
        ),
        content: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        action: actionLabel == null
            ? null
            : SnackBarAction(label: actionLabel, textColor: color, onPressed: onAction ?? () {}),
      ),
    );
  }
}
