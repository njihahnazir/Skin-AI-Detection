import 'visual_skin_cue_analyzer.dart';

export 'visual_skin_cue_analyzer.dart';

class SkinTypePrediction {
  final String skinType;
  final double confidence;
  final Map<String, double> probabilities;
  final VisualSkinCues? visualCues;

  const SkinTypePrediction({
    required this.skinType,
    required this.confidence,
    required this.probabilities,
    this.visualCues,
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
