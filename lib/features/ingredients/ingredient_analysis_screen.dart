import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/product.dart';
import '../../services/ingredient_analyzer.dart';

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
  String _filter = 'all'; // all | actives | watchouts | verified
  String _search = '';

  static const List<Color> _chartPalette = [
    Color(0xFF476343), // Deep botanical olive
    Color(0xFF74A662), // Fresh botanical leaf
    Color(0xFF9AC28C), // Soft sage mint
    Color(0xFF2F855A), // Emerald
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
      appBar: AppBar(
        title: Text(
          context.tr('Ingredient Analysis', 'Analisis Ramuan'),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: LanguageToggle(),
          ),
        ],
      ),
      body: report.totalCount == 0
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
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
              children: [
                // PRODUCT SUMMARY + SUITABILITY SCORE
                FadeSlideIn(
                  index: 0,
                  child: SoftCard(
                    gradient: AppTheme.softGradient,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ProductThumb(
                              category: widget.product.category,
                              imageUrl: widget.product.imageUrl,
                              size: 56,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.product.brand.toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.0,
                                      color: AppTheme.roseDeep,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    widget.product.name,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            children: [
                              ScoreRing(
                                percent: report.suitabilityScore.toDouble(),
                                size: 80,
                                stroke: 8,
                                color: report.suitabilityScore >= 80
                                    ? AppTheme.success
                                    : (report.suitabilityScore >= 65
                                        ? AppTheme.plum
                                        : AppTheme.warning),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.tr(
                                        'Formula Suitability',
                                        'Kesesuaian Formula',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      hasKnownSkin
                                          ? context.tr(
                                              'Evaluated for ${skinStyle.en} skin'
                                                  '${widget.sensitivity != null ? ' (${widget.sensitivity!.toLowerCase()} sensitivity)' : ''}.',
                                              'Dinilai untuk kulit ${skinStyle.ms}'
                                                  '${widget.sensitivity != null ? ' (sensitiviti: ${widget.sensitivity})' : ''}.',
                                            )
                                          : context.tr(
                                              'General formulation safety & active balance score.',
                                              'Skor keseimbangan bahan aktif & keselamatan umum.',
                                            ),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.muted,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        TagChip(
                                          label: context.tr(
                                            '${report.totalCount} INCI items',
                                            '${report.totalCount} ramuan INCI',
                                          ),
                                          color: AppTheme.plum,
                                          icon: Icons.format_list_numbered,
                                        ),
                                        TagChip(
                                          label: context.tr(
                                            '${report.verifiedCount} COSMILE verified',
                                            '${report.verifiedCount} disahkan COSMILE',
                                          ),
                                          color: AppTheme.success,
                                          icon: Icons.verified_outlined,
                                        ),
                                      ],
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

                const SizedBox(height: 22),

                // FUNCTION COMPOSITION DONUT CHART
                FadeSlideIn(
                  index: 1,
                  child: SoftCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'Formulation Breakdown',
                            'Pecahan Fungsi Ramuan',
                          ),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.tr(
                            'How each ingredient contributes to this product.',
                            'Peranan setiap kumpulan ramuan dalam produk ini.',
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.muted,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            SizedBox(
                              width: 140,
                              height: 140,
                              child: PieChart(
                                PieChartData(
                                  centerSpaceRadius: 36,
                                  sectionsSpace: 2,
                                  sections: List.generate(
                                    report.functionGroups.length,
                                    (i) {
                                      final g = report.functionGroups[i];
                                      final color = _chartPalette[
                                          i % _chartPalette.length];
                                      return PieChartSectionData(
                                        value: g.count.toDouble(),
                                        color: color,
                                        radius: 26,
                                        showTitle: false,
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: List.generate(
                                  report.functionGroups.take(6).length,
                                  (i) {
                                    final g = report.functionGroups[i];
                                    final color =
                                        _chartPalette[i % _chartPalette.length];
                                    final pct = (g.count / report.totalCount * 100)
                                        .round();
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 10,
                                            height: 10,
                                            decoration: BoxDecoration(
                                              color: color,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              context.tr(g.groupEn, g.groupMs),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '${g.count} ($pct%)',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.muted,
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

                const SizedBox(height: 22),

                // KEY ACTIVES
                FadeSlideIn(
                  index: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        title: context.tr(
                          'Hero Actives (${report.keyActives.length})',
                          'Bahan Aktif Utama (${report.keyActives.length})',
                        ),
                      ),
                      if (report.keyActives.isEmpty)
                        SoftCard(
                          child: Row(
                            children: [
                              const Icon(
                                Icons.spa_outlined,
                                color: AppTheme.plumLight,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  context.tr(
                                    'Basic supportive formula — focuses on cleansing, hydration or UV protection rather than concentrated treatment actives.',
                                    'Formula sokongan asas — fokus pada cucian, hidrasi atau pelindung UV tanpa bahan aktif rawatan pekat.',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.muted,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ...report.keyActives.map(
                          (active) => SoftCard(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: AppTheme.success
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.auto_awesome,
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
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15,
                                            ),
                                          ),
                                          Text(
                                            'INCI: ${active.matchedIngredient}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppTheme.muted,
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
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: active.suitedSkinTypes
                                      .map(
                                        (st) => TagChip(
                                          label: context.tr(
                                            '$st skin',
                                            'Kulit ${SkinTypeStyle.of(st).ms}',
                                          ),
                                          color: SkinTypeStyle.of(st).color,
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

                // WATCH-OUTS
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
                        SoftCard(
                          border: Border.all(
                            color: AppTheme.success.withValues(alpha: 0.3),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color:
                                      AppTheme.success.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check_circle_outline,
                                  color: AppTheme.success,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.tr(
                                        'Clean & Gentle Profile',
                                        'Profil Lembut & Bersih',
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14.5,
                                        color: AppTheme.success,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      context.tr(
                                        'No added parfum, drying alcohol, essential oil allergens or heavy pore-clogging flags detected.',
                                        'Tiada pewangi tambahan, alkohol pengering, minyak pati alergen atau bahan penyumbat pori dikesan.',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.muted,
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
                          return SoftCard(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(15),
                            border: Border.all(
                              color: color.withValues(alpha: 0.28),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  color: color,
                                  size: 22,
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
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                          TagChip(
                                            label: context.tr(
                                              w.categoryEn,
                                              w.categoryMs,
                                            ),
                                            color: color,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        context.tr(w.reasonEn, w.reasonMs),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppTheme.muted,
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

                // FULL INCI LIST
                FadeSlideIn(
                  index: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        title: context.tr(
                          'Full INCI Ingredient List',
                          'Senarai Penuh Ramuan INCI',
                        ),
                      ),
                      TextField(
                        onChanged: (v) => setState(() => _search = v),
                        decoration: InputDecoration(
                          hintText: context.tr(
                            'Search ingredient or function...',
                            'Cari nama atau fungsi ramuan...',
                          ),
                          prefixIcon: const Icon(Icons.search, size: 20),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _filterChip(
                              'all',
                              context.tr(
                                'All (${report.totalCount})',
                                'Semua (${report.totalCount})',
                              ),
                            ),
                            const SizedBox(width: 8),
                            _filterChip(
                              'actives',
                              context.tr(
                                'Actives (${report.keyActives.length})',
                                'Aktif (${report.keyActives.length})',
                              ),
                            ),
                            const SizedBox(width: 8),
                            _filterChip(
                              'watchouts',
                              context.tr(
                                'Watch-outs (${report.watchOuts.length})',
                                'Perhatian (${report.watchOuts.length})',
                              ),
                            ),
                            const SizedBox(width: 8),
                            _filterChip(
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
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: AppTheme.sand,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${ing.order > 0 ? ing.order : '•'}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.plum,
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
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          ing.functions.isEmpty
                                              ? context.tr(
                                                  'Function pending verification',
                                                  'Fungsi menunggu semakan',
                                                )
                                              : ing.functions,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.muted,
                                            height: 1.35,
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
                                  TagChip(
                                    label: context.tr(
                                      item.groupEn,
                                      item.groupMs,
                                    ),
                                    color: AppTheme.plum,
                                  ),
                                  if (item.keyActive != null)
                                    TagChip(
                                      label: context.tr(
                                        'Hero Active',
                                        'Bahan Aktif',
                                      ),
                                      color: AppTheme.success,
                                      icon: Icons.auto_awesome,
                                    ),
                                  if (item.watchOut != null)
                                    TagChip(
                                      label: context.tr(
                                        item.watchOut!.categoryEn,
                                        item.watchOut!.categoryMs,
                                      ),
                                      color: _severityColor(
                                        item.watchOut!.severity,
                                      ),
                                      icon: Icons.warning_amber_rounded,
                                    ),
                                  if (item.isVerified)
                                    GestureDetector(
                                      onTap: ing.verificationUrl.isNotEmpty
                                          ? () => _openUrl(ing.verificationUrl)
                                          : null,
                                      child: TagChip(
                                        label: ing.verificationUrl.isNotEmpty
                                            ? 'COSMILE ↗'
                                            : context.tr(
                                                'Source checked',
                                                'Disahkan',
                                              ),
                                        color: AppTheme.success,
                                        icon: Icons.verified_outlined,
                                      ),
                                    )
                                  else
                                    TagChip(
                                      label: context.tr(
                                        'Heuristic / Pending review',
                                        'Semakan awal',
                                      ),
                                      color: AppTheme.muted,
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
                    'Note: Ingredient lists are ordered by concentration as captured from Watsons Malaysia listings and cross-referenced with COSMILE Europe where verified. Individual skin reactions vary; always patch-test new products.',
                    'Nota: Senarai ramuan disusun mengikut kepekatan seperti dipaparkan di Watsons Malaysia dan dirujuk silang dengan pangkalan data COSMILE Europe. Tindak balas kulit berbeza bagi setiap individu; lakukan ujian tampalan (patch test) dahulu.',
                  ),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.muted,
                    height: 1.45,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _filterChip(String key, String label) {
    final selected = _filter == key;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = key),
      selectedColor: AppTheme.plum,
      backgroundColor: Colors.white,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : AppTheme.ink,
      ),
    );
  }
}
