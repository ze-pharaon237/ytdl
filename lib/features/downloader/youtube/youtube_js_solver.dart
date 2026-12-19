import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;
// The solver interface is not exported by youtube_explode_dart 3.1.0.
// ignore: implementation_imports
import 'package:youtube_explode_dart/src/reverse_engineering/challenges/js_challenge.dart';
import 'package:yt_downloader/services/log_service.dart';

/// Solves the JavaScript challenges of YouTube stream URLs (`n` and signature).
///
/// The challenge functions are in YouTube's player script, so they need a real
/// JavaScript engine: here a headless WebView running yt-dlp's EJS solver
/// (assets/ejs, see the README there). youtube_explode_dart only ships a
/// solver based on Deno, which cannot run on Android.
///
/// The WebView is started on the first call and closed by [dispose].
class YoutubeJsSolver extends BaseJSChallengeSolver {
  static const _tag = 'YouTube';
  static const _libAsset = 'assets/ejs/yt.solver.lib.min.js';
  static const _coreAsset = 'assets/ejs/yt.solver.core.min.js';

  /// EJS needs `require` for its bundled parser and generator (meriyah,
  /// astring), and `jsc.default` is its entry point. The player is parsed once,
  /// then its preprocessed form is kept in the page for the next calls.
  static const _glue = '''
Object.assign(globalThis, lib);
var require = function (name) { return lib[name]; };
''';
  static const _helper = '''
var __ytdlPlayers = {};
function __ytdlSolve(url, player, requests) {
  try {
    var pre = __ytdlPlayers[url];
    var input = pre
      ? { type: 'preprocessed', preprocessed_player: pre, requests: requests }
      : { type: 'player', player: player, requests: requests, output_preprocessed: true };
    var result = jsc.default(input);
    if (result.preprocessed_player) {
      __ytdlPlayers[url] = result.preprocessed_player;
      delete result.preprocessed_player;
    }
    return JSON.stringify(result);
  } catch (e) {
    return JSON.stringify({ type: 'error', error: String(e && e.stack || e) });
  }
}
''';

  /// Called with a short description of each step, to show it on screen.
  final void Function(String step) onStep;

  HeadlessInAppWebView? _webView;
  Future<InAppWebViewController>? _controller;
  final _playersInPage = <String>{};
  final _cache = <(String, JSChallengeType, String), String>{};

  YoutubeJsSolver({required this.onStep});

  @override
  Future<Map<String, String?>> solveBulk(
      String playerUrl, Map<JSChallengeType, List<String>> requests) async {
    final results = <String, String?>{};
    final todo = <JSChallengeType, List<String>>{};
    requests.forEach((type, challenges) {
      for (final challenge in challenges) {
        final cached = _cache[(playerUrl, type, challenge)];
        if (cached != null) {
          results[challenge] = cached;
        } else {
          (todo[type] ??= []).add(challenge);
        }
      }
    });
    if (todo.isEmpty) return results;

    final controller = await (_controller ??= _start());

    String? player;
    if (!_playersInPage.contains(playerUrl)) {
      onStep('YouTube: downloading the player script');
      LogService.d(_tag, 'Downloading player $playerUrl');
      final response = await http.get(Uri.parse(playerUrl));
      if (response.statusCode != 200) {
        throw Exception('Player download failed: HTTP ${response.statusCode} ($playerUrl)');
      }
      player = response.body;
      LogService.d(_tag, 'Player downloaded (${player.length} chars)');
    }

    final count = todo.values.fold<int>(0, (sum, list) => sum + list.length);
    onStep('YouTube: solving $count JS challenge(s)${player != null ? ' (first run, slower)' : ''}');
    final encodedRequests = [
      for (final entry in todo.entries) {'type': entry.key.name, 'challenges': entry.value},
    ];
    final watch = Stopwatch()..start();
    final raw = await controller.evaluateJavascript(
        source: '__ytdlSolve(${jsonEncode(playerUrl)}, ${jsonEncode(player)}, ${jsonEncode(encodedRequests)})');
    if (raw is! String) {
      throw Exception('JS solver returned no result ($raw)');
    }
    final data = jsonDecode(raw) as Map<String, dynamic>;
    if (data['type'] != 'result') {
      throw Exception('JS solver failed: ${data['error'] ?? data['type']}');
    }
    _playersInPage.add(playerUrl);

    final types = todo.keys.toList();
    final responses = data['responses'] as List;
    for (var i = 0; i < responses.length && i < types.length; i++) {
      final response = responses[i] as Map<String, dynamic>;
      if (response['type'] != 'result') {
        LogService.w(_tag, 'JS solver could not solve ${types[i].name}: ${response['error']}');
        continue;
      }
      (response['data'] as Map<String, dynamic>).forEach((challenge, solved) {
        results[challenge] = solved as String?;
        if (solved != null) _cache[(playerUrl, types[i], challenge)] = solved;
      });
    }
    LogService.d(_tag,
        'Solved ${results.length} challenge(s) in ${watch.elapsedMilliseconds} ms: ${todo.map((t, c) => MapEntry(t.name, c.length))}');
    return results;
  }

  @override
  Future<String> solve(String playerUrl, JSChallengeType type, String challenge) async {
    final solved = (await solveBulk(playerUrl, {type: [challenge]}))[challenge];
    if (solved == null) throw Exception('Challenge ${type.name} "$challenge" not solved');
    return solved;
  }

  /// Starts the headless WebView and loads EJS in it.
  Future<InAppWebViewController> _start() async {
    onStep('YouTube: starting the JS solver');
    final watch = Stopwatch()..start();
    final lib = await rootBundle.loadString(_libAsset);
    final core = await rootBundle.loadString(_coreAsset);

    final loaded = Completer<InAppWebViewController>();
    _webView = HeadlessInAppWebView(
      initialData: InAppWebViewInitialData(data: '<!DOCTYPE html><html><body></body></html>'),
      initialSettings: InAppWebViewSettings(isInspectable: kDebugMode),
      onLoadStop: (controller, url) {
        if (!loaded.isCompleted) loaded.complete(controller);
      },
      onConsoleMessage: (controller, message) => LogService.d(_tag, 'JS solver console: ${message.message}'),
    );
    await _webView!.run();
    final controller = await loaded.future.timeout(const Duration(seconds: 20),
        onTimeout: () => throw TimeoutException('JS solver WebView did not load'));

    await controller.evaluateJavascript(source: '$lib\n$_glue\n$core\n$_helper\ntrue;');
    final ready = await controller.evaluateJavascript(
        source: 'typeof jsc === "object" && typeof jsc.default === "function" && typeof __ytdlSolve === "function"');
    if (ready != true) {
      throw StateError('EJS did not load in the WebView (check: $ready)');
    }
    LogService.d(_tag, 'JS solver ready in ${watch.elapsedMilliseconds} ms');
    return controller;
  }

  @override
  void dispose() {
    _webView?.dispose();
    _webView = null;
    _controller = null;
    _playersInPage.clear();
  }
}
