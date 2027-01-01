import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';

import 'bottle_match_helper.dart';

class BottleOcrOutcome {
  final String text;
  final BottleImageQuality? quality;
  final String? error;

  const BottleOcrOutcome({
    required this.text,
    this.quality,
    this.error,
  });
}

class BottleOcrService {
  final TextRecognizer _recognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  bool get isNativeOcrSupported => true;

  Future<BottleOcrOutcome> extractWithQuality({
    String? filePath,
    Uint8List? imageBytes,
  }) async {
    final quality = (imageBytes != null && imageBytes.isNotEmpty)
        ? BottleMatchHelper.assessImageQuality(imageBytes)
        : null;
    final text = await extractText(
      filePath: filePath,
      imageBytes: imageBytes,
    );
    return BottleOcrOutcome(text: text, quality: quality);
  }

  /// Runs 100% offline Google ML Kit OCR on a captured bottle label image.
  Future<String> extractText({
    String? filePath,
    Uint8List? imageBytes,
  }) async {
    if (filePath != null && filePath.isNotEmpty && File(filePath).existsSync()) {
      return extractTextFromPath(filePath);
    }
    if (imageBytes != null && imageBytes.isNotEmpty) {
      final tmpDir = await getTemporaryDirectory();
      final tmpFile = File(
        '${tmpDir.path}/bottle_ocr_${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      await tmpFile.writeAsBytes(imageBytes, flush: true);
      try {
        return await extractTextFromPath(tmpFile.path);
      } finally {
        if (await tmpFile.exists()) {
          await tmpFile.delete();
        }
      }
    }
    return '';
  }

  Future<String> extractTextFromPath(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognized = await _recognizer.processImage(inputImage);
    return recognized.text.trim();
  }

  Future<void> dispose() async {
    await _recognizer.close();
  }
}
