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

  Future<FaceScanOutcome> analyzePhoto({
    String? filePath,
    Uint8List? imageBytes,
    void Function(int stage)? onStageChanged,
  }) async {
    if (imageBytes == null || imageBytes.isEmpty) {
      throw Exception('Unable to read image bytes on web.');
    }

    onStageChanged?.call(2);
    final b64 = base64Encode(imageBytes);
    final dataUrl = 'data:image/jpeg;base64,$b64';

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

    VisualSkinCues visualCues;
    final rawCues = decoded['concernsCues'];
    if (rawCues is Map) {
      visualCues = VisualSkinCues.fromJson(Map<String, dynamic>.from(rawCues));
    } else {
      visualCues = await VisualSkinCueAnalyzer.analyze(imageBytes);
    }

    final prediction = SkinTypePrediction(
      skinType: decoded['skinType']?.toString() ?? 'Combination',
      confidence: (decoded['confidence'] as num?)?.toDouble() ?? 0.0,
      probabilities: probs,
      visualCues: visualCues,
    );

    final previewDataUrl =
        decoded['previewDataUrl']?.toString() ?? dataUrl;

    return FaceScanOutcome(
      noFaceDetected: false,
      savedImagePath: previewDataUrl,
      prediction: prediction,
    );
  }

  Future<void> dispose() async {}
}
