import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../theme/app_theme.dart';
import 'app_widgets.dart';

/// Bilingual (EN | BM) iOS 26 Liquid Glass breakdown sheet explaining:
/// 1. How **Personal Skin Match %** (`RecommendationService`) is calculated.
/// 2. How **Formula Suitability (/100)** (`IngredientAnalyzer`) is calculated.
///
/// Gives both users and Workshop II examiners 100% transparent explainable AI!
class ScoreInfoSheet extends StatelessWidget {
  final int? matchPercent;
  final int? suitabilityScore;
  final List<String> reasons;
  final bool hasProfile;

  const ScoreInfoSheet({
    super.key,
    this.matchPercent,
    this.suitabilityScore,
    this.reasons = const [],
    this.hasProfile = true,
  });

  static Future<void> show(
    BuildContext context, {
    int? matchPercent,
    int? suitabilityScore,
    List<String> reasons = const [],
    bool hasProfile = true,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ScoreInfoSheet(
        matchPercent: matchPercent,
        suitabilityScore: suitabilityScore,
        reasons: reasons,
        hasProfile: hasProfile,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
      decoration: const BoxDecoration(
        gradient: AppTheme.softGradient,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.line,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: AppTheme.heroGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.calculate_outlined,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'How Skin Atelier Calculates Scores',
                        'Cara Skin Atelier Mengira Skor',
                      ),
                      style: AppTheme.display(18),
                    ),
                    Text(
                      context.tr(
                        'Transparent, rule-based explainable scoring',
                        'Pengiraan telus & boleh dijelaskan (Explainable AI)',
                      ),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              GlassCircleButton(
                icon: Icons.close_rounded,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: ListView(
              children: [
                // 1. PERSONAL SKIN MATCH %
                SoftCard(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.auto_awesome_rounded,
                            color: AppTheme.plum,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.tr(
                                '1. Personal Skin Match (%)',
                                '1. Peratus Padanan Kulit (%)',
                              ),
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                          if (matchPercent != null && hasProfile)
                            TagChip(
                              label: '$matchPercent%',
                              color: AppTheme.plum,
                              filled: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr(
                          'Measures how closely a product matches YOUR personal skin profile, goals, and safety preferences (normalised to 15%–98%):',
                          'Mengukur sejauh mana produk sepadan dengan profil kulit, masalah dan pilihan keselamatan ANDA (dinormalkan ke 15%–98%):',
                        ),
                        style: const TextStyle(
                          fontSize: 12.4,
                          color: AppTheme.muted,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _pointRow(
                        '+5',
                        context.tr(
                          'Matches your chosen product category',
                          'Sepadan kategori produk pilihan anda',
                        ),
                      ),
                      _pointRow(
                        '+4 / +2',
                        context.tr(
                          'Exact Skin Type match (+4) or All Skin Types (+2)',
                          'Padanan tepat Jenis Kulit (+4) atau Semua Jenis Kulit (+2)',
                        ),
                      ),
                      _pointRow(
                        '+2',
                        context.tr(
                          'Confirmed by AI Face Scan (≥80% confidence gate)',
                          'Disahkan oleh Imbasan Muka AI (keyakinan ≥80%)',
                        ),
                      ),
                      _pointRow(
                        '+2 ea',
                        context.tr(
                          'Targets your skin concerns & contains matching Hero INCI actives (up to +6)',
                          'Menyasar masalah kulit & mengandungi bahan aktif INCI padan (maks +6)',
                        ),
                      ),
                      _pointRow(
                        '+2 / −4',
                        context.tr(
                          'Bonus for fragrance/alcohol-free clean formulas; penalty if triggers or Avoid List items appear',
                          'Bonus jika bebas pewangi/alkohol pengering; tolak jika ada bahan iritasi / Senarai Elak',
                        ),
                      ),
                      if (reasons.isNotEmpty) ...[
                        const Divider(height: 18),
                        Text(
                          context.tr(
                            'Matched factors for this item:',
                            'Faktor yang menyumbang bagi produk ini:',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.plum,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...reasons.map(
                          (r) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  size: 14,
                                  color: AppTheme.success,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    r,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // 2. FORMULA SUITABILITY (/100)
                SoftCard(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.science_rounded,
                            color: AppTheme.success,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.tr(
                                '2. Formula Suitability ( / 100)',
                                '2. Kesesuaian Ramuan ( / 100)',
                              ),
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                          if (suitabilityScore != null)
                            TagChip(
                              label: '$suitabilityScore / 100',
                              color: AppTheme.success,
                              filled: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr(
                          'Evaluates the INCI ingredient list itself for gentleness and beneficial actives (25–99/100):',
                          'Menilai kualiti senarai ramuan INCI produk dari segi kelembutan dan bahan aktif bermanfaat (25–99/100):',
                        ),
                        style: const TextStyle(
                          fontSize: 12.4,
                          color: AppTheme.muted,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _pointRow(
                        '78',
                        context.tr(
                          'Clean baseline score (for verified INCI list)',
                          'Skor asas permulaan bagi senarai INCI',
                        ),
                      ),
                      _pointRow(
                        '+4 ea',
                        context.tr(
                          'Each Hero Active suited to your skin type (max +16)',
                          'Setiap Bahan Aktif Hero sesuai jenis kulit (maks +16)',
                        ),
                      ),
                      _pointRow(
                        '+4',
                        context.tr(
                          'Sensitive-skin bonus when zero high/medium irritants exist',
                          'Bonus kulit sensitif apabila tiada bahan perengsa',
                        ),
                      ),
                      _pointRow(
                        '−11 / −5',
                        context.tr(
                          'Watch-out deductions: High severity (−11), Medium (−5), Info (−2)',
                          'Tolakan isu sensitiviti: Risiko tinggi (−11), Sederhana (−5), Info (−2)',
                        ),
                      ),
                      _pointRow(
                        '−14',
                        context.tr(
                          'Deduction for any trigger on your personal Avoid List',
                          'Tolakan bagi bahan dalam Senarai Elak peribadi anda',
                        ),
                      ),
                    ],
                  ),
                ),

                SoftCard(
                  padding: const EdgeInsets.all(13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: AppTheme.plum,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Note: These scores are heuristic educational suitability indicators based on cosmetic INCI science, not clinical medical effectiveness ratings.',
                            'Nota: Skor ini ialah penunjuk kesesuaian pendidikan berasaskan sains ramuan kosmetik INCI, bukan kadar keberkesanan klinikal perubatan.',
                          ),
                          style: const TextStyle(
                            fontSize: 11.6,
                            color: AppTheme.muted,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GradientButton(
            height: 48,
            label: context.tr('Got It', 'Faham'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _pointRow(String badge, String text) {
    final isNeg = badge.startsWith('−') || badge.startsWith('-');
    final color = isNeg ? AppTheme.warning : AppTheme.plum;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12.2,
                color: AppTheme.ink,
                height: 1.38,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
