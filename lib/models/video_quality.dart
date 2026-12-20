/// A resolution that can be downloaded, with its estimated size.
class VideoQuality {
  final int height;
  /// Video + sound, in bytes; null when YouTube does not tell it.
  final int? size;

  const VideoQuality(this.height, this.size);

  String get label => '${height}p';
}
