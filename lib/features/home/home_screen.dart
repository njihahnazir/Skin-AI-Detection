import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/scan_image_bytes.dart';
import '../../models/product.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/product_data_service.dart';
import '../../services/product_search_helper.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/recommendation_service.dart';
import '../../services/routine_storage.dart';
import '../../services/scan_history_storage.dart';
import '../../services/supabase_analytics_service.dart';
import '../assistant/skin_assistant_sheet.dart';
import '../bottle_scanner/bottle_scanner_screen.dart';
import '../future_forecast/skin_future_forecast_screen.dart';
import '../guest/guest_setup_sheet.dart';
import '../guide/user_guide_sheet.dart';
import '../passport/skin_passport_screen.dart';
import '../product/product_detail_screen.dart';
import '../routine/routine_calendar_screen.dart';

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
  final TextEditingController _searchController = TextEditingController();
  String _selectedCat = 'All';
  double? _maxBudgetRm;
  String _quickSearch = '';
  final Set<String> _savedIds = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  static const List<String> _homeCategories = [
    'All',
    'Cleanser',
    'Moisturiser',
    'Serum',
    'Sunscreen',
    'Toner',
    'Mask',
  ];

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

    final allProducts = await ProductDataService().loadProducts();
    final ranked = RecommendationService.recommendProducts(
      products: allProducts,
      answers: answers ?? const <String, dynamic>{},
      aiSkinType: activeScan?.skinType,
      aiConfidence: activeScan?.confidence,
    );

    // Prioritize items with real Watsons product photos for the Home carousel
    final withPhotos = ranked.where((p) => p.imageUrl.startsWith('http')).toList();
    final withoutPhotos = ranked.where((p) => !p.imageUrl.startsWith('http')).toList();
    final featuredPool = [...withPhotos.take(40), ...withoutPhotos.take(20)];

    final routineLogs = await RoutineStorage.loadLogs();
    final glowStreak = RoutineScheduler.calculateGlowStreak(routineLogs);

    return _HomeSnapshot(
      guest: guest,
      answers: answers,
      latestOrSelectedScan: activeScan,
      totalScans: scans.length,
      totalProducts: allProducts.length,
      allProducts: allProducts,
      featuredPool: featuredPool,
      glowStreak: glowStreak,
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
    await RoutineStorage.clearAll();
    await SupabaseAnalyticsService.clearConsent();
    if (!mounted) return;
    await refresh();
    if (!mounted) return;
    await _openGuestSetup(null);
  }

  String _catLabel(BuildContext context, String cat) {
    switch (cat) {
      case 'All':
        return context.tr('All', 'Semua');
      case 'Cleanser':
        return context.tr('Cleanser', 'Pencuci');
      case 'Moisturiser':
        return context.tr('Moisturiser', 'Pelembap');
      case 'Serum':
        return context.tr('Serum', 'Serum');
      case 'Sunscreen':
        return context.tr('Sunscreen', 'Pelindung UV');
      case 'Toner':
        return context.tr('Toner', 'Toner');
      case 'Mask':
        return context.tr('Mask', 'Topeng');
      default:
        return cat;
    }
  }

  List<Product> _filteredFeatured(List<Product> pool) {
    return pool.where((p) {
      if (_selectedCat != 'All') {
        final norm = _selectedCat.toLowerCase();
        final allCats = [p.category, ...p.categories].map((e) => e.toLowerCase());
        final hit = allCats.any((c) =>
            norm == 'moisturiser'
                ? (c.contains('moisturiser') || c.contains('moisturizer'))
                : c.contains(norm));
        if (!hit) return false;
      }
      if (_maxBudgetRm != null) {
        if (p.priceRM == null || p.priceRM! > _maxBudgetRm!) return false;
      }
      if (_quickSearch.trim().isNotEmpty) {
        final q = _quickSearch.toLowerCase().trim();
        final hay = '${p.name} ${p.brand} ${p.category} ${p.listedConcerns}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).take(12).toList();
  }

  Future<void> _openQuickFilterSheet() async {
    String tempCat = _selectedCat;
    double? tempBudget = _maxBudgetRm;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          decoration: const BoxDecoration(
            color: AppTheme.cream,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.line,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.tune_rounded, color: AppTheme.plum, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    context.tr('Filter Products', 'Tapis Produk'),
                    style: AppTheme.display(18),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      setModalState(() {
                        tempCat = 'All';
                        tempBudget = null;
                      });
                    },
                    child: Text(context.tr('Reset', 'Set Semula')),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                context.tr('Category', 'Kategori'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.muted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _homeCategories.map((cat) {
                  final active = tempCat == cat;
                  return ChoiceChip(
                    label: Text(_catLabel(context, cat)),
                    selected: active,
                    showCheckmark: false,
                    selectedColor: AppTheme.obsidian,
                    backgroundColor: AppTheme.sand,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : AppTheme.ink,
                    ),
                    onSelected: (_) => setModalState(() => tempCat = cat),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                context.tr('Max Budget (RM)', 'Had Bajet (RM)'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.muted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [null, 30.0, 60.0, 100.0].map((cap) {
                  final active = tempBudget == cap;
                  final label = cap == null
                      ? context.tr('Any Price', 'Semua Harga')
                      : '≤ RM ${cap.toStringAsFixed(0)}';
                  return ChoiceChip(
                    label: Text(label),
                    selected: active,
                    showCheckmark: false,
                    selectedColor: AppTheme.obsidian,
                    backgroundColor: AppTheme.sand,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : AppTheme.ink,
                    ),
                    onSelected: (_) => setModalState(() => tempBudget = cap),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        widget.onDiscoverTap();
                      },
                      child: Text(context.tr('All 356 Items', 'Semua 356')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: GradientButton(
                      height: 48,
                      label: context.tr('Apply Filters', 'Guna Tapisan'),
                      onPressed: () {
                        setState(() {
                          _selectedCat = tempCat;
                          _maxBudgetRm = tempBudget;
                        });
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<({String step, String detail, double progress, IconData icon})>
      _routineSteps(BuildContext context, String? skinType) {
    final st = (skinType ?? '').toLowerCase();
    if (st == 'oily') {
      return [
        (
          step: context.tr('Low-pH Gel Cleanser', 'Pencuci Gel pH Rendah'),
          detail: context.tr('AM & PM · Oil control', 'Pagi & Malam · Kawal minyak'),
          progress: 1.0,
          icon: Icons.bubble_chart_outlined,
        ),
        (
          step: context.tr('Niacinamide / BHA Serum', 'Serum Niacinamide / BHA'),
          detail: context.tr('Refine pores & T-zone', 'Kecilkan pori & zon-T'),
          progress: 0.75,
          icon: Icons.science_outlined,
        ),
        (
          step: context.tr('Oil-Free Gel Moisturiser', 'Pelembap Gel Ringan'),
          detail: context.tr('Weightless hydration', 'Hidrasi tanpa melekit'),
          progress: 0.55,
          icon: Icons.water_drop_outlined,
        ),
        (
          step: context.tr('Matte SPF 50+ PA++++', 'Pelindung UV Matte SPF 50+'),
          detail: context.tr('AM only · Daily UV shield', 'Pagi sahaja · Perisai UV'),
          progress: 0.90,
          icon: Icons.wb_sunny_outlined,
        ),
      ];
    }
    if (st == 'dry') {
      return [
        (
          step: context.tr('Creamy Gentle Cleanser', 'Pencuci Krim Lembut'),
          detail: context.tr('AM & PM · Zero tightness', 'Pagi & Malam · Tidak tegang'),
          progress: 1.0,
          icon: Icons.bubble_chart_outlined,
        ),
        (
          step: context.tr('Hyaluronic Acid Serum', 'Serum Asid Hialuronik'),
          detail: context.tr('Deep plump hydration', 'Hidrasi mendalam'),
          progress: 0.80,
          icon: Icons.water_drop_outlined,
        ),
        (
          step: context.tr('Ceramide Barrier Cream', 'Krim Penghadang Ceramide'),
          detail: context.tr('Seals flaky patches', 'Kunci lembapan kulit'),
          progress: 0.95,
          icon: Icons.spa_outlined,
        ),
        (
          step: context.tr('Hydrating SPF 50+', 'Pelindung UV Melembap'),
          detail: context.tr('AM only · UV barrier', 'Pagi sahaja · Lindung UV'),
          progress: 0.85,
          icon: Icons.wb_sunny_outlined,
        ),
      ];
    }
    return [
      (
        step: context.tr('Gentle Low-pH Cleanser', 'Pencuci Lembut pH Rendah'),
        detail: context.tr('AM & PM · Fresh reset', 'Pagi & Malam · Bersih lembut'),
        progress: 1.0,
        icon: Icons.bubble_chart_outlined,
      ),
      (
        step: context.tr('Balancing Active Serum', 'Serum Aktif Seimbang'),
        detail: context.tr('Hydrate cheeks, calm T-zone', 'Seimbangkan zon wajah'),
        progress: 0.72,
        icon: Icons.science_outlined,
      ),
      (
        step: context.tr('Barrier Repair Moisturiser', 'Pelembap Pemulih Barrier'),
        detail: context.tr('Aircond & outdoor comfort', 'Selesa dalam aircond'),
        progress: 0.84,
        icon: Icons.spa_outlined,
      ),
      (
        step: context.tr('Broad-Spectrum SPF 50+', 'Pelindung UV SPF 50+'),
        detail: context.tr('AM only · Anti-aging shield', 'Pagi sahaja · Anti-penuaan'),
        progress: 0.92,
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
        final displayName =
            (guest != null && guest.nickname.isNotEmpty && guest.nickname != 'Guest')
                ? guest.nickname
                : context.tr('Guest', 'Tetamu');

        final step1Done = guest != null;
        final step2Done = quizSkinType != null;
        final step3Done = (data?.totalScans ?? 0) > 0;
        final completedSteps =
            (step1Done ? 1 : 0) + (step2Done ? 1 : 0) + (step3Done ? 1 : 0);

        final featuredProducts = _filteredFeatured(data?.featuredPool ?? const []);

        // CourseFlow "AI Studio" peeking carousel cards (botanical emerald-sage covers)
        final studioTools = <_StudioCardData>[
          _StudioCardData(
            badge: '87% CNN',
            title: context.tr('AI Face Scan', 'Imbasan Muka AI'),
            subtitle: scan != null
                ? '${SkinTypeStyle.of(scan.skinType).en} · ${scan.confidence.toStringAsFixed(0)}%'
                : context.tr('On-device skin classifier', 'Klasifikasi kulit AI'),
            meta: context.tr('10 sec · Offline', '10 saat · Luar talian'),
            icon: Icons.center_focus_strong_rounded,
            coverColors: const [Color(0xFF355234), Color(0xFF5D8458)],
            onTap: widget.onScanTap,
          ),
          _StudioCardData(
            badge: context.tr('−5 YRS GLOW', 'MUDA 5 THN'),
            title: context.tr('5-Year Skin Forecast', 'Ramalan Kulit 5 Thn'),
            subtitle: context.tr('Before vs After slider', 'Simulasi Sebelum & Selepas'),
            meta: context.tr('AI Time-Machine', 'Unjuran Visual AI'),
            icon: Icons.auto_fix_high_rounded,
            coverColors: const [Color(0xFF2D5A47), Color(0xFF59947A)],
            onTap: () => _openFutureForecast(data),
          ),
          _StudioCardData(
            badge: context.tr(
              '🔥 ${data?.glowStreak ?? 0}D STREAK',
              '🔥 ${data?.glowStreak ?? 0} HARI',
            ),
            title: context.tr('AM/PM Routine Log', 'Kalendar Rutin AM/PM'),
            subtitle: context.tr('Daily checklist & order', 'Jadual & turutan harian'),
            meta: context.tr('Calendar Tracker', 'Kalendar Interaktif'),
            icon: Icons.calendar_month_rounded,
            coverColors: const [Color(0xFF3E6139), Color(0xFF6B9964)],
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const RoutineCalendarScreen(),
                ),
              );
              if (mounted) await refresh();
            },
          ),
          _StudioCardData(
            badge: context.tr('SKINBOT AI', 'SKINBOT AI'),
            title: context.tr('SkinAI Advisor', 'Penasihat SkinAI'),
            subtitle: context.tr('36-topic skincare AI', 'Soal jawab skincare pintar'),
            meta: context.tr('356 Watsons MY', '356 Produk Watsons'),
            icon: Icons.auto_awesome_rounded,
            coverColors: const [Color(0xFF476343), Color(0xFF79A372)],
            onTap: () => SkinAssistantSheet.show(context),
          ),
          _StudioCardData(
            badge: 'LIVE OCR',
            title: context.tr('Bottle Label Scan', 'Imbas Botol INCI'),
            subtitle: context.tr('Decode any real bottle', 'Semak ramuan botol sebenar'),
            meta: context.tr('Age-safe check', 'Semakan selamat umur'),
            icon: Icons.document_scanner_rounded,
            coverColors: const [Color(0xFF3F614A), Color(0xFF6B9879)],
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BottleScannerScreen()),
              );
            },
          ),
          _StudioCardData(
            badge: 'ZERO-DB QR',
            title: context.tr('QR Skin Passport', 'Pasport Kulit QR'),
            subtitle: context.tr('Scan & keep your report', 'Laporan QR tanpa server'),
            meta: context.tr('100% PDPA-safe', '100% Selamat PDPA'),
            icon: Icons.qr_code_2_rounded,
            coverColors: const [Color(0xFF4F6644), Color(0xFF88A478)],
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SkinPassportScreen(
                    onNextVisitorReset: _startNextVisitorKiosk,
                    onStartQuiz: widget.onQuestionnaireTap,
                    onStartScan: widget.onScanTap,
                  ),
                ),
              );
            },
          ),
          _StudioCardData(
            badge: context.tr('2 MINS', '2 MINIT'),
            title: context.tr('2-Min Skin Quiz', 'Kuiz Kulit 2 Minit'),
            subtitle: quizSkinType != null
                ? '${context.tr('Result', 'Keputusan')}: $quizSkinType'
                : context.tr('8 real-life scenarios', '8 senario kulit harian'),
            meta: context.tr('Weighted v2', 'Skor Berwajaran v2'),
            icon: Icons.quiz_rounded,
            coverColors: const [Color(0xFF3A573B), Color(0xFF6D936E)],
            onTap: widget.onQuestionnaireTap,
          ),
        ];

        final isSearching = _quickSearch.trim().isNotEmpty;
        final groupedSearch = isSearching
            ? ProductSearchHelper.searchGrouped(
                data?.allProducts ?? const [],
                _quickSearch,
              )
            : null;

        return VerdiktAuraBackdrop(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 118),
              children: [
                // 1. COURSEFLOW TOP HEADER: Avatar + Name/Subtitle + Minimal Icons
                FadeSlideIn(
                  index: 0,
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => _openGuestSetup(guest),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: const BoxDecoration(
                                color: AppTheme.obsidian,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                displayName.substring(0, 1).toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      displayName,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                    if (guest != null) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.sand,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          guest.ageShortLabel(context.isMalay),
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  effectiveSkinType != null
                                      ? context.tr(
                                          '${SkinTypeStyle.of(effectiveSkinType).en} Skin · SkinAI Studio',
                                          'Kulit ${SkinTypeStyle.of(effectiveSkinType).ms} · SkinAI',
                                        )
                                      : context.tr(
                                          'Let\'s Start Your Skin Journey',
                                          'Mari Mula Analisis Kulit Anda',
                                        ),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.muted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      const LanguageToggle(),
                      const SizedBox(width: 8),
                      GlassCircleButton(
                        tooltip: context.tr('User Guide', 'Panduan'),
                        size: 36,
                        icon: Icons.help_outline_rounded,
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
                      ),
                      const SizedBox(width: 7),
                      GlassCircleButton(
                        tooltip: context.tr(
                          'Kiosk Mode: Next Visitor',
                          'Mod Kiosk: Pelawat Seterusnya',
                        ),
                        size: 36,
                        icon: Icons.restart_alt_rounded,
                        onTap: _startNextVisitorKiosk,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // 2. CHOSEN EDITORIAL HEADLINE #8 (Luxury Serif)
                FadeSlideIn(
                  index: 1,
                  child: Text(
                    context.tr(
                      'Know Your Skin. Choose Smarter.',
                      'Kenali Kulit Anda. Pilih Lebih Bijak.',
                    ),
                    style: AppTheme.editorial(23.5, color: AppTheme.ink),
                  ),
                ),

                const SizedBox(height: 12),

                // 3. iOS 26 LIQUID GLASS CAPSULE SEARCH BAR (Alphabet + Bilingual BM/EN + Ingredients)
                FadeSlideIn(
                  index: 1,
                  child: LiquidGlassBox(
                    radius: 999,
                    blurSigma: 24,
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _quickSearch = v),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: context.tr(
                          'Type a letter (N, T), brand, pencuci or INCI...',
                          'Taip huruf (N, T), jenama, pencuci atau bahan...',
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppTheme.plum,
                          size: 20,
                        ),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isSearching)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _quickSearch = '');
                                },
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: AppTheme.muted,
                                  size: 18,
                                ),
                              ),
                            IconButton(
                              tooltip: context.tr('Filter Products', 'Tapis Produk'),
                              onPressed: _openQuickFilterSheet,
                              icon: Badge(
                                isLabelVisible:
                                    _maxBudgetRm != null || _selectedCat != 'All',
                                backgroundColor: AppTheme.plum,
                                smallSize: 7,
                                child: const Icon(
                                  Icons.tune_rounded,
                                  color: AppTheme.plum,
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // LIVE GROUPED ALPHABET / BILINGUAL SEARCH RESULTS PANEL
                if (isSearching && groupedSearch != null) ...[
                  const SizedBox(height: 14),
                  _buildGroupedSearchResults(
                    context,
                    groupedSearch,
                    skinType: quizSkinType,
                    sensitivity: sensitivity,
                  ),
                ],

                const SizedBox(height: 18),

                // 4. COURSEFLOW "👋 JUMP BACK IN" SOLID HERO NEXT-STEP CARD
                FadeSlideIn(
                  index: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            context.tr('Jump Back In', 'Langkah Seterusnya'),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.ink,
                            ),
                          ),
                          const Spacer(),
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
                              context.tr(
                                'Step ${(completedSteps + 1).clamp(1, 4)}/4  →',
                                'Langkah ${(completedSteps + 1).clamp(1, 4)}/4  →',
                              ),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildJumpBackInCard(
                        context,
                        data: data,
                        guest: guest,
                        step1Done: step1Done,
                        step2Done: step2Done,
                        step3Done: step3Done,
                        completedSteps: completedSteps,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // 6. COURSEFLOW "AI STUDIO" 2-UP PEEKING HORIZONTAL CAROUSEL (Ongoing style)
                FadeSlideIn(
                  index: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            context.tr('AI Studio', 'Studio AI SkinAI'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.ink,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            context.tr('Swipe →', 'Leret →'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 212,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: studioTools.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (context, idx) =>
                              _buildStudioCarouselCard(studioTools[idx]),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // 7. COURSEFLOW "FEATURED PICKS" 2-UP PEEKING HORIZONTAL PRODUCT CAROUSEL
                FadeSlideIn(
                  index: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _selectedCat == 'All'
                                  ? context.tr(
                                      'Featured Watsons Picks',
                                      'Pilihan Watsons Terbaik',
                                    )
                                  : context.tr(
                                      'Top ${_catLabel(context, _selectedCat)} Picks',
                                      'Pilihan ${_catLabel(context, _selectedCat)}',
                                    ),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: widget.onDiscoverTap,
                            child: Text(
                              context.tr('See All →', 'Lihat Semua →'),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // HORIZONTAL CATEGORY FILTER PILLS (Directly above Featured Watsons Picks!)
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _homeCategories.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, idx) {
                            final cat = _homeCategories[idx];
                            final active = _selectedCat == cat;
                            return GestureDetector(
                              onTap: () => setState(() => _selectedCat = cat),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  gradient: active
                                      ? AppTheme.obsidianGradient
                                      : AppTheme.glassSurfaceGradient,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(
                                    color: active
                                        ? Colors.white.withValues(alpha: 0.25)
                                        : Colors.white.withValues(alpha: 0.92),
                                    width: 1.1,
                                  ),
                                  boxShadow: AppTheme.softShadow,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  _catLabel(context, cat),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: active ? Colors.white : AppTheme.ink,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (featuredProducts.isEmpty)
                        SoftCard(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            context.tr(
                              'No products matched that quick filter. Tap "See All" to explore all 356 products.',
                              'Tiada produk sepadan tapisan itu. Tekan "Lihat Semua" untuk teroka 356 produk.',
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.muted,
                            ),
                          ),
                        )
                      else
                        SizedBox(
                          height: 222,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: featuredProducts.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 12),
                            itemBuilder: (context, idx) =>
                                _buildProductCarouselCard(
                              context,
                              featuredProducts[idx],
                              skinType: quizSkinType,
                              sensitivity: sensitivity,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // 8. COURSEFLOW "DAILY ROUTINE" HORIZONTAL PROGRESS CARDS (My Courses style)
                FadeSlideIn(
                  index: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              effectiveSkinType != null
                                  ? context.tr(
                                      'Routine · ${SkinTypeStyle.of(effectiveSkinType).en} Skin',
                                      'Rutin · Kulit ${SkinTypeStyle.of(effectiveSkinType).ms}',
                                    )
                                  : context.tr(
                                      'Daily Routine Blueprint',
                                      'Pelan Rutin Harian',
                                    ),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const RoutineCalendarScreen(),
                                ),
                              );
                              if (mounted) await refresh();
                            },
                            child: Text(
                              context.tr('Open Calendar →', 'Buka Kalendar →'),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.plum,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ..._routineSteps(context, effectiveSkinType).map(
                        (item) => SoftCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          radius: 16,
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const RoutineCalendarScreen(),
                              ),
                            );
                            if (mounted) await refresh();
                          },
                          child: Row(
                            children: [
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: AppTheme.softShadow,
                                ),
                                child: Icon(
                                  item.icon,
                                  color: AppTheme.obsidian,
                                  size: 23,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.step,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.8,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.detail,
                                      style: const TextStyle(
                                        fontSize: 11.8,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(99),
                                      child: LinearProgressIndicator(
                                        value: item.progress,
                                        minHeight: 4,
                                        backgroundColor: const Color(0xFFD5E3D4),
                                        valueColor:
                                            const AlwaysStoppedAnimation(
                                          AppTheme.obsidian,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppTheme.muted,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// CourseFlow iconic solid-black (`#141414`) "Jump Back In" resume/next-step hero card.
  Widget _buildJumpBackInCard(
    BuildContext context, {
    required _HomeSnapshot? data,
    required GuestProfile? guest,
    required bool step1Done,
    required bool step2Done,
    required bool step3Done,
    required int completedSteps,
  }) {
    final String title;
    final String subtitle;
    final String meta;
    final IconData icon;
    final VoidCallback onPlay;

    if (!step1Done) {
      title = context.tr('Set Guest Profile', 'Isi Profil Tetamu');
      subtitle = context.tr(
        'Nickname & age-safe protection',
        'Nama & pelindung selamat umur',
      );
      meta = context.tr('Step 1 of 4 · 10 sec', 'Langkah 1/4 · 10 saat');
      icon = Icons.badge_outlined;
      onPlay = () => _openGuestSetup(guest);
    } else if (!step2Done) {
      title = context.tr('2-Min Skin Quiz', 'Kuiz Kulit 2 Minit');
      subtitle = context.tr(
        '8 scenarios to find your skin type',
        '8 senario kenal pasti jenis kulit',
      );
      meta = context.tr('Step 2 of 4 · 2 mins left', 'Langkah 2/4 · 2 minit');
      icon = Icons.quiz_rounded;
      onPlay = widget.onQuestionnaireTap;
    } else if (!step3Done) {
      title = context.tr('AI Face Scan', 'Imbasan Muka AI');
      subtitle = context.tr(
        'On-device CNN hybrid boost (≥80%)',
        'Pengesahan CNN pada peranti (≥80%)',
      );
      meta = context.tr('Step 3 of 4 · 10 sec', 'Langkah 3/4 · 10 saat');
      icon = Icons.center_focus_strong_rounded;
      onPlay = widget.onScanTap;
    } else {
      title = context.tr('5-Year Skin Forecast', 'Ramalan Kulit 5 Tahun');
      subtitle = context.tr(
        'Preview your smoother, brighter glow',
        'Lihat simulasi kulit licin & cerah',
      );
      meta = context.tr('Step 4 of 4 · Ready!', 'Langkah 4/4 · Sedia!');
      icon = Icons.auto_fix_high_rounded;
      onPlay = () => _openFutureForecast(data);
    }

    return Pressable(
      onTap: onPlay,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: AppTheme.heroGradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: AppTheme.glowShadow,
        ),
        child: Column(
          children: [
            Row(
              children: [
                // Left rounded thumbnail tile
                Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: Colors.white, size: 29),
                ),
                const SizedBox(width: 12),
                // Middle stacked text
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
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
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        meta,
                        style: const TextStyle(
                          color: Color(0xFFD8F3D0),
                          fontSize: 11.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                // Signature solid white circular Play button
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: AppTheme.deepForest,
                    size: 24,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Slim 4-step segmented progress bar inside the hero card
            Row(
              children: List.generate(4, (i) {
                final filled = i < completedSteps;
                final current = i == completedSteps;
                return Expanded(
                  child: Container(
                    height: 3.5,
                    margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                    decoration: BoxDecoration(
                      color: filled
                          ? Colors.white
                          : (current
                              ? AppTheme.peach
                              : Colors.white.withValues(alpha: 0.2)),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudioCarouselCard(_StudioCardData card) {
    return Pressable(
      onTap: card.onTap,
      child: Container(
        width: 214,
        decoration: BoxDecoration(
          gradient: AppTheme.glassSurfaceGradient,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.92),
            width: 1.3,
          ),
          boxShadow: AppTheme.softShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top dark editorial visual cover (echoes CourseFlow photo cover)
            Container(
              height: 106,
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: card.coverColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -6,
                    bottom: -8,
                    child: Icon(
                      card.icon,
                      size: 74,
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          card.badge,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          card.icon,
                          color: AppTheme.obsidian,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Card body
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    card.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: AppTheme.muted,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          card.meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.2,
                            color: AppTheme.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 17,
                        color: AppTheme.obsidian,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductCarouselCard(
    BuildContext context,
    Product p, {
    String? skinType,
    String? sensitivity,
  }) {
    final isSaved = _savedIds.contains(p.id);
    return Pressable(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailScreen(
              product: p,
              skinType: skinType,
              sensitivity: sensitivity,
            ),
          ),
        );
      },
      child: Container(
        width: 196,
        decoration: BoxDecoration(
          gradient: AppTheme.glassSurfaceGradient,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.92),
            width: 1.3,
          ),
          boxShadow: AppTheme.softShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product photo top frame
            Container(
              height: 108,
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.all(10),
              child: Center(
                child: ProductThumb(
                  category: p.category,
                  imageUrl: p.imageUrl,
                  size: 86,
                  radius: 12,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.brand.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.muted,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    p.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (skinType != null) ...[
                        const Icon(
                          Icons.star_rounded,
                          size: 15,
                          color: AppTheme.peach,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Expanded(
                        child: Text(
                          skinType != null
                              ? (p.priceRM != null
                                  ? '${p.matchPercent}% · RM ${p.priceRM!.toStringAsFixed(0)}'
                                  : '${p.matchPercent}% match')
                              : (p.priceRM != null
                                  ? 'RM ${p.priceRM!.toStringAsFixed(2)}'
                                  : p.category),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.8,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.plum,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isSaved) {
                              _savedIds.remove(p.id);
                            } else {
                              _savedIds.add(p.id);
                            }
                          });
                        },
                        child: Icon(
                          isSaved
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 18,
                          color: AppTheme.obsidian,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildGroupedSearchResults(
    BuildContext context,
    GroupedSearchResult res, {
    String? skinType,
    String? sensitivity,
  }) {
    if (res.isEmpty) {
      return SoftCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(Icons.search_off_rounded, size: 34, color: AppTheme.plum),
            const SizedBox(height: 8),
            Text(
              context.tr('No Matching Products Found', 'Produk Tidak Dijumpai'),
              style: AppTheme.display(16),
            ),
            const SizedBox(height: 5),
            Text(
              context.tr(
                '"${res.query}" isn\'t in our 356-product Watsons Malaysia catalogue yet. Try another brand, ingredient, or ask SkinBot for safe alternatives matched to your skin!',
                '"${res.query}" belum tersenarai dalam katalog 356 produk Watsons Malaysia kami. Cuba cari jenama atau ramuan lain, atau tanya SkinBot untuk alternatif yang sesuai dengan kulit anda!',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.2,
                color: AppTheme.muted,
                height: 1.42,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _quickSearch = '');
                    },
                    child: Text(context.tr('Clear', 'Kosongkan')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GradientButton(
                    height: 44,
                    label: context.tr('Ask SkinBot', 'Tanya SkinBot'),
                    icon: Icons.auto_awesome_rounded,
                    onPressed: () => SkinAssistantSheet.show(context),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    Widget miniRow(Product p) => InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProductDetailScreen(
                  product: p,
                  skinType: skinType,
                  sensitivity: sensitivity,
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                ProductThumb(
                  category: p.category,
                  imageUrl: p.imageUrl,
                  size: 42,
                  radius: 10,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.brand.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 9.8,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.plum,
                        ),
                      ),
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.8,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                if (p.priceRM != null)
                  Text(
                    'RM ${p.priceRM!.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.plum,
                    ),
                  ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppTheme.muted,
                ),
              ],
            ),
          ),
        );

    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (res.brandAndProductMatches.isNotEmpty) ...[
            Text(
              context.tr(
                'BRANDS & PRODUCTS (${res.brandAndProductMatches.length})',
                'JENAMA & PRODUK (${res.brandAndProductMatches.length})',
              ),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppTheme.plum,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            ...res.brandAndProductMatches.take(5).map(miniRow),
            if (res.brandAndProductMatches.length > 5)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: widget.onDiscoverTap,
                  child: Text(
                    context.tr(
                      'See all ${res.brandAndProductMatches.length} →',
                      'Lihat semua ${res.brandAndProductMatches.length} →',
                    ),
                  ),
                ),
              ),
          ],
          if (res.categoryMatches.isNotEmpty) ...[
            if (res.brandAndProductMatches.isNotEmpty) const Divider(height: 18),
            Text(
              context.tr(
                'CATEGORY · ${res.matchedCategoryEn?.toUpperCase()} (${res.categoryMatches.length})',
                'KATEGORI · ${res.matchedCategoryMs?.toUpperCase()} (${res.categoryMatches.length})',
              ),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppTheme.plum,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            ...res.categoryMatches.take(5).map(miniRow),
          ],
          if (res.matchedIngredients.isNotEmpty) ...[
            if (res.brandAndProductMatches.isNotEmpty ||
                res.categoryMatches.isNotEmpty)
              const Divider(height: 18),
            Text(
              context.tr(
                'INGREDIENTS · "${res.query.toUpperCase()}..." (${res.ingredientProductMatches.length})',
                'RAMUAN (INCI) · "${res.query.toUpperCase()}..." (${res.ingredientProductMatches.length})',
              ),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppTheme.plum,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: res.matchedIngredients
                  .take(6)
                  .map(
                    (ing) => TagChip(
                      label: ing,
                      color: AppTheme.plum,
                      icon: Icons.science_outlined,
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 6),
            ...res.ingredientProductMatches.take(4).map(miniRow),
          ],
        ],
      ),
    );
  }
}

class _StudioCardData {
  final String badge;
  final String title;
  final String subtitle;
  final String meta;
  final IconData icon;
  final List<Color> coverColors;
  final VoidCallback onTap;

  const _StudioCardData({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.meta,
    required this.icon,
    required this.coverColors,
    required this.onTap,
  });
}

class _HomeSnapshot {
  final GuestProfile? guest;
  final Map<String, dynamic>? answers;
  final ScanRecord? latestOrSelectedScan;
  final int totalScans;
  final int totalProducts;
  final List<Product> allProducts;
  final List<Product> featuredPool;
  final int glowStreak;

  const _HomeSnapshot({
    required this.guest,
    required this.answers,
    required this.latestOrSelectedScan,
    required this.totalScans,
    required this.totalProducts,
    required this.allProducts,
    required this.featuredPool,
    required this.glowStreak,
  });
}
