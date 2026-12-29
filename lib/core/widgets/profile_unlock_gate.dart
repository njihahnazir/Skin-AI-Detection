import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../theme/app_theme.dart';
import 'app_widgets.dart';

/// Frosted Anti-Slop Liquid Glass "Profile-First Unlock Gate" shown when a new
/// user opens an advanced personalised tool (Bottle Scanner, Routine Calendar,
/// or 5-Year Routine Preview) before Skin Atelier knows their skin profile.
class ProfileUnlockGate extends StatelessWidget {
  final IconData icon;
  final String titleEn;
  final String titleMs;
  final String previewEn;
  final String previewMs;
  final List<({String en, String ms})> highlights;
  final bool quizDone;
  final bool scanDone;
  final bool requireFaceScan;
  final VoidCallback? onStartQuiz;
  final VoidCallback? onStartScan;

  const ProfileUnlockGate({
    super.key,
    required this.icon,
    required this.titleEn,
    required this.titleMs,
    required this.previewEn,
    required this.previewMs,
    required this.highlights,
    required this.quizDone,
    required this.scanDone,
    this.requireFaceScan = false,
    this.onStartQuiz,
    this.onStartScan,
  });

  static const Color _pine = Color(0xFF1C3A23);
  static const Color _forest = Color(0xFF254D2E);
  static const Color _ink = Color(0xFF142117);
  static const Color _muted = Color(0xFF4E6251);

  @override
  Widget build(BuildContext context) {
    final needQuiz = !quizDone;
    final needScan = requireFaceScan && !scanDone;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
      children: [
        // Focal smoked-emerald preview card
        LiquidGlassBox(
          radius: 30,
          blurSigma: 30,
          gradient: AppTheme.emeraldGlassGradient,
          darkSurface: true,
          shadows: AppTheme.glowShadow,
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.lock_outline_rounded,
                          size: 13,
                          color: Color(0xFFE5DAC0),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          context.tr(
                            'Personalise to unlock',
                            'Lengkapkan profil untuk buka',
                          ),
                          style: const TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFE5DAC0),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                context.tr(titleEn, titleMs),
                style: AppTheme.editorial(24, color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(previewEn, previewMs),
                style: TextStyle(
                  fontSize: 13,
                  height: 1.48,
                  color: Colors.white.withValues(alpha: 0.84),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Preview of what this feature unlocks
        LiquidGlassBox(
          radius: 24,
          blurSigma: 26,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'What unlocks once Skin Atelier knows your skin',
                  'Apa yang terbuka selepas Skin Atelier kenali kulit anda',
                ),
                style: const TextStyle(
                  fontSize: 14.2,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 12),
              ...highlights.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.check_circle_outline_rounded,
                          size: 17,
                          color: _forest,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          context.tr(item.en, item.ms),
                          style: const TextStyle(
                            fontSize: 12.8,
                            color: _muted,
                            height: 1.4,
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
        const SizedBox(height: 16),

        // Unlock checklist card
        LiquidGlassBox(
          radius: 24,
          blurSigma: 26,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'Complete first to avoid wrong advice',
                  'Lengkapkan dahulu supaya cadangan tepat',
                ),
                style: const TextStyle(
                  fontSize: 14.2,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(
                  'Skin Atelier needs your skin type, sensitivity, and triggers before checking products or building routines.',
                  'Skin Atelier perlu tahu jenis kulit, sensitiviti, dan bahan pencetus anda sebelum menyemak produk atau membina rutin.',
                ),
                style: const TextStyle(
                  fontSize: 12.2,
                  color: _muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              _stepRow(
                context,
                stepNumber: '1',
                title: context.tr('2-Min Skin Quiz', 'Kuiz Kulit 2 Minit'),
                subtitle: context.tr(
                  'Skin type, sensitivity & avoid-ingredients',
                  'Jenis kulit, sensitiviti & bahan elak',
                ),
                done: quizDone,
                requiredStep: true,
              ),
              const SizedBox(height: 10),
              _stepRow(
                context,
                stepNumber: '2',
                title: context.tr('AI Face Scan', 'Imbasan Muka AI'),
                subtitle: requireFaceScan
                    ? context.tr(
                        'Required to preview visual changes on your face',
                        'Diperlukan untuk pratonton visual pada wajah anda',
                      )
                    : context.tr(
                        'Recommended · adds visual cues (redness, spots)',
                        'Disyorkan · tambah petunjuk visual (kemerahan, cela)',
                      ),
                done: scanDone,
                requiredStep: requireFaceScan,
              ),
              const SizedBox(height: 18),
              if (needQuiz)
                Pressable(
                  onTap: () {
                    Navigator.maybePop(context);
                    onStartQuiz?.call();
                  },
                  child: Container(
                    height: 48,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: _pine,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: AppTheme.glowShadow,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.quiz_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          context.tr('Start 2-min quiz', 'Mula kuiz 2 minit'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (needQuiz && (needScan || onStartScan != null))
                const SizedBox(height: 10),
              if (needScan || (!needQuiz && !scanDone && onStartScan != null))
                Pressable(
                  onTap: () {
                    Navigator.maybePop(context);
                    onStartScan?.call();
                  },
                  child: Container(
                    height: 48,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: needQuiz
                          ? Colors.white.withValues(alpha: 0.72)
                          : _pine,
                      borderRadius: BorderRadius.circular(999),
                      border: needQuiz
                          ? Border.all(
                              color: _pine.withValues(alpha: 0.25),
                            )
                          : null,
                      boxShadow: needQuiz ? null : AppTheme.glowShadow,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.center_focus_strong_rounded,
                          size: 18,
                          color: needQuiz ? _pine : Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          context.tr('Scan your face', 'Imbas wajah anda'),
                          style: TextStyle(
                            color: needQuiz ? _pine : Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stepRow(
    BuildContext context, {
    required String stepNumber,
    required String title,
    required String subtitle,
    required bool done,
    required bool requiredStep,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: done
            ? AppTheme.success.withValues(alpha: 0.08)
            : Colors.white.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: done
              ? AppTheme.success.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.85),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? AppTheme.success : _pine.withValues(alpha: 0.12),
            ),
            alignment: Alignment.center,
            child: done
                ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                : Text(
                    stepNumber,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _pine,
                    ),
                  ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.4,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 11.6, color: _muted),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: done
                  ? AppTheme.success.withValues(alpha: 0.14)
                  : (requiredStep
                      ? _pine.withValues(alpha: 0.10)
                      : Colors.black.withValues(alpha: 0.05)),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              done
                  ? context.tr('Done', 'Siap')
                  : (requiredStep
                      ? context.tr('Required', 'Wajib')
                      : context.tr('Optional', 'Pilihan')),
              style: TextStyle(
                fontSize: 10.6,
                fontWeight: FontWeight.w700,
                color: done ? AppTheme.success : _forest,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
