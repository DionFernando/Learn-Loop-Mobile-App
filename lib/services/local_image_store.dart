import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Keeps copies of note photos in the app's private storage on the phone.
/// Images are never uploaded; this keeps personal notes on the device.
class LocalImageStore {
  LocalImageStore._();

  /// Copies the picked image into the app folder and returns the new path.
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

  /// Deletes a stored image, ignoring files that are already gone.
  static Future<void> deleteQuietly(String? path) async {
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Not critical: a leftover file only uses a little space.
    }
  }
}
