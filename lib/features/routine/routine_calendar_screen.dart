import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/product.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/product_data_service.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/routine_storage.dart';
import '../../services/scan_history_storage.dart';

/// Interactive Daily AM / PM Skincare Routine Checklist & Monthly Calendar.
/// - Ultra-clean Active-Only Checklist: shows ONLY the steps/products the user
///   actually added (e.g. just Cleanser + Moisturiser = 2 clean cards!).
/// - Unadded steps (Toner, Serum, Sunscreen, Makeup Remover) stay neatly tucked
///   inside the `+ Add Product` sheet so the daily view is never cluttered.
/// - Every active step offers 1-tap `Change` and 1-tap `Remove` (with Undo!).
class RoutineCalendarScreen extends StatefulWidget {
  const RoutineCalendarScreen({super.key});

  @override
  State<RoutineCalendarScreen> createState() => _RoutineCalendarScreenState();
}

class _RoutineCalendarScreenState extends State<RoutineCalendarScreen> {
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  String _activePeriod = DateTime.now().hour >= 17 ? 'pm' : 'am';

  List<RoutineStepItem> _steps = const [];
  Map<String, List<String>> _logs = const {};
  List<Product> _catalog = const [];
  bool _hasSkinAnalysis = false;
  String? _skinTypeLabel;
  String? _ageGroup;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final products = await ProductDataService().loadProducts();
    final answers = await QuestionnaireStorage.loadAnswers();
    final guest = await GuestProfileStorage.load();
    final scans = await ScanHistoryStorage().getScans();
    final latestScan = scans.isNotEmpty ? scans.first : null;
    final hasAnalysis = (answers != null || latestScan != null);

    var steps = await RoutineStorage.loadSteps();
    if (steps == null || steps.isEmpty) {
      if (hasAnalysis) {
        steps = RoutineScheduler.buildAutoRoutine(
          products: products,
          answers: answers,
          aiSkinType: latestScan?.skinType,
          aiConfidence: latestScan?.confidence,
          ageGroup: guest?.ageGroup,
        );
        await RoutineStorage.saveSteps(steps);
      } else {
        // Brand-new user: 0 active steps -> clean uncluttered checklist!
        steps = RoutineScheduler.emptyBasicBlueprint();
      }
    }
    final logs = await RoutineStorage.loadLogs();

