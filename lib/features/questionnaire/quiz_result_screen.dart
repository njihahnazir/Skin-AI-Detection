import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../passport/skin_passport_screen.dart';
import 'questionnaire_data.dart';

class QuizResultScreen extends StatelessWidget {
  final Map<String, dynamic> answers;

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
        icon: Icons.science_rounded,
      ),
      (
        time: 'AM + PM',
        stepEn: moistEn,
        stepMs: moistMs,
        icon: Icons.spa_rounded,
      ),
      (
        time: 'AM ONLY',
        stepEn: 'Broad-Spectrum Sunscreen SPF 50+ PA++++',
        stepMs: 'Pelindung UV SPF 50+ PA++++ (Waktu Pagi)',
        icon: Icons.wb_sunny_rounded,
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

    return Scaffold(
      backgroundColor: AppTheme.cream,
      appBar: AppBar(
        title: Text(context.tr('Your Skin Story', 'Kisah Kulit Anda')),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: LanguageToggle(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
        children: [
          // HERO REVEAL
          FadeSlideIn(
            index: 0,
            child: SoftCard(
              gradient: AppTheme.heroGradient,
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(style.icon, size: 38, color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    context.tr(
                      'YOUR QUIZ SKIN PROFILE',
                      'PROFIL KUIZ KULIT ANDA',
                    ),
                    style: const TextStyle(
                      color: AppTheme.peach,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr('${style.en} Skin', 'Kulit ${style.ms}'),
                    textAlign: TextAlign.center,
                    style: AppTheme.display(34, color: Colors.white),
                  ),
                  if (quizConfidence != null && quizConfidence > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        quizBand == 'strong'
                            ? context.tr(
                                'Quiz Confidence: ${quizConfidence.toStringAsFixed(0)}% • Strong match',
                                'Keyakinan Kuiz: ${quizConfidence.toStringAsFixed(0)}% • Padanan kukuh',
                              )
                            : (quizBand == 'moderate'
                                ? context.tr(
                                    'Quiz Confidence: ${quizConfidence.toStringAsFixed(0)}% • Moderate (verify with Face Scan)',
                                    'Keyakinan Kuiz: ${quizConfidence.toStringAsFixed(0)}% • Sederhana (sahkan dengan Imbasan Wajah)',
                                  )
                                : context.tr(
                                    'Quiz Confidence: ${quizConfidence.toStringAsFixed(0)}% • Mixed signs — try AI Face Scan',
                                    'Keyakinan Kuiz: ${quizConfidence.toStringAsFixed(0)}% • Tanda bercampur — cuba Imbasan Wajah AI',
                                  )),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    context.tr(style.descEn, style.descMs),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // CONCERNS & SENSITIVITY
          FadeSlideIn(
            index: 1,
            child: SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Detected Focus Areas',
                      'Fokus & Keperluan Kulit',
                    ),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: concerns
                        .map(
                          (c) => TagChip(
                            label: QuestionnaireData.translateConcern(
                              c,
                              context.isMalay,
                            ),
                            color: AppTheme.plum,
                            icon: Icons.auto_awesome,
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(Icons.shield_outlined, color: sensColor, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        context.tr('Sensitivity Level:', 'Tahap Sensitiviti:'),
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      TagChip(label: sensLabel, color: sensColor),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // RECOMMENDED ROUTINE BLUEPRINT
          FadeSlideIn(
            index: 2,
            child: SoftCard(
              gradient: AppTheme.softGradient,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Suggested AM / PM Routine',
                      'Cadangan Rutin Pagi & Malam',
                    ),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.tr(
                      'Built around your answers to balance without overwhelming your skin.',
                      'Disusun mengikut jawapan anda supaya kulit seimbang tanpa beban berlebihan.',
                    ),
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.muted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ...routineSteps.map(
                    (r) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Row(
                        children: [
                          Icon(r.icon, color: AppTheme.plum, size: 21),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              context.tr(r.stepEn, r.stepMs),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          TagChip(label: r.time, color: AppTheme.roseDeep),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // SHOPPING FILTER SUMMARY
          FadeSlideIn(
            index: 3,
            child: SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Your Shopping Filters',
                      'Tapisan Belian Anda',
                    ),
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.shopping_bag_outlined,
                        size: 18,
                        color: AppTheme.plum,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          categories.join(', '),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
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
                        color: AppTheme.plum,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${context.tr('Budget', 'Bajet')}: $budget',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          GradientButton(
            label: context.tr(
              'Next Step: See My Product Matches →',
              'Seterusnya: Lihat Cadangan Produk →',
            ),
            icon: Icons.auto_awesome,
            onPressed: () => Navigator.pop(context, 'discover'),
          ),

          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pop(context, 'scan'),
              icon: const Icon(Icons.center_focus_strong_rounded, size: 19),
              label: Text(
                context.tr(
                  'Next Step: Run AI Face Scan (Hybrid Boost)',
                  'Seterusnya: Imbas Muka AI (Gabungan Hibrid)',
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SkinPassportScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.qr_code_2_rounded, size: 19),
              label: Text(
                context.tr(
                  'Show QR Digital Skin Passport',
                  'Papar Pasport Kulit Digital QR',
                ),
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
              color: AppTheme.muted,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
