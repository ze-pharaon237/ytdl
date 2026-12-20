import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:yt_downloader/models/video_record.dart';
import 'package:yt_downloader/services/log_service.dart';

/// The library: one JSON file in the app's private folder (`files/library.json`),
/// with a copy of each thumbnail next to it (`files/thumbnails/`).
class LibraryService {
  static const _tag = 'Library';
  static const _version = 1;

  static Future<Directory> _dir() => getApplicationSupportDirectory();

  static Future<File> _file() async => File(p.join((await _dir()).path, 'library.json'));

  /// Every entry, newest first. Empty when there is no file yet or it cannot
  /// be read (logged: the broken file is kept aside as library.json.bad).
  static Future<List<VideoRecord>> load() async {
    final file = await _file();
    try {
      if (!await file.exists()) return [];
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final records = [
        for (final entry in json['videos'] as List<dynamic>? ?? const [])
          VideoRecord.fromJson(entry as Map<String, dynamic>),
      ]..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
      LogService.d(_tag, '${records.length} entries loaded');
      return records;
    } catch (e, stack) {
      LogService.e(_tag, 'Cannot read "${file.path}", starting with an empty library', error: e, stack: stack);
      try {
        await file.rename('${file.path}.bad');
      } catch (_) {
        // Nothing more to do: the next save overwrites it.
      }
      return [];
    }
  }

  /// Writes every entry. Written to a temporary file then renamed, so that a
  /// crash in the middle never leaves a half-written library.
  static Future<void> save(List<VideoRecord> records) async {
    final file = await _file();
    final temp = File('${file.path}.tmp');
    try {
      await temp.writeAsString(
        jsonEncode({'version': _version, 'videos': [for (final r in records) r.toJson()]}),
        flush: true,
      );
      await temp.rename(file.path);
    } catch (e, stack) {
      LogService.e(_tag, 'Cannot save the library', error: e, stack: stack);
    }
  }

  /// Copies the thumbnail of [record] into the private folder. Returns its path,
  /// or null when there is none or it cannot be fetched (logged).
  static Future<String?> saveThumbnail(VideoRecord record) async {
    if (record.thumbnailUrl.isEmpty) return null;
    try {
      final response = await http.get(Uri.parse(record.thumbnailUrl)).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final dir = Directory(p.join((await _dir()).path, 'thumbnails'));
      await dir.create(recursive: true);
      final file = File(p.join(dir.path, '${record.key}.img'));
      await file.writeAsBytes(response.bodyBytes, flush: true);
      return file.path;
    } catch (e, stack) {
      LogService.w(_tag, 'Cannot save the thumbnail of "${record.title}"', error: e, stack: stack);
      return null;
    }
  }

  /// Where the thumbnail of the entry [key] is made when there is no remote one.
  static Future<String> thumbnailPathFor(String key) async =>
      p.join((await _dir()).path, 'thumbnails', '$key.jpg');

  static Future<void> deleteThumbnail(VideoRecord record) async {
    if (record.thumbnailPath.isEmpty) return;
    try {
      final file = File(record.thumbnailPath);
      if (await file.exists()) await file.delete();
    } catch (e, stack) {
      LogService.w(_tag, 'Cannot delete the thumbnail "${record.thumbnailPath}"', error: e, stack: stack);
    }
  }
}
