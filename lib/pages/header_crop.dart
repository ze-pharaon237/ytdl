import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/theme/app_colors.dart';
import 'package:yt_downloader/theme/app_theme.dart';

/// Crops a picture for the header: pinch to zoom, drag to move, inside a
/// frame of the header's shape. Pops with the PNG bytes of the frame (null if
/// cancelled).
class HeaderCropPage extends StatefulWidget {
  final String imagePath;

  const HeaderCropPage({super.key, required this.imagePath});

  @override
  State<HeaderCropPage> createState() => _HeaderCropPageState();
}

class _HeaderCropPageState extends State<HeaderCropPage> {
  /// Height of the full header (see AppHeader).
  static const _headerHeight = 196.0;
  /// Width of the saved image, in pixels: sharp on any phone, small on disk.
  static const _outputWidth = 1440.0;

  final _frame = GlobalKey();
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final boundary = _frame.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: _outputWidth / boundary.size.width);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (!mounted) return;
      Navigator.of(context).pop(data!.buffer.asUint8List());
    } catch (e, stack) {
      LogService.e('Settings', 'Cannot crop the header image', error: e, stack: stack);
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Header image'),
        actions: [
          TextButton(onPressed: _saving ? null : _save, child: const Text('Save')),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('Pinch to zoom, drag to move', style: AppText.muted(context)),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              border: Border.symmetric(horizontal: BorderSide(color: c.accent, width: 1.4)),
              boxShadow: c.glow(),
            ),
            child: AspectRatio(
              aspectRatio: width / _headerHeight,
              child: ClipRect(
                child: RepaintBoundary(
                  key: _frame,
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 6,
                    child: SizedBox.expand(
                      child: Image.file(File(widget.imagePath), fit: BoxFit.cover),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}
