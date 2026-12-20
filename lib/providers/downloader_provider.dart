import 'package:flutter/material.dart';
import 'package:yt_downloader/models/common_video.dart';
import 'package:yt_downloader/models/enum.dart';

class DownloaderProvider with ChangeNotifier {
  int _counter = 0;
  double _progress = 0;
  String _partLabel = '';
  int? _selectedHeight;
  bool _isLoading = false;
  DownloaderStatus _status = DownloaderStatus.pending;
  String _lastDownloadPath = '';
  String _lastContentUri = '';
  int _lastDownloadSize = 0;
  CommonVideo? _lastVideo;
  String _statusDetail = '';
  Future<void> Function()? _cancelAction;

  /// Download progress in percent.
  int get counter => _counter;
  /// Download progress in percent, with decimals (0 when unknown).
  double get progress => _progress;
  /// What is being downloaded: "video 1/2 · 1080p", "audio 2/2"… Empty when unknown.
  String get partLabel => _partLabel;
  /// Resolution picked for the download (YouTube), null for the best one.
  int? get selectedHeight => _selectedHeight;
  bool get isLoading => _isLoading;
  DownloaderStatus get status => _status;
  /// Current step of the search or download. Unlike [status], it is kept when
  /// the download fails, to show where it stopped. Reset by [init].
  String get statusDetail => _statusDetail;
  CommonVideo? get lastVideo => _lastVideo;
  String get lastDownloadPath => _lastDownloadPath;
  /// MediaStore URI of the last saved video (content://…).
  String get lastContentUri => _lastContentUri;
  int get lastDownloadSize => _lastDownloadSize;
  /// A download is running and can be stopped by [cancel].
  bool get canCancel => _cancelAction != null && _isLoading;

  /// Set by DownloaderService for the time of a download.
  void setCancelAction(Future<void> Function()? action) {
    _cancelAction = action;
    notifyListeners();
  }

  /// Stops the running download, if any.
  Future<void> cancel() async {
    final action = _cancelAction;
    _cancelAction = null;
    notifyListeners();
    await action?.call();
  }

  void init() {
    _lastVideo = null;
    _lastDownloadPath = "";
    _lastContentUri = '';
    _lastDownloadSize = 0;
    _progress = 0;
    _partLabel = '';
    _updateState(
      counter: 0,
      isLoading: false,
      status: DownloaderStatus.pending,
      statusDetail: '',
    );
  }

  void setStatusSearching() => _updateState(status: DownloaderStatus.searching);
  void setStatusSearchingComplete() => _updateState(status: DownloaderStatus.searchingComplete, statusDetail: '');
  void setStatusGetVideo() => _updateState(status: DownloaderStatus.getVideo);
  void setStatusDownloading() => _updateState(status: DownloaderStatus.downloading);
  void setStatusComplete() => _updateState(status: DownloaderStatus.complete, statusDetail: '');
  void setStatusFailed() => _updateState(status: DownloaderStatus.failed);
  void setStatusCancelled() => _updateState(status: DownloaderStatus.cancelled);

  void setStatusDetail(String detail) => _updateState(statusDetail: detail);

  void selectHeight(int? height) {
    _selectedHeight = height;
    notifyListeners();
  }

  void setPartLabel(String label) {
    _partLabel = label;
    notifyListeners();
  }

  void startLoading() => _updateState(isLoading: true);
  void stopLoading() => _updateState(isLoading: false);

  void updateDownloadCounter(int value, int max) {
    // max is 0 when the server does not give the size.
    _counter = max > 0 ? (value * 100) ~/ max : 0;
    _progress = max > 0 ? value * 100 / max : 0;
    _updateState(
      status: DownloaderStatus.downloading,
      statusDetail: max > 0 ? 'Downloading: ${_mb(value)} / ${_mb(max)} MB' : 'Downloading: ${_mb(value)} MB',
    );
  }

  /// Progress given in percent (yt-dlp), with the text to show under the status.
  void updateDownloadProgress(double percent, String detail) {
    _progress = percent.clamp(0, 100).toDouble();
    _updateState(
      counter: percent.clamp(0, 100).round(),
      status: DownloaderStatus.downloading,
      statusDetail: detail,
    );
  }

  static String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  void setLastDownload(String path, {String uri = '', int size = 0}) {
    _lastDownloadPath = path;
    _lastContentUri = uri;
    _lastDownloadSize = size;
    notifyListeners();
  }

  void setLastVideo(CommonVideo vid) {
    _lastVideo = vid;
    notifyListeners();
  }

  void _updateState({
    int? counter,
    bool? isLoading,
    DownloaderStatus? status,
    String? statusDetail,
  }) {
    _counter = counter ?? _counter;
    _isLoading = isLoading ?? _isLoading;
    _status = status ?? _status;
    _statusDetail = statusDetail ?? _statusDetail;
    notifyListeners();
  }
}
