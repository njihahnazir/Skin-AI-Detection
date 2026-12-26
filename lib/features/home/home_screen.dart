import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/scan_image_bytes.dart';
import '../../models/product.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/product_data_service.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/recommendation_service.dart';
import '../../services/scan_history_storage.dart';
import '../assistant/skin_assistant_sheet.dart';
import '../bottle_scanner/bottle_scanner_screen.dart';
import '../future_forecast/skin_future_forecast_screen.dart';
import '../guest/guest_setup_sheet.dart';
import '../guide/user_guide_sheet.dart';
import '../passport/skin_passport_screen.dart';
import '../product/product_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onQuestionnaireTap;
  final VoidCallback onScanTap;
  final VoidCallback onDiscoverTap;
  final VoidCallback? onProgressTap;
  final VoidCallback? onProfileTap;

  const HomeScreen({
    super.key,
    required this.onQuestionnaireTap,
    required this.onScanTap,
    required this.onDiscoverTap,
    this.onProgressTap,
    this.onProfileTap,
  });

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  Future<_HomeSnapshot>? _snapshotFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _snapshotFuture = _fetchSnapshot();
  }

  Future<void> refresh() async {
    setState(_load);
    await _snapshotFuture;
  }

  Future<_HomeSnapshot> _fetchSnapshot() async {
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
    if (answers != null) {
      final products = await ProductDataService().loadProducts();
      final ranked = RecommendationService.recommendProducts(
        products: products,
        answers: answers,
        aiSkinType: activeScan?.skinType,
        aiConfidence: activeScan?.confidence,
      );
      topMatches = ranked.take(3).toList();
    }

    return _HomeSnapshot(
      guest: guest,
      answers: answers,
      latestOrSelectedScan: activeScan,
      totalScans: scans.length,
      topMatches: topMatches,
    );
  }

  Future<void> _openGuestSetup(GuestProfile? current) async {
    final updated = await GuestSetupSheet.show(
      context,
      initialProfile: current,
    );
    if (updated != null && mounted) {
      await refresh();
    }
  }

  Future<void> _openFutureForecast(_HomeSnapshot? data) async {
    final scan = data?.latestOrSelectedScan;
    final bytes = (scan != null && scan.imagePath.isNotEmpty)
        ? await loadScanImageBytes(scan.imagePath)
        : null;
    if (!mounted) return;
    final skinType = data?.answers?['skinType']?.toString() ??
        scan?.skinType ??
        'Combination';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SkinFutureForecastScreen(
          initialImageBytes: bytes,
          skinType: skinType,
          confidence: scan?.confidence,
          onExploreProducts: widget.onDiscoverTap,
        ),
      ),
    );
  }

  Future<void> _startNextVisitorKiosk() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          context.tr('Next Booth Visitor?', 'Pelawat Seterusnya?'),
        ),
        content: Text(
          context.tr(
            'Clears the current visitor\'s quiz, face scan and nickname for a fresh kiosk demo (anonymous booth counts are kept).',
            'Memadam sesi pelawat semasa untuk demo baharu (statistik pameran tanpa nama dikekalkan).',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('Cancel', 'Batal')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('Start Fresh', 'Mula Baharu')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await QuestionnaireStorage.deleteAllAnswers();
    await ScanHistoryStorage().clearHistory();
    await GuestProfileStorage.clearGuest();
    if (!mounted) return;
    await refresh();
    if (!mounted) return;
    await _openGuestSetup(null);
  }

  String _greeting(BuildContext context) {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return context.tr('Good morning', 'Selamat pagi');
    } else if (hour < 18) {
      return context.tr('Good afternoon', 'Selamat petang');
    }
    return context.tr('Good evening', 'Selamat malam');
  }

  List<({String step, String detail, IconData icon})> _routineSteps(
    BuildContext context,
    String? skinType,
  ) {
    final st = (skinType ?? '').toLowerCase();
    if (st == 'oily') {
      return [
        (
          step: context.tr('1. Gel Cleanser', '1. Pencuci Gel'),
          detail: context.tr('Clear excess sebum gently', 'Cuci minyak berlebihan'),
          icon: Icons.bubble_chart_outlined,
        ),
        (
          step: context.tr('2. Niacinamide / BHA', '2. Niacinamide / BHA'),
          detail: context.tr('Refine pores & T-zone', 'Kawal pori & zon-T'),
          icon: Icons.science_outlined,
        ),
        (
          step: context.tr('3. Light Gel Moisturiser', '3. Pelembap Gel Ringan'),
          detail: context.tr('Oil-free hydration', 'Hidrasi tanpa minyak'),
          icon: Icons.water_drop_outlined,
        ),
        (
          step: context.tr('4. Matte SPF 50+', '4. Pelindung UV Matte'),
          detail: context.tr('Daily UV shield (AM)', 'Perlindungan UV pagi'),
          icon: Icons.wb_sunny_outlined,
        ),
      ];
    }
    if (st == 'dry') {
      return [
        (
          step: context.tr('1. Cream / Low-pH Wash', '1. Pencuci Lembut'),
          detail: context.tr('No tight after-feel', 'Elak rasa tegang'),
          icon: Icons.bubble_chart_outlined,
        ),
        (
          step: context.tr('2. Hyaluronic Toner/Serum', '2. Serum Asid Hialuronik'),
          detail: context.tr('Pull water into skin', 'Tarik lembapan mendalam'),
          icon: Icons.water_drop_outlined,
        ),
        (
          step: context.tr('3. Ceramide Barrier Cream', '3. Krim Ceramide'),
          detail: context.tr('Seal flaky patches', 'Kunci penghadang kulit'),
          icon: Icons.spa_outlined,
        ),
        (
          step: context.tr('4. Hydrating SPF 50+', '4. SPF Melembap'),
          detail: context.tr('Protect against UV dryness', 'Lindungi daripada UV'),
          icon: Icons.wb_sunny_outlined,
        ),
      ];
    }
    return [
      (
        step: context.tr('1. Gentle Cleanser', '1. Pencuci Lembut'),
        detail: context.tr('Reset without stripping', 'Bersih tanpa mengeringkan'),
        icon: Icons.bubble_chart_outlined,
      ),
      (
        step: context.tr('2. Balancing Toner / Serum', '2. Toner / Serum Seimbang'),
        detail: context.tr('Hydrate dry zones, calm T-zone', 'Seimbangkan zon wajah'),
        icon: Icons.science_outlined,
      ),
      (
        step: context.tr('3. Barrier Moisturiser', '3. Pelembap Penghadang'),
        detail: context.tr('Comfort in aircond & heat', 'Selesa dalam aircond'),
        icon: Icons.spa_outlined,
      ),
      (
        step: context.tr('4. Broad-Spectrum SPF', '4. Pelindung UV Harian'),
        detail: context.tr('Every morning before outdoors', 'Setiap pagi sebelum keluar'),
        icon: Icons.wb_sunny_outlined,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HomeSnapshot>(
      future: _snapshotFuture,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final guest = data?.guest;
        final quizSkinType = data?.answers?['skinType']?.toString();
        final sensitivity = data?.answers?['sensitivity']?.toString();
        final scan = data?.latestOrSelectedScan;
        final effectiveSkinType = quizSkinType ?? scan?.skinType;
        final hasNickname =
            guest != null && guest.nickname.isNotEmpty && guest.nickname != 'Guest';

        return VerdiktAuraBackdrop(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
              children: [
                // VERDIKT TOP BAR: [S] Mark + Language + Guide + Obsidian Kiosk + Profile
                FadeSlideIn(
                  index: 0,
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => _openGuestSetup(guest),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const VerdiktBracketMark(size: 32, color: AppTheme.plum),
                            const SizedBox(width: 9),
                            Text(
                              'SkinAI',
                              style: AppTheme.display(20, color: AppTheme.ink),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      const LanguageToggle(),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: context.tr(
                          'User Guide (How to use)',
                          'Panduan Penggunaan',
                        ),
                        child: GestureDetector(
                          onTap: () => UserGuideSheet.show(
                            context,
                            step1Done: guest != null,
                            step2Done: quizSkinType != null,
                            step3Done: (data?.totalScans ?? 0) > 0,
                            onStep1: () => _openGuestSetup(guest),
                            onStep2: widget.onQuestionnaireTap,
                            onStep3: widget.onScanTap,
                            onStep4: widget.onDiscoverTap,
                          ),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.92),
                              shape: BoxShape.circle,
                              border: Border.all(color: AppTheme.line),
                              boxShadow: AppTheme.softShadow,
                            ),
                            child: const Icon(
                              Icons.help_outline_rounded,
                              color: AppTheme.ink,
                              size: 19,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      GestureDetector(
                        onTap: widget.onProfileTap,
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            shape: BoxShape.circle,
                            border: Border.all(color: AppTheme.line),
                            boxShadow: AppTheme.softShadow,
                          ),
                          child: const Icon(
                            Icons.face_retouching_natural,
                            color: AppTheme.plum,
                            size: 19,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      // Verdikt signature solid near-black circular 4-dot action button (Kiosk / Reset)
                      Tooltip(
                        message: context.tr(
                          'Kiosk Mode: Next Visitor',
                          'Mod Kiosk: Pelawat Seterusnya',
                        ),
                        child: GestureDetector(
                          onTap: _startNextVisitorKiosk,
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppTheme.obsidian,
                              shape: BoxShape.circle,
                              boxShadow: AppTheme.glowShadow,
                            ),
                            child: const Icon(
                              Icons.apps_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // VERDIKT EDITORIAL GREETING HEADER ("Good morning, Nick" style)
                FadeSlideIn(
                  index: 1,
                  child: GestureDetector(
                    onTap: () => _openGuestSetup(guest),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              context.tr(
                                'AI Skincare Dashboard',
                                'Papan Pemuka Skincare AI',
                              ),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.muted,
                              ),
                            ),
                            if (guest != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: AppTheme.line),
                                ),
                                child: Text(
                                  guest.ageShortLabel(context.isMalay),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.plum,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          hasNickname
                              ? '${_greeting(context)},\n${guest.nickname}'
                              : '${_greeting(context)}',
                          style: AppTheme.display(29, color: AppTheme.ink),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // VERDIKT 2-COLUMN KPI TILES ("384 ↑ 12%" / "18 ↑ 50%" style)
                FadeSlideIn(
                  index: 1,
                  child: Row(
                    children: [
                      Expanded(
                        child: SoftCard(
                          onTap: widget.onDiscoverTap,
                          color: Colors.white.withValues(alpha: 0.88),
                          padding: const EdgeInsets.all(16),
                          radius: 22,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr(
                                  'Watsons\nCatalogue',
                                  'Katalog\nWatsons MY',
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.25,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.muted,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '356',
                                    style: AppTheme.display(26, color: AppTheme.ink),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      context.tr('↑ Verified', '↑ Sah'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.success,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SoftCard(
                          onTap: widget.onProgressTap ?? widget.onScanTap,
                          color: Colors.white.withValues(alpha: 0.88),
                          padding: const EdgeInsets.all(16),
                          radius: 22,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr(
                                  'AI Face\nScans Saved',
                                  'Imbasan AI\nDisimpan',
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.25,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.muted,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '${data?.totalScans ?? 0}',
                                    style: AppTheme.display(26, color: AppTheme.ink),
                                  ),
                                  const SizedBox(width: 6),
                                  const Flexible(
                                    child: Text(
                                      '87% CNN',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.plum,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // HERO / SKIN SNAPSHOT (Verdikt Periwinkle-Lavender Analytics Card)
                FadeSlideIn(
                  index: 1,
                  child: (quizSkinType == null && scan == null)
                      ? _buildWelcomeHero(context)
                      : _buildSnapshotHero(context, data!),
                ),

              const SizedBox(height: 16),

              // INTERACTIVE 4-STEP USER GUIDELINE ("WHAT TO TAP NEXT?")
              FadeSlideIn(
                index: 2,
                child: _buildGuidedJourneyCard(
                  context,
                  guest: guest,
                  hasQuiz: quizSkinType != null,
                  hasScan: (data?.totalScans ?? 0) > 0,
                ),
              ),

              const SizedBox(height: 22),

              // QUICK ACTIONS BENTO
              FadeSlideIn(
                index: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: context.tr(
                        'Your Skincare Studio',
                        'Studio Penjagaan Kulit',
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _ActionBentoCard(
                            icon: Icons.center_focus_strong_rounded,
                            accent: AppTheme.plum,
                            title: context.tr('AI Face Scan', 'Imbasan Muka AI'),
                            subtitle: context.tr(
                              'CNN skin-type analysis',
                              'Analisis jenis kulit CNN',
                            ),
                            onTap: widget.onScanTap,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ActionBentoCard(
                            icon: Icons.quiz_rounded,
                            accent: AppTheme.roseDeep,
                            title: context.tr('Skin Quiz', 'Kuiz Kulit'),
                            subtitle: quizSkinType == null
                                ? context.tr(
                                    '2-min skin story',
                                    'Kenali kulit 2 minit',
                                  )
                                : context.tr(
                                    'Retake or update',
                                    'Jawab semula kuiz',
                                  ),
                            onTap: widget.onQuestionnaireTap,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _ActionBentoCard(
                            icon: Icons.science_rounded,
                            accent: AppTheme.success,
                            title: context.tr(
                              'Decode & Compare',
                              'Ramuan & Banding',
                            ),
                            subtitle: context.tr(
                              'INCI check & side-by-side',
                              'Semak INCI & banding harga',
                            ),
                            onTap: widget.onDiscoverTap,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ActionBentoCard(
                            icon: Icons.insights_rounded,
                            accent: const Color(0xFF3C8DAD),
                            title: context.tr('Scan Progress', 'Rekod Imbasan'),
                            subtitle: context.tr(
                              '${data?.totalScans ?? 0} saved scan(s)',
                              '${data?.totalScans ?? 0} rekod disimpan',
                            ),
                            onTap: widget.onProgressTap ?? widget.onDiscoverTap,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _ActionBentoCard(
                            icon: Icons.document_scanner_rounded,
                            accent: const Color(0xFF7B4AA8),
                            title: context.tr(
                              'Bottle OCR Scan',
                              'Imbas Botol INCI',
                            ),
                            subtitle: context.tr(
                              'Scan any bottle label live',
                              'Imbas label botol sebenar',
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const BottleScannerScreen(),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ActionBentoCard(
                            icon: Icons.qr_code_2_rounded,
                            accent: const Color(0xFFC27A2C),
                            title: context.tr(
                              'QR Skin Passport',
                              'Pasport Kulit QR',
                            ),
                            subtitle: context.tr(
                              'Zero-DB shareable report',
                              'Laporan QR tanpa pelayan',
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SkinPassportScreen(
                                    onNextVisitorReset: _startNextVisitorKiosk,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SoftCard(
                      onTap: () => _openFutureForecast(data),
                      gradient: AppTheme.heroGradient,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.auto_fix_high_rounded,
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
                                    'AI 5-Year Future Skin Forecast',
                                    'Ramalan Kulit 5 Tahun AI',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  context.tr(
                                    'Before vs After slider — preview smoother, brighter & younger skin',
                                    'Simulasi Sebelum vs Selepas — kulit licin, cerah & awet muda',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: Colors.white70,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SoftCard(
                      onTap: () => SkinAssistantSheet.show(context),
                      gradient: AppTheme.obsidianGradient,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppTheme.plum.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.auto_awesome_rounded,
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
                                    'Ask SkinAI Skincare Advisor',
                                    'Tanya Penasihat Skincare SkinAI',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  context.tr(
                                    'Offline AI Q&A for ingredients, RM budget & routines',
                                    'Soal jawab AI luar talian tentang ramuan, bajet & rutin',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: Colors.white70,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // TOP PRODUCT MATCHES
              if (data != null && data.topMatches.isNotEmpty) ...[
                const SizedBox(height: 26),
                FadeSlideIn(
                  index: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        title: context.tr(
                          'Top Matches For You',
                          'Padanan Terbaik Anda',
                        ),
                        actionLabel: context.tr('See all →', 'Lihat semua →'),
                        onAction: widget.onDiscoverTap,
                      ),
                      ...data.topMatches.map(
                        (p) => SoftCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProductDetailScreen(
                                  product: p,
                                  skinType: quizSkinType,
                                  sensitivity: sensitivity,
                                ),
                              ),
                            );
                          },
                          child: Row(
                            children: [
                              ProductThumb(category: p.category, imageUrl: p.imageUrl, size: 52),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.brand.toUpperCase(),
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.roseDeep,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      p.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      p.priceRM != null
                                          ? 'RM ${p.priceRM!.toStringAsFixed(2)} · ${p.category}'
                                          : p.category,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TagChip(
                                label: '${p.matchPercent}%',
                                color: AppTheme.plum,
                                filled: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 26),

              // DAILY ROUTINE BLUEPRINT
              FadeSlideIn(
                index: 4,
                child: SoftCard(
                  gradient: AppTheme.softGradient,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.wb_twilight_rounded,
                            color: AppTheme.plum,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              effectiveSkinType != null
                                  ? context.tr(
                                      'Daily Routine for ${SkinTypeStyle.of(effectiveSkinType).en} Skin',
                                      'Rutin Harian Kulit ${SkinTypeStyle.of(effectiveSkinType).ms}',
                                    )
                                  : context.tr(
                                      'Essential 4-Step Routine',
                                      'Rutin Asas 4 Langkah',
                                    ),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ..._routineSteps(context, effectiveSkinType).map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.88),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  item.icon,
                                  color: AppTheme.plum,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.step,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        item.detail,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.muted,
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
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // DAILY SKIN SCIENCE TIP
              FadeSlideIn(
                index: 5,
                child: SoftCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.rose.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.lightbulb_outline_rounded,
                          color: AppTheme.roseDeep,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('Skin Science Tip', 'Tip Sains Kulit'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.tr(
                                'Not all "alcohol" on an INCI label is drying! Fatty alcohols like Cetyl & Cetearyl Alcohol actually soften and protect your skin barrier.',
                                'Bukan semua "alcohol" pada label ramuan mengeringkan kulit! Alkohol lemak seperti Cetyl & Cetearyl Alcohol sebenarnya melembutkan dan melindungi kulit.',
                              ),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.muted,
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
            ],
          ),
        ),
        );
      },
    );
  }

  Widget _buildWelcomeHero(BuildContext context) {
    return SoftCard(
      gradient: AppTheme.heroGradient,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              context.tr('AI + DERM-INSPIRED QUIZ', 'AI + KUIZ ANALISIS KULIT'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.tr(
              'Decode your skin.\nShop with confidence.',
              'Kenali kulit anda.\nPilih tanpa ragu.',
            ),
            style: AppTheme.display(28, color: Colors.white),
          ),
          const SizedBox(height: 10),
          Text(
            context.tr(
              'Combine real-time CNN facial skin classification with a situational quiz, INCI ingredient decoder and Watsons product comparison.',
              'Gabungkan klasifikasi kulit wajah AI (CNN) dengan kuiz situasi harian, penganalisis ramuan INCI dan perbandingan produk Watsons.',
            ),
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: widget.onQuestionnaireTap,
                  icon: const Icon(Icons.quiz_outlined, size: 18),
                  label: Text(context.tr('Start Quiz', 'Mula Kuiz')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.plum,
                    minimumSize: const Size(0, 48),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.onScanTap,
                  icon: const Icon(
                    Icons.center_focus_strong,
                    size: 18,
                    color: Colors.white,
                  ),
                  label: Text(
                    context.tr('Face Scan', 'Imbas Muka'),
                    style: const TextStyle(color: Colors.white),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white60, width: 1.2),
                    minimumSize: const Size(0, 48),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSnapshotHero(BuildContext context, _HomeSnapshot data) {
    final quizType = data.answers?['skinType']?.toString();
    final scan = data.latestOrSelectedScan;
    final quizStyle = SkinTypeStyle.of(quizType);
    final scanStyle = SkinTypeStyle.of(scan?.skinType);

    final confirmedByAi = quizType != null &&
        scan != null &&
        scan.confidence >= 80 &&
        quizType.toLowerCase() == scan.skinType.toLowerCase();

    return SoftCard(
      gradient: AppTheme.heroGradient,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: AppTheme.peach, size: 18),
              const SizedBox(width: 6),
              Text(
                context.tr('YOUR SKIN SNAPSHOT', 'RINGKASAN KULIT ANDA'),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const Spacer(),
              if (confirmedByAi)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.success,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        context.tr('Confirmed by AI', 'Disahkan AI'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _snapshotMetric(
                  label: context.tr('SKIN QUIZ', 'KUIZ KULIT'),
                  value: quizType != null
                      ? context.tr('${quizStyle.en} Skin', 'Kulit ${quizStyle.ms}')
                      : context.tr('Not taken', 'Belum dijawab'),
                  sub: quizType != null
                      ? context.tr('Tap below to retake', 'Profil situasi')
                      : context.tr('2-min quiz', 'Kuiz 2 minit'),
                  onTap: widget.onQuestionnaireTap,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _snapshotMetric(
                  label: context.tr('AI FACE SCAN', 'IMBASAN AI'),
                  value: scan != null
                      ? context.tr('${scanStyle.en} Skin', 'Kulit ${scanStyle.ms}')
                      : context.tr('No scan yet', 'Tiada imbasan'),
                  sub: scan != null
                      ? '${scan.confidence.toStringAsFixed(1)}% ${context.tr('confidence', 'keyakinan')}'
                      : context.tr('Tap to scan', 'Tekan untuk imbas'),
                  onTap: widget.onScanTap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: widget.onDiscoverTap,
              icon: const Icon(Icons.shopping_bag_outlined, size: 18),
              label: Text(
                context.tr(
                  'Explore Matched Products',
                  'Lihat Cadangan Produk',
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppTheme.plum,
                minimumSize: const Size(0, 46),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _snapshotMetric({
    required String label,
    required String value,
    required String sub,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuidedJourneyCard(
    BuildContext context, {
    required GuestProfile? guest,
    required bool hasQuiz,
    required bool hasScan,
  }) {
    final step1Done = guest != null;
    final step2Done = hasQuiz;
    final step3Done = hasScan;

    final int completedCount =
        (step1Done ? 1 : 0) + (step2Done ? 1 : 0) + (step3Done ? 1 : 0);

    // Determine exact next action so users ALWAYS know "next nak tekan apa?"
    final String nextTitle;
    final String nextCta;
    final IconData nextIcon;
    final VoidCallback nextAction;

    if (!step1Done) {
      nextTitle = context.tr(
        'Step 1 of 4 • Set nickname & age group',
        'Langkah 1 daripada 4 • Tetapkan nama & umur',
      );
      nextCta = context.tr('Next: Set Guest Profile →', 'Seterusnya: Isi Profil →');
      nextIcon = Icons.badge_outlined;
      nextAction = () => _openGuestSetup(guest);
    } else if (!step2Done) {
      nextTitle = context.tr(
        'Step 2 of 4 • Take our 2-min skin quiz',
        'Langkah 2 daripada 4 • Jawab kuiz kulit 2 minit',
      );
      nextCta = context.tr('Next: Start Skin Quiz →', 'Seterusnya: Mula Kuiz →');
      nextIcon = Icons.quiz_rounded;
      nextAction = widget.onQuestionnaireTap;
    } else if (!step3Done) {
      nextTitle = context.tr(
        'Step 3 of 4 • Boost with AI Face Scan',
        'Langkah 3 daripada 4 • Imbas Muka AI (Hibrid)',
      );
      nextCta = context.tr('Next: Run AI Face Scan →', 'Seterusnya: Imbas Muka AI →');
      nextIcon = Icons.center_focus_strong_rounded;
      nextAction = widget.onScanTap;
    } else {
      nextTitle = context.tr(
        'Step 4 of 4 • Explore matches & QR Passport!',
        'Langkah 4 daripada 4 • Lihat produk & Pasport QR!',
      );
      nextCta = context.tr('Next: View Matched Products →', 'Seterusnya: Lihat Produk →');
      nextIcon = Icons.shopping_bag_rounded;
      nextAction = widget.onDiscoverTap;
    }

    Widget stepPill(int num, String label, bool done, bool current, VoidCallback onTap) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
            decoration: BoxDecoration(
              color: done
                  ? AppTheme.success.withValues(alpha: 0.12)
                  : (current
                      ? AppTheme.plum.withValues(alpha: 0.12)
                      : AppTheme.cream),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: done
                    ? AppTheme.success.withValues(alpha: 0.4)
                    : (current ? AppTheme.plum : AppTheme.line),
                width: current ? 1.4 : 1.0,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                  size: 16,
                  color: done
                      ? AppTheme.success
                      : (current ? AppTheme.plum : AppTheme.muted),
                ),
                const SizedBox(height: 3),
                Text(
                  '$num. $label',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: done
                        ? AppTheme.success
                        : (current ? AppTheme.plum : AppTheme.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SoftCard(
      padding: const EdgeInsets.all(16),
      border: Border.all(color: AppTheme.rose.withValues(alpha: 0.5)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.route_rounded,
                size: 18,
                color: AppTheme.plum,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  context.tr('Quick Step-by-Step Guide', 'Panduan Langkah Demi Langkah'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.plum,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => UserGuideSheet.show(
                  context,
                  step1Done: step1Done,
                  step2Done: step2Done,
                  step3Done: step3Done,
                  onStep1: () => _openGuestSetup(guest),
                  onStep2: widget.onQuestionnaireTap,
                  onStep3: widget.onScanTap,
                  onStep4: widget.onDiscoverTap,
                ),
                child: Text(
                  context.tr('Full Guide ?', 'Panduan ?'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.roseDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              stepPill(
                1,
                context.tr('Guest', 'Profil'),
                step1Done,
                !step1Done,
                () => _openGuestSetup(guest),
              ),
              const SizedBox(width: 6),
              stepPill(
                2,
                context.tr('Quiz', 'Kuiz'),
                step2Done,
                step1Done && !step2Done,
                widget.onQuestionnaireTap,
              ),
              const SizedBox(width: 6),
              stepPill(
                3,
                context.tr('AI Scan', 'Imbas'),
                step3Done,
                step1Done && step2Done && !step3Done,
                widget.onScanTap,
              ),
              const SizedBox(width: 6),
              stepPill(
                4,
                context.tr('Match', 'Produk'),
                false,
                completedCount == 3,
                widget.onDiscoverTap,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            nextTitle,
            style: const TextStyle(
              fontSize: 12.2,
              fontWeight: FontWeight.w700,
              color: AppTheme.muted,
            ),
          ),
          const SizedBox(height: 8),
          GradientButton(
            height: 44,
            label: nextCta,
            icon: nextIcon,
            onPressed: nextAction,
          ),
        ],
      ),
    );
  }
}

class _HomeSnapshot {
  final GuestProfile? guest;
  final Map<String, dynamic>? answers;
  final ScanRecord? latestOrSelectedScan;
  final int totalScans;
  final List<Product> topMatches;

  const _HomeSnapshot({
    required this.guest,
    required this.answers,
    required this.latestOrSelectedScan,
    required this.totalScans,
    required this.topMatches,
  });
}

class _ActionBentoCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionBentoCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: accent, size: 23),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.muted,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}
