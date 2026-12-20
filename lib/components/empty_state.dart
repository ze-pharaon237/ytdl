import 'package:flutter/material.dart';
import 'package:yt_downloader/theme/app_colors.dart';

/// Line drawing (a screen with a play sign) with a title and a hint.
class EmptyState extends StatelessWidget {
  final String title;
  final String hint;

  const EmptyState({super.key, required this.title, required this.hint});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(size: const Size(96, 72), painter: _ScreenPainter(c.accent)),
          const SizedBox(height: 18),
          Text(title, style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(hint, style: theme.textTheme.bodyMedium?.copyWith(color: c.textMuted), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _ScreenPainter extends CustomPainter {
  final Color color;

  _ScreenPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final screen = RRect.fromRectAndRadius(Rect.fromLTWH(4, 4, size.width - 8, size.height - 20), const Radius.circular(10));
    final foot = Path()
      ..moveTo(size.width * 0.36, size.height - 4)
      ..lineTo(size.width * 0.64, size.height - 4);
    final cx = size.width / 2, cy = (size.height - 16) / 2 + 2;
    final play = Path()
      ..moveTo(cx - 8, cy - 11)
      ..lineTo(cx + 12, cy)
      ..lineTo(cx - 8, cy + 11)
      ..close();

    for (final paint in [glow, line]) {
      canvas.drawRRect(screen, paint);
      canvas.drawPath(foot, paint);
      canvas.drawPath(play, paint);
    }
  }

  @override
  bool shouldRepaint(_ScreenPainter old) => old.color != color;
}
