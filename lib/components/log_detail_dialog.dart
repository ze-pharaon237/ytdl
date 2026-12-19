import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yt_downloader/components/log_level_badge.dart';
import 'package:yt_downloader/models/log_entry.dart';

class LogDetailDialog {
  static void show(BuildContext context, LogEntry entry) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            spacing: 10,
            children: [
              LogLevelBadgeWidget(level: entry.level),
              Expanded(child: Text(entry.source, overflow: TextOverflow.ellipsis)),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: SelectableText(
                entry.fullText,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: entry.fullText));
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Log copied')));
                }
              },
              child: const Text('Copy'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
}
