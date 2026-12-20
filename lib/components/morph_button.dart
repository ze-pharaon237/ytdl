import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yt_downloader/components/animations/motion.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';

enum MorphState {
  /// "⬇ Download 1080p", accent with a glow.
  ready,
  /// Started, no percentage yet.
  preparing,
  /// Filling up with the percentage.
  progress,
  /// "✓ Saved", green.
  done,
  /// Red outline, tap to retry.
  failed,
}

/// The main button of the result card, which changes shape with the download:
/// ready → progress (filling, percentage, part, Cancel) → Saved.
/// It shrinks to 96 % under the finger, with a small vibration.
class MorphButton extends StatefulWidget {
  final MorphState state;
  final String label;
  /// 0 to 100.
  final double progress;
  /// Under the button during the download ("video 1/2 · 1080p").
  final String detail;
  final VoidCallback? onPressed;
  final VoidCallback? onCancel;

  const MorphButton({
    super.key,
    required this.state,
    required this.label,
    this.progress = 0,
    this.detail = '',
    this.onPressed,
    this.onCancel,
  });

  @override
  State<MorphButton> createState() => _MorphButtonState();
}

class _MorphButtonState extends State<MorphButton> {
  bool _down = false;

  bool get _tappable =>
      widget.onPressed != null &&
      (widget.state == MorphState.ready || widget.state == MorphState.done || widget.state == MorphState.failed);

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final state = widget.state;
    final running = state == MorphState.preparing || state == MorphState.progress;
    final duration = Motion.of(context, Motion.medium);

    final Color background = switch (state) {
      MorphState.ready => c.accent,
      MorphState.done => c.successButton,
      MorphState.failed => c.errorBackground,
      _ => c.surface,
    };
    final Color border = switch (state) {
      MorphState.done => c.successButton,
      MorphState.failed => c.error,
      _ => c.accent,
    };

    final button = GestureDetector(
      onTapDown: _tappable ? (_) => setState(() => _down = true) : null,
      onTapCancel: _tappable ? () => setState(() => _down = false) : null,
      onTapUp: _tappable ? (_) => setState(() => _down = false) : null,
      onTap: _tappable
          ? () {
              HapticFeedback.lightImpact();
              widget.onPressed!();
            }
          : null,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: Motion.of(context, Motion.fast),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          height: 54,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppRadius.field),
            border: Border.all(color: border, width: running ? 1.4 : 1),
            boxShadow: state == MorphState.ready || running ? c.glow() : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (running)
                Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedFractionallySizedBox(
                    duration: duration,
                    widthFactor: state == MorphState.progress ? (widget.progress / 100).clamp(0, 1) : 0,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [
                          c.accent.withValues(alpha: 0.18),
                          c.accent.withValues(alpha: 0.38),
                        ]),
                      ),
                    ),
                  ),
                ),
              if (state == MorphState.preparing)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: LinearProgressIndicator(minHeight: 2, backgroundColor: Colors.transparent, color: c.accent),
                ),
              Center(
                child: AnimatedSwitcher(
                  duration: Motion.of(context, Motion.fast),
                  child: _content(context, c),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Column(
      children: [
        button,
        AnimatedSize(
          duration: duration,
          child: running
              ? Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.detail,
                          style: AppText.mono(context, size: 12, color: c.textMuted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: widget.onCancel,
                        style: TextButton.styleFrom(foregroundColor: c.error),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        label: const Text('Cancel'),
                      ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _content(BuildContext context, AppColors c) {
    TextStyle style(Color color) => AppText.font(AppFonts.body, 15, FontWeight.w700, color);
    switch (widget.state) {
      case MorphState.ready:
        return Row(
          key: const ValueKey('ready'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.download_rounded, color: c.onAccent, size: 20),
            const SizedBox(width: 8),
            Text(widget.label, style: style(c.onAccent)),
          ],
        );
      case MorphState.preparing:
        return Text('Starting…', key: const ValueKey('preparing'), style: style(c.text));
      case MorphState.progress:
        return Text(
          '${widget.progress.toStringAsFixed(widget.progress < 10 ? 1 : 0)} %',
          key: const ValueKey('progress'),
          style: AppText.mono(context, size: 16, weight: FontWeight.w700),
        );
      case MorphState.done:
        return Row(
          key: const ValueKey('done'),
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text('Saved', style: style(Colors.white)),
          ],
        );
      case MorphState.failed:
        return Row(
          key: const ValueKey('failed'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.refresh_rounded, color: c.error, size: 20),
            const SizedBox(width: 8),
            Text('Retry', style: style(c.error)),
          ],
        );
    }
  }
}
