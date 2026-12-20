import 'package:open_file/open_file.dart';
import 'package:yt_downloader/services/log_service.dart';

class FileService {
  static const _tag = 'Files';

  static Future<OpenResult> launchVideo(String path) async {
    final result = await OpenFile.open(path);
    if (result.type != ResultType.done) {
      LogService.w(_tag, 'Cannot open "$path": ${result.type.name} ${result.message}');
    }
    return result;
  }
}
