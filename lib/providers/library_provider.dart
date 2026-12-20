import 'dart:io';

import 'package:flutter/material.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/media_video.dart';
import 'package:yt_downloader/models/video_record.dart';
import 'package:yt_downloader/services/library_service.dart';
import 'package:yt_downloader/services/log_service.dart';
import 'package:yt_downloader/services/media_store_service.dart';

/// The downloaded videos and the history of downloads (library.json).
class LibraryProvider with ChangeNotifier {
  static const _tag = 'Library';

  List<VideoRecord> _records = [];

  /// Entries hidden while their deletion can still be undone.
  final Set<String> _hidden = {};
  bool _loaded = false;

  bool _importing = false;

  LibraryProvider() {
    refresh(ask: false);
  }

  bool get loaded => _loaded;

  /// Every entry, failures included, newest first.
  List<VideoRecord> get history => [
        for (final r in _records)
          if (!_hidden.contains(r.key)) r,
      ];

  /// The videos that are on the phone, newest first.
  List<VideoRecord> get videos => [
        for (final r in history)
          if (r.isOk) r,
      ];

  /// Key of the latest download, shown with a "NEW" badge.
  String? get newestKey {
    for (final r in videos) {
      if (r.site != VideoSite.other) return r.key;
    }
    return null;
  }

  bool get hasOther => videos.any((r) => r.site == VideoSite.other);

  int get totalSize => videos.fold(0, (sum, r) => sum + r.size);

  int sizeOf(VideoSite site) => videos.where((r) => r.site == site).fold(0, (sum, r) => sum + r.size);

  /// The video already downloaded from [site] with [videoId], if any.
  VideoRecord? findDownloaded(VideoSite site, String videoId) {
    for (final r in videos) {
      if (r.site == site && r.videoId == videoId) return r;
    }
    return null;
  }

  /// Reads library.json again. Videos whose file is gone (deleted outside the
  /// app) are dropped; failed downloads stay in the history.
  Future<void> reload() async {
    final records = await LibraryService.load();
    final kept = <VideoRecord>[];
    for (final r in records) {
      if (r.isOk && r.filePath.isNotEmpty && !await File(r.filePath).exists()) {
        LogService.i(_tag, 'Removed from the library, file gone: "${r.filePath}"');
        await LibraryService.deleteThumbnail(r);
        continue;
      }
      kept.add(r);
    }
    _records = kept;
    _loaded = true;
    notifyListeners();
    if (kept.length != records.length) await LibraryService.save(_records);
  }

  /// Reads library.json again, then adds the videos of Movies/YT Downloader
  /// that have no entry (moved there by hand). [ask]: may show Android's
  /// "Videos" permission request. [allowed] is false without that permission:
  /// only the videos saved by the app are then seen.
  Future<({int added, bool allowed})> refresh({required bool ask}) async {
    await reload();
    if (_importing) return (added: 0, allowed: true);
    _importing = true;
    try {
      return await _importFolder(ask: ask);
    } finally {
      _importing = false;
    }
  }

  Future<({int added, bool allowed})> _importFolder({required bool ask}) async {
    var allowed = false;
    final List<MediaVideo> found;
    try {
      allowed = await MediaStoreService.readAccess(ask: ask);
      found = await MediaStoreService.list();
    } catch (e, stack) {
      LogService.e(_tag, 'Cannot list ${MediaStoreService.folder}', error: e, stack: stack);
      return (added: 0, allowed: allowed);
    }
    final knownUris = {
      for (final r in _records)
        if (r.contentUri.isNotEmpty) r.contentUri
    };
    final knownPaths = {
      for (final r in _records)
        if (r.filePath.isNotEmpty) r.filePath
    };
    final now = DateTime.now().microsecondsSinceEpoch;
    final added = <(VideoRecord, MediaVideo)>[];
    for (final v in found) {
      if (knownUris.contains(v.uri) || knownPaths.contains(v.path)) continue;
      final dot = v.name.lastIndexOf('.');
      added.add((
        VideoRecord(
          key: '$now-${added.length}',
          videoId: v.uri,
          site: VideoSite.other,
          link: '',
          title: dot > 0 ? v.name.substring(0, dot) : v.name,
          channel: '',
          duration: v.duration,
          downloadedAt: v.addedAt,
          filePath: v.path,
          contentUri: v.uri,
          size: v.size,
          quality: '',
          thumbnailUrl: '',
          state: RecordState.ok,
        ),
        v,
      ));
    }
    if (added.isEmpty) return (added: 0, allowed: allowed);

    _records
      ..addAll(added.map((a) => a.$1))
      ..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
    notifyListeners();
    await LibraryService.save(_records);
    LogService.i(_tag, '${added.length} videos of ${MediaStoreService.folder} added to the library');

    // Thumbnails one by one, made by Android (the cover embedded in the MP4, else a frame).
    for (final (record, video) in added) {
      final path = await LibraryService.thumbnailPathFor(record.key);
      if (await MediaStoreService.thumbnail(video, path)) _replace(record.key, (r) => r.copyWith(thumbnailPath: path));
    }
    await LibraryService.save(_records);
    return (added: added.length, allowed: allowed);
  }

  /// Adds a download, then saves a copy of its thumbnail.
  Future<void> add(VideoRecord record) async {
    _records.insert(0, record);
    notifyListeners();
    await LibraryService.save(_records);
    LogService.i(_tag, 'Added "${record.title}" (${record.state.name})');

    final thumbnail = await LibraryService.saveThumbnail(record);
    if (thumbnail == null) return;
    _replace(record.key, (r) => r.copyWith(thumbnailPath: thumbnail));
    await LibraryService.save(_records);
  }

  void _replace(String key, VideoRecord Function(VideoRecord) change) {
    final i = _records.indexWhere((r) => r.key == key);
    if (i < 0) return;
    _records[i] = change(_records[i]);
    notifyListeners();
  }

  /// Hides [keys] at once; [restore] brings them back, [deleteHidden] deletes them for good.
  void hide(Iterable<String> keys) {
    _hidden.addAll(keys);
    notifyListeners();
  }

  void restore(Iterable<String> keys) {
    _hidden.removeAll(keys);
    notifyListeners();
  }

  /// Deletes the entries [keys], with their video file and thumbnail.
  /// When Android asks the user first (videos the app did not create) and the
  /// answer is no, the entries come back.
  Future<void> deleteHidden(Iterable<String> keys) async {
    final keySet = keys.toSet();
    final gone = _records.where((r) => keySet.contains(r.key)).toList();
    final files = gone.where((r) => r.isOk).toList();
    if (!await _deleteFiles(files)) {
      restore(keySet);
      return;
    }
    for (final r in gone) {
      await LibraryService.deleteThumbnail(r);
    }
    _records.removeWhere((r) => keySet.contains(r.key));
    _hidden.removeAll(keySet);
    notifyListeners();
    await LibraryService.save(_records);
  }

  /// False when the deletion was refused or failed (logged).
  Future<bool> _deleteFiles(List<VideoRecord> records) async {
    try {
      final uris = [
        for (final r in records)
          if (r.contentUri.isNotEmpty) r.contentUri
      ];
      if (!await MediaStoreService.delete(uris)) return false;
      // Saved without a MediaStore URI (rare): a plain file.
      for (final r in records.where((r) => r.contentUri.isEmpty)) {
        final file = File(r.filePath);
        if (await file.exists()) await file.delete();
      }
      return true;
    } catch (e, stack) {
      LogService.e(_tag, 'Cannot delete ${records.length} videos', error: e, stack: stack);
      return false;
    }
  }
}
