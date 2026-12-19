import 'package:youtube_explode_dart/youtube_explode_dart.dart';

/// YouTube API clients used to get the streams of a video, tried in order.
///
/// Only the `tv` and `mweb` clients still return the muxed stream (itag 18,
/// 360p, video + audio in one file) without a PO token. Its URL has an `n`
/// challenge that [YoutubeJsSolver] must solve, otherwise YouTube answers 403.
/// The android/ios clients return HD streams, but only as separate video and
/// audio files that are cut with a 403 after the first MB without a PO token.
///
/// YouTube rejects clients whose version gets too old: when a client starts
/// failing, update its version from yt-dlp (yt_dlp/extractor/youtube/_base.py).
abstract final class YoutubeClients {
  /// TV client of youtube_explode_dart 3.1.0 (version 7.20251105.10.00).
  static const tv = YoutubeApiClient.tv;

  static const _mwebVersion = '2.20250925.01.00';
  static const _mwebUserAgent =
      'Mozilla/5.0 (iPad; CPU OS 16_7_10 like Mac OS X) AppleWebKit/605.1.15 '
      '(KHTML, like Gecko) Version/16.6 Mobile/15E148 Safari/604.1,gzip(gfe)';

  /// Mobile web client. The one of youtube_explode_dart (2024) is outdated.
  static const mweb = YoutubeApiClient(
    {
      'context': {
        'client': {
          'clientName': 'MWEB',
          'clientVersion': _mwebVersion,
          'userAgent': _mwebUserAgent,
          'hl': 'en',
          'gl': 'US',
        },
      },
      'contentCheckOk': true,
      'racyCheckOk': true,
    },
    'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
    headers: {
      'X-YouTube-Client-Name': '2',
      'X-YouTube-Client-Version': _mwebVersion,
    },
  );

  /// Clients to try, in this order, with their name for the logs and the screen.
  static const forDownload = <(String, YoutubeApiClient)>[
    ('tv', tv),
    ('mweb', mweb),
  ];
}
