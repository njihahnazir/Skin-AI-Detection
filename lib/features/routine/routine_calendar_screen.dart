import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/profile_unlock_gate.dart';
import '../../models/product.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/ingredient_analyzer.dart';
import '../../services/product_data_service.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/routine_storage.dart';
import '../../services/scan_history_storage.dart';

/// Interactive Daily AM / PM Skincare Routine Checklist & Monthly Calendar.
/// - Profile-First Unlock Gate: prompts new users to complete Skin Quiz first.
/// - Live Safety & Layering Conflict Checker: flags products that irritate the
///   user's skin/age/allergies + 1-tap Swap to safer match.
class RoutineCalendarScreen extends StatefulWidget {
  final VoidCallback? onStartQuiz;
  final VoidCallback? onStartScan;

  const RoutineCalendarScreen({
    super.key,
    this.onStartQuiz,
    this.onStartScan,
  });

  @override
  State<RoutineCalendarScreen> createState() => _RoutineCalendarScreenState();
}

class _RoutineCalendarScreenState extends State<RoutineCalendarScreen> {
  static const Color _ink = Color(0xFF142117);
  static const Color _muted = Color(0xFF4E6251);
  static const Color _pine = Color(0xFF1C3A23);
  static const Color _forest = Color(0xFF254D2E);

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
  bool _quizDone = false;
  bool _scanDone = false;
  String? _skinTypeLabel;
  String? _sensitivity;
  List<String> _avoidList = const [];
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
        // Brand-new user: 0 active steps for an uncluttered checklist.
        steps = RoutineScheduler.emptyBasicBlueprint();
      }
    }
    final logs = await RoutineStorage.loadLogs();

    final avoid = <String>[];
    final rawAvoid = answers?['avoidIngredients'];
    if (rawAvoid is List) {
      for (final e in rawAvoid) {
        final s = e.toString().trim();
        if (s.isNotEmpty && s.toLowerCase() != 'none') avoid.add(s);
      }
    }

    if (!mounted) return;
    setState(() {
      _catalog = products;
      _steps = steps!;
      _logs = logs;
      _hasSkinAnalysis = hasAnalysis;
      _quizDone = answers != null;
      _scanDone = scans.isNotEmpty;
      _ageGroup = guest?.ageGroup;
      _sensitivity = answers?['sensitivity']?.toString();
      _avoidList = avoid;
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
              'Take the Skin Quiz or Face Scan first for automatic matches, or tap "+ Add Product" below.',
              'Jawab Kuiz Kulit atau Imbasan Muka dahulu untuk padanan automatik, atau tekan "+ Tambah Produk" di bawah.',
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
            'Auto-arranged AM & PM routine for $label skin.',
            'Rutin Pagi & Malam disusun semula untuk kulit $label.',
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

  /// Opens the "+ Add Product" picker listing only steps not yet active for
  /// the current AM/PM period.
  Future<void> _openAddStepPicker(List<RoutineStepItem> unaddedSteps) async {
    if (unaddedSteps.isEmpty) return;
    HapticFeedback.selectionClick();

    final selectedSlot = await showModalBottomSheet<RoutineStepItem>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
        decoration: const BoxDecoration(
          gradient: AppTheme.softGradient,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SafeArea(
          top: false,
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
              const SizedBox(height: 16),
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
                style: AppTheme.editorial(22, color: _ink),
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(
                  'Choose a step to add. Skin Atelier keeps your routine in proper application order.',
                  'Pilih langkah untuk ditambah. Skin Atelier susun mengikut turutan sapuan yang betul.',
                ),
                style: const TextStyle(fontSize: 12.2, color: _muted),
              ),
              const SizedBox(height: 14),
              ...unaddedSteps.map(
                (slot) => SoftCard(
                  radius: 22,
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
                                fontWeight: FontWeight.w700,
                                color: _ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              context.tr(slot.tipEn, slot.tipMs),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: _muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.add_circle_outline_rounded,
                        color: _pine,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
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
                          style: AppTheme.editorial(20, color: _ink),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            Navigator.pop(ctx, step.asBasicActiveStep()),
                        child: Text(
                          context.tr('Basic Step Only', 'Langkah Asas'),
                          style: const TextStyle(
                            fontSize: 12,
                            color: _forest,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LiquidGlassBox(
                    radius: 999,
                    blurSigma: 22,
                    padding: const EdgeInsets.all(4),
                    child: TabBar(
                      indicator: BoxDecoration(
                        color: _pine,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      labelColor: Colors.white,
                      unselectedLabelColor: _ink,
                      labelStyle: const TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                      ),
                      tabs: [
                        Tab(
                          height: 36,
                          text: context.tr(
                            'Watsons MY (${_catalog.length})',
                            'Katalog Watsons (${_catalog.length})',
                          ),
                        ),
                        Tab(
                          height: 36,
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
                            LiquidGlassBox(
                              radius: 999,
                              blurSigma: 22,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 2,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.search_rounded,
                                    size: 19,
                                    color: _muted,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      onChanged: (v) =>
                                          setModalState(() => filter = v),
                                      style: const TextStyle(
                                        fontSize: 13.2,
                                        color: _ink,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: context.tr(
                                          'Search Watsons brand or product...',
                                          'Cari jenama atau produk Watsons...',
                                        ),
                                        hintStyle: const TextStyle(
                                          fontSize: 13,
                                          color: _muted,
                                        ),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        filled: false,
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Expanded(
                              child: ListView.separated(
                                itemCount: visible.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, idx) {
                                  final p = visible[idx];
                                  final isCurrent = p.id == step.productId;
                                  return SoftCard(
                                    radius: 20,
                                    padding: const EdgeInsets.all(11),
                                    onTap: () => Navigator.pop(
                                      ctx,
                                      step.withProduct(p),
                                    ),
                                    border: isCurrent
                                        ? Border.all(
                                            color: _pine,
                                            width: 1.5,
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
                                                  fontWeight: FontWeight.w700,
                                                  color: _muted,
                                                  letterSpacing: 0.6,
                                                ),
                                              ),
                                              Text(
                                                p.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: _ink,
                                                ),
                                              ),
                                              if (p.priceRM != null)
                                                Text(
                                                  'RM ${p.priceRM!.toStringAsFixed(2)}',
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    color: _forest,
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
                                radius: 22,
                                padding: const EdgeInsets.all(14),
                                child: Text(
                                  context.tr(
                                    'Already own a product outside our Watsons list? Enter it below to track it in your ${step.titleEn} step.',
                                    'Ada produk sendiri di luar senarai Watsons? Masukkan di bawah untuk rekod dalam langkah ${step.titleMs} anda.',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12.2,
                                    color: _muted,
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
                                  fontWeight: FontWeight.w700,
                                  color: _ink,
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
                                  fontWeight: FontWeight.w700,
                                  color: _ink,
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
                              Pressable(
                                onTap: () {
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
                                child: Container(
                                  height: 48,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: _pine,
                                    borderRadius: BorderRadius.circular(999),
                                    boxShadow: AppTheme.glowShadow,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    context.tr(
                                      'Save My Product',
                                      'Simpan Produk Saya',
                                    ),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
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
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              // TRANSPARENT LIQUID GLASS HEADER (Guaranteed non-truncating on 390px)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                child: Row(
                  children: [
                    GlassCircleButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      size: 38,
                      onTap: () => Navigator.maybePop(context),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          context.tr('Daily Routine', 'Rutin Harian'),
                          maxLines: 1,
                          style: AppTheme.editorial(24, color: _ink),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GlassCircleButton(
                      icon: Icons.playlist_add_check_rounded,
                      iconColor: _pine,
                      size: 36,
                      tooltip: context.tr('Auto-Match Routine', 'Susun Automatik'),
                      onTap: _loading ? null : _regenerateAutoRoutine,
                    ),
                    const SizedBox(width: 6),
                    const LanguageToggle(),
                  ],
                ),
              ),

              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : !_quizDone
                        ? ProfileUnlockGate(
                            icon: Icons.calendar_month_rounded,
                            titleEn: 'Daily AM / PM Routine',
                            titleMs: 'Rutin Harian AM / PM',
                            previewEn:
                                'Arrange your morning and night steps in the right order, log daily consistency, and get automatic ingredient conflict alerts before applying.',
                            previewMs:
                                'Susun langkah pagi dan malam ikut turutan tepat, rekod konsistensi harian, dan terima amaran konflik bahan automatik sebelum memakainya.',
                            highlights: const [
                              (
                                en: 'Warns if a chosen product contains triggers for your skin or age (<18)',
                                ms: 'Beri amaran jika produk pilihan mengandungi pencetus kulit atau umur (<18)',
                              ),
                              (
                                en: 'Detects risky active layering such as Retinol + AHA/BHA in the same session',
                                ms: 'Mengesan konflik gabungan bahan aktif seperti Retinol + AHA/BHA dalam sesi sama',
                              ),
                              (
                                en: 'Tracks AM & PM completion streaks on an interactive monthly calendar',
                                ms: 'Menjejak rekod rutin Pagi & Malam pada kalendar bulanan interaktif',
                              ),
                            ],
                            quizDone: _quizDone,
                            scanDone: _scanDone,
                            requireFaceScan: false,
                            onStartQuiz: widget.onStartQuiz,
                            onStartScan: widget.onStartScan,
                          )
                        : ListView(
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 44),
                        children: [
                          // 1. SMOKED-EMERALD CRYSTAL STREAK HERO
                          FadeSlideIn(
                            index: 0,
                            child: LiquidGlassBox(
                              radius: 28,
                              blurSigma: 30,
                              gradient: AppTheme.emeraldGlassGradient,
                              darkSurface: true,
                              shadows: AppTheme.glowShadow,
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.local_fire_department_rounded,
                                              size: 14,
                                              color: Color(0xFFE5DAC0),
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              context.tr(
                                                '$streak-day consistency streak',
                                                'Streak konsisten $streak hari',
                                              ),
                                              style: const TextStyle(
                                                color: Color(0xFFE5DAC0),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          _hasSkinAnalysis &&
                                                  _skinTypeLabel != null
                                              ? context.tr(
                                                  '$_skinTypeLabel Skin Plan',
                                                  'Pelan Kulit ${SkinTypeStyle.of(_skinTypeLabel!).ms}',
                                                )
                                              : context.tr(
                                                  'AM & PM Routine',
                                                  'Rutin Pagi & Malam',
                                                ),
                                          style: AppTheme.editorial(
                                            23,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          totalActive == 0
                                              ? context.tr(
                                                  'No products added yet. Tap Add Product below.',
                                                  'Belum ada produk. Tekan Tambah Produk di bawah.',
                                                )
                                              : context.tr(
                                                  'AM $amDone/${activeAm.length} · PM $pmDone/${activePm.length} · $selectedKey',
                                                  'Pagi $amDone/${activeAm.length} · Malam $pmDone/${activePm.length} · $selectedKey',
                                                ),
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.78),
                                            fontSize: 12.2,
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
                                    trackColor:
                                        Colors.white.withValues(alpha: 0.20),
                                    center: Text(
                                      '${dayPercent.round()}%',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // 2. INTERACTIVE MONTHLY CALENDAR (LIQUID GLASS)
                          FadeSlideIn(
                            index: 1,
                            child: _buildCalendarCard(context, totalActive),
                          ),

                          const SizedBox(height: 16),

                          // 3. FULL-PILL FROSTED MORNING / NIGHT SEGMENTED TOGGLE
                          FadeSlideIn(
                            index: 2,
                            child: LiquidGlassBox(
                              radius: 999,
                              blurSigma: 26,
                              padding: const EdgeInsets.all(5),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _periodTab(
                                      active: _activePeriod == 'am',
                                      icon: Icons.wb_sunny_outlined,
                                      label: context.tr(
                                        'Morning ($amDone/${activeAm.length})',
                                        'Pagi ($amDone/${activeAm.length})',
                                      ),
                                      onTap: () =>
                                          setState(() => _activePeriod = 'am'),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: _periodTab(
                                      active: _activePeriod == 'pm',
                                      icon: Icons.nightlight_outlined,
                                      label: context.tr(
                                        'Night ($pmDone/${activePm.length})',
                                        'Malam ($pmDone/${activePm.length})',
                                      ),
                                      onTap: () =>
                                          setState(() => _activePeriod = 'pm'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // 4. ACTIVE-ONLY UNCLUTTERED CHECKLIST
                          if (visibleActive.isEmpty)
                            FadeSlideIn(
                              index: 3,
                              child: LiquidGlassBox(
                                radius: 26,
                                blurSigma: 26,
                                padding: const EdgeInsets.all(22),
                                child: Column(
                                  children: [
                                    Container(
                                      width: 54,
                                      height: 54,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.white
                                            .withValues(alpha: 0.72),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.92),
                                        ),
                                      ),
                                      child: Icon(
                                        _activePeriod == 'am'
                                            ? Icons.wb_sunny_outlined
                                            : Icons.nightlight_outlined,
                                        color: _pine,
                                        size: 25,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      _activePeriod == 'am'
                                          ? context.tr(
                                              'Morning routine is empty',
                                              'Rutin pagi masih kosong',
                                            )
                                          : context.tr(
                                              'Night routine is empty',
                                              'Rutin malam masih kosong',
                                            ),
                                      style: AppTheme.editorial(19, color: _ink),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      context.tr(
                                        'Add only the products you actually use so your daily checklist stays clear.',
                                        'Masukkan produk yang anda pakai sahaja supaya senarai semak harian kekal kemas.',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 12.6,
                                        color: _muted,
                                        height: 1.45,
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    Pressable(
                                      onTap: () =>
                                          _openAddStepPicker(unaddedForPeriod),
                                      child: Container(
                                        height: 46,
                                        width: double.infinity,
                                        decoration: BoxDecoration(
                                          color: _pine,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          boxShadow: AppTheme.glowShadow,
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.add_rounded,
                                              color: Colors.white,
                                              size: 19,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              context.tr(
                                                'Add Product to Routine',
                                                'Tambah Produk ke Rutin',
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
                                  ],
                                ),
                              ),
                            )
                          else ...[
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: 10,
                                left: 4,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.format_list_numbered_rounded,
                                    size: 16,
                                    color: _forest,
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
                                        fontSize: 12.2,
                                        fontWeight: FontWeight.w700,
                                        color: _forest,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ..._buildPeriodConflictBanner(context, visibleActive),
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
                              Pressable(
                                onTap: () =>
                                    _openAddStepPicker(unaddedForPeriod),
                                child: LiquidGlassBox(
                                  radius: 24,
                                  blurSigma: 26,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 13,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: const BoxDecoration(
                                          color: _pine,
                                          shape: BoxShape.circle,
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
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              context.tr(
                                                'Add Product',
                                                'Tambah Produk',
                                              ),
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: _ink,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              unaddedForPeriod
                                                  .map(
                                                    (s) => context.tr(
                                                      s.titleEn,
                                                      s.titleMs,
                                                    ),
                                                  )
                                                  .join(' · '),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11.6,
                                                color: _muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: _forest,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],

                          const SizedBox(height: 12),
                          if (_ageGroup == 'under_18')
                            LiquidGlassBox(
                              radius: 22,
                              blurSigma: 24,
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.shield_outlined,
                                    color: AppTheme.success,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      context.tr(
                                        'Teen-Safe (<18) Active: Strong anti-aging retinoids are excluded from your routine.',
                                        'Mod Selamat Remaja (<18): Bahan retinoid kuat dikecualikan daripada rutin anda.',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: _muted,
                                        fontWeight: FontWeight.w600,
                                        height: 1.4,
                                      ),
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

    return LiquidGlassBox(
      radius: 26,
      blurSigma: 26,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        children: [
          Row(
            children: [
              GlassCircleButton(
                size: 32,
                icon: Icons.chevron_left_rounded,
                iconColor: _ink,
                onTap: () {
                  setState(() {
                    _focusedMonth = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month - 1,
                    );
                  });
                },
              ),
              Expanded(
                child: Text(
                  _monthTitle(_focusedMonth, context.isMalay),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ),
              GlassCircleButton(
                size: 32,
                icon: Icons.chevron_right_rounded,
                iconColor: _ink,
                onTap: () {
                  setState(() {
                    _focusedMonth = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month + 1,
                    );
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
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
                          color: _muted,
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
              final date =
                  DateTime(_focusedMonth.year, _focusedMonth.month, day);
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
                    color: isSelected
                        ? _pine
                        : (isToday
                            ? _pine.withValues(alpha: 0.11)
                            : Colors.transparent),
                    borderRadius: BorderRadius.circular(12),
                    border: isToday && !isSelected
                        ? Border.all(
                            color: _pine.withValues(alpha: 0.55),
                            width: 1.2,
                          )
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
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSelected ? Colors.white : _ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (doneCount > 0)
                        Container(
                          width: 5.5,
                          height: 5.5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: totalDailySteps > 0 &&
                                    doneCount >= totalDailySteps
                                ? (isSelected
                                    ? const Color(0xFFD8F3D0)
                                    : AppTheme.success)
                                : (isSelected
                                    ? const Color(0xFFE5DAC0)
                                    : AppTheme.warning),
                          ),
                        )
                      else
                        const SizedBox(height: 5.5),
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
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
        decoration: BoxDecoration(
          color: active ? _pine : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          boxShadow: active ? AppTheme.softShadow : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? Colors.white : _muted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.4,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : _ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Product? _findCatalogueProduct(RoutineStepItem step) {
    if (step.productId == null || step.isCustomProduct) return null;
    for (final p in _catalog) {
      if (p.id == step.productId) return p;
    }
    return null;
  }

  List<Widget> _buildPeriodConflictBanner(
    BuildContext context,
    List<RoutineStepItem> visibleActive,
  ) {
    final periodProducts = <Product>[];
    for (final s in visibleActive) {
      final p = _findCatalogueProduct(s);
      if (p != null) periodProducts.add(p);
    }
    final conflicts = IngredientAnalyzer.detectConflicts(periodProducts);
    if (conflicts.isEmpty) return const [];

    return [
      LiquidGlassBox(
        radius: 22,
        blurSigma: 24,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        border: Border.all(color: AppTheme.danger.withValues(alpha: 0.48)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AppTheme.danger,
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr(
                      'Active layering conflict in this routine',
                      'Konflik gabungan bahan aktif dalam rutin ini',
                    ),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.danger,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...conflicts.map(
              (c) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '• ${context.tr(c.titleEn, c.titleMs)}: ${context.tr(c.detailEn, c.detailMs)}',
                  style: const TextStyle(
                    fontSize: 11.8,
                    color: _ink,
                    height: 1.38,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _buildChecklistCard(
    BuildContext context,
    RoutineStepItem step,
    int displayNum,
    bool checked,
  ) {
    final matchedProd = _findCatalogueProduct(step);
    WatchOutHit? primaryWarning;
    String? amSunWarning;
    if (matchedProd != null && matchedProd.ingredients.isNotEmpty) {
      final rep = IngredientAnalyzer.analyze(
        matchedProd,
        skinType: _skinTypeLabel,
        sensitivity: _sensitivity,
        avoidList: _avoidList,
        ageGroup: _ageGroup,
      );
      final highs =
          rep.watchOuts.where((w) => w.severity == WatchOutSeverity.high);
      primaryWarning = highs.isNotEmpty
          ? highs.first
          : (rep.watchOuts.isNotEmpty && _sensitivity == 'Often'
              ? rep.watchOuts.first
              : null);
      if (step.period == 'am' &&
          rep.keyActives.any((a) => a.id == 'retinoid')) {
        amSunWarning = context.tr(
          'Contains Retinoid — best moved to Night (PM) routine; always apply SPF 50+ in the morning.',
          'Mengandungi Retinoid — lebih sesuai untuk rutin Malam (PM); wajib pakai SPF 50+ pada waktu pagi.',
        );
      }
    }

    return Pressable(
      onTap: () => _toggleStep(step.id),
      child: LiquidGlassBox(
        radius: 24,
        blurSigma: 26,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        border: checked
            ? Border.all(
                color: AppTheme.success.withValues(alpha: 0.65),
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
                color: checked
                    ? _pine
                    : Colors.white.withValues(alpha: 0.72),
                shape: BoxShape.circle,
                border: Border.all(
                  color: checked ? _pine : _muted.withValues(alpha: 0.35),
                  width: 1.4,
                ),
              ),
              child: checked
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 16,
                    )
                  : Center(
                      child: Text(
                        '$displayNum',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _forest,
                        ),
                      ),
                    ),
            ),
            const SizedBox(width: 11),
            ProductThumb(
              category: step.productCategory ?? step.slotType,
              imageUrl: step.productImageUrl,
              size: 48,
              radius: 14,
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
                            fontWeight: FontWeight.w700,
                            color: _forest,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      if (step.isCustomProduct)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _pine.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            context.tr('My Product', 'Produk Saya'),
                            style: const TextStyle(
                              fontSize: 9.8,
                              fontWeight: FontWeight.w700,
                              color: _forest,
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
                      fontSize: 13.4,
                      fontWeight: FontWeight.w700,
                      color: checked ? _muted : _ink,
                      decoration: checked ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    context.tr(step.tipEn, step.tipMs),
                    style: const TextStyle(
                      fontSize: 11.6,
                      color: _muted,
                      height: 1.35,
                    ),
                  ),
                  if (primaryWarning != null || amSunWarning != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: (primaryWarning?.severity == WatchOutSeverity.high
                                ? AppTheme.danger
                                : AppTheme.warning)
                            .withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: (primaryWarning?.severity ==
                                      WatchOutSeverity.high
                                  ? AppTheme.danger
                                  : AppTheme.warning)
                              .withValues(alpha: 0.30),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            primaryWarning != null
                                ? context.tr(
                                    'Not ideal for your skin: ${primaryWarning.ingredientName} (${primaryWarning.categoryEn})',
                                    'Kurang sesuai untuk kulit anda: ${primaryWarning.ingredientName} (${primaryWarning.categoryMs})',
                                  )
                                : context.tr(
                                    'Timing advisory',
                                    'Nasihat waktu penggunaan',
                                  ),
                            style: TextStyle(
                              fontSize: 11.4,
                              fontWeight: FontWeight.w800,
                              color: primaryWarning?.severity ==
                                      WatchOutSeverity.high
                                  ? AppTheme.danger
                                  : AppTheme.warning,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            primaryWarning != null
                                ? context.tr(
                                    primaryWarning.reasonEn,
                                    primaryWarning.reasonMs,
                                  )
                                : amSunWarning!,
                            style: const TextStyle(
                              fontSize: 11.2,
                              color: _ink,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      GestureDetector(
                        onTap: () => _pickOrChangeProductForStep(step),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: primaryWarning != null
                                ? _pine
                                : _pine.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.swap_horiz_rounded,
                                size: 14,
                                color: primaryWarning != null
                                    ? Colors.white
                                    : _pine,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                primaryWarning != null
                                    ? context.tr(
                                        'Swap to safer match',
                                        'Tukar ke pilihan selamat',
                                      )
                                    : context.tr('Change', 'Tukar'),
                                style: TextStyle(
                                  fontSize: 11.4,
                                  fontWeight: FontWeight.w700,
                                  color: primaryWarning != null
                                      ? Colors.white
                                      : _pine,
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
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.danger.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(999),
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
                                  fontSize: 11.4,
                                  fontWeight: FontWeight.w700,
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
      ),
    );
  }
}