    if (!mounted) return;
    setState(() {
      _catalog = products;
      _steps = steps!;
      _logs = logs;
      _hasSkinAnalysis = hasAnalysis;
      _ageGroup = guest?.ageGroup;
      _skinTypeLabel = hasAnalysis
          ? (answers?['skinType']?.toString() ?? latestScan?.skinType)
          : null;
      _loading = false;
    });
  }

  Future<void> _regenerateAutoRoutine() async {
    HapticFeedback.lightImpact();
    final answers = await QuestionnaireStorage.loadAnswers();
    final scans = await ScanHistoryStorage().getScans();
    final latestScan = scans.isNotEmpty ? scans.first : null;

    if (answers == null && latestScan == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Take the Skin Quiz or AI Face Scan first for automatic matches — or tap "+ Add Product" below!',
              'Jawab Kuiz Kulit atau Imbasan Muka AI dahulu untuk padanan automatik — atau tekan "+ Tambah Produk" di bawah!',
            ),
          ),
        ),
      );
      return;
    }

    final fresh = RoutineScheduler.buildAutoRoutine(
      products: _catalog,
      answers: answers,
      aiSkinType: latestScan?.skinType,
      aiConfidence: latestScan?.confidence,
      ageGroup: _ageGroup,
    );
    await RoutineStorage.saveSteps(fresh);
    final label =
        answers?['skinType']?.toString() ?? latestScan?.skinType ?? 'your';
    if (!mounted) return;
    setState(() {
      _steps = fresh;
      _hasSkinAnalysis = true;
      _skinTypeLabel = label;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr(
            'Auto-arranged AM & PM routine for $label skin!',
            'Rutin Pagi & Malam disusun semula untuk kulit $label!',
          ),
        ),
      ),
    );
  }

  Future<void> _toggleStep(String stepId) async {
    HapticFeedback.selectionClick();
    final updated = await RoutineStorage.toggleStepForDate(
      date: _selectedDate,
      stepId: stepId,
    );
    if (!mounted) return;
    setState(() => _logs = updated);
  }

  Future<void> _removeStep(RoutineStepItem step) async {
    HapticFeedback.lightImpact();
    final previous = step;
    final updated = _steps
        .map((s) => s.id == step.id ? s.removeFromRoutine() : s)
        .toList();
    await RoutineStorage.saveSteps(updated);
    if (!mounted) return;
    setState(() => _steps = updated);

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr(
            'Removed ${step.titleEn} from your routine.',
            '${step.titleMs} dibuang daripada rutin anda.',
          ),
        ),
        action: SnackBarAction(
          label: context.tr('Undo', 'Batal'),
          textColor: const Color(0xFFD8F3D0),
          onPressed: () async {
            final restored =
                _steps.map((s) => s.id == previous.id ? previous : s).toList();
            await RoutineStorage.saveSteps(restored);
            if (mounted) setState(() => _steps = restored);
          },
        ),
      ),
    );
  }

  /// Opens the uncluttered "+ Add Product" picker listing ONLY steps that are
  /// not yet active for the current AM/PM period (e.g. Toner, Serum, Sunscreen).
  Future<void> _openAddStepPicker(List<RoutineStepItem> unaddedSteps) async {
    if (unaddedSteps.isEmpty) return;
    HapticFeedback.selectionClick();

    final selectedSlot = await showModalBottomSheet<RoutineStepItem>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        decoration: const BoxDecoration(
          gradient: AppTheme.softGradient,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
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
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _activePeriod == 'am'
                  ? context.tr(
                      'Add to Morning (AM) Routine',
                      'Tambah ke Rutin Pagi (AM)',
                    )
                  : context.tr(
                      'Add to Night (PM) Routine',
                      'Tambah ke Rutin Malam (PM)',
                    ),
              style: AppTheme.display(18),
            ),
            const SizedBox(height: 4),
            Text(
              context.tr(
                'Choose a step to add — SkinAI automatically keeps your routine in the exact skincare order.',
                'Pilih langkah untuk ditambah — SkinAI susun automatik mengikut turutan skincare yang betul.',
              ),
              style: const TextStyle(fontSize: 12, color: AppTheme.muted),
            ),
            const SizedBox(height: 14),
            ...unaddedSteps.map(
              (slot) => SoftCard(
                margin: const EdgeInsets.only(bottom: 9),
                padding: const EdgeInsets.all(12),
                onTap: () => Navigator.pop(ctx, slot),
                child: Row(
                  children: [
                    ProductThumb(
                      category: slot.slotType,
                      size: 42,
                      radius: 12,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(slot.titleEn, slot.titleMs),
                            style: const TextStyle(
                              fontSize: 13.8,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.tr(slot.tipEn, slot.tipMs),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.add_circle_rounded,
                      color: AppTheme.plum,
                      size: 22,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (selectedSlot == null || !mounted) return;
    await _pickOrChangeProductForStep(selectedSlot, isAddingNew: true);
  }

  Future<void> _pickOrChangeProductForStep(
    RoutineStepItem step, {
    bool isAddingNew = false,
  }) async {
    final matchingPool = _catalog
        .where((p) => RoutineScheduler.inferSlotType(p) == step.slotType)
        .toList()
      ..sort((a, b) => a.brand.toLowerCase().compareTo(b.brand.toLowerCase()));
    final pool = matchingPool.isNotEmpty ? matchingPool : _catalog;

    String filter = '';
    final brandCtrl = TextEditingController(
      text: step.isCustomProduct && step.productBrand != 'My Product'
          ? (step.productBrand ?? '')
          : '',
    );
    final nameCtrl = TextEditingController(
      text: step.isCustomProduct ? (step.productName ?? '') : '',
    );

    final result = await showModalBottomSheet<RoutineStepItem?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DefaultTabController(
        length: 2,
        initialIndex: step.isCustomProduct ? 1 : 0,
        child: StatefulBuilder(
          builder: (ctx, setModalState) {
            final visible = filter.trim().isEmpty
                ? pool
                : pool.where((p) {
                    final q = filter.toLowerCase().trim();
                    return p.brand.toLowerCase().contains(q) ||
                        p.name.toLowerCase().contains(q);
                  }).toList();
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.80,
              padding: EdgeInsets.fromLTRB(18, 12, 18, 16 + bottomInset),
              decoration: const BoxDecoration(
                gradient: AppTheme.softGradient,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.line,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isAddingNew
                              ? context.tr(
                                  'Add · ${step.titleEn}',
                                  'Tambah · ${step.titleMs}',
                                )
                              : context.tr(
                                  'Change · ${step.titleEn}',
                                  'Tukar · ${step.titleMs}',
                                ),
                          style: AppTheme.display(17),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            Navigator.pop(ctx, step.asBasicActiveStep()),
                        child: Text(
                          context.tr('Basic Step Only', 'Langkah Asas'),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LiquidGlassBox(
                    radius: 14,
                    padding: const EdgeInsets.all(4),
                    child: TabBar(
                      indicator: BoxDecoration(
                        gradient: AppTheme.obsidianGradient,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      labelColor: Colors.white,
                      unselectedLabelColor: AppTheme.ink,
                      labelStyle: const TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w800,
                      ),
                      tabs: [
                        Tab(
                          text: context.tr(
                            'Watsons MY (356)',
                            'Katalog Watsons',
                          ),
                        ),
                        Tab(
                          text: context.tr(
                            'My Own Product',
                            'Produk Sendiri',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: TabBarView(
                      children: [
                        // TAB 1: WATSONS MY CATALOGUE
                        Column(
                          children: [
                            TextField(
                              onChanged: (v) =>
                                  setModalState(() => filter = v),
                              decoration: InputDecoration(
                                hintText: context.tr(
                                  'Search Watsons brand or product...',
                                  'Cari jenama atau produk Watsons...',
                                ),
                                prefixIcon:
                                    const Icon(Icons.search_rounded, size: 19),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Expanded(
                              child: ListView.separated(
                                itemCount: visible.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, idx) {
                                  final p = visible[idx];
                                  final isCurrent = p.id == step.productId;
                                  return SoftCard(
                                    padding: const EdgeInsets.all(11),
                                    onTap: () => Navigator.pop(
                                      ctx,
                                      step.withProduct(p),
                                    ),
                                    border: isCurrent
                                        ? Border.all(
                                            color: AppTheme.plum,
                                            width: 1.6,
                                          )
                                        : null,
                                    child: Row(
                                      children: [
                                        ProductThumb(
                                          category: p.category,
                                          imageUrl: p.imageUrl,
                                          size: 46,
                                          radius: 12,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                p.brand.toUpperCase(),
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppTheme.muted,
                                                ),
                                              ),
                                              Text(
                                                p.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              if (p.priceRM != null)
                                                Text(
                                                  'RM ${p.priceRM!.toStringAsFixed(2)}',
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    color: AppTheme.plum,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        if (isCurrent)
                                          const Icon(
                                            Icons.check_circle_rounded,
                                            color: AppTheme.success,
                                            size: 20,
                                          ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),

                        // TAB 2: USER'S OWN PRODUCT (CUSTOM)
                        SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SoftCard(
                                padding: const EdgeInsets.all(14),
                                child: Text(
                                  context.tr(
                                    'Already own a product not in our Watsons list? Type it below to track it in your ${step.titleEn} step!',
                                    'Ada produk sendiri di luar senarai Watsons? Taip di bawah untuk rekod dalam langkah ${step.titleMs} anda!',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12.2,
                                    color: AppTheme.muted,
                                    height: 1.42,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                context.tr(
                                  'Brand (optional)',
                                  'Jenama (pilihan)',
                                ),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: brandCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: InputDecoration(
                                  hintText: context.tr(
                                    'e.g. Aiken, Garnier, Safi...',
                                    'cth. Aiken, Garnier, Safi...',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                context.tr('Product Name', 'Nama Produk'),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: nameCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: InputDecoration(
                                  hintText: context.tr(
                                    'e.g. My Daily ${step.titleEn}',
                                    'cth. ${step.titleMs} Harian Saya',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              GradientButton(
                                height: 48,
                                label: context.tr(
                                  'Save My Product',
                                  'Simpan Produk Saya',
                                ),
                                onPressed: () {
                                  final name = nameCtrl.text.trim();
                                  if (name.isEmpty) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          context.tr(
                                            'Please enter your product name.',
                                            'Sila masukkan nama produk anda.',
                                          ),
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  Navigator.pop(
                                    ctx,
                                    step.withCustomProduct(
                                      brand: brandCtrl.text,
                                      name: name,
                                    ),
                                  );
                                },
                              ),
                              if (!isAddingNew) ...[
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () => Navigator.pop(
                                      ctx,
                                      step.removeFromRoutine(),
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                      color: AppTheme.danger,
                                    ),
                                    label: Text(
                                      context.tr(
                                        'Remove Step from Routine',
                                        'Buang Langkah daripada Rutin',
                                      ),
                                      style: const TextStyle(
                                        color: AppTheme.danger,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    brandCtrl.dispose();
    nameCtrl.dispose();

    if (result == null || !mounted) return;
    final updatedSteps =
        _steps.map((s) => s.id == step.id ? result : s).toList();
    await RoutineStorage.saveSteps(updatedSteps);
    if (!mounted) return;
    setState(() => _steps = updatedSteps);
  }

  String _monthTitle(DateTime m, bool isMalay) {
    const en = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    const ms = [
      'Januari', 'Februari', 'Mac', 'April', 'Mei', 'Jun',
      'Julai', 'Ogos', 'September', 'Oktober', 'November', 'Disember',
    ];
    return '${(isMalay ? ms : en)[m.month - 1]} ${m.year}';
  }

  @override
  Widget build(BuildContext context) {
    final allAm = _steps.where((s) => s.period == 'am').toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final allPm = _steps.where((s) => s.period == 'pm').toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    final activeAm = allAm.where((s) => s.isActive).toList();
    final activePm = allPm.where((s) => s.isActive).toList();
    final visibleActive = _activePeriod == 'am' ? activeAm : activePm;
    final unaddedForPeriod = (_activePeriod == 'am' ? allAm : allPm)
        .where((s) => !s.isActive)
        .toList();

    final selectedKey = RoutineScheduler.dateKey(_selectedDate);
    final tickedIds = _logs[selectedKey] ?? const <String>[];
    final amDone = activeAm.where((s) => tickedIds.contains(s.id)).length;
    final pmDone = activePm.where((s) => tickedIds.contains(s.id)).length;
    final totalActive = activeAm.length + activePm.length;
    final dayPercent = totalActive == 0
        ? 0.0
        : ((amDone + pmDone) / totalActive * 100).clamp(0.0, 100.0);
    final streak = RoutineScheduler.calculateGlowStreak(_logs);

    return Scaffold(
      backgroundColor: AppTheme.cream,
      appBar: AppBar(
        title: Text(
          context.tr('AM / PM Routine', 'Rutin AM / PM'),
          style: AppTheme.display(18),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: GlassCircleButton(
              icon: Icons.auto_awesome_rounded,
              iconColor: AppTheme.plum,
              size: 36,
              tooltip: context.tr('Auto-Match Routine', 'Susun Automatik'),
              onTap: _loading ? null : _regenerateAutoRoutine,
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: LanguageToggle(),
          ),
        ],
      ),
      body: VerdiktAuraBackdrop(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 44),
                children: [
                  // 1. GLOW STREAK & DAILY PROGRESS HERO CARD
                  FadeSlideIn(
                    index: 0,
                    child: SoftCard(
                      gradient: AppTheme.heroGradient,
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    context.tr(
                                      '🔥 $streak-Day Glow Streak',
                                      '🔥 Streak $streak Hari Konsisten',
                                    ),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _hasSkinAnalysis && _skinTypeLabel != null
                                      ? context.tr(
                                          '$_skinTypeLabel Skin Plan',
                                          'Pelan Kulit ${SkinTypeStyle.of(_skinTypeLabel!).ms}',
                                        )
                                      : context.tr(
                                          'My Daily Routine',
                                          'Rutin Harian Saya',
                                        ),
                                  style: AppTheme.display(20, color: Colors.white),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  totalActive == 0
                                      ? context.tr(
                                          'No products added yet · Tap + Add Product below',
                                          'Belum tambah produk · Tekan + Tambah Produk di bawah',
                                        )
                                      : context.tr(
                                          'AM $amDone/${activeAm.length} · PM $pmDone/${activePm.length} done ($selectedKey)',
                                          'Pagi $amDone/${activeAm.length} · Malam $pmDone/${activePm.length} selesai ($selectedKey)',
                                        ),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          ScoreRing(
                            percent: dayPercent,
                            size: 68,
                            stroke: 6.5,
                            color: const Color(0xFFD8F3D0),
                            trackColor: Colors.white.withValues(alpha: 0.22),
                            center: Text(
                              '${dayPercent.round()}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 2. INTERACTIVE MONTHLY CALENDAR
                  FadeSlideIn(
                    index: 1,
                    child: _buildCalendarCard(context, totalActive),
                  ),

                  const SizedBox(height: 16),

                  // 3. MORNING (AM) / NIGHT (PM) iOS 26 LIQUID GLASS SEGMENTED TOGGLE
                  FadeSlideIn(
                    index: 2,
                    child: LiquidGlassBox(
                      radius: 18,
                      padding: const EdgeInsets.all(5),
                      child: Row(
                        children: [
                          Expanded(
                            child: _periodTab(
                              active: _activePeriod == 'am',
                              icon: Icons.wb_sunny_rounded,
                              label: context.tr(
                                'Morning AM ($amDone/${activeAm.length})',
                                'Pagi AM ($amDone/${activeAm.length})',
                              ),
                              onTap: () => setState(() => _activePeriod = 'am'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _periodTab(
                              active: _activePeriod == 'pm',
                              icon: Icons.nightlight_round,
                              label: context.tr(
                                'Night PM ($pmDone/${activePm.length})',
                                'Malam PM ($pmDone/${activePm.length})',
                              ),
                              onTap: () => setState(() => _activePeriod = 'pm'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 4. ACTIVE-ONLY UNCLUTTERED CHECKLIST
                  if (visibleActive.isEmpty)
                    FadeSlideIn(
                      index: 3,
                      child: SoftCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: AppTheme.softGradient,
                              ),
                              child: Icon(
                                _activePeriod == 'am'
                                    ? Icons.wb_sunny_outlined
                                    : Icons.nightlight_outlined,
                                color: AppTheme.plum,
                                size: 26,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _activePeriod == 'am'
                                  ? context.tr(
                                      'Your Morning Routine is Clean',
                                      'Rutin Pagi Masih Kosong',
                                    )
                                  : context.tr(
                                      'Your Night Routine is Clean',
                                      'Rutin Malam Masih Kosong',
                                    ),
                              style: AppTheme.display(16.5),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              context.tr(
                                'Add only the products you actually use (e.g. Cleanser + Moisturiser) so your daily checklist stays neat and clutter-free!',
                                'Masukkan produk yang awak pakai sahaja (cth. Pencuci + Pelembap) supaya senarai semak harian kekal kemas dan tidak serabut!',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12.4,
                                color: AppTheme.muted,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 16),
                            GradientButton(
                              height: 46,
                              icon: Icons.add_rounded,
                              label: context.tr(
                                'Add Product to Routine',
                                'Tambah Produk ke Rutin',
                              ),
                              onPressed: () =>
                                  _openAddStepPicker(unaddedForPeriod),
                            ),
                          ],
                        ),
                      ),
                    )
                  else ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10, left: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.format_list_numbered_rounded,
                            size: 16,
                            color: AppTheme.plum,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _activePeriod == 'am'
                                  ? context.tr(
                                      'Morning order (${visibleActive.length} active step${visibleActive.length == 1 ? '' : 's'})',
                                      'Turutan Pagi (${visibleActive.length} langkah aktif)',
                                    )
                                  : context.tr(
                                      'Night order (${visibleActive.length} active step${visibleActive.length == 1 ? '' : 's'})',
                                      'Turutan Malam (${visibleActive.length} langkah aktif)',
                                    ),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.plum,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...visibleActive.asMap().entries.map((entry) {
                      final displayNum = entry.key + 1;
                      final step = entry.value;
                      final checked = tickedIds.contains(step.id);
                      return FadeSlideIn(
                        index: entry.key + 3,
                        child: _buildChecklistCard(
                          context,
                          step,
                          displayNum,
                          checked,
                        ),
                      );
                    }),

                    // 5. UNCLUTTERED "+ ADD PRODUCT" TRIGGER FOR REMAINING SLOTS
                    if (unaddedForPeriod.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      SoftCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        onTap: () => _openAddStepPicker(unaddedForPeriod),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: AppTheme.obsidianGradient,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.add_rounded,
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
                                      'Add Product',
                                      'Tambah Produk',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    unaddedForPeriod
                                        .map((s) =>
                                            context.tr(s.titleEn, s.titleMs))
                                        .join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.4,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppTheme.plum,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],

                  const SizedBox(height: 12),
                  if (_ageGroup == 'under_18')
                    SoftCard(
                      padding: const EdgeInsets.all(13),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.shield_outlined,
                            color: AppTheme.success,
                            size: 19,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              context.tr(
                                'Teen-Safe (<18) Active: Strong anti-aging Retinoids are automatically excluded from your routine.',
                                'Mod Selamat Remaja (<18): Bahan Retinoid kuat dikecualikan secara automatik daripada rutin anda.',
                              ),
                              style: const TextStyle(
                                fontSize: 11.8,
                                color: AppTheme.muted,
                                fontWeight: FontWeight.w600,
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
  }

  Widget _buildCalendarCard(BuildContext context, int totalDailySteps) {
    final firstDay = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leadingBlanks = (firstDay.weekday - 1) % 7;
    final today = DateTime.now();
    final dayNames = context.isMalay
        ? const ['Isn', 'Sel', 'Rab', 'Kha', 'Jum', 'Sab', 'Ahd']
        : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  setState(() {
                    _focusedMonth = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month - 1,
                    );
                  });
                },
                icon: const Icon(Icons.chevron_left_rounded, color: AppTheme.ink),
              ),
              Expanded(
                child: Text(
                  _monthTitle(_focusedMonth, context.isMalay),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  setState(() {
                    _focusedMonth = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month + 1,
                    );
                  });
                },
                icon:
                    const Icon(Icons.chevron_right_rounded, color: AppTheme.ink),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: dayNames
                .map(
                  (d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.muted,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leadingBlanks + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1.05,
            ),
            itemBuilder: (_, idx) {
              if (idx < leadingBlanks) return const SizedBox.shrink();
              final day = idx - leadingBlanks + 1;
              final date = DateTime(_focusedMonth.year, _focusedMonth.month, day);
              final key = RoutineScheduler.dateKey(date);
              final doneCount = (_logs[key] ?? const []).length;
              final isSelected = _selectedDate.year == date.year &&
                  _selectedDate.month == date.month &&
                  _selectedDate.day == date.day;
              final isToday = today.year == date.year &&
                  today.month == date.month &&
                  today.day == date.day;

              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedDate = date);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  decoration: BoxDecoration(
                    gradient: isSelected ? AppTheme.obsidianGradient : null,
                    color: isSelected
                        ? null
                        : (isToday
                            ? AppTheme.plum.withValues(alpha: 0.12)
                            : Colors.transparent),
                    borderRadius: BorderRadius.circular(11),
                    border: isToday && !isSelected
                        ? Border.all(color: AppTheme.plum, width: 1.2)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$day',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isSelected || isToday
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: isSelected ? Colors.white : AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (doneCount > 0)
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: totalDailySteps > 0 &&
                                    doneCount >= totalDailySteps
                                ? (isSelected
                                    ? const Color(0xFFD8F3D0)
                                    : AppTheme.success)
                                : (isSelected
                                    ? AppTheme.peach
                                    : AppTheme.warning),
                          ),
                        )
                      else
                        const SizedBox(height: 6),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _periodTab({
    required bool active,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
        decoration: BoxDecoration(
          gradient: active ? AppTheme.obsidianGradient : null,
          borderRadius: BorderRadius.circular(13),
          boxShadow: active ? AppTheme.softShadow : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? Colors.white : AppTheme.muted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : AppTheme.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChecklistCard(
    BuildContext context,
    RoutineStepItem step,
    int displayNum,
    bool checked,
  ) {
    return SoftCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      onTap: () => _toggleStep(step.id),
      border: checked
          ? Border.all(
              color: AppTheme.success.withValues(alpha: 0.7),
              width: 1.4,
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              gradient: checked ? AppTheme.obsidianGradient : null,
              color: checked ? null : Colors.white.withValues(alpha: 0.86),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: checked ? AppTheme.obsidian : AppTheme.line,
                width: 1.5,
              ),
            ),
            child: checked
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 17)
                : Center(
                    child: Text(
                      '$displayNum',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.plum,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 11),
          ProductThumb(
            category: step.productCategory ?? step.slotType,
            imageUrl: step.productImageUrl,
            size: 48,
            radius: 12,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr(
                          'STEP $displayNum · ${step.titleEn.toUpperCase()}',
                          'LANGKAH $displayNum · ${step.titleMs.toUpperCase()}',
                        ),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.plum,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    if (step.isCustomProduct)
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
                          context.tr('My Product', 'Produk Saya'),
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.plum,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  step.hasProduct
                      ? (step.productBrand == 'My Product'
                          ? step.productName!
                          : '${step.productBrand} ${step.productName}')
                      : context.tr(
                          'Basic ${step.titleEn}',
                          'Asas ${step.titleMs}',
                        ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w800,
                    color: checked ? AppTheme.muted : AppTheme.ink,
                    decoration: checked ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  context.tr(step.tipEn, step.tipMs),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.muted,
                    height: 1.32,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    GestureDetector(
                      onTap: () => _pickOrChangeProductForStep(step),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.plum.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.swap_horiz_rounded,
                              size: 14,
                              color: AppTheme.plum,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              context.tr('Change', 'Tukar'),
                              style: const TextStyle(
                                fontSize: 11.2,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.plum,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _removeStep(step),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.danger.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.delete_outline_rounded,
                              size: 14,
                              color: AppTheme.danger,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              context.tr('Remove', 'Buang'),
                              style: const TextStyle(
                                fontSize: 11.2,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.danger,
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
          ),
        ],
      ),
    );
  }
}
