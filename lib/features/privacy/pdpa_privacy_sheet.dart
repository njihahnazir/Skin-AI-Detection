import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// Bilingual (EN | BM) Malaysia PDPA 2010 Privacy Notice & Non-Medical Legal Disclaimer.
class PdpaPrivacySheet extends StatelessWidget {
  const PdpaPrivacySheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PdpaPrivacySheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
      decoration: const BoxDecoration(
        color: AppTheme.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.verified_user_rounded,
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
                        'Privacy Policy (PDPA 2010)',
                        'Polisi Privasi (PDPA 2010)',
                      ),
                      style: AppTheme.display(18),
                    ),
                    Text(
                      context.tr(
                        'Personal Data Protection Act 2010 (Malaysia)',
                        'Akta Perlindungan Data Peribadi 2010 (Malaysia)',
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
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: ListView(
              children: [
                _policyCard(
                  icon: Icons.smartphone_rounded,
                  color: AppTheme.success,
                  title: context.tr(
                    '1. What Stays 100% On Your Device',
                    '1. Data Yang Kekal 100% Dalam Peranti Anda',
                  ),
                  body: context.tr(
                    '• Your facial photos / selfies are processed strictly on-device and are NEVER uploaded to any cloud database.\n• Your nickname, saved quiz answers, scan history, and daily AM/PM routine logs remain locally on your phone/browser.\n• Your QR Digital Skin Passport encodes summary text directly in the QR link without storing your personal profile on any server.',
                    '• Swafoto / gambar wajah anda diproses sepenuhnya pada peranti dan TIDAK sesekali dimuat naik ke mana-mana pangkalan data awan.\n• Nama panggilan, jawapan kuiz, sejarah imbasan dan rekod rutin AM/PM kekal disimpan secara setempat pada telefon/pelayar anda.\n• Pasport Kulit Digital QR mengekod ringkasan terus dalam pautan QR tanpa menyimpan profil peribadi di pelayan.',
                  ),
                ),
                _policyCard(
                  icon: Icons.analytics_outlined,
                  color: AppTheme.plum,
                  title: context.tr(
                    '2. Optional Anonymous Cloud Research (Supabase)',
                    '2. Statistik Penyelidikan Tanpa Nama (Pilihan / Opt-In)',
                  ),
                  body: context.tr(
                    'ONLY if you actively tick the opt-in consent box, SkinAI sends an anonymous statistical count to our UTeM academic Supabase database:\n• Fields shared: Age Group (e.g. 18–25), Skin Type (e.g. Oily), Confidence %, Sensitivity level, Skin Concerns, and Platform.\n• NEVER shared: Name, face photo, email, phone number, or device ID.\n• Because the record cannot identify any person, your identity remains 100% private. You may opt out anytime in Profile.',
                    'HANYA jika anda sendiri menanda kotak persetujuan (Opt-In), SkinAI akan menghantar rekod statistik tanpa nama ke pangkalan data akademik Supabase kami:\n• Data yang dikongsi: Kumpulan Umur (cth. 18–25), Jenis Kulit (cth. Berminyak), Peratus Keyakinan, Tahap Sensitiviti, Fokus Kulit dan Platform.\n• TIDAK PERNAH dikongsi: Nama, gambar muka, emel, nombor telefon atau ID peranti.\n• Rekod ini tidak dapat mengenal pasti identiti individu. Anda boleh mematikan persetujuan ini bila-bila masa di halaman Profil.',
                  ),
                ),
                _policyCard(
                  icon: Icons.health_and_safety_outlined,
                  color: AppTheme.warning,
                  title: context.tr(
                    '3. Non-Medical Educational Disclaimer',
                    '3. Penafian Pendidikan (Bukan Perubatan)',
                  ),
                  body: context.tr(
                    'SkinAI is an academic skincare recommendation and ingredient education system (UTeM FAIX Workshop II). It does NOT provide medical diagnosis, clinical dermatology treatment, or prescriptions. Always consult a licensed doctor or dermatologist for medical skin conditions, burns, allergies, or severe acne.',
                    'SkinAI ialah sistem akademik cadangan produk skincare dan pendidikan ramuan INCI (UTeM FAIX Workshop II). Ia BUKAN diagnosis perubatan, rawatan klinikal atau preskripsi doktor. Sila rujuk doktor atau pakar kulit bertauliah bagi penyakit kulit, melecur, alahan atau jerawat kronik.',
                  ),
                ),
                _policyCard(
                  icon: Icons.delete_outline_rounded,
                  color: AppTheme.danger,
                  title: context.tr(
                    '4. Your PDPA Rights & Instant Data Erasure',
                    '4. Hak PDPA Anda & Pemadaman Serta-Merta',
                  ),
                  body: context.tr(
                    'You have full control over your local data. Tap "Reset All App Data" in Profile (or the Kiosk Reset button on Home) at any time to immediately erase all stored quizzes, scans, nickname, and routine records from this device.',
                    'Anda mempunyai kawalan penuh ke atas data setempat anda. Tekan "Padam Semua Data Aplikasi" di Profil (atau butang Mod Kiosk di halaman utama) pada bila-bila masa untuk memadam semua kuiz, imbasan, nama dan rekod rutin daripada peranti ini serta-merta.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GradientButton(
            height: 48,
            label: context.tr('I Understand', 'Saya Faham'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _policyCard({
    required IconData icon,
    required Color color,
    required String title,
    required String body,
  }) {
    return SoftCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: const TextStyle(
              fontSize: 12.4,
              color: AppTheme.muted,
              height: 1.48,
            ),
          ),
        ],
      ),
    );
  }
}
