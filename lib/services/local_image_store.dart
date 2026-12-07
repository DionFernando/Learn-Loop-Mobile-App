import 'dart:io';

import 'package:path_provider/path_provider.dart';

class LocalImageStore {
  LocalImageStore._();

  static Future<String> saveCopy(String sourcePath) async {
    final docs = await getApplicationDocumentsDirectory();
    final folder = Directory('${docs.path}/note_pages');
    if (!await folder.exists()) await folder.create(recursive: true);

    final fileName = sourcePath.split(RegExp(r'[\\/]')).last;
    final dot = fileName.lastIndexOf('.');
    final ext = dot >= 0 ? fileName.substring(dot) : '.jpg';
    final target = '${folder.path}/${DateTime.now().microsecondsSinceEpoch}$ext';

    await File(sourcePath).copy(target);
    return target;
  }

  static Future<void> deleteQuietly(String? path) async {
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      
    }
  }
}
