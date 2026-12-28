import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

@JS('skinaiRunOcrWeb')
external JSPromise<JSString> _skinaiRunOcrWeb(JSString dataUrl);

/// On-device Web OCR powered by Tesseract.js (WebAssembly) inside the browser.
/// Zero bottle photos are uploaded to any external server.
class BottleOcrService {
  bool get isNativeOcrSupported => true;

  Future<String> extractText({
    String? filePath,
    Uint8List? imageBytes,
  }) async {
    if (imageBytes == null || imageBytes.isEmpty) return '';
    final b64 = base64Encode(imageBytes);
    final dataUrl = 'data:image/jpeg;base64,$b64';
    final jsRes = await _skinaiRunOcrWeb(dataUrl.toJS).toDart;
    final decoded = jsonDecode(jsRes.toDart) as Map<String, dynamic>;
    final text = decoded['text']?.toString().trim() ?? '';
    return text;
  }

  Future<String> extractTextFromPath(String imagePath) async => '';

  Future<void> dispose() async {}
}
