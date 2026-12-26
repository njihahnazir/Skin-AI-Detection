import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/supabase_config.dart';

/// 100% Malaysia PDPA 2010 Compliant Anonymous Cloud Analytics via Supabase REST.
///
/// Legal safeguards enforced by code:
/// 1. Explicit Opt-In Consent (`skinai_pdpa_analytics_consent_v1`) defaults to `false`.
///    Zero network requests are ever sent unless the user actively opts in.
/// 2. Strict Zero-PII & Zero-Biometrics payload: NEVER collects or transmits
///    face photos, names/nicknames, emails, phone numbers, or device IDs.
/// 3. Works identically across Android APK, iOS Safari PWA, and Desktop Web
///    using lightweight HTTPS REST (`POST /rest/v1/anonymous_skin_analytics`).
class SupabaseAnalyticsService {
  static const String _consentKey = 'skinai_pdpa_analytics_consent_v1';
  static const String _appVersion = '3.8.0';

  static Future<bool> loadConsent() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_consentKey) ?? false;
  }

  static Future<void> saveConsent(bool consented) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_consentKey, consented);
  }

  static Future<void> clearConsent() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_consentKey);
  }

  static String _currentPlatform() {
    if (kIsWeb) return 'web_pwa';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      default:
        return 'other';
    }
  }

  /// Pure helper that constructs a strictly non-identifying statistical payload.
  /// Contains ZERO PII (no name, no photo, no email, no device identifier).
  static Map<String, dynamic> buildAnonymousPayload({
    required String source,
    required String skinType,
    String? ageGroup,
    double? confidence,
    String? sensitivity,
    List<String> concerns = const [],
    String? platformOverride,
  }) {
    final normalizedSource =
        (source == 'ai_scan' || source == 'quiz') ? source : 'quiz';
    final cleanConcerns = concerns
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .take(5)
        .toList();

    return {
      'analysis_source': normalizedSource,
      'skin_type': skinType.trim(),
      'age_group': (ageGroup != null && ageGroup.trim().isNotEmpty)
          ? ageGroup.trim()
          : 'unspecified',
      if (confidence != null)
        'confidence_pct': double.parse(confidence.clamp(0, 100).toStringAsFixed(1)),
      if (sensitivity != null && sensitivity.trim().isNotEmpty)
        'sensitivity': sensitivity.trim(),
      'concerns': cleanConcerns,
      'platform': platformOverride ?? _currentPlatform(),
      'app_version': _appVersion,
    };
  }

  /// Sends a single anonymous aggregate record to Supabase if and only if:
  /// 1. The user explicitly opted in to PDPA anonymous research analytics, AND
  /// 2. [SupabaseConfig.isConfigured] is true.
  ///
  /// Fails silently offline so it never interrupts the user's skincare flow.
  static Future<bool> recordAnonymousAnalysis({
    required String source,
    required String skinType,
    String? ageGroup,
    double? confidence,
    String? sensitivity,
    List<String> concerns = const [],
  }) async {
    try {
      final consented = await loadConsent();
      if (!consented) return false;
      if (!SupabaseConfig.isConfigured) return false;

      final payload = buildAnonymousPayload(
        source: source,
        skinType: skinType,
        ageGroup: ageGroup,
        confidence: confidence,
        sensitivity: sensitivity,
        concerns: concerns,
      );

      final base = SupabaseConfig.supabaseUrl.trim().replaceAll(RegExp(r'/$'), '');
      final uri = Uri.parse('$base/rest/v1/${SupabaseConfig.analyticsTable}');

      final response = await http
          .post(
            uri,
            headers: {
              'apikey': SupabaseConfig.supabaseAnonKey.trim(),
              'Authorization': 'Bearer ${SupabaseConfig.supabaseAnonKey.trim()}',
              'Content-Type': 'application/json',
              'Prefer': 'return=minimal',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 6));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }
}
