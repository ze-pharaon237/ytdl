import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yt_downloader/components/log_list_item.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/providers/log_provider.dart';

class LogsPage extends StatefulWidget {
  const LogsPage({super.key});

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: context.read<LogProvider>().query);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<LogProvider>();
    final entries = provider.entries;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Logs'),
        actions: [
          IconButton(
            tooltip: 'Clear logs',
            icon: const Icon(Icons.delete_sweep),
            onPressed: provider.total == 0 ? null : () => _confirmClear(provider),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search',
                isDense: true,
                prefixIcon: Icon(Icons.search, color: theme.iconTheme.color),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: Icon(Icons.clear, color: theme.iconTheme.color),
                        onPressed: () {
                          _searchController.clear();
                          provider.setQuery('');
                        },
                      ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onChanged: provider.setQuery,
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              spacing: 6,
              children: [
                for (final level in LogLevel.values)
                  FilterChip(
                    label: Text(level.label),
                    selected: provider.isLevelVisible(level),
                    onSelected: (_) => provider.toggleLevel(level),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
              '${entries.length} / ${provider.total} entries',
              style: TextStyle(fontSize: 12, color: theme.textTheme.bodySmall?.color),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: Text('No logs', style: TextStyle(color: theme.textTheme.bodyLarge?.color)),
                  )
                : ListView.separated(
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) => LogListItemWidget(entry: entries[index]),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClear(LogProvider provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear logs'),
        content: const Text('Delete all logs? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Yes')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('No')),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.clear();
    }
  }
}
