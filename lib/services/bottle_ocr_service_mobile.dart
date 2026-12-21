import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class BottleOcrService {
  final TextRecognizer _recognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  bool get isNativeOcrSupported => true;

  /// Runs 100% offline Google ML Kit OCR on a captured bottle label image path.
  Future<String> extractTextFromPath(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognized = await _recognizer.processImage(inputImage);
    return recognized.text.trim();
  }

  Future<void> dispose() async {
    await _recognizer.close();
  }
}
