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
class SkinPassportScreen extends StatefulWidget {
  final VoidCallback? onNextVisitorReset;

  const SkinPassportScreen({super.key, this.onNextVisitorReset});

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
            'skinType': activeScan?.skinType ?? 'Combination',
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

          final skinType = data.payload['skin']?.toString() ?? 'Combination';
          final style = SkinTypeStyle.of(skinType);
          final guestName = data.payload['name']?.toString() ?? 'Guest';
          final hasAi = data.activeScan != null;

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
                            context.tr('Zero-DB Privacy', 'Privasi Tanpa Pelayan'),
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
                      context.tr(
                        '${style.en} Skin${data.guest != null ? ' • Age ${data.guest!.ageShortLabel(false)}' : ''}',
                        'Kulit ${style.ms}${data.guest != null ? ' • Umur ${data.guest!.ageShortLabel(true)}' : ''}',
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
                      context.tr(
                        'Scan with any iPhone or Android camera to keep your results & routine anytime!',
                        'Imbas dengan kamera iPhone atau Android untuk simpan keputusan & rutin anda bila-bila masa!',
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
                              'Your results are encoded directly inside this QR link (client-side only). Zero selfies and zero personal records are stored in any external database — 100% PDPA compliant.',
                              'Keputusan anda dikodkan terus dalam pautan QR ini sahaja. Tiada swafoto atau data peribadi disimpan dalam mana-mana pangkalan data pelayan — 100% patuh PDPA.',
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
                      context.tr('Quiz Skin Profile', 'Profil Kuiz Kulit'),
                      context.tr(style.en, style.ms),
                    ),
                    if (hasAi)
                      _summaryRow(
                        context.tr('AI Face Scan', 'Imbasan Wajah AI'),
                        '${data.activeScan!.skinType} (${data.activeScan!.confidence.toStringAsFixed(1)}%)',
                      ),
                    _summaryRow(
                      context.tr('Top Matched Products', 'Produk Terbaik Padan'),
                      '${data.topMatches.length} Watsons MY picks',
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
