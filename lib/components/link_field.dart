import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yt_downloader/components/animations/motion.dart';
import 'package:yt_downloader/components/animations/pop_in.dart';
import 'package:yt_downloader/components/animations/shake.dart';
import 'package:yt_downloader/components/site_badge.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/services/downloader_service.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';

/// "VIDEO LINK" field with Paste / ✕, the site pill once the link is known,
/// and the square search button. A link the app does not know shakes the field.
class LinkField extends StatefulWidget {
  final TextEditingController controller;
  /// A search is running: the button shows a wheel and nothing can be typed.
  final bool busy;
  final ValueChanged<String> onSearch;

  const LinkField({super.key, required this.controller, required this.busy, required this.onSearch});

  @override
  State<LinkField> createState() => _LinkFieldState();
}

class _LinkFieldState extends State<LinkField> {
  final _focus = FocusNode();
  final _shake = ShakeController();
  VideoSite? _site;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
    _focus.addListener(() => setState(() {}));
    _site = DownloaderService.siteOf(widget.controller.text);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    _focus.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _onText() {
    final site = DownloaderService.siteOf(widget.controller.text);
    if (site != _site || _error != null) {
      setState(() {
        _site = site;
        _error = null;
      });
    } else {
      setState(() {}); // Paste ↔ ✕
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) return;
    widget.controller.text = DownloaderService.findLink(text) ?? text;
    widget.controller.selection = TextSelection.collapsed(offset: widget.controller.text.length);
  }

  void _submit() {
    if (widget.busy) return;
    final link = widget.controller.text.trim();
    if (_site == null) {
      HapticFeedback.mediumImpact();
      _shake.shake();
      setState(() => _error = link.isEmpty ? 'Paste a YouTube or TikTok link' : 'Not a YouTube or TikTok video link');
      return;
    }
    HapticFeedback.lightImpact();
    _focus.unfocus();
    widget.onSearch(link);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final ready = _site != null && !widget.busy;
    final focused = _focus.hasFocus;
    final empty = widget.controller.text.isEmpty;
    final borderColor = _error != null ? c.error : (focused ? c.accent : c.line);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('VIDEO LINK', style: AppText.label(context)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Shake(
                controller: _shake,
                child: AnimatedContainer(
                  duration: Motion.of(context, Motion.fast),
                  height: 52,
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(AppRadius.field),
                    border: Border.all(color: borderColor, width: focused ? 1.4 : 1),
                    boxShadow: focused ? c.glow(borderColor) : null,
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 14),
                      Icon(Icons.link_rounded, size: 20, color: focused ? c.accent : c.textMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: widget.controller,
                          focusNode: _focus,
                          enabled: !widget.busy,
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _submit(),
                          style: Theme.of(context).textTheme.bodyMedium,
                          decoration: const InputDecoration(
                            hintText: 'youtube.com/… or tiktok.com/…',
                            filled: false,
                            isCollapsed: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                          ),
                        ),
                      ),
                      PopIn(
                        visible: _site != null,
                        child: _site == null ? const SizedBox.shrink() : SiteBadge(site: _site!),
                      ),
                      if (empty)
                        TextButton(onPressed: widget.busy ? null : _paste, child: const Text('Paste'))
                      else
                        IconButton(
                          tooltip: 'Clear',
                          onPressed: widget.busy ? null : widget.controller.clear,
                          icon: Icon(Icons.close_rounded, size: 20, color: c.textMuted),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _SearchButton(ready: ready, busy: widget.busy, onPressed: _submit),
          ],
        ),
        AnimatedSize(
          duration: Motion.of(context, Motion.fast),
          alignment: Alignment.topLeft,
          child: _error == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Text(_error!, style: AppText.font(AppFonts.body, 12, FontWeight.w500, c.error)),
                ),
        ),
      ],
    );
  }
}

/// Square button: grey until the link is known, accent with a glow then,
/// a wheel during the search.
class _SearchButton extends StatelessWidget {
  final bool ready;
  final bool busy;
  final VoidCallback onPressed;

  const _SearchButton({required this.ready, required this.busy, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return AnimatedContainer(
      duration: Motion.of(context, Motion.medium),
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: ready ? c.accent : c.surface,
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(color: ready ? c.accent : c.line),
        boxShadow: ready ? c.glow() : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.field),
          onTap: busy ? null : onPressed,
          child: Center(
            child: busy
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: c.accent),
                  )
                : Icon(Icons.search_rounded, color: ready ? c.onAccent : c.textMuted),
          ),
        ),
      ),
    );
  }
}
