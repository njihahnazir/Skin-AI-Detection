import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/liquid_glass_shader.dart';

/// Interactive bilingual User Guideline sheet explaining the exact
/// 4-step Skin Atelier flow ("What to tap next?") plus bonus AI tools.
class UserGuideSheet extends StatelessWidget {
  final bool step1Done;
  final bool step2Done;
  final bool step3Done;
  final VoidCallback onStep1;
  final VoidCallback onStep2;
  final VoidCallback onStep3;
  final VoidCallback onStep4;

  static const Color _inkDark = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);
  static const Color _emeraldBtn = Color(0xFF1C3A23);

  const UserGuideSheet({
    super.key,
    required this.step1Done,
    required this.step2Done,
    required this.step3Done,
    required this.onStep1,
    required this.onStep2,
    required this.onStep3,
    required this.onStep4,
  });

  static Future<void> show(
    BuildContext context, {
    required bool step1Done,
    required bool step2Done,
    required bool step3Done,
    required VoidCallback onStep1,
    required VoidCallback onStep2,
    required VoidCallback onStep3,
    required VoidCallback onStep4,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => UserGuideSheet(
        step1Done: step1Done,
        step2Done: step2Done,
        step3Done: step3Done,
        onStep1: onStep1,
        onStep2: onStep2,
        onStep3: onStep3,
        onStep4: onStep4,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nextIdx = !step1Done
        ? 1
        : (!step2Done ? 2 : (!step3Done ? 3 : 4));

    return DraggableScrollableSheet(
      initialChildSize: 0.84,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: BackdropFilter(
          filter: LiquidGlassShaderEngine.buildBackdropFilter(
            blurSigma: 28,
            radius: 30,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xEBF7F6F0),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(30)),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.92),
                  width: 1.4,
                ),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _inkDark.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 14, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(
                                'How to Use Skin Atelier',
                                'Panduan Penggunaan Skin Atelier',
                              ),
                              style: AppTheme.editorial(23, color: _inkDark),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              context.tr(
                                'Follow these 4 steps. Tap any step to jump straight there.',
                                'Ikut 4 langkah ini. Tekan mana-mana langkah untuk terus ke sana.',
                              ),
                              style: const TextStyle(
                                fontSize: 12.2,
                                color: _mutedOlive,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GlassCircleButton(
                        icon: Icons.close_rounded,
                        size: 34,
                        tooltip: context.tr('Close', 'Tutup'),
                        onTap: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  color: _emeraldBtn.withValues(alpha: 0.10),
                ),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                    children: [
                      _GuideStepTile(
                        number: 1,
                        done: step1Done,
                        isNext: nextIdx == 1,
                        icon: Icons.badge_outlined,
                        title: context.tr(
                          'Set Nickname & Age Group',
                          'Tetapkan Nama & Kumpulan Umur',
                        ),
                        desc: context.tr(
                          'No account or password needed. Age group enables Teen-Safe (<18) ingredient protection automatically.',
                          'Tiada akaun atau kata laluan diperlukan. Kumpulan umur mengaktifkan pelindung bahan Selamat Remaja (<18) secara automatik.',
                        ),
                        cta: context.tr('Open Guest Setup', 'Buka Profil Tetamu'),
                        onTap: () {
                          Navigator.pop(context);
                          onStep1();
                        },
                      ),
                      _GuideStepTile(
                        number: 2,
                        done: step2Done,
                        isNext: nextIdx == 2,
                        icon: Icons.quiz_outlined,
                        title: context.tr(
                          'Answer the 2-Min Skin Quiz',
                          'Jawab Kuiz Kulit 2 Minit',
                        ),
                        desc: context.tr(
                          '8 real-life skin scenarios calculate your skin type, concerns, sensitivity, and RM budget.',
                          '8 senario kulit harian mengira jenis kulit, masalah kulit, sensitiviti, dan bajet RM anda.',
                        ),
                        cta: step2Done
                            ? context.tr('Update Quiz', 'Kemaskini Kuiz')
                            : context.tr('Start Quiz', 'Mula Kuiz'),
                        onTap: () {
                          Navigator.pop(context);
                          onStep2();
                        },
                      ),
                      _GuideStepTile(
                        number: 3,
                        done: step3Done,
                        isNext: nextIdx == 3,
                        icon: Icons.center_focus_strong_rounded,
                        title: context.tr(
                          'Run AI Face Scan (Optional Hybrid Boost)',
                          'Imbasan Muka AI (Pilihan Gabungan Hibrid)',
                        ),
                        desc: context.tr(
                          'Take a selfie or upload a face photo. Our offline CNN checks 4 skin classes, and when confidence is 80% or higher it boosts your product ranking.',
                          'Ambil swafoto atau muat naik foto wajah. CNN luar talian menyemak 4 jenis kulit, dan jika keyakinan 80% ke atas ia membantu susunan produk anda.',
                        ),
                        cta: context.tr(
                          'Go to AI Face Scan',
                          'Ke Imbasan Muka AI',
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          onStep3();
                        },
                      ),
                      _GuideStepTile(
                        number: 4,
                        done: false,
                        isNext: nextIdx == 4,
                        icon: Icons.shopping_bag_outlined,
                        title: context.tr(
                          'Explore Matches, Compare & QR Passport',
                          'Teroka Produk, Banding & Pasport QR',
                        ),
                        desc: context.tr(
                          'Browse 1,162 Watsons MY products, tap any item to decode INCI, compare 2 to 3 items side-by-side, or generate your shareable QR Digital Skin Passport.',
                          'Teroka 1,162 produk Watsons MY, tekan produk untuk semak INCI, banding 2 hingga 3 produk sebelah-menyebelah, atau jana Pasport Kulit Digital QR anda.',
                        ),
                        cta: context.tr(
                          'Explore Matched Products',
                          'Lihat Produk Padan',
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          onStep4();
                        },
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.94),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.tune_rounded,
                                  color: _emeraldBtn,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  context.tr(
                                    'More Tools on Home',
                                    'Alat Tambahan di Utama',
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.8,
                                    color: _inkDark,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.tr(
                                '• Bottle OCR Scan: Point your camera at any skincare bottle INCI label for a quick safety check.\n• Skin Atelier Advisor Chat: Ask about skin concerns, RM budget, active layering, or routines anytime.\n• Reset Icon (top bar): Clears the current visitor session in one tap for booth demos.',
                                '• Imbas Botol INCI (OCR): Halakan kamera ke label ramuan botol sebenar untuk semakan keselamatan segera.\n• Penasihat Skincare AI: Tanya cadangan produk, bajet RM, gabungan bahan aktif, atau rutin bila-bila masa.\n• Ikon Mod Kiosk (bar atas): Set semula pelawat semasa dalam satu klik ketika pameran.',
                              ),
                              style: const TextStyle(
                                fontSize: 12.4,
                                color: _mutedOlive,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Pressable(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          height: 48,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: _emeraldBtn,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            context.tr('Got It', 'Faham'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GuideStepTile extends StatelessWidget {
  final int number;
  final bool done;
  final bool isNext;
  final IconData icon;
  final String title;
  final String desc;
  final String cta;
  final VoidCallback onTap;

  static const Color _inkDark = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);
  static const Color _emeraldBtn = Color(0xFF1C3A23);

  const _GuideStepTile({
    required this.number,
    required this.done,
    required this.isNext,
    required this.icon,
    required this.title,
    required this.desc,
    required this.cta,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: isNext
                ? Colors.white.withValues(alpha: 0.90)
                : Colors.white.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isNext
                  ? _emeraldBtn.withValues(alpha: 0.65)
                  : Colors.white.withValues(alpha: 0.92),
              width: isNext ? 1.5 : 1.1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done
                      ? AppTheme.success
                      : (isNext
                          ? _emeraldBtn
                          : _emeraldBtn.withValues(alpha: 0.10)),
                ),
                alignment: Alignment.center,
                child: done
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 18,
                      )
                    : Text(
                        '$number',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isNext ? Colors.white : _emeraldBtn,
                          fontSize: 14,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: _inkDark,
                            ),
                          ),
                        ),
                        if (isNext)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _emeraldBtn,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              context.tr('Next', 'Seterusnya'),
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          )
                        else if (done)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.success.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              context.tr('Done', 'Selesai'),
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.success,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      desc,
                      style: const TextStyle(
                        fontSize: 12.3,
                        color: _mutedOlive,
                        height: 1.42,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(icon, size: 15, color: _emeraldBtn),
                        const SizedBox(width: 6),
                        Text(
                          cta,
                          style: const TextStyle(
                            fontSize: 12.4,
                            fontWeight: FontWeight.w700,
                            color: _emeraldBtn,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 13,
                          color: _emeraldBtn,
                        ),
                      ],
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
