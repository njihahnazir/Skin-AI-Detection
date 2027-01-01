import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

class SkinForecastImages {
  final Uint8List todayBytes;
  final Uint8List routine5YearBytes;
  final Uint8List noRoutine5YearBytes;
  final int width;
  final int height;

  const SkinForecastImages({
    required this.todayBytes,
    required this.routine5YearBytes,
    required this.noRoutine5YearBytes,
    required this.width,
    required this.height,
  });
}

class SkinForecastMetric {
  final String labelEn;
  final String labelMs;
  final int currentScore;
  final int projected5YrScore;
  final String gainLabelEn;
  final String gainLabelMs;

  const SkinForecastMetric({
    required this.labelEn,
    required this.labelMs,
    required this.currentScore,
    required this.projected5YrScore,
    required this.gainLabelEn,
    required this.gainLabelMs,
  });
}

/// Pure-Dart, 100% on-device AI Skin-Mask Guided 5-Year Visual Simulator.
/// Works identically on Android APK, iOS Safari, and Desktop Web PWA without
/// uploading the user's face to any cloud server (100% PDPA-safe).
class SkinFutureSimulator {
  static Future<SkinForecastImages> simulate({
    required Uint8List sourceBytes,
    required String skinType,
  }) async {
    final request = _SimRequest(sourceBytes: sourceBytes, skinType: skinType);
    if (kIsWeb) {
      return _runSimulation(request);
    }
    return compute(_runSimulation, request);
  }

