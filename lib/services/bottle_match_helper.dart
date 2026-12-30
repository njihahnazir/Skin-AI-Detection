import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models/product.dart';
import 'ingredient_analyzer.dart';

enum BottleScanMode {
  inciList,
  catalogueMatch,
  outsideCatalogueFront,
  unreadable,
}

class BottleImageQuality {
  final bool isTooDark;
  final bool isOverexposed;
  final bool isLowContrast;

  const BottleImageQuality({
    this.isTooDark = false,
    this.isOverexposed = false,
    this.isLowContrast = false,
  });

  bool get hasIssue => isTooDark || isOverexposed || isLowContrast;

  String adviceEn() {
    if (isTooDark) {
      return 'The photo looks too dark. Move to brighter light and retake.';
    }
    if (isOverexposed) {
      return 'Bright glare or flash is washing out the text. Tilt the bottle slightly away from direct light and retake.';
    }
    if (isLowContrast) {
      return 'The label appears blurry or low contrast. Hold the phone steady closer to the text and retake.';
    }
    return 'Photo clarity looks good.';
  }

  String adviceMs() {
    if (isTooDark) {
      return 'Gambar kelihatan terlalu gelap. Cuba di tempat lebih terang dan ambil semula.';
    }
    if (isOverexposed) {
      return 'Silau cahaya atau flash menutupi teks. Condongkan sedikit botol daripada lampu dan ambil semula.';
    }
    if (isLowContrast) {
      return 'Label kelihatan kabur atau kontras rendah. Pegang telefon lebih dekat serta stabil dan ambil semula.';
    }
    return 'Kejelasan gambar baik.';
  }
}

class BottleMatchOutcome {
  final BottleScanMode mode;
  final String rawText;
  final List<Product> matchedProducts;
  final int confidencePercent;

  const BottleMatchOutcome({
    required this.mode,
    required this.rawText,
    this.matchedProducts = const [],
    this.confidencePercent = 0,
  });
}

/// Pure-Dart smart classifier for Bottle Scanner OCR text:
/// - Auto-detects back-of-bottle INCI ingredient lists (works for ANY bottle worldwide!)
/// - Auto-matches front-of-bottle brand/product names against the active catalogue
/// - Politely detects outside-catalogue front labels and unreadable/blurry shots
class BottleMatchHelper {
  static const Set<String> _inciAnchorKeywords = {
    'water',
    'aqua',
    'glycerin',
    'butylene glycol',
    'propanediol',
    'niacinamide',
    'sodium hyaluronate',
    'hyaluronic acid',
    'phenoxyethanol',
    'panthenol',
    'allantoin',
    'tocopherol',
    'carbomer',
    'dimethicone',
    'ceramide',
    'centella',
    'salicylic acid',
    'glycolic acid',
    'retinol',
    'alcohol denat',
    'parfum',
    'fragrance',
    'citric acid',
    'disodium edta',
    'caprylyl glycol',
    'xanthan gum',
    'squalane',
    'cetearyl alcohol',
    'cetyl alcohol',
    'stearic acid',
    'peg-',
    'polysorbate',
    'ethylhexyl',
    'zinc oxide',
    'titanium dioxide',
  };

  static const Set<String> _stopWords = {
    'the',
    'and',
    'for',
    'with',
    'skin',
    'face',
    'facial',
    'care',
    'new',
    'ml',
    'g',
    'pcs',
    'spf',
    'pa',
    'plus',
    'net',
    'wt',
    'fl',
    'oz',
  };

  static const Set<String> _genericCategoryWords = {
    'cream',
    'gel',
    'lotion',
    'serum',
    'toner',
    'cleanser',
    'wash',
    'mask',
    'water',
    'oil',
    'foam',
    'essence',
    'sunscreen',
    'moisturiser',
    'moisturizer',
    'balm',
    'mist',
    'scrub',
    'wipes',
    'pads',
    'strip',
    'strips',
    'pack',
    'daily',
    'gentle',
    'hydrating',
    'soothing',
    'brightening',
    'repair',
    'barrier',
    'relief',
    'mild',
    'deep',
    'clean',
    'cleansing',
    'moisture',
    'day',
    'night',
  };

  static final RegExp _sizeTokenRegex =
      RegExp(r'^\d+(?:\.\d+)?(?:ml|g|mg|oz|l|s|pcs|sheets|pads)$');

  static bool _isDistinctiveToken(String token) {
    if (token.length < 3) return false;
    if (_stopWords.contains(token)) return false;
    if (_genericCategoryWords.contains(token)) return false;
    if (_sizeTokenRegex.hasMatch(token)) return false;
    return true;
  }

  /// Quick on-device brightness & contrast pre-check (`<40ms`).
  static BottleImageQuality assessImageQuality(Uint8List bytes) {
    if (bytes.isEmpty) {
      return const BottleImageQuality(isLowContrast: true);
    }
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      return const BottleImageQuality(isLowContrast: true);
    }
    final small = img.copyResize(decoded, width: 80, height: 80);
    double sum = 0;
    double sumSq = 0;
    var brightCount = 0;
    const total = 80 * 80;

    for (var y = 0; y < 80; y++) {
      for (var x = 0; x < 80; x++) {
        final p = small.getPixel(x, y);
        final lum = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        sum += lum;
        sumSq += lum * lum;
        if (lum > 242) brightCount++;
      }
    }

    final mean = sum / total;
    final variance = (sumSq / total) - (mean * mean);
    final stdDev = variance > 0 ? variance : 0.0;
    final glareRatio = brightCount / total;

