import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// Interactive bilingual User Guideline sheet explaining the exact
/// 4-step SkinAI flow ("What to tap next?") plus bonus AI tools.
class UserGuideSheet extends StatelessWidget {
  final bool step1Done;
  final bool step2Done;
  final bool step3Done;
  final VoidCallback onStep1;
  final VoidCallback onStep2;
  final VoidCallback onStep3;
  final VoidCallback onStep4;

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
      builder: (context, scrollController) => Container(
        decoration: const BoxDecoration(
          color: AppTheme.cream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 4.5,
              decoration: BoxDecoration(
                color: AppTheme.line,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: AppTheme.heroGradient,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.menu_book_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'How to Use SkinAI',
                            'Panduan Penggunaan SkinAI',
                          ),
                          style: AppTheme.display(20, color: AppTheme.plum),
                        ),
                        Text(
                          context.tr(
                            'Follow these 4 easy steps — tap any step to jump straight there!',
                            'Ikut 4 langkah mudah ini — tekan mana-mana langkah untuk terus ke sana!',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: AppTheme.muted),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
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
                    icon: Icons.quiz_rounded,
                    title: context.tr(
                      'Answer the 2-Min Skin Quiz',
                      'Jawab Kuiz Kulit 2 Minit',
                    ),
                    desc: context.tr(
                      '8 real-life skin scenarios calculate your skin type, concerns, sensitivity & RM budget.',
                      '8 senario kulit harian mengira jenis kulit, masalah kulit, sensitiviti & bajet RM anda.',
                    ),
                    cta: step2Done
                        ? context.tr('Update Quiz', 'Kemaskini Kuiz')
                        : context.tr('Start Quiz →', 'Mula Kuiz →'),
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
                      'Take a selfie or upload a face photo. Our 100% offline CNN checks 4 skin classes — if confidence ≥80%, it boosts your product ranking!',
                      'Ambil swafoto atau muat naik foto wajah. CNN luar talian 100% menyemak 4 jenis kulit — jika keyakinan ≥80%, ia membantu susunan produk!',
                    ),
                    cta: context.tr('Go to AI Face Scan →', 'Ke Imbasan Muka AI →'),
                    onTap: () {
                      Navigator.pop(context);
                      onStep3();
                    },
                  ),
                  _GuideStepTile(
                    number: 4,
                    done: false,
                    isNext: nextIdx == 4,
                    icon: Icons.shopping_bag_rounded,
                    title: context.tr(
                      'Explore Matches, Compare & QR Passport',
                      'Teroka Produk, Banding & Pasport QR',
                    ),
                    desc: context.tr(
                      'Browse 350+ Watsons MY products, tap any item to decode INCI, compare 2–3 items side-by-side, or generate your shareable QR Digital Skin Passport.',
                      'Teroka 350+ produk Watsons MY, tekan produk untuk semak INCI, banding 2–3 produk sebelah-menyebelah, atau jana Pasport Kulit Digital QR anda.',
                    ),
                    cta: context.tr('Explore Matched Products →', 'Lihat Produk Padan →'),
                    onTap: () {
                      Navigator.pop(context);
                      onStep4();
                    },
                  ),
                  const SizedBox(height: 12),
                  SoftCard(
                    gradient: AppTheme.softGradient,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              color: AppTheme.plum,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              context.tr(
                                'Extra Smart Tools on Home',
                                'Alat Pintar Tambahan di Utama',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: AppTheme.plum,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.tr(
                            '• Bottle OCR Scan: Point camera at any real skincare bottle INCI label for an instant safety check.\n• SkinAI Advisor Chat: Ask about dry/oily products, RM budget, active layering, or routines anytime.\n• Kiosk Reset Icon (top bar): Resets current visitor in 1 tap during booth demos.',
                            '• Imbas Botol INCI (OCR): Halakan kamera ke label ramuan botol sebenar untuk semakan keselamatan segera.\n• Penasihat Skincare AI: Tanya cadangan produk, bajet RM, gabungan bahan aktif, atau rutin bila-bila masa.\n• Ikon Mod Kiosk (bar atas): Set semula pelawat semasa dalam 1 klik ketika pameran.',
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.ink,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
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
    return SoftCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      border: isNext
          ? Border.all(color: AppTheme.roseDeep, width: 1.8)
          : Border.all(color: AppTheme.line),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? AppTheme.success
                  : (isNext ? AppTheme.plum : AppTheme.sand),
            ),
            alignment: Alignment.center,
            child: done
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                : Text(
                    '$number',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: isNext ? Colors.white : AppTheme.plum,
                      fontSize: 15,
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
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    if (isNext)
                      TagChip(
                        label: context.tr('NEXT', 'SETERUSNYA'),
                        color: AppTheme.roseDeep,
                        filled: true,
                      )
                    else if (done)
                      TagChip(
                        label: context.tr('DONE', 'SELESAI'),
                        color: AppTheme.success,
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  desc,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.muted,
                    height: 1.42,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(icon, size: 15, color: AppTheme.plum),
                    const SizedBox(width: 6),
                    Text(
                      cta,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.plum,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
