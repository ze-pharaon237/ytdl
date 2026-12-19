import 'package:flutter/material.dart';
import 'package:yt_downloader/components/log_detail_dialog.dart';
import 'package:yt_downloader/components/log_level_badge.dart';
import 'package:yt_downloader/models/log_entry.dart';
import 'package:yt_downloader/utils/tools.dart';

class LogListItemWidget extends StatelessWidget {
  final LogEntry entry;

  const LogListItemWidget({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListTile(
      dense: true,
      leading: LogLevelBadgeWidget(level: entry.level),
      title: Text(
        entry.summary,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: theme.textTheme.bodyLarge?.color),
      ),
      subtitle: Text(
        '${formatDate(entry.time)} · ${entry.source}',
        style: TextStyle(fontSize: 11, color: theme.textTheme.bodySmall?.color),
      ),
      trailing: entry.hasDetails ? Icon(Icons.chevron_right, color: theme.iconTheme.color) : null,
      onTap: () => LogDetailDialog.show(context, entry),
    );
  }
}
