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
import '../assistant/floating_skinbot.dart';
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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

    final withPhotos =
        ranked.where((p) => p.imageUrl.startsWith('http')).toList();
    final withoutPhotos =
        ranked.where((p) => !p.imageUrl.startsWith('http')).toList();
    final featuredPool = [...withPhotos.take(40), ...withoutPhotos.take(20)];

    final routineLogs = await RoutineStorage.loadLogs();
    final glowStreak = RoutineScheduler.calculateGlowStreak(routineLogs);
    final savedSteps = await RoutineStorage.loadSteps();
    final activeSteps =
        (savedSteps ?? const <RoutineStepItem>[]).where((s) => s.isActive).toList();
    final uniqueActiveSlots = <String>[];
    for (final step in activeSteps) {
      final label = _slotShortName(step.slotType);
      if (!uniqueActiveSlots.contains(label)) {
        uniqueActiveSlots.add(label);
      }
    }

    final todayKey = RoutineScheduler.dateKey(DateTime.now());
    final todayDoneIds = routineLogs[todayKey] ?? const <String>[];
    final activeIds = activeSteps.map((s) => s.id).toSet();
    final doneTodayCount =
        todayDoneIds.where((id) => activeIds.contains(id)).length;

    return _HomeSnapshot(
      guest: guest,
      answers: answers,
      latestOrSelectedScan: activeScan,
      totalScans: scans.length,
      totalProducts: allProducts.length,
      allProducts: allProducts,
      featuredPool: featuredPool,
      glowStreak: glowStreak,
      activeRoutineCount: activeSteps.length,
      doneTodayCount: doneTodayCount,
      activeSlotNames: uniqueActiveSlots,
    );
  }

  String _slotShortName(String slotType) {
    switch (slotType.toLowerCase()) {
      case 'cleanser':
        return 'Cleanser';
      case 'toner':
        return 'Toner';
      case 'serum':
        return 'Serum';
      case 'moisturiser':
        return 'Moisturiser';
      case 'sunscreen':
        return 'Sunscreen';
      case 'remover':
        return 'Remover';
      default:
        return slotType;
    }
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

  String _timeGreeting(BuildContext context, String name) {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return context.tr('Good morning, $name', 'Selamat pagi, $name');
    } else if (hour < 18) {
      return context.tr('Good afternoon, $name', 'Selamat petang, $name');
    } else {
      return context.tr('Good evening, $name', 'Selamat malam, $name');
    }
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
        final allCats =
            [p.category, ...p.categories].map((e) => e.toLowerCase());
        final hit = allCats.any((c) => norm == 'moisturiser'
            ? (c.contains('moisturiser') || c.contains('moisturizer'))
            : c.contains(norm));
        if (!hit) return false;
      }
      if (_maxBudgetRm != null) {
        if (p.priceRM == null || p.priceRM! > _maxBudgetRm!) return false;
      }
      if (_quickSearch.trim().isNotEmpty) {
        final q = _quickSearch.toLowerCase().trim();
        final hay =
            '${p.name} ${p.brand} ${p.category} ${p.listedConcerns}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).take(8).toList();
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
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                  const Icon(Icons.tune_rounded,
                      color: AppTheme.plum, size: 20),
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

        final displayName = (guest != null &&
                guest.nickname.isNotEmpty &&
                guest.nickname != 'Guest')
            ? guest.nickname
            : context.tr('Guest', 'Tetamu');

        final featuredProducts = _filteredFeatured(data?.featuredPool ?? const []);
        final isSearching = _quickSearch.trim().isNotEmpty;
        final groupedSearch = isSearching
            ? ProductSearchHelper.searchGrouped(
                data?.allProducts ?? const [],
                _quickSearch,
              )
            : null;

        final activeCount = data?.activeRoutineCount ?? 0;
        final doneToday = data?.doneTodayCount ?? 0;
        final slotNames = data?.activeSlotNames ?? const <String>[];
        final routineBadge = activeCount > 0
            ? '$doneToday / $activeCount'
            : context.tr('Empty', 'Kosong');
        final routineSub = slotNames.isNotEmpty
            ? slotNames.take(2).join(' · ')
            : context.tr('Tap to add products', 'Tekan untuk tambah');

        return VerdiktAuraBackdrop(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 122),
              children: [
                // 1. QUIET-LUXURY EDITORIAL HEADER (Skin Atelier + Circular Glass Controls)
                FadeSlideIn(
                  index: 0,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _openGuestSetup(guest),
                          behavior: HitTestBehavior.opaque,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      _timeGreeting(context, displayName),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.2,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF465E49),
                                        letterSpacing: 0.1,
                                      ),
                                    ),
                                  ),
                                  if (guest != null) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.56),
                                        borderRadius: BorderRadius.circular(99),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.78),
                                        ),
                                      ),
                                      child: Text(
                                        guest.ageShortLabel(context.isMalay),
                                        style: const TextStyle(
                                          fontSize: 10.2,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.deepForest,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              RichText(
                                text: TextSpan(
                                  children: [
                                    TextSpan(
                                      text: 'Skin ',
                                      style: AppTheme.editorial(
                                        29,
                                        color: const Color(0xFF132216),
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'Atelier',
                                      style: AppTheme.editorial(
                                        29,
                                        color: const Color(0xFF2B5332),
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const LanguageToggle(),
                            const SizedBox(width: 6),
                            GlassCircleButton(
                              icon: Icons.help_outline_rounded,
                              size: 36,
                              tooltip: context.tr('Guide', 'Panduan'),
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
                            ),
                            const SizedBox(width: 6),
                            GlassCircleButton(
                              icon: Icons.refresh_rounded,
                              size: 36,
                              tooltip: context.tr(
                                'Next Booth Visitor',
                                'Pelawat Seterusnya',
                              ),
                              onTap: _startNextVisitorKiosk,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 2. FULL-PILL FROSTED CAPSULE SEARCH BAR
                FadeSlideIn(
                  index: 1,
                  child: LiquidGlassBox(
                    radius: 999,
                    blurSigma: 26,
                    padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.search_rounded,
                          size: 19,
                          color: Color(0xFF315336),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (v) => setState(() => _quickSearch = v),
                            style: const TextStyle(
                              fontSize: 13.4,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.ink,
                            ),
                            decoration: InputDecoration(
                              hintText: context.tr(
                                'Search brand, pencuci, or INCI',
                                'Cari jenama, pencuci, atau INCI',
                              ),
                              hintStyle: const TextStyle(
                                fontSize: 13.0,
                                color: Color(0xFF4E6451),
                                fontWeight: FontWeight.w500,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                        if (_quickSearch.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              setState(() => _quickSearch = '');
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: AppTheme.muted,
                              ),
                            ),
                          ),
                        GlassCircleButton(
                          icon: Icons.tune_rounded,
                          size: 32,
                          iconColor: _maxBudgetRm != null
                              ? AppTheme.plum
                              : const Color(0xFF234328),
                          tooltip: context.tr('Filter', 'Tapis'),
                          onTap: _openQuickFilterSheet,
                        ),
                      ],
                    ),
                  ),
                ),

                if (isSearching && groupedSearch != null) ...[
                  const SizedBox(height: 14),
                  FadeSlideIn(
                    index: 2,
                    child: _buildGroupedSearchResults(
                      context,
                      groupedSearch,
                      skinType: effectiveSkinType,
                      sensitivity: sensitivity,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 18),

                  // 3. DEEP TRANSLUCENT EMERALD LIQUID GLASS HERO CARD
                  FadeSlideIn(
                    index: 2,
                    child: _buildEmeraldGlassHero(
                      context,
                      quizSkinType: quizSkinType,
                      scan: scan,
                      totalProducts: data?.totalProducts ?? 356,
                    ),
                  ),
                  const SizedBox(height: 22),

                  // 4. iOS 26 CONTROL CENTER FROSTED BENTO GRID ("Studio")
                  FadeSlideIn(
                    index: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Row(
                            children: [
                              Text(
                                context.tr('Studio', 'Studio AI'),
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF18291B),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                context.tr(
                                  '100% on-device',
                                  '100% dalam peranti',
                                ),
                                style: const TextStyle(
                                  fontSize: 11.8,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF4E6451),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Row 1: Asymmetric Bento (Tall Left AM/PM Log + 2 Stacked Right Tiles)
                        SizedBox(
                          height: 162,
                          child: Row(
                            children: [
                              // Tall Left Bento Tile: AM / PM Log
                              Expanded(
                                child: Pressable(
                                  onTap: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const RoutineCalendarScreen(),
                                      ),
                                    );
                                    if (mounted) await refresh();
                                  },
                                  child: LiquidGlassBox(
                                    radius: 28,
                                    blurSigma: 26,
                                    padding: const EdgeInsets.all(15),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 40,
                                              height: 40,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: Colors.white
                                                    .withValues(alpha: 0.65),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.90),
                                                ),
                                              ),
                                              child: const Icon(
                                                Icons.calendar_month_rounded,
                                                size: 19,
                                                color: Color(0xFF1F4226),
                                              ),
                                            ),
                                            const Spacer(),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF1F4226)
                                                    .withValues(alpha: 0.11),
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                              ),
                                              child: Text(
                                                routineBadge,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF1F4226),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              context.tr(
                                                'AM / PM Log',
                                                'Rutin AM / PM',
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF132216),
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              routineSub,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF4D6450),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Right 2 Stacked Frosted Glass Tiles
                              Expanded(
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: _buildCompactBentoTile(
                                        icon: Icons.auto_fix_high_rounded,
                                        title: context.tr(
                                          '5-Yr Forecast',
                                          'Ramalan 5 Thn',
                                        ),
                                        subtitle: context.tr(
                                          'Before / after',
                                          'Sebelum / selepas',
                                        ),
                                        onTap: () => _openFutureForecast(data),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Expanded(
                                      child: _buildCompactBentoTile(
                                        icon: Icons.qr_code_2_rounded,
                                        title: context.tr(
                                          'QR Passport',
                                          'Pasport QR',
                                        ),
                                        subtitle: context.tr(
                                          'PDPA-safe',
                                          'Selamat PDPA',
                                        ),
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => SkinPassportScreen(
                                                onNextVisitorReset:
                                                    _startNextVisitorKiosk,
                                                onStartQuiz:
                                                    widget.onQuestionnaireTap,
                                                onStartScan: widget.onScanTap,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Row 2: Bottle OCR + SkinBot AI (with mini 3D mascot!)
                        SizedBox(
                          height: 74,
                          child: Row(
                            children: [
                              Expanded(
                                child: _buildCompactBentoTile(
                                  icon: Icons.document_scanner_rounded,
                                  title: context.tr('Bottle OCR', 'Imbas Botol'),
                                  subtitle: context.tr(
                                    'Decode INCI',
                                    'Semak bahan',
                                  ),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const BottleScannerScreen(),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Pressable(
                                  onTap: () => SkinAssistantSheet.show(context),
                                  child: LiquidGlassBox(
                                    radius: 24,
                                    blurSigma: 24,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    child: Row(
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
                                          alignment: Alignment.center,
                                          child: const SkinBotAvatar(size: 30),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                context.tr(
                                                  'SkinBot AI',
                                                  'SkinBot AI',
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12.8,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF132216),
                                                ),
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                context.tr(
                                                  'Ask skincare',
                                                  'Tanya kulit',
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF4D6450),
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 5. WATSONS PICKS + TRANSLUCENT CATEGORY PILLS + 2-COLUMN LIQUID GLASS GRID
                  FadeSlideIn(
                    index: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Row(
                            children: [
                              Text(
                                context.tr('Watsons Picks', 'Pilihan Watsons'),
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF18291B),
                                ),
                              ),
                              const Spacer(),
                              GestureDetector(
                                onTap: widget.onDiscoverTap,
                                child: Text(
                                  context.tr('See all', 'Lihat semua'),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF23482B),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Full-pill translucent frosted category strip directly above picks
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _homeCategories.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final cat = _homeCategories[idx];
                              final active = _selectedCat == cat;
                              return Pressable(
                                onTap: () =>
                                    setState(() => _selectedCat = cat),
                                child: active
                                    ? Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 15,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF1E3E25),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFF1E3E25)
                                                  .withValues(alpha: 0.22),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          _catLabel(context, cat),
                                          style: const TextStyle(
                                            fontSize: 12.2,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      )
                                    : LiquidGlassBox(
                                        radius: 999,
                                        blurSigma: 20,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 15,
                                          vertical: 7,
                                        ),
                                        child: Center(
                                          child: Text(
                                            _catLabel(context, cat),
                                            style: const TextStyle(
                                              fontSize: 12.2,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF1B351F),
                                            ),
                                          ),
                                        ),
                                      ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 2-Column Frosted Liquid Glass Product Grid
                        if (featuredProducts.isEmpty)
                          SoftCard(
                            padding: const EdgeInsets.all(18),
                            child: Center(
                              child: Text(
                                context.tr(
                                  'No products match this filter yet.',
                                  'Tiada produk sepadan buat masa ini.',
                                ),
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.muted,
                                ),
                              ),
                            ),
                          )
                        else
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: featuredProducts.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.69,
                            ),
                            itemBuilder: (_, idx) => _buildGlassProductCard(
                              context,
                              featuredProducts[idx],
                              skinType: quizSkinType,
                              sensitivity: sensitivity,
                            ),
                          ),
                        const SizedBox(height: 14),

                        // Clean full-pill frosted CTA to browse all 356 Watsons items
                        Pressable(
                          onTap: widget.onDiscoverTap,
                          child: LiquidGlassBox(
                            radius: 999,
                            blurSigma: 24,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 13,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  context.tr(
                                    'Browse all ${data?.totalProducts ?? 356} Watsons formulas',
                                    'Lihat semua ${data?.totalProducts ?? 356} produk Watsons',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1B351F),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 16,
                                  color: Color(0xFF1B351F),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmeraldGlassHero(
    BuildContext context, {
    required String? quizSkinType,
    required ScanRecord? scan,
    required int totalProducts,
  }) {
    final effectiveType = quizSkinType ?? scan?.skinType;
    final statusLabel = effectiveType != null
        ? context.tr(
            'Skin Profile · ${SkinTypeStyle.of(effectiveType).en}',
            'Profil Kulit · ${SkinTypeStyle.of(effectiveType).ms}',
          )
        : context.tr('Skin Profile · Ready', 'Profil Kulit · Sedia');

    final badgeValue =
        scan != null ? '${scan.confidence.toStringAsFixed(0)}%' : '87%';
    final badgeSub = scan != null ? 'SCAN' : 'CNN';

    final primaryLabel = quizSkinType != null
        ? context.tr('Explore Matches', 'Lihat Padanan')
        : context.tr('Start Skin Quiz', 'Mula Kuiz Kulit');
    final primaryAction =
        quizSkinType != null ? widget.onDiscoverTap : widget.onQuestionnaireTap;

    return LiquidGlassBox(
      radius: 30,
      blurSigma: 30,
      gradient: AppTheme.emeraldGlassGradient,
      darkSurface: true,
      shadows: AppTheme.glowShadow,
      padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6.5,
                          height: 6.5,
                          decoration: const BoxDecoration(
                            color: Color(0xFFE6C983),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            statusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.2,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFE9DFC4),
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'Know Your Skin.\nChoose Smarter.',
                        'Kenali Kulit Anda.\nPilih Lebih Bijak.',
                      ),
                      style: AppTheme.editorial(
                        23,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr(
                        'Eight quick checks matched against $totalProducts Watsons Malaysia formulas.',
                        'Lapan semakan pantas dipadankan dengan $totalProducts produk Watsons Malaysia.',
                      ),
                      style: TextStyle(
                        fontSize: 12.2,
                        height: 1.4,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Translucent Circular Glass CNN Metric Ring
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.13),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.34),
                    width: 1.1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      badgeValue,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      badgeSub,
                      style: TextStyle(
                        fontSize: 9.2,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.76),
                        letterSpacing: 0.4,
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
                child: Pressable(
                  onTap: primaryAction,
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      primaryLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF17351D),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Pressable(
                onTap: widget.onScanTap,
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.34),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.center_focus_strong_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        context.tr('Face Scan', 'Imbas Muka'),
                        style: const TextStyle(
                          fontSize: 12.6,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompactBentoTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Pressable(
      onTap: onTap,
      child: LiquidGlassBox(
        radius: 24,
        blurSigma: 24,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.65),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.90),
                ),
              ),
              child: Icon(
                icon,
                size: 18,
                color: const Color(0xFF1F4226),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.8,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF132216),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF4D6450),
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

  Widget _buildGlassProductCard(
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
      child: LiquidGlassBox(
        radius: 26,
        blurSigma: 24,
        padding: const EdgeInsets.all(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Luminous Translucent Inner Showcase Frame
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.72),
                      const Color(0xFFDCECD9).withValues(alpha: 0.36),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.80),
                  ),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: ProductThumb(
                          category: p.category,
                          imageUrl: p.imageUrl,
                          size: 86,
                          radius: 14,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isSaved) {
                              _savedIds.remove(p.id);
                            } else {
                              _savedIds.add(p.id);
                            }
                          });
                        },
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.78),
                          ),
                          child: Icon(
                            isSaved
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 15,
                            color: isSaved
                                ? const Color(0xFFCF4B4B)
                                : const Color(0xFF1F4226),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              p.brand.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.8,
                fontWeight: FontWeight.w800,
                color: Color(0xFF4D6650),
                letterSpacing: 0.7,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              p.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.4,
                height: 1.25,
                fontWeight: FontWeight.w800,
                color: Color(0xFF132216),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    p.priceRM != null
                        ? 'RM ${p.priceRM!.toStringAsFixed(2)}'
                        : p.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1E3E25),
                    ),
                  ),
                ),
                if (skinType != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E3E25).withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '${p.matchPercent}%',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E3E25),
                      ),
                    ),
                  ),
              ],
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
            const Icon(Icons.search_off_rounded,
                size: 34, color: AppTheme.plum),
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

class _HomeSnapshot {
  final GuestProfile? guest;
  final Map<String, dynamic>? answers;
  final ScanRecord? latestOrSelectedScan;
  final int totalScans;
  final int totalProducts;
  final List<Product> allProducts;
  final List<Product> featuredPool;
  final int glowStreak;
  final int activeRoutineCount;
  final int doneTodayCount;
  final List<String> activeSlotNames;

  const _HomeSnapshot({
    required this.guest,
    required this.answers,
    required this.latestOrSelectedScan,
    required this.totalScans,
    required this.totalProducts,
    required this.allProducts,
    required this.featuredPool,
    required this.glowStreak,
    required this.activeRoutineCount,
    required this.doneTodayCount,
    required this.activeSlotNames,
  });
}
