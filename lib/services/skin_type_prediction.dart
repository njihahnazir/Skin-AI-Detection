class SkinTypePrediction {
  final String skinType;
  final double confidence;
  final Map<String, double> probabilities;

  const SkinTypePrediction({
    required this.skinType,
    required this.confidence,
    required this.probabilities,
  });
}

class FaceScanOutcome {
  final bool noFaceDetected;
  final String? savedImagePath;
  final SkinTypePrediction? prediction;

  const FaceScanOutcome({
    this.noFaceDetected = false,
    this.savedImagePath,
    this.prediction,
  });
}
