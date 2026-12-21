import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class GuestProfile {
  final String nickname;
  final String ageGroup; // 'under_18', '18_25', '26_35', '36_plus'
  final DateTime updatedAt;

  const GuestProfile({
    required this.nickname,
    required this.ageGroup,
    required this.updatedAt,
  });

  bool get isTeenOrChild => ageGroup == 'under_18';
  bool get isMature => ageGroup == '36_plus';

  String ageLabel(bool isMalay) {
    switch (ageGroup) {
      case 'under_18':
        return isMalay ? 'Bawah 18 tahun (Remaja)' : 'Under 18 (Teen)';
      case '18_25':
        return isMalay ? '18 – 25 tahun (Belia)' : '18 – 25 (Young Adult)';
      case '26_35':
        return isMalay ? '26 – 35 tahun (Dewasa)' : '26 – 35 (Adult)';
      case '36_plus':
        return isMalay ? '36+ tahun (Matang)' : '36+ (Mature Skin)';
      default:
        return isMalay ? 'Tidak dinyatakan' : 'Not specified';
    }
  }

  String ageShortLabel(bool isMalay) {
    switch (ageGroup) {
      case 'under_18':
        return '<18';
      case '18_25':
        return '18–25';
      case '26_35':
        return '26–35';
      case '36_plus':
        return '36+';
      default:
        return isMalay ? 'Umum' : 'Any';
    }
  }

  String ageGuidance(bool isMalay) {
    switch (ageGroup) {
      case 'under_18':
        return isMalay
            ? 'Mod keselamatan remaja aktif: elakkan Retinol atau asid kuat; fokus pencuci lembut, pelembap & pelindung UV.'
            : 'Teen safety mode active: avoids harsh Retinol or strong acids; focuses on gentle cleansing, barrier moisture & SPF.';
      case '18_25':
        return isMalay
            ? 'Fokus kawalan minyak/pori, pencerahan sekata & pelindung UV harian untuk cegah penuaan awal.'
            : 'Focuses on pore/sebum balance, tone clarity & daily UV protection to prevent early barrier aging.';
      case '26_35':
        return isMalay
            ? 'Sesuai tambah antioksidan (Niacinamide/Vitamin C) & penghidratan mendalam untuk keanjalan kulit.'
            : 'Ideal time for antioxidants (Niacinamide/Vitamin C) & deep hydration to support skin elasticity.';
      case '36_plus':
        return isMalay
            ? 'Keutamaan hidrasi intensif, Ceramides/Peptida & pelindung UV tinggi bagi melindungi kolagen kulit.'
            : 'Prioritises rich hydration, Ceramides/Peptides & broad-spectrum SPF to protect skin elasticity.';
      default:
        return '';
    }
  }

  Map<String, dynamic> toJson() => {
        'nickname': nickname,
        'ageGroup': ageGroup,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory GuestProfile.fromJson(Map<String, dynamic> json) => GuestProfile(
        nickname: (json['nickname']?.toString() ?? '').trim(),
        ageGroup: json['ageGroup']?.toString() ?? '18_25',
        updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
            DateTime.now(),
      );
}

/// Anonymous aggregate exhibition booth analytics (zero PII or photos stored).
class BoothStats {
  final int totalSessions;
  final Map<String, int> ageGroupCounts;
  final Map<String, int> skinTypeCounts;

  const BoothStats({
    this.totalSessions = 0,
    this.ageGroupCounts = const {},
    this.skinTypeCounts = const {},
  });

  Map<String, dynamic> toJson() => {
        'totalSessions': totalSessions,
        'ageGroupCounts': ageGroupCounts,
        'skinTypeCounts': skinTypeCounts,
      };

  factory BoothStats.fromJson(Map<String, dynamic> json) {
    Map<String, int> parseMap(dynamic raw) {
      final out = <String, int>{};
      if (raw is Map) {
        raw.forEach((k, v) {
          if (v is num) out[k.toString()] = v.toInt();
        });
      }
      return out;
    }

    return BoothStats(
      totalSessions: (json['totalSessions'] as num?)?.toInt() ?? 0,
      ageGroupCounts: parseMap(json['ageGroupCounts']),
      skinTypeCounts: parseMap(json['skinTypeCounts']),
    );
  }
}

class GuestProfileStorage {
  static const _profileKey = 'skinai_guest_profile';
  static const _boothStatsKey = 'skinai_booth_stats';

  static const List<({String id, String en, String ms, String descEn, String descMs})>
      ageGroups = [
    (
      id: 'under_18',
      en: 'Under 18',
      ms: 'Bawah 18',
      descEn: 'Gentle barrier care (blocks harsh Retinol)',
      descMs: 'Penjagaan lembut (elak Retinol kuat)',
    ),
    (
      id: '18_25',
      en: '18 – 25',
      ms: '18 – 25',
      descEn: 'Pore balance, clarity & daily SPF',
      descMs: 'Kawal pori, cerah & SPF harian',
    ),
    (
      id: '26_35',
      en: '26 – 35',
      ms: '26 – 35',
      descEn: 'Antioxidants, hydration & prevention',
      descMs: 'Antioksidan, hidrasi & pencegahan',
    ),
    (
      id: '36_plus',
      en: '36+',
      ms: '36+',
      descEn: 'Deep moisture, peptides & barrier support',
      descMs: 'Lembapan mendalam, peptida & barrier',
    ),
  ];

  static Future<GuestProfile?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return GuestProfile.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  static Future<GuestProfile> save({
    required String nickname,
    required String ageGroup,
  }) async {
    final profile = GuestProfile(
      nickname: nickname.trim().isEmpty ? 'Guest' : nickname.trim(),
      ageGroup: ageGroup,
      updatedAt: DateTime.now(),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
    return profile;
  }

  static Future<void> clearGuest() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_profileKey);
  }

  /// Records an anonymous booth summary count (no nickname, no face image).
  static Future<void> recordBoothSession({
    String? ageGroup,
    String? skinType,
  }) async {
    final current = await loadBoothStats();
    final ages = Map<String, int>.from(current.ageGroupCounts);
    final skins = Map<String, int>.from(current.skinTypeCounts);

    if (ageGroup != null && ageGroup.isNotEmpty) {
      ages[ageGroup] = (ages[ageGroup] ?? 0) + 1;
    }
    if (skinType != null && skinType.isNotEmpty) {
      skins[skinType] = (skins[skinType] ?? 0) + 1;
    }

    final next = BoothStats(
      totalSessions: current.totalSessions + 1,
      ageGroupCounts: ages,
      skinTypeCounts: skins,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_boothStatsKey, jsonEncode(next.toJson()));
  }

  static Future<BoothStats> loadBoothStats() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_boothStatsKey);
    if (raw == null || raw.isEmpty) return const BoothStats();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return BoothStats.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return const BoothStats();
  }

  static Future<void> clearBoothStats() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_boothStatsKey);
  }
}
