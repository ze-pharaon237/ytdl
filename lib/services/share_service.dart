import 'package:flutter/services.dart';
import 'package:yt_downloader/services/log_service.dart';

/// Talks to ShareActivity (android/.../ShareActivity.kt), which runs the share panel.
class ShareService {
  static const _channel = MethodChannel('ytdl/share');

  /// The text shared to the app (often a link with words around it).
  static Future<String?> sharedText() async {
    try {
      return await _channel.invokeMethod<String>('sharedText');
    } catch (e, stack) {
      LogService.e('Share', 'Cannot read the shared text', error: e, stack: stack);
      return null;
    }
  }

  /// Calls [onShared] when another text is shared while the panel is open.
  static void listen(void Function(String? text) onShared) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onShared') onShared(call.arguments as String?);
    });
  }

  /// Closes the panel: the app that shared shows again.
  static Future<void> close() => _channel.invokeMethod<void>('close');
}
