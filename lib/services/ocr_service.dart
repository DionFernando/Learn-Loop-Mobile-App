import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// On-device text recognition with Google ML Kit. Works offline.
class OcrService {
  final TextRecognizer _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  /// Reads the text in the image at [imagePath].
  /// Each ML Kit block (roughly a paragraph) is separated by a blank line.
  Future<String> extractText(String imagePath) async {
    final result = await _recognizer.processImage(InputImage.fromFilePath(imagePath));
    final paragraphs = result.blocks
        .map((block) => block.lines.map((line) => line.text.trim()).join('\n'))
        .where((p) => p.trim().isNotEmpty);
    return clean(paragraphs.join('\n\n'));
  }

  /// Removes stray spaces and repeated blank lines.
  static String clean(String raw) {
    return raw
        .replaceAll('\r', '')
        .replaceAll(RegExp(r'[ \t]+\n'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  Future<void> dispose() => _recognizer.close();
}
