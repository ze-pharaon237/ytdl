import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:yt_downloader/theme/app_colors.dart';

/// Thumbnail of a video: the local copy when there is one, else the remote image,
/// else a film icon.
class VideoThumbnail extends StatelessWidget {
  final String localPath;
  final String url;
  final double iconSize;

  const VideoThumbnail({super.key, this.localPath = '', this.url = '', this.iconSize = 32});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final placeholder = Container(
      color: c.surface,
      alignment: Alignment.center,
      child: Icon(Icons.movie_outlined, size: iconSize, color: c.line),
    );
    if (localPath.isNotEmpty) {
      return Image.file(
        File(localPath),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => url.isEmpty ? placeholder : _network(placeholder),
      );
    }
    if (url.isNotEmpty) return _network(placeholder);
    return placeholder;
  }

  Widget _network(Widget placeholder) => CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        placeholder: (_, __) => placeholder,
        errorWidget: (_, __, ___) => placeholder,
      );
}
