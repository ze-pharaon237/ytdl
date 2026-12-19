import 'package:flutter/material.dart';
import 'package:yt_downloader/models/enum.dart';

class LogLevelBadgeWidget extends StatelessWidget {
  final LogLevel level;

  const LogLevelBadgeWidget({super.key, required this.level});

  static Color colorOf(LogLevel level, ThemeData theme) => switch (level) {
        LogLevel.debug => Colors.grey,
        LogLevel.info => Colors.lightBlue,
        LogLevel.warning => Colors.orange,
        LogLevel.error => theme.colorScheme.error,
      };

  @override
  Widget build(BuildContext context) {
    final color = colorOf(level, Theme.of(context));

    return Container(
      width: 64,
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        level.label,
        textAlign: TextAlign.center,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }
}
