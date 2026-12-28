import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Non-medical, on-device supporting visual surface cues estimated from a
/// cropped face image (Redness, Acne/Blemish activity, and Dark Spots / Uneven
/// Tone), designed to complement the Skin Quiz in Module 1 of the proposal.
class VisualSkinCues {
  final int rednessScore; // 0..100
  final int blemishScore; // 0..100
  final int darkSpotScore; // 0..100
  final bool isTrainedModel;

  const VisualSkinCues({
    required this.rednessScore,
    required this.blemishScore,
    required this.darkSpotScore,
    this.isTrainedModel = false,
  });

  static String levelEn(int score) {
    if (score >= 65) return 'Notable';
    if (score >= 42) return 'Moderate';
    return 'Low';
  }

  static String levelMs(int score) {
    if (score >= 65) return 'Ketara';
    if (score >= 42) return 'Sederhana';
    return 'Rendah';
  }

  /// Supporting concern labels merged softly with the user's Skin Quiz profile.
  List<String> get detectedConcerns {
    final list = <String>[];
    if (rednessScore >= 45) list.add('Redness');
    if (blemishScore >= 45) list.add('Acne');
    if (darkSpotScore >= 45) list.add('Dark spots');
    return list;
  }

  Map<String, dynamic> toJson() => {
        'rednessScore': rednessScore,
        'blemishScore': blemishScore,
        'darkSpotScore': darkSpotScore,
        if (isTrainedModel) 'isTrainedModel': true,
      };

  factory VisualSkinCues.fromJson(Map<String, dynamic> json) => VisualSkinCues(
        rednessScore: (json['rednessScore'] as num?)?.round().clamp(0, 100) ?? 0,
        blemishScore: (json['blemishScore'] as num?)?.round().clamp(0, 100) ?? 0,
        darkSpotScore:
            (json['darkSpotScore'] as num?)?.round().clamp(0, 100) ?? 0,
        isTrainedModel: json['isTrainedModel'] == true,
      );
}

/// Pure-Dart 100% on-device visual surface cue estimator (works identically on
/// Android APK, iOS Safari, and Desktop Web without cloud photo upload).
class VisualSkinCueAnalyzer {
  static Future<VisualSkinCues> analyze(Uint8List imageBytes) async {
    if (imageBytes.isEmpty) {
      return const VisualSkinCues(
        rednessScore: 18,
        blemishScore: 15,
        darkSpotScore: 16,
      );
    }
    if (kIsWeb) {
      return _analyzeSync(imageBytes);
    }
    return compute(_analyzeSync, imageBytes);
  }

  static VisualSkinCues analyzeSync(Uint8List imageBytes) =>
      _analyzeSync(imageBytes);