    return BottleImageQuality(
      isTooDark: mean < 44,
      isOverexposed: mean > 234 || glareRatio > 0.58,
      isLowContrast: stdDev < 180, // std < ~13.4 -> very flat / blurry
    );
  }

  static BottleMatchOutcome classifyAndMatch(
    String rawText,
    List<Product> catalogue,
  ) {
    final cleaned = rawText.trim();
    final alphaOnly = cleaned.replaceAll(RegExp(r'[^a-zA-Z]'), '');
    if (cleaned.length < 4 || alphaOnly.length < 4) {
      return BottleMatchOutcome(
        mode: BottleScanMode.unreadable,
        rawText: cleaned,
      );
    }

    final lower = cleaned.toLowerCase();
    final hasInciHeader = RegExp(
      r'\b(ingredients?|ramuan|kandungan)\s*[:\-]',
      caseSensitive: false,
    ).hasMatch(cleaned);

    var inciHits = 0;
    for (final kw in _inciAnchorKeywords) {
      if (lower.contains(kw)) inciHits++;
    }
    final commaCount = ','.allMatches(cleaned).length;
    final parsedTokens = IngredientAnalyzer.parseRawInciTokens(cleaned);

    // 1. Back-of-bottle INCI list (works for ALL bottles worldwide!)
    if ((hasInciHeader && parsedTokens.length >= 3) ||
        (inciHits >= 3 && (commaCount >= 2 || parsedTokens.length >= 4)) ||
        (inciHits >= 4)) {
      return BottleMatchOutcome(
        mode: BottleScanMode.inciList,
        rawText: cleaned,
        confidencePercent: (65 + inciHits * 5).clamp(70, 98),
      );
    }

    // 2. Front-of-bottle brand/product matcher against active catalogue
    final ocrTokens = _tokenize(cleaned);
    if (ocrTokens.isEmpty) {
      return BottleMatchOutcome(
        mode: BottleScanMode.unreadable,
        rawText: cleaned,
      );
    }

    final scored = <({Product product, double score})>[];
    for (final p in catalogue) {
      final brandLower = p.brand.toLowerCase().trim();
      final brandTokens = _tokenize(brandLower);
      final nameTokens = _tokenize(p.name);

      var score = 0.0;
      var brandMatched = false;

      // Exact brand phrase match is a strong signal
      if (brandLower.length >= 3 && lower.contains(brandLower)) {
        score += 4.5;
        brandMatched = true;
      } else {
        for (final bt in brandTokens) {
          if (bt.length >= 3 && !_stopWords.contains(bt) && ocrTokens.contains(bt)) {
            score += 2.2;
            brandMatched = true;
          }
        }
      }

      // Specific product name tokens
      var nameHits = 0;
      var distinctiveExactHits = 0;
      for (final nt in nameTokens) {
        if (nt.length < 3 || _stopWords.contains(nt) || _sizeTokenRegex.hasMatch(nt)) {
          continue;
        }
        if (ocrTokens.contains(nt)) {
          nameHits++;
          score += _isDistinctiveToken(nt) ? 1.8 : 0.9;
          if (_isDistinctiveToken(nt)) distinctiveExactHits++;
        } else if (brandMatched &&
            ocrTokens.any((ot) =>
                ot.length >= 4 &&
                nt.length >= 4 &&
                (ot.contains(nt) || nt.contains(ot)))) {
          nameHits++;
          score += 1.0;
        }
      }

      // Must match either brand + at least 1 product word, or >= 3 distinctive exact product words
      if ((brandMatched && score >= 5.4 && nameHits >= 1) ||
          distinctiveExactHits >= 3) {
        scored.add((product: p, score: score));
      }
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    if (scored.isNotEmpty) {
      final topScore = scored.first.score;
      final conf = ((topScore / 10.0) * 100).round().clamp(68, 97);
      return BottleMatchOutcome(
        mode: BottleScanMode.catalogueMatch,
        rawText: cleaned,
        matchedProducts: scored.take(3).map((e) => e.product).toList(),
        confidencePercent: conf,
      );
    }

    // 3. Readable front label text, but NOT in our active catalogue
    return BottleMatchOutcome(
      mode: BottleScanMode.outsideCatalogueFront,
      rawText: cleaned,
    );
  }

  /// Finds up to 2 gentler, high-suitability alternatives from the active
  /// catalogue when a scanned bottle has high-severity watch-outs.
  static List<Product> findSaferAlternatives({
    required List<Product> catalogue,
    String? skinType,
    String? sensitivity,
    List<String> avoidList = const [],
    String? ageGroup,
    String? preferredCategory,
  }) {
    final candidates = <({Product product, int score})>[];
    final prefCat = (preferredCategory ?? '').toLowerCase().trim();

    for (final p in catalogue) {
      if (!p.isFacialProduct || p.ingredients.isEmpty) continue;
      if (prefCat.isNotEmpty &&
          !p.category.toLowerCase().contains(prefCat)) {
        continue;
      }
      final report = IngredientAnalyzer.analyze(
        p,
        skinType: skinType,
        sensitivity: sensitivity,
        avoidList: avoidList,
        ageGroup: ageGroup,
      );
      final hasHigh =
          report.watchOuts.any((w) => w.severity == WatchOutSeverity.high);
      if (hasHigh || report.suitabilityScore < 72) continue;

      var rank = report.suitabilityScore;
      if (skinType != null &&
          p.listedSkinType.toLowerCase().contains(skinType.toLowerCase())) {
        rank += 8;
      }
      if (p.imageUrl.startsWith('http')) rank += 4;
      candidates.add((product: p, score: rank));
    }

    candidates.sort((a, b) => b.score.compareTo(a.score));
    return candidates.take(2).map((e) => e.product).toList();
  }

  static Set<String> _tokenize(String text) {
    return text
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.length >= 2)
        .toSet();
  }
}
