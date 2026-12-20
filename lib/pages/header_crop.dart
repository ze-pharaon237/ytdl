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
  final _transform = TransformationController();
  bool _saving = false;
  /// Size of the picture in pixels, once read.
  Size? _imageSize;
  /// Frame size the starting position was computed for (once).
  Size? _placedFor;

  @override
  void initState() {
    super.initState();
    _readSize();
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  Future<void> _readSize() async {
    try {
      final image = await decodeImageFromList(await File(widget.imagePath).readAsBytes());
      final size = Size(image.width.toDouble(), image.height.toDouble());
      image.dispose();
      if (mounted) setState(() => _imageSize = size);
    } catch (e, stack) {
      LogService.e('Settings', 'Cannot read the picture "${widget.imagePath}"', error: e, stack: stack);
      if (mounted) Navigator.of(context).pop();
    }
  }

  /// The whole picture, at its own proportions, just big enough to cover the
  /// frame: it can be dragged along its long side without zooming.
  static Size _coverSize(Size image, Size frame) {
    final scale = (frame.width / image.width) > (frame.height / image.height)
        ? frame.width / image.width
        : frame.height / image.height;
    return Size(image.width * scale, image.height * scale);
  }

  Widget _viewer(Size frame) {
    final child = _coverSize(_imageSize!, frame);
    if (_placedFor == null) {
      // Starts centered (set before the viewer exists, so nobody listens yet).
      _placedFor = frame;
      _transform.value = Matrix4.translationValues(
        -(child.width - frame.width) / 2,
        -(child.height - frame.height) / 2,
        0,
      );
    }
    return InteractiveViewer(
      transformationController: _transform,
      constrained: false,
      boundaryMargin: EdgeInsets.zero,
      minScale: 1,
      maxScale: 6,
      child: SizedBox(
        width: child.width,
        height: child.height,
        child: Image.file(File(widget.imagePath), fit: BoxFit.fill),
      ),
    );
  }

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
          TextButton(onPressed: _saving || _imageSize == null ? null : _save, child: const Text('Save')),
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
                  child: _imageSize == null
                      ? const Center(child: CircularProgressIndicator())
                      : LayoutBuilder(
                          builder: (context, constraints) => _viewer(constraints.biggest),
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
