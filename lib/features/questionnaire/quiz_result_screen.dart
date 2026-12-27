import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../passport/skin_passport_screen.dart';
import 'questionnaire_data.dart';

class QuizResultScreen extends StatelessWidget {
  final Map<String, dynamic> answers;

  static const Color _inkDark = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);
  static const Color _emeraldBtn = Color(0xFF1C3A23);
  static const Color _emeraldAccent = Color(0xFF254D2E);

  const QuizResultScreen({super.key, required this.answers});

  List<String> _stringList(dynamic value) {
    if (value is! List) return const [];
    return value.map((e) => e.toString()).toList();
  }

  List<({String time, String stepEn, String stepMs, IconData icon})>
      _buildRoutine(String skinType, List<String> concerns, String sensitivity) {
    final lowerSkin = skinType.toLowerCase();
    final hasAcne = concerns.any((c) => c.toLowerCase().contains('acne'));
    final hasRedness = concerns.any((c) => c.toLowerCase().contains('redness'));
    final isSensitive = sensitivity == 'Often';

    final treatmentEn = isSensitive || hasRedness
        ? 'Centella / Panthenol Calming Serum'
        : (hasAcne || lowerSkin == 'oily'
            ? 'Niacinamide or Gentle BHA Serum'
            : (lowerSkin == 'dry'
                ? 'Hyaluronic Acid + Ceramide Serum'
                : 'Balancing Hydrating Serum'));

    final treatmentMs = isSensitive || hasRedness
        ? 'Serum Penenang Centella / Panthenol'
        : (hasAcne || lowerSkin == 'oily'
            ? 'Serum Niacinamide atau BHA Lembut'
            : (lowerSkin == 'dry'
                ? 'Serum Asid Hialuronik + Ceramide'
                : 'Serum Hidrasi Seimbang'));

    final moistEn = lowerSkin == 'oily'
        ? 'Lightweight Oil-Free Gel Moisturiser'
        : (lowerSkin == 'dry'
            ? 'Rich Barrier-Repair Ceramide Cream'
            : 'Balanced Water-Cream Moisturiser');

    final moistMs = lowerSkin == 'oily'
        ? 'Pelembap Gel Ringan Tanpa Minyak'
        : (lowerSkin == 'dry'
            ? 'Krim Pelembap Kaya Ceramide'
            : 'Pelembap Krim-Air Seimbang');

    return [
      (
        time: 'AM + PM',
        stepEn: 'Low-pH Gentle Facial Cleanser',
        stepMs: 'Pencuci Muka Lembut pH Rendah',
        icon: Icons.bubble_chart_rounded,
      ),
      (
        time: 'AM + PM',
        stepEn: treatmentEn,
        stepMs: treatmentMs,
        icon: Icons.science_outlined,
      ),
      (
        time: 'AM + PM',
        stepEn: moistEn,
        stepMs: moistMs,
        icon: Icons.spa_outlined,
      ),
      (
        time: 'AM ONLY',
        stepEn: 'Broad-Spectrum Sunscreen SPF 50+ PA++++',
        stepMs: 'Pelindung UV SPF 50+ PA++++ (Waktu Pagi)',
        icon: Icons.wb_sunny_outlined,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final skinType = answers['skinType']?.toString() ?? 'Normal';
    final quizConfidence = (answers['quizConfidence'] as num?)?.toDouble();
    final quizBand = answers['quizConfidenceBand']?.toString() ?? '';
    final style = SkinTypeStyle.of(skinType);
    final concerns = _stringList(answers['skinConcerns']);
    final sensitivity = answers['sensitivity']?.toString() ?? 'Never';
    final categories = _stringList(answers['productCategories']);
    final budget = answers['budget']?.toString() ?? 'Not sure';
    final routineSteps = _buildRoutine(skinType, concerns, sensitivity);

    final sensLabel = sensitivity == 'Often'
        ? context.tr('High (Reactive)', 'Tinggi (Mudah Sensitif)')
        : (sensitivity == 'Sometimes'
            ? context.tr('Moderate', 'Sederhana')
            : context.tr('Resilient (Low)', 'Tahan Lasak (Rendah)'));

    final sensColor = sensitivity == 'Often'
        ? AppTheme.danger
        : (sensitivity == 'Sometimes' ? AppTheme.warning : AppTheme.success);

    final confidenceLine = (quizConfidence != null && quizConfidence > 0)
        ? (quizBand == 'strong'
            ? context.tr(
                'Quiz confidence: ${quizConfidence.toStringAsFixed(0)}% · Strong match',
                'Keyakinan kuiz: ${quizConfidence.toStringAsFixed(0)}% · Padanan kukuh',
              )
            : (quizBand == 'moderate'
                ? context.tr(
                    'Quiz confidence: ${quizConfidence.toStringAsFixed(0)}% · Moderate (verify with Face Scan)',
                    'Keyakinan kuiz: ${quizConfidence.toStringAsFixed(0)}% · Sederhana (sahkan dengan Imbasan Wajah)',
                  )
                : context.tr(
                    'Quiz confidence: ${quizConfidence.toStringAsFixed(0)}% · Mixed signs, try Face Scan',
                    'Keyakinan kuiz: ${quizConfidence.toStringAsFixed(0)}% · Tanda bercampur, cuba Imbasan Wajah',
                  )))
        : null;

    return Scaffold(
      backgroundColor: AppTheme.cream,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              // CLEAN EDITORIAL TOP BAR
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                child: Row(
                  children: [
                    GlassCircleButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      size: 38,
                      tooltip: context.tr('Back', 'Kembali'),
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.tr('Your Skin Story', 'Kisah Kulit Anda'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.editorial(24, color: _inkDark),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const LanguageToggle(),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
                  children: [
                    // FOCAL EMERALD HERO REVEAL
                    FadeSlideIn(
                      index: 0,
                      child: LiquidGlassBox(
                        radius: 28,
                        blurSigma: 30,
                        gradient: AppTheme.emeraldGlassGradient,
                        darkSurface: true,
                        shadows: AppTheme.glowShadow,
                        padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                        child: Column(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.28),
                                ),
                              ),
                              child: Icon(
                                style.icon,
                                size: 30,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              context.tr(
                                'Quiz skin profile',
                                'Profil kuiz kulit',
                              ),
                              style: const TextStyle(
                                color: Color(0xFFE5DAC0),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              context.tr(
                                '${style.en} Skin',
                                'Kulit ${style.ms}',
                              ),
                              textAlign: TextAlign.center,
                              style: AppTheme.editorial(32, color: Colors.white),
                            ),
                            if (confidenceLine != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                confidenceLine,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFFE5DAC0),
                                  fontSize: 12.2,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Text(
                              context.tr(style.descEn, style.descMs),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.84),
                                fontSize: 13.4,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // CONCERNS & SENSITIVITY
                    FadeSlideIn(
                      index: 1,
                      child: LiquidGlassBox(
                        radius: 26,
                        blurSigma: 26,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(
                                'Detected Focus Areas',
                                'Fokus & Keperluan Kulit',
                              ),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _inkDark,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: concerns
                                  .map(
                                    (c) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _emeraldBtn
                                            .withValues(alpha: 0.09),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        QuestionnaireData.translateConcern(
                                          c,
                                          context.isMalay,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 12.2,
                                          fontWeight: FontWeight.w700,
                                          color: _emeraldAccent,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 16),
                            Divider(
                              height: 1,
                              color: _emeraldBtn.withValues(alpha: 0.12),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  color: sensColor,
                                  size: 19,
                                ),
                                const SizedBox(width: 9),
                                Text(
                                  context.tr(
                                    'Sensitivity Level',
                                    'Tahap Sensitiviti',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 13.2,
                                    color: _mutedOlive,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sensColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    sensLabel,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: sensColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // RECOMMENDED ROUTINE BLUEPRINT
                    FadeSlideIn(
                      index: 2,
                      child: LiquidGlassBox(
                        radius: 26,
                        blurSigma: 26,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(
                                'Suggested AM / PM Routine',
                                'Cadangan Rutin Pagi & Malam',
                              ),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _inkDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.tr(
                                'Built around your answers to balance without overwhelming your skin.',
                                'Disusun mengikut jawapan anda supaya kulit seimbang tanpa beban berlebihan.',
                              ),
                              style: const TextStyle(
                                fontSize: 12.4,
                                color: _mutedOlive,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 14),
                            ...routineSteps.map(
                              (r) => Container(
                                margin: const EdgeInsets.only(bottom: 9),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.64),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.88),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      r.icon,
                                      color: _emeraldAccent,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 11),
                                    Expanded(
                                      child: Text(
                                        context.tr(r.stepEn, r.stepMs),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.2,
                                          color: _inkDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _emeraldBtn
                                            .withValues(alpha: 0.09),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        r.time,
                                        style: const TextStyle(
                                          fontSize: 10.8,
                                          fontWeight: FontWeight.w700,
                                          color: _emeraldAccent,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // SHOPPING FILTER SUMMARY
                    FadeSlideIn(
                      index: 3,
                      child: LiquidGlassBox(
                        radius: 26,
                        blurSigma: 26,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(
                                'Your Shopping Filters',
                                'Tapisan Belian Anda',
                              ),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _inkDark,
                              ),
                            ),
                            const SizedBox(height: 11),
                            Row(
                              children: [
                                const Icon(
                                  Icons.shopping_bag_outlined,
                                  size: 18,
                                  color: _emeraldAccent,
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    categories.join(', '),
                                    style: const TextStyle(
                                      fontSize: 13.4,
                                      fontWeight: FontWeight.w700,
                                      color: _inkDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.payments_outlined,
                                  size: 18,
                                  color: _emeraldAccent,
                                ),
                                const SizedBox(width: 9),
                                Text(
                                  '${context.tr('Budget', 'Bajet')}: $budget',
                                  style: const TextStyle(
                                    fontSize: 13.2,
                                    color: _mutedOlive,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // PRIMARY PILL CTA
                    Pressable(
                      onTap: () => Navigator.pop(context, 'discover'),
                      child: Container(
                        height: 52,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: _emeraldBtn,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: AppTheme.glowShadow,
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.tr(
                                'See My Product Matches',
                                'Lihat Cadangan Produk',
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14.2,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 7),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 17,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // SECONDARY FROSTED PILL: FACE SCAN
                    Pressable(
                      onTap: () => Navigator.pop(context, 'scan'),
                      child: LiquidGlassBox(
                        radius: 999,
                        blurSigma: 24,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.center_focus_strong_rounded,
                              size: 18,
                              color: _emeraldBtn,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                context.tr(
                                  'Run AI Face Scan (Hybrid Boost)',
                                  'Imbas Muka AI (Gabungan Hibrid)',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.4,
                                  fontWeight: FontWeight.w700,
                                  color: _emeraldBtn,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // SECONDARY FROSTED PILL: QR PASSPORT
                    Pressable(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SkinPassportScreen(),
                          ),
                        );
                      },
                      child: LiquidGlassBox(
                        radius: 999,
                        blurSigma: 24,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.qr_code_2_rounded,
                              size: 18,
                              color: _emeraldBtn,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                context.tr(
                                  'Show QR Digital Skin Passport',
                                  'Papar Pasport Kulit Digital QR',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.4,
                                  fontWeight: FontWeight.w700,
                                  color: _emeraldBtn,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),
                    Text(
                      context.tr(
                        'Tip: Pair your Skin Quiz with an AI Face Scan in the Scan tab for hybrid AI + Quiz ranking.',
                        'Tip: Gabungkan Kuiz Kulit ini dengan Imbasan Muka AI di tab Imbas untuk susunan hibrid AI + Kuiz.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: _mutedOlive,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
