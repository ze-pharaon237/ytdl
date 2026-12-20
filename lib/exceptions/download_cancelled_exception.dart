/// The user stopped the download (Cancel button). Not an error: the download
/// ends with the status "cancelled" and nothing is left in the folder.
class DownloadCancelledException implements Exception {
  const DownloadCancelledException();

  @override
  String toString() => 'Download cancelled';
}
