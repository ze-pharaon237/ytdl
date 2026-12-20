/// A video found in Movies/YT Downloader by MediaStore.
class MediaVideo {
  final String uri;
  final String path;
  /// File name, with its extension.
  final String name;
  final int size;
  /// In seconds, 0 when unknown.
  final int duration;
  final DateTime addedAt;

  const MediaVideo({
    required this.uri,
    required this.path,
    required this.name,
    required this.size,
    required this.duration,
    required this.addedAt,
  });

  factory MediaVideo.fromMap(Map<Object?, Object?> map) => MediaVideo(
        uri: map['uri'] as String? ?? '',
        path: map['path'] as String? ?? '',
        name: map['name'] as String? ?? '',
        size: (map['size'] as num?)?.toInt() ?? 0,
        duration: ((map['durationMs'] as num?)?.toInt() ?? 0) ~/ 1000,
        addedAt: DateTime.fromMillisecondsSinceEpoch(((map['dateAdded'] as num?)?.toInt() ?? 0) * 1000),
      );
}
