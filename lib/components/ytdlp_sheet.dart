import 'package:flutter/material.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/ytdlp_release.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/ytdlp_release_service.dart';
import 'package:yt_downloader/services/ytdlp_service.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';
import 'package:yt_downloader/utils/tools.dart';

/// Bottom panel: installed yt-dlp version, latest stable and nightly ones,
/// and installs the one the user picks. Nothing is installed without a tap.
class YtDlpSheet extends StatefulWidget {
  const YtDlpSheet({super.key});

  /// Opens the panel; returns the installed version when it is closed (null if unknown).
  static Future<String?> show(BuildContext context) => showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const YtDlpSheet(),
      );

  @override
  State<YtDlpSheet> createState() => _YtDlpSheetState();
}

class _YtDlpSheetState extends State<YtDlpSheet> {
  static const _tag = 'yt-dlp';

  String? _installed;
  String? _installedError;
  final Map<YtDlpChannel, YtDlpRelease> _latest = {};
  final Map<YtDlpChannel, String> _latestErrors = {};
  YtDlpChannel? _installing;
  String? _installMessage;

  @override
  void initState() {
    super.initState();
    _loadInstalled();
    for (final channel in YtDlpChannel.values) {
      _loadLatest(channel);
    }
  }

  Future<void> _loadInstalled() async {
    try {
      final version = await YtDlpService.version();
      if (mounted) setState(() => _installed = version);
    } catch (e, stack) {
      LogService.w(_tag, 'Cannot read the installed version', error: e, stack: stack);
      if (mounted) setState(() => _installedError = e.toString());
    }
  }

  Future<void> _loadLatest(YtDlpChannel channel) async {
    try {
      final release = await YtDlpReleaseService.latest(channel);
      if (mounted) setState(() => _latest[channel] = release);
    } catch (e) {
      if (mounted) setState(() => _latestErrors[channel] = e.toString());
    }
  }

  Future<void> _install(YtDlpChannel channel) async {
    setState(() {
      _installing = channel;
      _installMessage = null;
    });
    String message;
    try {
      final status = await YtDlpService.update(channel);
      message = status == 'ALREADY_UP_TO_DATE'
          ? '${channel.label} version already installed'
          : '${channel.label} version installed';
      await _loadInstalled();
    } catch (e, stack) {
      LogService.e(_tag, 'Install of the ${channel.label} version failed', error: e, stack: stack);
      message = 'Install failed: $e';
    }
    if (mounted) {
      setState(() {
        _installing = null;
        _installMessage = message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final busy = _installing != null;

    return PopScope(
      canPop: !busy,
      onPopInvokedWithResult: (didPop, _) {},
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('yt-dlp', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text('Downloads YouTube videos. An old version can fail on YouTube.', style: AppText.muted(context)),
              const SizedBox(height: 16),
              _row(
                context,
                icon: Icons.check_circle_outline,
                title: 'Installed',
                value: _installedError ?? _installed ?? 'Reading…',
                error: _installedError != null,
              ),
              for (final channel in YtDlpChannel.values) _channelRow(context, channel, busy),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (busy) ...[
                      const SizedBox(height: 12),
                      Text('Installing the ${_installing!.label.toLowerCase()} version…', style: AppText.muted(context)),
                      const SizedBox(height: 8),
                      ClipRRect(borderRadius: BorderRadius.circular(99), child: const LinearProgressIndicator()),
                    ],
                    if (_installMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(_installMessage!, style: theme.textTheme.bodyMedium?.copyWith(color: c.accent)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: busy ? null : () => Navigator.of(context).pop(_installed),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _channelRow(BuildContext context, YtDlpChannel channel, bool busy) {
    final release = _latest[channel];
    final error = _latestErrors[channel];
    final String value;
    if (error != null) {
      value = 'Unavailable: $error';
    } else if (release == null) {
      value = 'Reading…';
    } else {
      final date = release.publishedAt == null ? '' : ' · ${formatDate(release.publishedAt!.toLocal()).split(' ').first}';
      value = '${release.version}$date';
    }
    final isInstalled = release != null && release.version == _installed;
    return _row(
      context,
      icon: channel == YtDlpChannel.stable ? Icons.verified_outlined : Icons.nightlight_outlined,
      title: 'Latest ${channel.label.toLowerCase()}',
      value: value,
      error: error != null,
      trailing: isInstalled
          ? Text('Installed', style: AppText.font(AppFonts.body, 13, FontWeight.w600, AppColors.of(context).success))
          : FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 16)),
              onPressed: busy || release == null ? null : () => _install(channel),
              child: const Text('Install'),
            ),
    );
  }

  Widget _row(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
    bool error = false,
    Widget? trailing,
  }) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: c.textMuted, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(value, style: AppText.mono(context, size: 12, color: error ? c.error : c.textMuted)),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }
}
