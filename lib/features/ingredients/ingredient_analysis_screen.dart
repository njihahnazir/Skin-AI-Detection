import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/product.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/ingredient_analyzer.dart';
import '../../services/questionnaire_storage.dart';

class IngredientAnalysisScreen extends StatefulWidget {
  final Product product;
  final String? skinType;
  final String? sensitivity;

  const IngredientAnalysisScreen({
    super.key,
    required this.product,
    this.skinType,
    this.sensitivity,
  });

  @override
  State<IngredientAnalysisScreen> createState() =>
      _IngredientAnalysisScreenState();
}

class _IngredientAnalysisScreenState extends State<IngredientAnalysisScreen> {
  static const Color _ink = Color(0xFF142117);
  static const Color _muted = Color(0xFF4E6251);
  static const Color _pine = Color(0xFF1C3A23);
  static const Color _forest = Color(0xFF254D2E);

  String _filter = 'all'; // all | actives | watchouts | verified
  String _search = '';
  List<String> _avoidList = const [];
  String? _ageGroup;

  @override
  void initState() {
    super.initState();
    _loadSafetyContext();
  }

  Future<void> _loadSafetyContext() async {
    final answers = await QuestionnaireStorage.loadAnswers();
    final guest = await GuestProfileStorage.load();
    if (!mounted) return;
    final avoid = <String>[];
    final raw = answers?['avoidIngredients'];
    if (raw is List) {
      for (final e in raw) {
        final s = e.toString().trim();
        if (s.isNotEmpty && s.toLowerCase() != 'none') avoid.add(s);
      }
    }
    setState(() {
      _avoidList = avoid;
      _ageGroup = guest?.ageGroup;
    });
  }

