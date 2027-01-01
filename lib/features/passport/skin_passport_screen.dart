import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/product.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/passport_codec.dart';
import '../../services/product_data_service.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/recommendation_service.dart';
import '../../services/scan_history_storage.dart';

/// Displays a scannable Zero-Database Digital Skin Passport QR Code that any
/// iPhone, Android, or laptop can open in its browser anytime with zero
/// cloud database storage (100% PDPA-safe).
///
/// For new users who have not done a Skin Quiz or AI Face Scan yet, shows ONLY
/// their Name & Age Group plus a clear suggestion card inviting them to
/// complete their skin analysis first.
class SkinPassportScreen extends StatefulWidget {
  final VoidCallback? onNextVisitorReset;
  final VoidCallback? onStartQuiz;
  final VoidCallback? onStartScan;

  const SkinPassportScreen({
    super.key,
    this.onNextVisitorReset,
    this.onStartQuiz,
    this.onStartScan,
  });

  @override
  State<SkinPassportScreen> createState() => _SkinPassportScreenState();
}

class _SkinPassportScreenState extends State<SkinPassportScreen> {
  static const Color _inkDark = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);
  static const Color _emeraldBtn = Color(0xFF1C3A23);

  Future<_PassportBundle>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_PassportBundle> _load() async {
    final guest = await GuestProfileStorage.load();
    final answers = await QuestionnaireStorage.loadAnswers();
    final scanStorage = ScanHistoryStorage();
    final scans = await scanStorage.getScans();
    final selectedKey = await scanStorage.getSelectedScanKey();
    ScanRecord? activeScan;
    if (selectedKey != null) {
      for (final s in scans) {
        if (scanStorage.scanKey(s) == selectedKey) {
          activeScan = s;
          break;
        }
      }
    }
    activeScan ??= scans.isNotEmpty ? scans.first : null;

    List<Product> topMatches = const [];
    if (answers != null || activeScan != null) {
      final all = await ProductDataService().loadProducts();
      final effective = answers ??
          <String, dynamic>{
            'skinType': activeScan?.skinType ?? 'Normal',
          };
      topMatches = RecommendationService.recommendProducts(
        products: all,
        answers: effective,
        aiSkinType: activeScan?.skinType,
        aiConfidence: activeScan?.confidence,
      ).take(3).toList();
    }

    final payload = PassportCodec.buildPayload(
      guest: guest,
      answers: answers,
      activeScan: activeScan,
      topMatches: topMatches,
    );
    final url = PassportCodec.encodeToUrl(payload);

    return _PassportBundle(
      guest: guest,
      answers: answers,
      activeScan: activeScan,
      topMatches: topMatches,
      passportUrl: url,
      payload: payload,
    );
  }

  @override
  Widget build(BuildContext context) {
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
                        context.tr(
                          'Digital Skin Passport',
                          'Pasport Kulit Digital',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.editorial(22, color: _inkDark),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const LanguageToggle(),
                  ],
                ),
              ),

              Expanded(
                child: FutureBuilder<_PassportBundle>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final data = snap.data;
                    if (data == null) {
                      return const SizedBox.shrink();
                    }

                    final hasAnalysis = data.payload['analyzed'] == true &&
                        data.payload['skin'] != null;
                    final skinType = data.payload['skin']?.toString();
                    final style =
                        skinType != null ? SkinTypeStyle.of(skinType) : null;
                    final guestName =
                        data.payload['name']?.toString() ?? 'Guest';
                    final hasAi = data.activeScan != null;
                    final ageEn = data.guest?.ageShortLabel(false) ?? '18-25';
                    final ageMs = data.guest?.ageShortLabel(true) ?? '18-25';

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 34),
                      children: [
                        // FOCAL SMOKED-EMERALD PASSPORT QR HERO
                        FadeSlideIn(
                          index: 0,
                          child: LiquidGlassBox(
                            radius: 28,
                            blurSigma: 30,
                            gradient: AppTheme.emeraldGlassGradient,
                            darkSurface: true,
                            shadows: AppTheme.glowShadow,
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'SKIN ATELIER PASSPORT',
                                      style: TextStyle(
                                        color: Color(0xFFE5DAC0),
                                        fontSize: 11.2,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.5,
                                      ),
                                    ),
                                    Text(
                                      context.tr(
                                        'Zero-DB Privacy',
                                        'Privasi Tanpa Pelayan',
                                      ),
                                      style: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.78),
                                        fontSize: 11.2,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  guestName,
                                  textAlign: TextAlign.center,
                                  style: AppTheme.editorial(
                                    28,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  hasAnalysis && style != null
                                      ? context.tr(
                                          '${style.en} Skin · Age $ageEn',
                                          'Kulit ${style.ms} · Umur $ageMs',
                                        )
                                      : context.tr(
                                          'Age $ageEn · Skin not analysed yet',
                                          'Umur $ageMs · Kulit belum dianalisis',
                                        ),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color:
                                        Colors.white.withValues(alpha: 0.78),
                                    fontSize: 13.2,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(22),
                                    boxShadow: AppTheme.softShadow,
                                  ),
                                  child: QrImageView(
                                    data: data.passportUrl,
                                    version: QrVersions.auto,
                                    size: 208,
                                    eyeStyle: const QrEyeStyle(
                                      eyeShape: QrEyeShape.square,
                                      color: _emeraldBtn,
                                    ),
                                    dataModuleStyle: const QrDataModuleStyle(
                                      dataModuleShape: QrDataModuleShape.square,
                                      color: _inkDark,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  hasAnalysis
                                      ? context.tr(
                                          'Scan with any iPhone or Android camera to keep your results and routine offline.',
                                          'Imbas dengan kamera iPhone atau Android untuk simpan keputusan dan rutin anda bila-bila masa.',
                                        )
                                      : context.tr(
                                          'Currently shows your Name and Age only. Complete a skin analysis below to unlock your full report.',
                                          'Buat masa ini hanya memaparkan Nama dan Umur. Lengkapkan analisis kulit di bawah untuk laporan penuh.',
                                        ),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color:
                                        Colors.white.withValues(alpha: 0.86),
                                    fontSize: 12.4,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // HONEST NEW-USER ANALYSIS SUGGESTION CARD
                        if (!hasAnalysis) ...[
                          const SizedBox(height: 16),
                          FadeSlideIn(
                            index: 1,
                            child: LiquidGlassBox(
                              radius: 26,
                              blurSigma: 26,
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white
                                              .withValues(alpha: 0.68),
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.90),
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.spa_outlined,
                                          color: _emeraldBtn,
                                          size: 19,
                                        ),
                                      ),
                                      const SizedBox(width: 11),
                                      Expanded(
                                        child: Text(
                                          context.tr(
                                            'Discover Your Skin Type First',
                                            'Kenali Jenis Kulit Anda Dahulu',
                                          ),
                                          style: const TextStyle(
                                            fontSize: 14.8,
                                            fontWeight: FontWeight.w700,
                                            color: _inkDark,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    context.tr(
                                      'You have not completed a skin analysis yet, so we will not guess your skin type. Take the 2-minute Skin Quiz or AI Face Scan first to identify your real skin profile and match Watsons products.',
                                      'Anda belum membuat analisis kulit lagi, jadi kami tidak meneka jenis kulit anda. Lengkapkan Kuiz Kulit 2 Minit atau Imbasan Muka AI dahulu supaya kami dapat mengenali kulit sebenar anda dan mengisi pasport ini.',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.6,
                                      color: _mutedOlive,
                                      height: 1.48,
                                    ),
                                  ),
                                  if (widget.onStartQuiz != null ||
                                      widget.onStartScan != null) ...[
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        if (widget.onStartQuiz != null)
                                          Expanded(
                                            child: Pressable(
                                              onTap: () {
                                                Navigator.of(context).pop();
                                                widget.onStartQuiz!();
                                              },
                                              child: Container(
                                                height: 46,
                                                decoration: BoxDecoration(
                                                  color: _emeraldBtn,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                ),
                                                alignment: Alignment.center,
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons.quiz_outlined,
                                                      size: 16,
                                                      color: Colors.white,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      context.tr(
                                                        'Skin Quiz',
                                                        'Kuiz Kulit',
                                                      ),
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (widget.onStartQuiz != null &&
                                            widget.onStartScan != null)
                                          const SizedBox(width: 10),
                                        if (widget.onStartScan != null)
                                          Expanded(
                                            child: Pressable(
                                              onTap: () {
                                                Navigator.of(context).pop();
                                                widget.onStartScan!();
                                              },
                                              child: LiquidGlassBox(
                                                radius: 999,
                                                blurSigma: 22,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  vertical: 12,
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    const Icon(
                                                      Icons
                                                          .center_focus_strong_rounded,
                                                      size: 16,
                                                      color: _emeraldBtn,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      context.tr(
                                                        'Face Scan',
                                                        'Imbas Muka',
                                                      ),
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: _emeraldBtn,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 14),

                        // ZERO-DATABASE PRIVACY EXPLANATION
                        FadeSlideIn(
                          index: 2,
                          child: LiquidGlassBox(
                            radius: 24,
                            blurSigma: 26,
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppTheme.success
                                        .withValues(alpha: 0.12),
                                  ),
                                  child: const Icon(
                                    Icons.verified_user_outlined,
                                    color: AppTheme.success,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.tr(
                                          'How Zero-Database QR Privacy Works',
                                          'Bagaimana Privasi QR Tanpa Pelayan Berfungsi',
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.4,
                                          color: _inkDark,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        context.tr(
                                          'Your results are encoded directly inside this QR link on your device. Zero selfies and zero personal records are stored in any external database, keeping it 100% PDPA 2010 compliant.',
                                          'Keputusan anda dikodkan terus dalam pautan QR ini sahaja. Tiada swafoto atau data peribadi disimpan dalam mana-mana pangkalan data pelayan, 100% patuh PDPA 2010.',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 12.2,
                                          color: _mutedOlive,
                                          height: 1.44,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // WHAT'S INCLUDED SUMMARY
                        FadeSlideIn(
                          index: 3,
                          child: LiquidGlassBox(
                            radius: 24,
                            blurSigma: 26,
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr(
                                    'Included in This Passport',
                                    'Kandungan Dalam Pasport Ini',
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                    color: _inkDark,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _summaryRow(
                                  context.tr('Visitor Name', 'Nama Pelawat'),
                                  guestName,
                                ),
                                _summaryRow(
                                  context.tr('Age Group', 'Kumpulan Umur'),
                                  context.tr(ageEn, ageMs),
                                ),
                                _summaryRow(
                                  context.tr('Skin Profile', 'Profil Kulit'),
                                  hasAnalysis && style != null
                                      ? context.tr(style.en, style.ms)
                                      : context.tr(
                                          'Not analysed yet',
                                          'Belum dianalisis',
                                        ),
                                ),
                                if (hasAi)
                                  _summaryRow(
                                    context.tr(
                                      'AI Face Scan',
                                      'Imbasan Wajah AI',
                                    ),
                                    '${data.activeScan!.skinType} (${data.activeScan!.confidence.toStringAsFixed(1)}%)',
                                  ),
                                _summaryRow(
                                  context.tr(
                                    'Top Matched Products',
                                    'Produk Terbaik Padan',
                                  ),
                                  hasAnalysis
                                      ? '${data.topMatches.length} Watsons MY picks'
                                      : context.tr(
                                          '0 (Analyse first)',
                                          '0 (Analisis dahulu)',
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        Row(
                          children: [
                            Expanded(
                              child: Pressable(
                                onTap: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: data.passportUrl),
                                  );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        context.tr(
                                          'Passport link copied.',
                                          'Pautan pasport disalin.',
                                        ),
                                      ),
                                    ),
                                  );
                                },
                                child: Container(
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: _emeraldBtn,
                                    borderRadius: BorderRadius.circular(999),
                                    boxShadow: AppTheme.glowShadow,
                                  ),
                                  alignment: Alignment.center,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.copy_rounded,
                                        size: 17,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        context.tr(
                                          'Copy Link',
                                          'Salin Pautan',
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Pressable(
                                onTap: () async {
                                  final uri = Uri.tryParse(data.passportUrl);
                                  if (uri != null) {
                                    await launchUrl(
                                      uri,
                                      mode: LaunchMode.externalApplication,
                                    );
                                  }
                                },
                                child: LiquidGlassBox(
                                  radius: 999,
                                  blurSigma: 24,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.open_in_new_rounded,
                                        size: 17,
                                        color: _emeraldBtn,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        context.tr('Open Web', 'Buka Web'),
                                        style: const TextStyle(
                                          color: _emeraldBtn,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        if (widget.onNextVisitorReset != null) ...[
                          const SizedBox(height: 14),
                          Center(
                            child: TextButton.icon(
                              onPressed: () {
                                Navigator.of(context).pop();
                                widget.onNextVisitorReset!();
                              },
                              icon: const Icon(
                                Icons.restart_alt_rounded,
                                size: 18,
                                color: _emeraldBtn,
                              ),
                              label: Text(
                                context.tr(
                                  'Done? Reset for Next Booth Visitor',
                                  'Selesai? Tetapkan Semula Untuk Pelawat Seterusnya',
                                ),
                                style: const TextStyle(
                                  color: _emeraldBtn,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12.8, color: _mutedOlive),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _inkDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PassportBundle {
  final GuestProfile? guest;
  final Map<String, dynamic>? answers;
  final ScanRecord? activeScan;
  final List<Product> topMatches;
  final String passportUrl;
  final Map<String, dynamic> payload;

  const _PassportBundle({
    required this.guest,
    required this.answers,
    required this.activeScan,
    required this.topMatches,
    required this.passportUrl,
    required this.payload,
  });
}
