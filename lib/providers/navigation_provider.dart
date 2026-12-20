import 'package:flutter/material.dart';

/// Tabs of the bottom bar.
enum AppTab { download, library, settings }

/// Current tab, and a link another tab asks the Download tab to search
/// ("Retry" in the history, shared link).
class NavigationProvider with ChangeNotifier {
  AppTab _tab = AppTab.download;
  String? _pendingLink;

  AppTab get tab => _tab;

  void goTo(AppTab tab) {
    if (_tab == tab) return;
    _tab = tab;
    notifyListeners();
  }

  /// Opens the Download tab and searches [link] there.
  void search(String link) {
    _pendingLink = link;
    _tab = AppTab.download;
    notifyListeners();
  }

  /// The link to search, once: null after the first call.
  String? takePendingLink() {
    final link = _pendingLink;
    _pendingLink = null;
    return link;
  }
}
