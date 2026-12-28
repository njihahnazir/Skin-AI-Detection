import 'dart:convert';

import '../models/product.dart';
import 'guest_profile_storage.dart';
import 'scan_history_storage.dart';

/// Zero-database, PDPA-safe Digital Skin Passport codec.
/// Encodes the visitor's non-biometric skin summary into a compact URL hash
/// so any iPhone/Android browser can view it anytime without storing user data
/// on any cloud server.
///
/// For brand-new visitors who have NOT completed a Skin Quiz or AI Face Scan,
/// encodes ONLY their Name & Age Group (`analyzed: false`) without assuming
/// any skin type or fake products.
class PassportCodec {
  static const String basePassportUrl =
      'https://njihahnazir.github.io/Skin-AI-Detection/passport.html';

  static Map<String, dynamic> buildPayload({
    GuestProfile? guest,
    Map<String, dynamic>? answers,
    ScanRecord? activeScan,
    List<Product> topMatches = const [],
  }) {
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final name =
        (guest?.nickname.isNotEmpty == true) ? guest!.nickname : 'Guest';
    final age = guest?.ageGroup ?? '18_25';
    final hasAnalysis = (answers != null || activeScan != null);

    if (!hasAnalysis) {
      return {
        'v': 2,
        'd': dateStr,
        'name': name,
        'age': age,
        'analyzed': false,
        'top': <Map<String, dynamic>>[],
      };
    }

    final quizSkin =
        answers?['skinType']?.toString() ?? activeScan?.skinType ?? 'Normal';
    final quizConf = (answers?['quizConfidence'] as num?)?.round();
    final sens = answers?['sensitivity']?.toString() ?? 'Moderate';
    final rawConcerns = answers?['skinConcerns'];
    final concerns = rawConcerns is List
        ? rawConcerns.map((e) => e.toString()).take(4).toList()
        : <String>[];

    final picks = topMatches.take(3).map((p) {
      return {
        'b': p.brand,
        'n': p.name,
        'c': p.category,
        'rm': p.priceRM != null ? p.priceRM!.toStringAsFixed(2) : 'TBA',
        'm': p.matchPercent,
      };
    }).toList();

    return {
      'v': 2,
      'd': dateStr,
      'name': name,
      'age': age,
      'analyzed': true,
      'skin': quizSkin,
      if (quizConf != null) 'qc': quizConf,
      if (activeScan != null) 'ai': activeScan.skinType,
      if (activeScan != null)
        'ac': double.parse(activeScan.confidence.toStringAsFixed(1)),
      if (activeScan?.visualCues != null)
        'vc': {
          'r': activeScan!.visualCues!.rednessScore,
          'b': activeScan.visualCues!.blemishScore,
          'd': activeScan.visualCues!.darkSpotScore,
        },
      'sens': sens,
      'cn': concerns,
      'top': picks,
    };
  }

  static String encodeToUrl(Map<String, dynamic> payload) {
    final jsonStr = jsonEncode(payload);
    final encoded = base64UrlEncode(utf8.encode(jsonStr)).replaceAll('=', '');
    return '$basePassportUrl#p=$encoded';
  }

  static Map<String, dynamic>? decodeFromEncoded(String encoded) {
    try {
      var padded = encoded;
      while (padded.length % 4 != 0) {
        padded += '=';
      }
      final bytes = base64Url.decode(padded);
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }
}