  static VisualSkinCues _analyzeSync(Uint8List imageBytes) {
    final decoded = img.decodeImage(imageBytes);
    if (decoded == null) {
      return const VisualSkinCues(
        rednessScore: 20,
        blemishScore: 16,
        darkSpotScore: 18,
      );
    }

    var base = img.bakeOrientation(decoded);
    const dim = 160;
    base = img.copyResize(base, width: dim, height: dim);

    final n = dim * dim;
    final lum = Float32List(n);
    final ery = Float32List(n);
    final isSkin = Uint8List(n);

    final skinLums = <double>[];
    final skinErys = <double>[];

    // 1. Central facial ROI skin mask via YCbCr skin-tone probability
    //    (focuses on forehead, cheeks, nose bridge & chin; excludes hair/background/eyes)
    for (var y = 0; y < dim; y++) {
      final ny = (y / dim - 0.50).abs();
      for (var x = 0; x < dim; x++) {
        final nx = (x / dim - 0.50).abs();
        final idx = y * dim + x;
        final p = base.getPixel(x, y);
        final r = p.r.toDouble();
        final g = p.g.toDouble();
        final b = p.b.toDouble();

        final yLum = 0.299 * r + 0.587 * g + 0.114 * b;
        final cb = 128.0 - 0.168736 * r - 0.331264 * g + 0.5 * b;
        final cr = 128.0 + 0.5 * r - 0.418688 * g - 0.081312 * b;

        // Erythema / redness proxy: excess red relative to green & blue
        final erythema = r - (0.55 * g + 0.45 * b);

        lum[idx] = yLum;
        ery[idx] = erythema;

        final inFaceEllipse = (nx * nx) / (0.38 * 0.38) + (ny * ny) / (0.42 * 0.42) <= 1.0;
        final looksLikeSkin = yLum > 52 &&
            yLum < 245 &&
            cb >= 74 &&
            cb <= 134 &&
            cr >= 127 &&
            cr <= 185;

        if (inFaceEllipse && looksLikeSkin) {
          isSkin[idx] = 1;
          skinLums.add(yLum);
          skinErys.add(erythema);
        }
      }
    }

    // Fallback: if lighting is unusual and very few skin pixels matched, sample central box
    if (skinLums.length < 150) {
      skinLums.clear();
      skinErys.clear();
      for (var y = 36; y < dim - 36; y++) {
        for (var x = 36; x < dim - 36; x++) {
          final idx = y * dim + x;
          if (lum[idx] > 42 && lum[idx] < 246) {
            isSkin[idx] = 1;
            skinLums.add(lum[idx]);
            skinErys.add(ery[idx]);
          }
        }
      }
    }

    if (skinLums.isEmpty) {
      return const VisualSkinCues(
        rednessScore: 20,
        blemishScore: 16,
        darkSpotScore: 18,
      );
    }

    skinLums.sort();
    skinErys.sort();
    final medianLum = skinLums[skinLums.length ~/ 2];
    final medianEry = skinErys[skinErys.length ~/ 2];
    final p85Ery = skinErys[(skinErys.length * 0.85).floor().clamp(0, skinErys.length - 1)];

    // 2. Compute Redness, Blemish/Acne local clusters, and Dark-Spot luminance dips
    var skinCount = 0;
    var flushedCount = 0;
    var blemishCount = 0;
    var darkSpotCount = 0;
    double eryExcessSum = 0;

    for (var y = 4; y < dim - 4; y++) {
      for (var x = 4; x < dim - 4; x++) {
        final idx = y * dim + x;
        if (isSkin[idx] == 0) continue;
        skinCount++;

        final curEry = ery[idx];
        final curLum = lum[idx];

        // Global + localized redness excess
        final eryAboveBase = math.max(0.0, curEry - 34.0);
        eryExcessSum += eryAboveBase;
        if (curEry > medianEry + 11.0 || curEry > 54.0) {
          flushedCount++;
        }

        // Local 9x9 ring average (radius 4) to isolate spots vs smooth shading
        double ringLum = 0;
        double ringEry = 0;
        var ringN = 0;
        for (var dy = -4; dy <= 4; dy += 4) {
          for (var dx = -4; dx <= 4; dx += 4) {
            if (dx == 0 && dy == 0) continue;
            final nIdx = (y + dy) * dim + (x + dx);
            if (isSkin[nIdx] == 1) {
              ringLum += lum[nIdx];
              ringEry += ery[nIdx];
              ringN++;
            }
          }
        }

        if (ringN >= 4) {
          final avgRingLum = ringLum / ringN;
          final avgRingEry = ringEry / ringN;

          // Localized inflammatory blemish / acne spot: noticeably redder + slightly darker than immediate surrounding skin
          final localRedSpike = curEry - avgRingEry;
          final localLumDrop = avgRingLum - curLum;
          if ((localRedSpike > 9.5 && localLumDrop > 4.0) ||
              (localRedSpike > 14.0)) {
            blemishCount++;
          }

          // Localized dark spot / hyperpigmentation patch: darker than both immediate ring and facial median
          if (localLumDrop > 11.0 && curLum < medianLum - 12.0) {
            darkSpotCount++;
          }
        }
      }
    }

    if (skinCount == 0) {
      return const VisualSkinCues(
        rednessScore: 20,
        blemishScore: 16,
        darkSpotScore: 18,
      );
    }

    final meanEryExcess = eryExcessSum / skinCount;
    final flushedRatio = flushedCount / skinCount;
    final blemishRatio = blemishCount / skinCount;
    final darkSpotRatio = darkSpotCount / skinCount;

    // Calibrated 0..100 visual index curves (smooth, realistic, non-alarmist)
    final rawRedness =
        (meanEryExcess * 1.45) + (flushedRatio * 145.0) + math.max(0.0, (p85Ery - 42.0) * 0.65);
    final rawBlemish = (blemishRatio * 880.0) + (flushedRatio * 18.0);
    final rawDarkSpot = darkSpotRatio * 760.0;

    return VisualSkinCues(
      rednessScore: rawRedness.round().clamp(8, 92),
      blemishScore: rawBlemish.round().clamp(6, 90),
      darkSpotScore: rawDarkSpot.round().clamp(6, 90),
    );
  }
}
