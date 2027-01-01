import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'bottle_match_helper.dart';

@JS('skinaiRunOcrWeb')
external JSPromise<JSString> _skinaiRunOcrWeb(JSString dataUrl);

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

/// On-device Web OCR powered by Tesseract.js (WebAssembly) inside the browser.
/// Zero bottle photos are uploaded to any external server.
class BottleOcrService {
  bool get isNativeOcrSupported => true;

  static String _detectMime(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  Future<BottleOcrOutcome> extractWithQuality({
    String? filePath,
    Uint8List? imageBytes,
  }) async {
    if (imageBytes == null || imageBytes.isEmpty) {
      return const BottleOcrOutcome(text: '');
    }
    final mime = _detectMime(imageBytes);
    final b64 = base64Encode(imageBytes);
    final dataUrl = 'data:$mime;base64,$b64';
    final jsRes = await _skinaiRunOcrWeb(dataUrl.toJS).toDart;
    final decoded = jsonDecode(jsRes.toDart) as Map<String, dynamic>;
    final text = decoded['text']?.toString().trim() ?? '';
    final err = decoded['error']?.toString();
    BottleImageQuality? quality;
    final rawQ = decoded['quality'];
    if (rawQ is Map) {
      quality = BottleImageQuality(
        isTooDark: rawQ['isTooDark'] == true,
        isOverexposed: rawQ['isOverexposed'] == true,
        isLowContrast: rawQ['isLowContrast'] == true,
      );
    }
    return BottleOcrOutcome(text: text, quality: quality, error: err);
  }

  Future<String> extractText({
    String? filePath,
    Uint8List? imageBytes,
  }) async {
    final res = await extractWithQuality(
      filePath: filePath,
      imageBytes: imageBytes,
    );
    return res.text;
  }

  Future<String> extractTextFromPath(String imagePath) async => '';

  Future<void> dispose() async {}
}
