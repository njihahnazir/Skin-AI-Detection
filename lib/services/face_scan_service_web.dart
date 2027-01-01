import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'skin_type_prediction.dart';

export 'skin_type_prediction.dart';

@JS('skinaiRunOnnxWeb')
external JSPromise<JSString> _skinaiRunOnnxWeb(JSString dataUrl);

/// Web / PWA FaceScanService running the exact same PyTorch-ONNX CNN model
/// (`skinai_skin_type_v2.onnx`) 100% on-device inside iPhone Safari, Android
/// Chrome, and Desktop browsers via ONNX Runtime Web (WebAssembly).
class FaceScanService {
  bool get isWebEngine => true;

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

  static Uint8List? _decodeDataUrlBytes(String? dataUrl) {
    if (dataUrl == null || !dataUrl.startsWith('data:image/')) return null;
    final comma = dataUrl.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(dataUrl.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  Future<FaceScanOutcome> analyzePhoto({
    String? filePath,
    Uint8List? imageBytes,
    void Function(int stage)? onStageChanged,
  }) async {
    if (imageBytes == null || imageBytes.isEmpty) {
      throw Exception('Unable to read image bytes on web.');
    }

    onStageChanged?.call(2);
    final mime = _detectMime(imageBytes);
    final b64 = base64Encode(imageBytes);
    final dataUrl = 'data:$mime;base64,$b64';

    onStageChanged?.call(3);
    final jsResult = await _skinaiRunOnnxWeb(dataUrl.toJS).toDart;
    final decoded = jsonDecode(jsResult.toDart) as Map<String, dynamic>;

    if (decoded['error'] != null) {
      throw Exception(decoded['error'].toString());
    }

    final rawProbs = decoded['probabilities'] as Map<String, dynamic>;
    final probs = <String, double>{};
    rawProbs.forEach((k, v) {
      if (v is num) probs[k] = v.toDouble();
    });

    final previewDataUrl = decoded['previewDataUrl']?.toString() ?? dataUrl;

    // Use the already-cropped 224x224 JPEG bytes (~8 KB) instead of raw 12MP
    // phone camera bytes so VisualSkinCueAnalyzer finishes in <20ms on mobile Web!
    VisualSkinCues visualCues;
    final rawCues = decoded['concernsCues'];
    if (rawCues is Map) {
      visualCues = VisualSkinCues.fromJson(Map<String, dynamic>.from(rawCues));
    } else {
      final compactBytes = _decodeDataUrlBytes(previewDataUrl) ?? imageBytes;
      visualCues = await VisualSkinCueAnalyzer.analyze(compactBytes);
    }

    final prediction = SkinTypePrediction(
      skinType: decoded['skinType']?.toString() ?? 'Combination',
      confidence: (decoded['confidence'] as num?)?.toDouble() ?? 0.0,
      probabilities: probs,
      visualCues: visualCues,
    );

    return FaceScanOutcome(
      noFaceDetected: false,
      savedImagePath: previewDataUrl,
      prediction: prediction,
    );
  }

  Future<void> dispose() async {}
}
