import 'package:flutter/material.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/ytdlp_release.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/ytdlp_release_service.dart';
import 'package:yt_downloader/services/ytdlp_service.dart';
import 'package:yt_downloader/utils/tools.dart';

/// Shows the installed yt-dlp version and the latest stable and nightly ones,
/// and installs the one the user picks. Nothing is installed without a tap.
///
/// Pops with the installed version (null if it could not be read).
class YtDlpUpdateDialog extends StatefulWidget {
  const YtDlpUpdateDialog({super.key});

  @override
  State<YtDlpUpdateDialog> createState() => _YtDlpUpdateDialogState();
}

class _YtDlpUpdateDialogState extends State<YtDlpUpdateDialog> {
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
    final theme = Theme.of(context);
    final busy = _installing != null;

    return AlertDialog(
      title: const Text('yt-dlp'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.check_circle_outline),
            title: const Text('Installed'),
            subtitle: Text(_installedError ?? _installed ?? 'Reading…'),
          ),
          for (final channel in YtDlpChannel.values) _buildChannel(theme, channel, busy),
          if (busy) ...[
            const SizedBox(height: 8),
            Text('Installing the ${_installing!.label} version…'),
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
          if (_installMessage != null) ...[
            const SizedBox(height: 8),
            Text(_installMessage!, style: TextStyle(color: theme.colorScheme.primary)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(_installed),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _buildChannel(ThemeData theme, YtDlpChannel channel, bool busy) {
    final release = _latest[channel];
    final error = _latestErrors[channel];
    final String subtitle;
    if (error != null) {
      subtitle = 'Unavailable: $error';
    } else if (release == null) {
      subtitle = 'Reading…';
    } else {
      final date = release.publishedAt == null ? '' : ' (${formatDate(release.publishedAt!.toLocal()).split(' ').first})';
      subtitle = '${release.version}$date';
    }
    final isInstalled = release != null && release.version == _installed;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(channel == YtDlpChannel.stable ? Icons.verified_outlined : Icons.nightlight_outlined),
      title: Text('Latest ${channel.label.toLowerCase()}'),
      subtitle: Text(subtitle, style: error == null ? null : TextStyle(color: theme.colorScheme.error)),
      trailing: isInstalled
          ? const Text('Installed')
          : TextButton(
              onPressed: busy || release == null ? null : () => _install(channel),
              child: const Text('Install'),
            ),
    );
  }
}
