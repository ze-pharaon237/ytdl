import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yt_downloader/exceptions/directory_pick_exception.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/providers/video_provider.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/settings_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String? _downloadPath;
  LogLevel _minLogLevel = LogService.minLevel;

  @override
  void initState() {
    super.initState();
    _loadDownloadPath();
  }

  Future<void> _loadDownloadPath() async {
    final path = await SettingsService.getDownloadDirectoryPath();
    if (mounted) setState(() => _downloadPath = path);
  }

  Future<void> _changeDownloadPath() async {
    final String? path;
    try {
      path = await SettingsService.askdownloadDirectoryPath(title: 'Select destination directory');
    } on DirectoryPickException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    if (!mounted || path == null || path.isEmpty) return;
    setState(() => _downloadPath = path);
    context.read<VideoProvider>().reloadVideos();
  }

  Future<void> _changeMinLogLevel(LogLevel? level) async {
    if (level == null) return;
    setState(() => _minLogLevel = level);
    await SettingsService.setMinLogLevel(level);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          _buildSectionTitle(theme, 'Downloads'),
          ListTile(
            leading: Icon(Icons.folder, color: theme.iconTheme.color),
            title: const Text('Download directory'),
            subtitle: Text(
              _downloadPath == null || _downloadPath!.isEmpty ? 'Not set' : _downloadPath!,
              style: TextStyle(color: theme.textTheme.bodySmall?.color),
            ),
            trailing: Icon(Icons.edit, color: theme.iconTheme.color),
            onTap: _changeDownloadPath,
          ),
          const Divider(),
          _buildSectionTitle(theme, 'Logs'),
          ListTile(
            leading: Icon(Icons.filter_list, color: theme.iconTheme.color),
            title: const Text('Minimum log level'),
            subtitle: Text(
              'Lower levels are not recorded',
              style: TextStyle(color: theme.textTheme.bodySmall?.color),
            ),
            trailing: DropdownButton<LogLevel>(
              value: _minLogLevel,
              onChanged: _changeMinLogLevel,
              items: [
                for (final level in LogLevel.values) DropdownMenuItem(value: level, child: Text(level.label)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(ThemeData theme, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary),
      ),
    );
  }
}
