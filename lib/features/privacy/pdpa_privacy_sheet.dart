import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/liquid_glass_shader.dart';

/// Bilingual (EN | BM) Malaysia PDPA 2010 Privacy Notice & Non-Medical Legal Disclaimer.
class PdpaPrivacySheet extends StatelessWidget {
  static const Color _inkDark = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);
  static const Color _emeraldBtn = Color(0xFF1C3A23);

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
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      child: BackdropFilter(
        filter: LiquidGlassShaderEngine.buildBackdropFilter(
          blurSigma: 28,
          radius: 30,
        ),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.84,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _inkDark.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.78),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.94),
                      ),
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      color: _emeraldBtn,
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
                            'Privacy Policy (PDPA 2010)',
                            'Polisi Privasi (PDPA 2010)',
                          ),
                          style: AppTheme.editorial(21, color: _inkDark),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.tr(
                            'Personal Data Protection Act 2010 (Malaysia)',
                            'Akta Perlindungan Data Peribadi 2010 (Malaysia)',
                          ),
                          style: const TextStyle(
                            fontSize: 11.8,
                            color: _mutedOlive,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GlassCircleButton(
                    icon: Icons.close_rounded,
                    size: 34,
                    tooltip: context.tr('Close', 'Tutup'),
                    onTap: () => Navigator.of(context).pop(),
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
                        '• Your facial photos and selfies are processed strictly on-device and are NEVER uploaded to any cloud database.\n• Your nickname, saved quiz answers, scan history, and daily AM/PM routine logs remain locally on your phone or browser.\n• Your QR Digital Skin Passport encodes summary text directly in the QR link without storing your personal profile on any server.',
                        '• Swafoto dan gambar wajah anda diproses sepenuhnya pada peranti dan TIDAK sesekali dimuat naik ke mana-mana pangkalan data awan.\n• Nama panggilan, jawapan kuiz, sejarah imbasan dan rekod rutin AM/PM kekal disimpan secara setempat pada telefon atau pelayar anda.\n• Pasport Kulit Digital QR mengekod ringkasan terus dalam pautan QR tanpa menyimpan profil peribadi di pelayan.',
                      ),
                    ),
                    _policyCard(
                      icon: Icons.analytics_outlined,
                      color: _emeraldBtn,
                      title: context.tr(
                        '2. Optional Anonymous Cloud Research (Supabase)',
                        '2. Statistik Penyelidikan Tanpa Nama (Pilihan / Opt-In)',
                      ),
                      body: context.tr(
                        'ONLY if you actively tick the opt-in consent box, Skin Atelier sends an anonymous statistical count to our UTeM academic Supabase database:\n• Fields shared: Age Group (e.g. 18-25), Skin Type (e.g. Oily), Confidence %, Sensitivity level, Skin Concerns, and Platform.\n• NEVER shared: Name, face photo, email, phone number, or device ID.\n• Because the record cannot identify any person, your identity remains 100% private. You may opt out anytime in Profile.',
                        'HANYA jika anda sendiri menanda kotak persetujuan (Opt-In), Skin Atelier akan menghantar rekod statistik tanpa nama ke pangkalan data akademik Supabase kami:\n• Data yang dikongsi: Kumpulan Umur (cth. 18-25), Jenis Kulit (cth. Berminyak), Peratus Keyakinan, Tahap Sensitiviti, Fokus Kulit dan Platform.\n• TIDAK PERNAH dikongsi: Nama, gambar muka, emel, nombor telefon atau ID peranti.\n• Rekod ini tidak dapat mengenal pasti identiti individu. Anda boleh mematikan persetujuan ini bila-bila masa di halaman Profil.',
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
                        'Skin Atelier is an academic skincare recommendation and ingredient education system (UTeM FAIX Workshop II). It does NOT provide medical diagnosis, clinical dermatology treatment, or prescriptions. Always consult a licensed doctor or dermatologist for medical skin conditions, burns, allergies, or severe acne.',
                        'Skin Atelier ialah sistem akademik cadangan produk skincare dan pendidikan ramuan INCI (UTeM FAIX Workshop II). Ia BUKAN diagnosis perubatan, rawatan klinikal atau preskripsi doktor. Sila rujuk doktor atau pakar kulit bertauliah bagi penyakit kulit, melecur, alahan atau jerawat kronik.',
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
              const SizedBox(height: 12),
              Pressable(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  height: 50,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: _emeraldBtn,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: AppTheme.glowShadow,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    context.tr('I Understand', 'Saya Faham'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _policyCard({
    required IconData icon,
    required Color color,
    required String title,
    required String body,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
              Icon(icon, color: color, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w700,
                    color: _inkDark,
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
              color: _mutedOlive,
              height: 1.48,
            ),
          ),
        ],
      ),
    );
  }
}