  static const List<Color> _chartPalette = [
    Color(0xFF2D5134), // Deep botanical pine
    Color(0xFF568358), // Fresh botanical leaf
    Color(0xFF88B482), // Soft sage mint
    Color(0xFF2B7F55), // Emerald
    Color(0xFFC29B53), // Warm olive gold
    Color(0xFF5D8A78), // Eucalyptus teal
    Color(0xFFB5A984), // Warm khaki sand
    Color(0xFF6B8E66), // Moss green
    Color(0xFFA7BFA3), // Pale celadon
  ];

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Color _severityColor(WatchOutSeverity severity) {
    switch (severity) {
      case WatchOutSeverity.high:
        return AppTheme.danger;
      case WatchOutSeverity.medium:
        return AppTheme.warning;
      case WatchOutSeverity.info:
        return AppTheme.plumLight;
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = IngredientAnalyzer.analyze(
      widget.product,
      skinType: widget.skinType,
      sensitivity: widget.sensitivity,
      avoidList: _avoidList,
      ageGroup: _ageGroup,
    );

    final skinStyle = SkinTypeStyle.of(widget.skinType);
    final hasKnownSkin = widget.skinType != null &&
        widget.skinType!.trim().isNotEmpty &&
        widget.skinType!.toLowerCase() != 'not sure';

    final filteredIngredients = report.classifiedIngredients.where((item) {
      if (_filter == 'actives' && item.keyActive == null) return false;
      if (_filter == 'watchouts' && item.watchOut == null) return false;
      if (_filter == 'verified' && !item.isVerified) return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.toLowerCase().trim();
        final hay =
            '${item.ingredient.name} ${item.groupEn} ${item.groupMs} ${item.ingredient.functions}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.cream,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              // TRANSPARENT LIQUID GLASS HEADER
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
                          context.tr('Ingredients', 'Analisis Ramuan'),
                          maxLines: 1,
                          style: AppTheme.editorial(24, color: _ink),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const LanguageToggle(),
                  ],
                ),
              ),

              Expanded(
                child: report.totalCount == 0
                    ? EmptyState(
                        icon: Icons.science_outlined,
                        title: context.tr(
                          'No Ingredient List Available',
                          'Tiada Senarai Ramuan',
                        ),
                        message: context.tr(
                          'This catalogue item does not include captured INCI ingredients yet.',
                          'Produk ini belum mempunyai senarai ramuan INCI dalam katalog.',
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
                        children: [
                          // 1. SMOKED-EMERALD CRYSTAL SUITABILITY HERO
                          FadeSlideIn(
                            index: 0,
                            child: LiquidGlassBox(
                              radius: 28,
                              blurSigma: 30,
                              gradient: AppTheme.emeraldGlassGradient,
                              darkSurface: true,
                              shadows: AppTheme.glowShadow,
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      ProductThumb(
                                        category: widget.product.category,
                                        imageUrl: widget.product.imageUrl,
                                        size: 52,
                                        radius: 14,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              widget.product.brand
                                                  .toUpperCase(),
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.9,
                                                color: Color(0xFFE5DAC0),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              widget.product.name,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                                height: 1.25,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.20),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        ScoreRing(
                                          percent: report.suitabilityScore
                                              .toDouble(),
                                          size: 74,
                                          stroke: 7,
                                          color: report.suitabilityScore >= 80
                                              ? const Color(0xFFD8F3D0)
                                              : (report.suitabilityScore >= 65
                                                  ? const Color(0xFFE5DAC0)
                                                  : const Color(0xFFF6C28B)),
                                          trackColor: Colors.white
                                              .withValues(alpha: 0.18),
                                          center: Text(
                                            '${report.suitabilityScore}%',
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                context.tr(
                                                  'Formula Suitability',
                                                  'Kesesuaian Formula',
                                                ),
                                                style: AppTheme.editorial(
                                                  19,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                hasKnownSkin
                                                    ? context.tr(
                                                        'Evaluated for ${skinStyle.en} skin${widget.sensitivity != null ? ' (${widget.sensitivity!.toLowerCase()} sensitivity)' : ''}.',
                                                        'Dinilai untuk kulit ${skinStyle.ms}${widget.sensitivity != null ? ' (sensitiviti: ${widget.sensitivity})' : ''}.',
                                                      )
                                                    : context.tr(
                                                        'General formulation safety and active balance score.',
                                                        'Skor keseimbangan bahan aktif dan keselamatan umum.',
                                                      ),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.white
                                                      .withValues(alpha: 0.80),
                                                  height: 1.38,
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                context.tr(
                                                  '${report.totalCount} INCI items · ${report.verifiedCount} COSMILE verified',
                                                  '${report.totalCount} ramuan INCI · ${report.verifiedCount} disahkan COSMILE',
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 11.4,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFFE5DAC0),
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

                          const SizedBox(height: 18),

                          // 2. FUNCTION COMPOSITION DONUT CHART
                          FadeSlideIn(
                            index: 1,
                            child: LiquidGlassBox(
                              radius: 26,
                              blurSigma: 26,
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.tr(
                                      'Formulation Breakdown',
                                      'Pecahan Fungsi Ramuan',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: _ink,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    context.tr(
                                      'How each ingredient group contributes to this formula.',
                                      'Peranan setiap kumpulan ramuan dalam produk ini.',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.2,
                                      color: _muted,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 136,
                                        height: 136,
                                        child: PieChart(
                                          PieChartData(
                                            centerSpaceRadius: 36,
                                            sectionsSpace: 2,
                                            sections: List.generate(
                                              report.functionGroups.length,
                                              (i) {
                                                final g =
                                                    report.functionGroups[i];
                                                final color = _chartPalette[
                                                    i % _chartPalette.length];
                                                return PieChartSectionData(
                                                  value: g.count.toDouble(),
                                                  color: color,
                                                  radius: 24,
                                                  showTitle: false,
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: List.generate(
                                            report.functionGroups.take(6).length,
                                            (i) {
                                              final g =
                                                  report.functionGroups[i];
                                              final color = _chartPalette[
                                                  i % _chartPalette.length];
                                              final pct = (g.count /
                                                      report.totalCount *
                                                      100)
                                                  .round();
                                              return Padding(
                                                padding: const EdgeInsets.only(
                                                  bottom: 8,
                                                ),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      width: 9,
                                                      height: 9,
                                                      decoration: BoxDecoration(
                                                        color: color,
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        context.tr(
                                                          g.groupEn,
                                                          g.groupMs,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 12.2,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: _ink,
                                                        ),
                                                      ),
                                                    ),
                                                    Text(
                                                      '${g.count} ($pct%)',
                                                      style: const TextStyle(
                                                        fontSize: 11.8,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: _muted,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 20),

                          // 3. KEY ACTIVES
                          FadeSlideIn(
                            index: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SectionHeader(
                                  title: context.tr(
                                    'Key Actives (${report.keyActives.length})',
                                    'Bahan Aktif Utama (${report.keyActives.length})',
                                  ),
                                ),
                                if (report.keyActives.isEmpty)
                                  LiquidGlassBox(
                                    radius: 24,
                                    blurSigma: 26,
                                    padding: const EdgeInsets.all(16),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.spa_outlined,
                                          color: _forest,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            context.tr(
                                              'Supportive base formula focused on cleansing, hydration, or UV protection rather than concentrated treatment actives.',
                                              'Formula sokongan asas yang fokus pada cucian, hidrasi, atau pelindung UV tanpa bahan aktif rawatan pekat.',
                                            ),
                                            style: const TextStyle(
                                              fontSize: 12.8,
                                              color: _muted,
                                              height: 1.45,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  ...report.keyActives.map(
                                    (active) => LiquidGlassBox(
                                      radius: 24,
                                      blurSigma: 26,
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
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
                                                  Icons.science_outlined,
                                                  size: 18,
                                                  color: AppTheme.success,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      active.displayName,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 14.8,
                                                        color: _ink,
                                                      ),
                                                    ),
                                                    Text(
                                                      'INCI: ${active.matchedIngredient}',
                                                      style: const TextStyle(
                                                        fontSize: 11.4,
                                                        color: _muted,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            context.tr(
                                              active.benefitEn,
                                              active.benefitMs,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 13,
                                              height: 1.45,
                                              color: _ink,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: active.suitedSkinTypes
                                                .map(
                                                  (st) => _pillTag(
                                                    label: context.tr(
                                                      '$st skin',
                                                      'Kulit ${SkinTypeStyle.of(st).ms}',
                                                    ),
                                                    color: SkinTypeStyle.of(st)
                                                        .color,
                                                  ),
                                                )
                                                .toList(),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          // 4. SENSITIVITY & WATCH-OUTS
                          FadeSlideIn(
                            index: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SectionHeader(
                                  title: context.tr(
                                    'Sensitivity & Watch-Outs (${report.watchOuts.length})',
                                    'Perhatian & Sensitiviti (${report.watchOuts.length})',
                                  ),
                                ),
                                if (report.watchOuts.isEmpty)
                                  LiquidGlassBox(
                                    radius: 24,
                                    blurSigma: 26,
                                    padding: const EdgeInsets.all(16),
                                    border: Border.all(
                                      color: AppTheme.success
                                          .withValues(alpha: 0.30),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: AppTheme.success
                                                .withValues(alpha: 0.12),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.check_circle_outline_rounded,
                                            color: AppTheme.success,
                                            size: 21,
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
                                                  'Gentle Formula Profile',
                                                  'Profil Formula Lembut',
                                                ),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14.5,
                                                  color: AppTheme.success,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                context.tr(
                                                  'No added fragrance, drying alcohol, essential oil allergens, or heavy pore-clogging flags detected.',
                                                  'Tiada pewangi tambahan, alkohol pengering, minyak pati alergen, atau bahan penyumbat pori dikesan.',
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 12.4,
                                                  color: _muted,
                                                  height: 1.4,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  ...report.watchOuts.map((w) {
                                    final color = _severityColor(w.severity);
                                    return LiquidGlassBox(
                                      radius: 24,
                                      blurSigma: 26,
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(15),
                                      border: Border.all(
                                        color: color.withValues(alpha: 0.28),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(
                                            Icons.warning_amber_rounded,
                                            color: color,
                                            size: 21,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        w.ingredientName,
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontSize: 14,
                                                          color: _ink,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    _pillTag(
                                                      label: context.tr(
                                                        w.categoryEn,
                                                        w.categoryMs,
                                                      ),
                                                      color: color,
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 5),
                                                Text(
                                                  context.tr(
                                                    w.reasonEn,
                                                    w.reasonMs,
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 12.4,
                                                    color: _muted,
                                                    height: 1.4,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          // 5. FULL INCI LIST
                          FadeSlideIn(
                            index: 4,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SectionHeader(
                                  title: context.tr(
                                    'Full INCI List',
                                    'Senarai Penuh INCI',
                                  ),
                                ),
                                LiquidGlassBox(
                                  radius: 999,
                                  blurSigma: 26,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 3,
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
                                              setState(() => _search = v),
                                          style: const TextStyle(
                                            fontSize: 13.2,
                                            fontWeight: FontWeight.w600,
                                            color: _ink,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: context.tr(
                                              'Search ingredient or function...',
                                              'Cari nama atau fungsi ramuan...',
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
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 36,
                                  child: ListView(
                                    scrollDirection: Axis.horizontal,
                                    children: [
                                      _filterPill(
                                        'all',
                                        context.tr(
                                          'All (${report.totalCount})',
                                          'Semua (${report.totalCount})',
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _filterPill(
                                        'actives',
                                        context.tr(
                                          'Actives (${report.keyActives.length})',
                                          'Aktif (${report.keyActives.length})',
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _filterPill(
                                        'watchouts',
                                        context.tr(
                                          'Watch-outs (${report.watchOuts.length})',
                                          'Perhatian (${report.watchOuts.length})',
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _filterPill(
                                        'verified',
                                        context.tr(
                                          'COSMILE (${report.verifiedCount})',
                                          'COSMILE (${report.verifiedCount})',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                ...filteredIngredients.map((item) {
                                  final ing = item.ingredient;
                                  return SoftCard(
                                    radius: 22,
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              width: 28,
                                              height: 28,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: _pine
                                                    .withValues(alpha: 0.09),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Text(
                                                '${ing.order > 0 ? ing.order : '•'}',
                                                style: const TextStyle(
                                                  fontSize: 11.2,
                                                  fontWeight: FontWeight.w700,
                                                  color: _forest,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    ing.name,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 13.8,
                                                      color: _ink,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    ing.functions.isEmpty
                                                        ? context.tr(
                                                            'Function pending verification',
                                                            'Fungsi menunggu semakan',
                                                          )
                                                        : ing.functions,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: _muted,
                                                      height: 1.38,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            _pillTag(
                                              label: context.tr(
                                                item.groupEn,
                                                item.groupMs,
                                              ),
                                              color: _forest,
                                            ),
                                            if (item.keyActive != null)
                                              _pillTag(
                                                label: context.tr(
                                                  'Key Active',
                                                  'Bahan Aktif',
                                                ),
                                                color: AppTheme.success,
                                              ),
                                            if (item.watchOut != null)
                                              _pillTag(
                                                label: context.tr(
                                                  item.watchOut!.categoryEn,
                                                  item.watchOut!.categoryMs,
                                                ),
                                                color: _severityColor(
                                                  item.watchOut!.severity,
                                                ),
                                              ),
                                            if (item.isVerified)
                                              GestureDetector(
                                                onTap: ing.verificationUrl
                                                        .isNotEmpty
                                                    ? () => _openUrl(
                                                          ing.verificationUrl,
                                                        )
                                                    : null,
                                                child: _pillTag(
                                                  label: ing.verificationUrl
                                                          .isNotEmpty
                                                      ? 'COSMILE ↗'
                                                      : context.tr(
                                                          'Verified',
                                                          'Disahkan',
                                                        ),
                                                  color: AppTheme.success,
                                                ),
                                              )
                                            else
                                              _pillTag(
                                                label: context.tr(
                                                  'Pending review',
                                                  'Semakan awal',
                                                ),
                                                color: _muted,
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),
                          Text(
                            context.tr(
                              'Note: Ingredient lists follow concentration order from Watsons Malaysia listings and are cross-referenced with COSMILE Europe where verified. Individual skin reactions vary; patch-test new products first.',
                              'Nota: Senarai ramuan disusun mengikut kepekatan daripada Watsons Malaysia dan dirujuk silang dengan COSMILE Europe. Tindak balas kulit berbeza bagi setiap individu; lakukan ujian tampalan dahulu.',
                            ),
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: _muted,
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
    );
  }

  Widget _filterPill(String key, String label) {
    final active = _filter == key;
    return Pressable(
      onTap: () => setState(() => _filter = key),
      child: active
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
              decoration: BoxDecoration(
                color: _pine,
                borderRadius: BorderRadius.circular(999),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            )
          : LiquidGlassBox(
              radius: 999,
              blurSigma: 22,
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
              child: Center(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _pillTag({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.2,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