  static SkinForecastImages _runSimulation(_SimRequest req) {
    final decoded = img.decodeImage(req.sourceBytes);
    if (decoded == null) {
      throw StateError('Unable to decode face photo for 5-year simulation.');
    }

    // Fix EXIF orientation and resize cleanly for fast, crisp retina rendering
    var base = img.bakeOrientation(decoded);
    const maxDim = 420;
    if (base.width > maxDim || base.height > maxDim) {
      if (base.width >= base.height) {
        base = img.copyResize(base, width: maxDim);
      } else {
        base = img.copyResize(base, height: maxDim);
      }
    }

    final w = base.width;
    final h = base.height;
    final n = w * h;

    // 1. Extract RGB buffers + soft YCbCr skin-tone probability mask
    final rBuf = Float32List(n);
    final gBuf = Float32List(n);
    final bBuf = Float32List(n);
    final skinMask = Float32List(n);

    double skinRSum = 0, skinGSum = 0, skinBSum = 0, skinWeightSum = 0;

    for (var y = 0; y < h; y++) {
      // Gentle spatial prior: faces are usually near center-upper frame
      final ny = (y / h - 0.48).abs();
      for (var x = 0; x < w; x++) {
        final idx = y * w + x;
        final p = base.getPixel(x, y);
        final r = p.r.toDouble();
        final g = p.g.toDouble();
        final b = p.b.toDouble();
        rBuf[idx] = r;
        gBuf[idx] = g;
        bBuf[idx] = b;

        // YCbCr skin likelihood (works cleanly across fair, tan & deeper tones)
        final yLum = 0.299 * r + 0.587 * g + 0.114 * b;
        final cb = 128.0 - 0.168736 * r - 0.331264 * g + 0.5 * b;
        final cr = 128.0 + 0.5 * r - 0.418688 * g - 0.081312 * b;

        double m = 0.0;
        if (yLum > 42 && cb > 72 && cb < 132 && cr > 128 && cr < 180) {
          final cbScore = 1.0 - ((cb - 102.0).abs() / 30.0).clamp(0.0, 1.0);
          final crScore = 1.0 - ((cr - 151.0).abs() / 26.0).clamp(0.0, 1.0);
          final lumScore = ((yLum - 42.0) / 38.0).clamp(0.0, 1.0);
          m = (cbScore * crScore * 1.65).clamp(0.0, 1.0) * lumScore;
        }

        // Preserve very dark features (pupils, eyebrows, lashes) strictly unblurred
        if (yLum < 58) m *= 0.15;

        // Soft peripheral fade near far image corners
        final nx = (x / w - 0.5).abs();
        final dist = math.sqrt(nx * nx + ny * ny);
        if (dist > 0.44) {
          m *= (1.0 - ((dist - 0.44) / 0.22)).clamp(0.0, 1.0);
        }

        skinMask[idx] = m;
        if (m > 0.35) {
          skinRSum += r * m;
          skinGSum += g * m;
          skinBSum += b * m;
          skinWeightSum += m;
        }
      }
    }

    // Fallback clean median skin tone
    final meanR = skinWeightSum > 10 ? skinRSum / skinWeightSum : 205.0;
    final meanG = skinWeightSum > 10 ? skinGSum / skinWeightSum : 168.0;
    final meanB = skinWeightSum > 10 ? skinBSum / skinWeightSum : 148.0;

    // 2. Fast Edge-Preserving Bilateral Filter on skin regions
    // Smooths pores, blemishes, uneven shadows & fine wrinkles while keeping
    // eyes, eyebrows, nose bridge, lips, and hair crisp!
    final smoothR = Float32List(n);
    final smoothG = Float32List(n);
    final smoothB = Float32List(n);

    const radius = 5;
    const step = 2; // 5x5 sparse kernel over 11x11 footprint -> fast & silky!
    const invTwoSigmaColorSq = 1.0 / (2.0 * 30.0 * 30.0);

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final idx = y * w + x;
        final mask = skinMask[idx];
        final cr = rBuf[idx];
        final cg = gBuf[idx];
        final cb = bBuf[idx];

        if (mask < 0.04) {
          smoothR[idx] = cr;
          smoothG[idx] = cg;
          smoothB[idx] = cb;
          continue;
        }

        double accR = cr;
        double accG = cg;
        double accB = cb;
        double accW = 1.0;

        for (var dy = -radius; dy <= radius; dy += step) {
          final ny = y + dy;
          if (ny < 0 || ny >= h) continue;
          final rowOff = ny * w;
          for (var dx = -radius; dx <= radius; dx += step) {
            if (dx == 0 && dy == 0) continue;
            final nx = x + dx;
            if (nx < 0 || nx >= w) continue;
            final nIdx = rowOff + nx;
            final nr = rBuf[nIdx];
            final ng = gBuf[nIdx];
            final nb = bBuf[nIdx];
            final dr = nr - cr;
            final dg = ng - cg;
            final db = nb - cb;
            final colorDistSq = dr * dr + dg * dg + db * db;
            final wColor = math.exp(-colorDistSq * invTwoSigmaColorSq);
            accR += nr * wColor;
            accG += ng * wColor;
            accB += nb * wColor;
            accW += wColor;
          }
        }

        smoothR[idx] = accR / accW;
        smoothG[idx] = accG / accW;
        smoothB[idx] = accB / accW;
      }
    }

    // 3. Render "+5 Years With Skin Atelier Routine" (Smooth, Radiant, Bright, −5 Yrs Look)
    //    AND "+5 Years Without Routine / No SPF" (Duller, rougher texture preview)
    final st = req.skinType.toLowerCase();
    final glowBoost = st == 'dry' ? 1.15 : (st == 'oily' ? 1.11 : 1.13);
    final smoothStrength = st == 'oily' ? 0.78 : 0.74;

    final routineImg = img.Image(width: w, height: h);
    final noRoutineImg = img.Image(width: w, height: h);

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final idx = y * w + x;
        final m = skinMask[idx];
        final r0 = rBuf[idx];
        final g0 = gBuf[idx];
        final b0 = bBuf[idx];

        final sr = smoothR[idx];
        final sg = smoothG[idx];
        final sb = smoothB[idx];

        // --- A. WITH SKIN ATELIER ROUTINE (+5 YEARS GLOW & YOUTH) ---
        // 1) Surface smoothing (blemishes, pores, fine lines softened)
        final blend = m * smoothStrength;
        var rr = r0 * (1.0 - blend) + sr * blend;
        var rg = g0 * (1.0 - blend) + sg * blend;
        var rb = b0 * (1.0 - blend) + sb * blend;

        // 2) Even out blotchiness / dullness gently toward bright clean skin tone
        if (m > 0.05) {
          final evenK = m * 0.20;
          final targetR = (meanR * 1.07).clamp(0.0, 255.0);
          final targetG = (meanG * 1.07).clamp(0.0, 255.0);
          final targetB = (meanB * 1.08).clamp(0.0, 255.0);
          rr = rr * (1.0 - evenK) + targetR * evenK;
          rg = rg * (1.0 - evenK) + targetG * evenK;
          rb = rb * (1.0 - evenK) + targetB * evenK;

          // 3) Soft S-curve luminosity lift (lifts dull shadows & brightens skin naturally)
          final lift = 1.0 + (glowBoost - 1.0) * m;
          rr = _softBrightLift(rr, lift) + 4.5 * m;
          rg = _softBrightLift(rg, lift) + 4.0 * m;
          rb = _softBrightLift(rb, lift) + 5.0 * m;
        }

        routineImg.setPixelRgba(
          x,
          y,
          rr.round().clamp(0, 255),
          rg.round().clamp(0, 255),
          rb.round().clamp(0, 255),
          255,
        );

        // --- B. WITHOUT ROUTINE / NO SPF (+5 YEARS PHOTOAGING PREVIEW) ---
        var ur = r0;
        var ug = g0;
        var ub = b0;
        if (m > 0.05) {
          // Emphasize micro-texture / pores / fine lines using high-pass detail
          final detailR = r0 - sr;
          final detailG = g0 - sg;
          final detailB = b0 - sb;
          final texK = m * 0.55;
          ur = r0 + detailR * texK;
          ug = g0 + detailG * texK;
          ub = b0 + detailB * texK;

          // Subtle UV dullness / yellowish sallow cast & slight darkening
          final dullK = m * 0.14;
          final gray = 0.299 * ur + 0.587 * ug + 0.114 * ub;
          ur = (ur * (1.0 - dullK) + gray * dullK) * (1.0 - 0.04 * m);
          ug = (ug * (1.0 - dullK) + gray * dullK) * (1.0 - 0.06 * m);
          ub = (ub * (1.0 - dullK) + gray * dullK) * (1.0 - 0.10 * m);
        }

        noRoutineImg.setPixelRgba(
          x,
          y,
          ur.round().clamp(0, 255),
          ug.round().clamp(0, 255),
          ub.round().clamp(0, 255),
          255,
        );
      }
    }

    return SkinForecastImages(
      todayBytes: Uint8List.fromList(img.encodeJpg(base, quality: 88)),
      routine5YearBytes: Uint8List.fromList(img.encodeJpg(routineImg, quality: 90)),
      noRoutine5YearBytes: Uint8List.fromList(img.encodeJpg(noRoutineImg, quality: 88)),
      width: w,
      height: h,
    );
  }

  /// Gentle highlight-protecting brightness lift so bright areas never clip white.
  static double _softBrightLift(double value, double factor) {
    final norm = (value / 255.0).clamp(0.0, 1.0);
    final lifted = 1.0 - math.pow(1.0 - norm, factor).toDouble();
    return (lifted * 255.0).clamp(0.0, 255.0);
  }

  static List<SkinForecastMetric> metricsForSkinType(String skinType) {
    switch (skinType.toLowerCase()) {
      case 'oily':
        return const [
          SkinForecastMetric(
            labelEn: 'Pore Clarity & Smooth Texture',
            labelMs: 'Kejelasan Pori & Tekstur Licin',
            currentScore: 61,
            projected5YrScore: 91,
            gainLabelEn: '+30% smoother',
            gainLabelMs: '+30% lebih licin',
          ),
          SkinForecastMetric(
            labelEn: 'Oil Balance & Matte Radiance',
            labelMs: 'Keseimbangan Minyak & Seri Wajah',
            currentScore: 58,
            projected5YrScore: 89,
            gainLabelEn: '+31% balanced',
            gainLabelMs: '+31% seimbang',
          ),
          SkinForecastMetric(
            labelEn: 'Even Bright Tone (Less Marks)',
            labelMs: 'Tona Cerah Sekata (Kurang Parut)',
            currentScore: 64,
            projected5YrScore: 92,
            gainLabelEn: '+28% brighter',
            gainLabelMs: '+28% lebih cerah',
          ),
          SkinForecastMetric(
            labelEn: 'UV & Fine-Line Youth Shield',
            labelMs: 'Perisai UV & Awet Muda (−5 Thn)',
            currentScore: 62,
            projected5YrScore: 94,
            gainLabelEn: '−5 yrs skin look',
            gainLabelMs: 'Nampak 5 thn muda',
          ),
        ];
      case 'dry':
        return const [
          SkinForecastMetric(
            labelEn: 'Deep Hydration & Plump Bounce',
            labelMs: 'Hidrasi Mendalam & Kulit Anjal',
            currentScore: 55,
            projected5YrScore: 92,
            gainLabelEn: '+37% hydrated',
            gainLabelMs: '+37% lebih lembap',
          ),
          SkinForecastMetric(
            labelEn: 'Firmness & Softened Fine Lines',
            labelMs: 'Ketegangan & Garis Halus Berkurang',
            currentScore: 59,
            projected5YrScore: 90,
            gainLabelEn: '−5 yrs skin look',
            gainLabelMs: 'Nampak 5 thn muda',
          ),
          SkinForecastMetric(
            labelEn: 'Luminous Glass-Skin Radiance',
            labelMs: 'Seri Cerah & Hilang Kusam',
            currentScore: 60,
            projected5YrScore: 93,
            gainLabelEn: '+33% brighter',
            gainLabelMs: '+33% lebih berseri',
          ),
          SkinForecastMetric(
            labelEn: 'Ceramide Barrier Strength',
            labelMs: 'Kekuatan Penghadang Ceramide',
            currentScore: 57,
            projected5YrScore: 91,
            gainLabelEn: '+34% stronger',
            gainLabelMs: '+34% lebih kuat',
          ),
        ];
      default:
        return const [
          SkinForecastMetric(
            labelEn: 'Skin Smoothness & Refined Texture',
            labelMs: 'Kehalusan & Tekstur Kulit Licin',
            currentScore: 64,
            projected5YrScore: 93,
            gainLabelEn: '+29% smoother',
            gainLabelMs: '+29% lebih licin',
          ),
          SkinForecastMetric(
            labelEn: 'Brightening & Even Luminous Tone',
            labelMs: 'Pencerahan & Tona Sekata Berseri',
            currentScore: 62,
            projected5YrScore: 92,
            gainLabelEn: '+30% brighter',
            gainLabelMs: '+30% lebih cerah',
          ),
          SkinForecastMetric(
            labelEn: 'Firmness & Anti-Wrinkle Protection',
            labelMs: 'Kulit Tegang & Kawalan Kedutan',
            currentScore: 63,
            projected5YrScore: 94,
            gainLabelEn: '−5 yrs skin look',
            gainLabelMs: 'Nampak 5 thn muda',
          ),
          SkinForecastMetric(
            labelEn: 'Barrier Hydration & Zone Balance',
            labelMs: 'Hidrasi Barrier & Keseimbangan Zon',
            currentScore: 61,
            projected5YrScore: 91,
            gainLabelEn: '+30% balanced',
            gainLabelMs: '+30% seimbang',
          ),
        ];
    }
  }
}

class _SimRequest {
  final Uint8List sourceBytes;
  final String skinType;

  const _SimRequest({required this.sourceBytes, required this.skinType});
}
