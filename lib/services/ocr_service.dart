import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OcrService {
  final TextRecognizer _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  Future<String> extractText(String imagePath) async {
    final result = await _recognizer.processImage(InputImage.fromFilePath(imagePath));
    final paragraphs = result.blocks
        .map((block) => block.lines.map((line) => line.text.trim()).join('\n'))
        .where((p) => p.trim().isNotEmpty);
    return clean(paragraphs.join('\n\n'));
  }

  static String clean(String raw) {
    return raw
        .replaceAll('\r', '')
        .replaceAll(RegExp(r'[ \t]+\n'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  Future<void> dispose() => _recognizer.close();
}
