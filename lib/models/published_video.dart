/// A video saved by MediaStore into Movies/YT Downloader.
class PublishedVideo {
  /// content://media/… ; empty if Android did not give one (Android 9 and below, rarely).
  final String uri;
  /// Real file path (MediaStore may have renamed it: "title (1).mp4").
  final String path;
  final int size;

  const PublishedVideo({required this.uri, required this.path, required this.size});

  factory PublishedVideo.fromMap(Map<Object?, Object?> map) => PublishedVideo(
        uri: map['uri'] as String? ?? '',
        path: map['path'] as String? ?? '',
        size: (map['size'] as num?)?.toInt() ?? 0,
      );
}
