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
/// iPhone, Android, or laptop can open in its browser anytime — with zero
/// cloud database storage (100% PDPA-safe).
///
/// For new users who have not done a Skin Quiz or AI Face Scan yet, shows ONLY
/// their Name & Age Group plus a clear suggestion card inviting them to
/// complete their skin analysis first!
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
      appBar: AppBar(
        title: Text(
          context.tr('Digital Skin Passport', 'Pasport Kulit Digital'),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: LanguageToggle(),
          ),
        ],
      ),
      body: FutureBuilder<_PassportBundle>(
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
          final guestName = data.payload['name']?.toString() ?? 'Guest';
          final hasAi = data.activeScan != null;
          final ageEn = data.guest?.ageShortLabel(false) ?? '18–25';
          final ageMs = data.guest?.ageShortLabel(true) ?? '18–25';

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
            children: [
              // LUXURY PASSPORT CARD WITH QR CODE
              SoftCard(
                gradient: AppTheme.heroGradient,
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'SKINAI PASSPORT',
                          style: TextStyle(
                            color: AppTheme.peach.withValues(alpha: 0.95),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.8,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            context.tr(
                              'Zero-DB Privacy',
                              'Privasi Tanpa Pelayan',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      guestName,
                      style: AppTheme.display(26, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasAnalysis && style != null
                          ? context.tr(
                              '${style.en} Skin • Age $ageEn',
                              'Kulit ${style.ms} • Umur $ageMs',
                            )
                          : context.tr(
                              'Age $ageEn • Skin not analysed yet',
                              'Umur $ageMs • Kulit belum dianalisis',
                            ),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13.5,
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
                        size: 210,
                        eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: AppTheme.plum,
                        ),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      hasAnalysis
                          ? context.tr(
                              'Scan with any iPhone or Android camera to keep your results & routine anytime!',
                              'Imbas dengan kamera iPhone atau Android untuk simpan keputusan & rutin anda bila-bila masa!',
                            )
                          : context.tr(
                              'Currently shows your Name & Age only — complete a Skin Analysis below to unlock your full report!',
                              'Buat masa ini hanya memaparkan Nama & Umur — lengkapkan Analisis Kulit di bawah untuk laporan penuh!',
                            ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              // NEW-USER ANALYSIS SUGGESTION CARD
              if (!hasAnalysis) ...[
                const SizedBox(height: 16),
                SoftCard(
                  border: Border.all(
                    color: AppTheme.plum.withValues(alpha: 0.45),
                    width: 1.4,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              gradient: AppTheme.heroGradient,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              Icons.auto_awesome_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.tr(
                                'Discover Your Skin Type First!',
                                'Kenali Jenis Kulit Anda Dahulu!',
                              ),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr(
                          'You haven\'t completed a skin analysis yet, so we won\'t guess your skin type! Take the quick 2-Minute Skin Quiz or AI Face Scan first so we can identify your real skin profile and match your Watsons products.',
                          'Anda belum membuat analisis kulit lagi, jadi kami tidak meneka jenis kulit anda! Lengkapkan Kuiz Kulit 2 Minit atau Imbasan Muka AI dahulu supaya kami dapat mengenali kulit sebenar anda dan mengisi pasport ini.',
                        ),
                        style: const TextStyle(
                          fontSize: 12.6,
                          color: AppTheme.muted,
                          height: 1.45,
                        ),
                      ),
                      if (widget.onStartQuiz != null ||
                          widget.onStartScan != null) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            if (widget.onStartQuiz != null)
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    widget.onStartQuiz!();
                                  },
                                  icon: const Icon(
                                    Icons.quiz_outlined,
                                    size: 17,
                                  ),
                                  label: Text(
                                    context.tr('Skin Quiz', 'Kuiz Kulit'),
                                  ),
                                ),
                              ),
                            if (widget.onStartQuiz != null &&
                                widget.onStartScan != null)
                              const SizedBox(width: 10),
                            if (widget.onStartScan != null)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    widget.onStartScan!();
                                  },
                                  icon: const Icon(
                                    Icons.center_focus_strong_rounded,
                                    size: 17,
                                  ),
                                  label: Text(
                                    context.tr('AI Face Scan', 'Imbas Muka AI'),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // PRIVACY EXPLANATION FOR EXAMINERS
              SoftCard(
                color: const Color(0xFFF1FBF6),
                border: Border.all(
                  color: AppTheme.success.withValues(alpha: 0.4),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.verified_user_rounded,
                      color: AppTheme.success,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(
                              'How Zero-Database QR Privacy Works',
                              'Bagaimana Privasi QR Tanpa Pangkalan Data Berfungsi',
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: AppTheme.success,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.tr(
                              'Your results are encoded directly inside this QR link (client-side only). Zero selfies and zero personal records are stored in any external database — 100% PDPA 2010 compliant.',
                              'Keputusan anda dikodkan terus dalam pautan QR ini sahaja. Tiada swafoto atau data peribadi disimpan dalam mana-mana pangkalan data pelayan — 100% patuh PDPA 2010.',
                            ),
                            style: const TextStyle(
                              fontSize: 12.2,
                              color: AppTheme.ink,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // WHAT'S INCLUDED SUMMARY
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'Included in This Passport',
                        'Kandungan Dalam Pasport Ini',
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 10),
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
                          : context.tr('Not analysed yet', 'Belum dianalisis'),
                    ),
                    if (hasAi)
                      _summaryRow(
                        context.tr('AI Face Scan', 'Imbasan Wajah AI'),
                        '${data.activeScan!.skinType} (${data.activeScan!.confidence.toStringAsFixed(1)}%)',
                      ),
                    _summaryRow(
                      context.tr('Top Matched Products', 'Produk Terbaik Padan'),
                      hasAnalysis
                          ? '${data.topMatches.length} Watsons MY picks'
                          : context.tr('0 (Analyse first)', '0 (Analisis dahulu)'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: data.passportUrl),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              context.tr(
                                'Passport link copied!',
                                'Pautan pasport disalin!',
                              ),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: Text(context.tr('Copy Link', 'Salin Pautan')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final uri = Uri.tryParse(data.passportUrl);
                        if (uri != null) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        }
                      },
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: Text(context.tr('Open Web', 'Buka Web')),
                    ),
                  ),
                ],
              ),

              if (widget.onNextVisitorReset != null) ...[
                const SizedBox(height: 14),
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onNextVisitorReset!();
                  },
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: Text(
                    context.tr(
                      'Done? Reset for Next Booth Visitor',
                      'Selesai? Tetapkan Semula Untuk Pelawat Seterusnya',
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppTheme.muted),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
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
