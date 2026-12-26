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

/// Interactive Daily AM / PM Skincare Routine Checklist & Monthly Calendar Tracker.
/// Auto-sequences matched or user-bought Watsons MY products into exact AM/PM
/// application order and tracks daily completion & Glow Streak on-device.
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
  String _skinTypeLabel = 'Combination';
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

    var steps = await RoutineStorage.loadSteps();
    if (steps == null || steps.isEmpty) {
      steps = RoutineScheduler.buildAutoRoutine(
        products: products,
        answers: answers,
        aiSkinType: latestScan?.skinType,
        aiConfidence: latestScan?.confidence,
        ageGroup: guest?.ageGroup,
      );
      await RoutineStorage.saveSteps(steps);
    }
    final logs = await RoutineStorage.loadLogs();

    if (!mounted) return;
    setState(() {
      _catalog = products;
      _steps = steps!;
      _logs = logs;
      _ageGroup = guest?.ageGroup;
      _skinTypeLabel =
          answers?['skinType']?.toString() ?? latestScan?.skinType ?? 'Combination';
      _loading = false;
    });
  }

  Future<void> _regenerateAutoRoutine() async {
    HapticFeedback.lightImpact();
    final answers = await QuestionnaireStorage.loadAnswers();
    final scans = await ScanHistoryStorage().getScans();
    final latestScan = scans.isNotEmpty ? scans.first : null;
    final fresh = RoutineScheduler.buildAutoRoutine(
      products: _catalog,
      answers: answers,
      aiSkinType: latestScan?.skinType,
      aiConfidence: latestScan?.confidence,
      ageGroup: _ageGroup,
    );
    await RoutineStorage.saveSteps(fresh);
    if (!mounted) return;
    setState(() => _steps = fresh);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr(
            'Auto-arranged AM & PM routine for $_skinTypeLabel skin!',
            'Rutin Pagi & Malam disusun semula untuk kulit $_skinTypeLabel!',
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

  Future<void> _swapProductForStep(RoutineStepItem step) async {
    final matchingPool = _catalog
        .where((p) => RoutineScheduler.inferSlotType(p) == step.slotType)
        .toList()
      ..sort((a, b) => a.brand.toLowerCase().compareTo(b.brand.toLowerCase()));
    final pool = matchingPool.isNotEmpty ? matchingPool : _catalog;

    String filter = '';
    final chosen = await showModalBottomSheet<Product?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final visible = filter.trim().isEmpty
              ? pool
              : pool.where((p) {
                  final q = filter.toLowerCase().trim();
                  return p.brand.toLowerCase().contains(q) ||
                      p.name.toLowerCase().contains(q);
                }).toList();
          return Container(
            height: MediaQuery.of(ctx).size.height * 0.72,
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            decoration: const BoxDecoration(
              color: AppTheme.cream,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                Text(
                  context.tr(
                    'Pick Product · ${step.titleEn}',
                    'Pilih Produk · ${step.titleMs}',
                  ),
                  style: AppTheme.display(17),
                ),
                const SizedBox(height: 10),
                TextField(
                  onChanged: (v) => setModalState(() => filter = v),
                  decoration: InputDecoration(
                    hintText: context.tr(
                      'Filter brand or product...',
                      'Tapis jenama atau produk...',
                    ),
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.separated(
                    itemCount: visible.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final p = visible[idx];
                      final isCurrent = p.id == step.productId;
                      return SoftCard(
                        padding: const EdgeInsets.all(11),
                        onTap: () => Navigator.pop(ctx, p),
                        border: isCurrent
                            ? Border.all(color: AppTheme.plum, width: 1.6)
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
                                crossAxisAlignment: CrossAxisAlignment.start,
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
          );
        },
      ),
    );

    if (chosen == null || !mounted) return;
    final updatedSteps = _steps
        .map((s) => s.id == step.id ? s.withProduct(chosen) : s)
        .toList();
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
    final amSteps = _steps.where((s) => s.period == 'am').toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final pmSteps = _steps.where((s) => s.period == 'pm').toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final visibleSteps = _activePeriod == 'am' ? amSteps : pmSteps;

    final selectedKey = RoutineScheduler.dateKey(_selectedDate);
    final tickedIds = _logs[selectedKey] ?? const <String>[];
    final amDone = amSteps.where((s) => tickedIds.contains(s.id)).length;
    final pmDone = pmSteps.where((s) => tickedIds.contains(s.id)).length;
    final totalSteps = _steps.isEmpty ? 10 : _steps.length;
    final dayPercent = ((amDone + pmDone) / totalSteps * 100).clamp(0.0, 100.0);
    final streak = RoutineScheduler.calculateGlowStreak(_logs);

    return Scaffold(
      backgroundColor: AppTheme.cream,
      appBar: AppBar(
        title: Text(
          context.tr('AM / PM Routine Calendar', 'Kalendar Rutin Pagi & Malam'),
          style: AppTheme.display(18),
        ),
        actions: [
          IconButton(
            tooltip: context.tr('Auto-Match Routine', 'Susun Automatik'),
            onPressed: _loading ? null : _regenerateAutoRoutine,
            icon: const Icon(Icons.auto_awesome_rounded, color: AppTheme.plum),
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
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 40),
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
                                  context.tr(
                                    '$_skinTypeLabel Skin Plan',
                                    'Pelan Kulit ${SkinTypeStyle.of(_skinTypeLabel).ms}',
                                  ),
                                  style: AppTheme.display(20, color: Colors.white),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  context.tr(
                                    'AM $amDone/${amSteps.length} · PM $pmDone/${pmSteps.length} completed on $selectedKey',
                                    'Pagi $amDone/${amSteps.length} · Malam $pmDone/${pmSteps.length} selesai ($selectedKey)',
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

                  // 2. INTERACTIVE MONTHLY CALENDAR (LIQUID GLASS)
                  FadeSlideIn(
                    index: 1,
                    child: _buildCalendarCard(context, totalSteps),
                  ),

                  const SizedBox(height: 16),

                  // 3. MORNING (AM) / NIGHT (PM) LIQUID GLASS SEGMENTED TOGGLE
                  FadeSlideIn(
                    index: 2,
                    child: LiquidGlassBox(
                      radius: 16,
                      padding: const EdgeInsets.all(5),
                      child: Row(
                        children: [
                          Expanded(
                            child: _periodTab(
                              active: _activePeriod == 'am',
                              icon: Icons.wb_sunny_rounded,
                              label: context.tr(
                                'Morning AM ($amDone/${amSteps.length})',
                                'Pagi AM ($amDone/${amSteps.length})',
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
                                'Night PM ($pmDone/${pmSteps.length})',
                                'Malam PM ($pmDone/${pmSteps.length})',
                              ),
                              onTap: () => setState(() => _activePeriod = 'pm'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ORDER GUIDANCE CAPTION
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
                                    'Follow exact Morning order (Step 1 → Step 5, finish with SPF 50+)',
                                    'Ikut turutan Pagi yang tepat (Langkah 1 → 5, akhiri dengan SPF 50+)',
                                  )
                                : context.tr(
                                    'Follow exact Night order (Step 1 → Step 5, cleanse & repair barrier)',
                                    'Ikut turutan Malam yang tepat (Langkah 1 → 5, bersih & pulih barrier)',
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

                  // 4. ORDERED CHECKLIST CARDS (WITH SWAP PRODUCT BUTTON)
                  ...visibleSteps.asMap().entries.map((entry) {
                    final step = entry.value;
                    final checked = tickedIds.contains(step.id);
                    return FadeSlideIn(
                      index: entry.key + 3,
                      child: _buildChecklistCard(context, step, checked),
                    );
                  }),

                  const SizedBox(height: 8),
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
    final leadingBlanks = (firstDay.weekday - 1) % 7; // Mon = 0 .. Sun = 6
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
                icon: const Icon(Icons.chevron_right_rounded, color: AppTheme.ink),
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
                            color: doneCount >= totalDailySteps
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
          borderRadius: BorderRadius.circular(12),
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
    bool checked,
  ) {
    return SoftCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      onTap: () => _toggleStep(step.id),
      border: checked
          ? Border.all(color: AppTheme.success.withValues(alpha: 0.7), width: 1.4)
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Animated 3D Checkbox
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              gradient: checked ? AppTheme.obsidianGradient : null,
              color: checked ? null : Colors.white.withValues(alpha: 0.9),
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
                      '${step.orderIndex}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.plum,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 11),
          // Product Photo or Category Icon
          ProductThumb(
            category: step.productCategory ?? step.slotType,
            imageUrl: step.productImageUrl,
            size: 48,
            radius: 12,
          ),
          const SizedBox(width: 11),
          // Step details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      context.tr(
                        'STEP ${step.orderIndex} · ${step.titleEn.toUpperCase()}',
                        'LANGKAH ${step.orderIndex} · ${step.titleMs.toUpperCase()}',
                      ),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.plum,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  step.hasProduct
                      ? '${step.productBrand} ${step.productName}'
                      : context.tr(
                          'Tap Swap to pick a Watsons product',
                          'Tekan Tukar untuk pilih produk Watsons',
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
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => _swapProductForStep(step),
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
                        context.tr('Swap product', 'Tukar produk'),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.plum,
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
    );
  }
}
