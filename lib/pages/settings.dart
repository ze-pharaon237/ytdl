import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yt_downloader/components/app_header.dart';
import 'package:yt_downloader/components/app_snack_bar.dart';
import 'package:yt_downloader/components/settings_group.dart';
import 'package:yt_downloader/components/ytdlp_sheet.dart';
import 'package:yt_downloader/exceptions/directory_pick_exception.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/ytdlp_release.dart';
import 'package:yt_downloader/pages/header_crop.dart';
import 'package:yt_downloader/pages/logs.dart';
import 'package:yt_downloader/providers/theme_provider.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/settings_service.dart';
import 'package:yt_downloader/services/ytdlp_service.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';

/// Settings tab: Appearance, Downloads, yt-dlp, Advanced.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String? _downloadPath;
  int _defaultQuality = 1080;
  LogLevel _minLogLevel = LogService.minLevel;
  String? _ytDlpVersion;

  @override
  void initState() {
    super.initState();
    _load();
    _loadYtDlpVersion();
  }

  Future<void> _load() async {
    final path = await SettingsService.getDownloadDirectoryPath();
    final quality = await SettingsService.getDefaultQuality();
    if (mounted) {
      setState(() {
        _downloadPath = path;
        _defaultQuality = quality;
      });
    }
  }

  Future<void> _loadYtDlpVersion() async {
    String version;
    try {
      version = await YtDlpService.version();
    } catch (e, stack) {
      LogService.w('Settings', 'Cannot read the yt-dlp version', error: e, stack: stack);
      version = 'Unknown';
    }
    if (mounted) setState(() => _ytDlpVersion = version);
  }

  Future<void> _openYtDlp() async {
    final installed = await YtDlpSheet.show(context);
    if (mounted && installed != null) setState(() => _ytDlpVersion = installed);
  }

  Future<void> _changeDownloadPath() async {
    final String? path;
    try {
      path = await SettingsService.askdownloadDirectoryPath(title: 'Select destination directory');
    } on DirectoryPickException catch (e) {
      if (mounted) AppSnackBar.show(context, e.message, kind: SnackKind.error);
      return;
    }
    if (!mounted || path == null || path.isEmpty) return;
    setState(() => _downloadPath = path);
  }

  Future<void> _changeHeader() async {
    final theme = context.read<ThemeProvider>();
    final FilePickerResult? picked;
    try {
      picked = await FilePicker.platform.pickFiles(type: FileType.image);
    } catch (e, stack) {
      LogService.w('Settings', 'Image picker failed', error: e, stack: stack);
      if (mounted) AppSnackBar.show(context, 'Cannot open the gallery', kind: SnackKind.error);
      return;
    }
    final path = picked?.files.single.path;
    if (path == null || !mounted) return;
    final bytes = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute(builder: (_) => HeaderCropPage(imagePath: path)),
    );
    if (bytes != null) await theme.setHeader(bytes);
  }

  Future<void> _setDefaultQuality(int height) async {
    setState(() => _defaultQuality = height);
    await SettingsService.setDefaultQuality(height);
  }

  Future<void> _changeMinLogLevel(LogLevel? level) async {
    if (level == null) return;
    setState(() => _minLogLevel = level);
    await SettingsService.setMinLogLevel(level);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = context.watch<ThemeProvider>();

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const AppHeader(title: 'Settings', compact: true),
        SettingsGroup(
          title: 'Appearance',
          children: [
            SettingsRow(
              icon: Icons.image_outlined,
              title: 'Header image',
              subtitle: theme.hasCustomHeader ? 'Your picture' : 'Default',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image(image: theme.headerImage, width: 56, height: 32, fit: BoxFit.cover),
                  ),
                  const SizedBox(width: 4),
                  if (theme.hasCustomHeader)
                    IconButton(
                      tooltip: 'Back to the default image',
                      icon: Icon(Icons.restart_alt_rounded, color: c.textMuted),
                      onPressed: () => theme.setHeader(null),
                    ),
                  TextButton(onPressed: _changeHeader, child: const Text('Change')),
                ],
              ),
            ),
            SettingsRow(
              icon: Icons.palette_outlined,
              title: 'Colors from the header',
              subtitle: 'Accent color taken from the image',
              trailing: Switch(value: theme.colorsFromHeader, onChanged: theme.setColorsFromHeader),
              onTap: () => theme.setColorsFromHeader(!theme.colorsFromHeader),
            ),
            SettingsRow(
              icon: Icons.contrast_rounded,
              title: 'Theme',
              below: SizedBox(
                width: double.infinity,
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                    ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
                  ],
                  selected: {theme.mode},
                  onSelectionChanged: (s) => theme.setMode(s.first),
                ),
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Downloads',
          children: [
            SettingsRow(
              icon: Icons.folder_outlined,
              title: 'Folder',
              subtitle: _downloadPath == null || _downloadPath!.isEmpty ? 'Not set' : _downloadPath!,
              trailing: Icon(Icons.chevron_right_rounded, color: c.textMuted),
              onTap: _changeDownloadPath,
            ),
            SettingsRow(
              icon: Icons.high_quality_outlined,
              title: 'Default quality',
              subtitle: 'YouTube: the best one up to it',
              below: Wrap(
                spacing: 8,
                children: [
                  for (final h in SettingsService.defaultQualityChoices)
                    ChoiceChip(
                      label: Text('${h}p'),
                      selected: _defaultQuality == h,
                      onSelected: (_) => _setDefaultQuality(h),
                    ),
                ],
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: 'yt-dlp',
          children: [
            SettingsRow(
              icon: Icons.system_update_alt_rounded,
              title: 'Version',
              subtitle: _ytDlpVersion == null
                  ? 'Reading…'
                  : _ytDlpVersion == 'Unknown'
                      ? 'Unknown'
                      : '$_ytDlpVersion · ${YtDlpRelease.channelOf(_ytDlpVersion!).label.toLowerCase()}',
              trailing: Icon(Icons.chevron_right_rounded, color: c.textMuted),
              onTap: _openYtDlp,
            ),
          ],
        ),
        SettingsGroup(
          title: 'Advanced',
          children: [
            SettingsRow(
              icon: Icons.receipt_long_outlined,
              title: 'Logs',
              trailing: Icon(Icons.chevron_right_rounded, color: c.textMuted),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LogsPage())),
            ),
            SettingsRow(
              icon: Icons.filter_list_rounded,
              title: 'Minimum log level',
              subtitle: 'Lower levels are not recorded',
              trailing: DropdownButton<LogLevel>(
                value: _minLogLevel,
                underline: const SizedBox.shrink(),
                style: AppText.mono(context, size: 12),
                dropdownColor: c.card,
                onChanged: _changeMinLogLevel,
                items: [
                  for (final level in LogLevel.values) DropdownMenuItem(value: level, child: Text(level.label)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 120),
      ],
    );
  }
}
