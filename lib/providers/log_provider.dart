import 'dart:async';

import 'package:flutter/material.dart';
import 'package:yt_downloader/models/enum.dart';
import 'package:yt_downloader/models/log_entry.dart';
import 'package:yt_downloader/services/log_service.dart';

class LogProvider with ChangeNotifier {
  final Set<LogLevel> _visibleLevels = LogLevel.values.toSet();
  String _query = '';
  late final StreamSubscription<void> _subscription;

  LogProvider() {
    _subscription = LogService.changes.listen((_) => notifyListeners());
  }

  String get query => _query;
  int get total => LogService.entries.length;

  bool isLevelVisible(LogLevel level) => _visibleLevels.contains(level);

  /// Entries matching the level filter and the search, newest first.
  List<LogEntry> get entries {
    final query = _query.toLowerCase();
    return LogService.entries.reversed
        .where((entry) => _visibleLevels.contains(entry.level))
        .where((entry) =>
            query.isEmpty ||
            entry.message.toLowerCase().contains(query) ||
            entry.source.toLowerCase().contains(query) ||
            (entry.error?.toLowerCase().contains(query) ?? false))
        .toList();
  }

  void toggleLevel(LogLevel level) {
    if (!_visibleLevels.remove(level)) {
      _visibleLevels.add(level);
    }
    notifyListeners();
  }

  void setQuery(String query) {
    _query = query.trim();
    notifyListeners();
  }

  Future<void> clear() => LogService.clear();

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
