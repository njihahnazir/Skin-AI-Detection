import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/score_info_sheet.dart';
import '../../models/product.dart';
import '../../services/ingredient_analyzer.dart';
import '../product/product_detail_screen.dart';

class CompareScreen extends StatelessWidget {
  final List<Product> products;
  final String? skinType;
  final String? sensitivity;

  const CompareScreen({
    super.key,
    required this.products,
    this.skinType,
    this.sensitivity,
  });

  static const Color _pine = Color(0xFF1C3A23);
  static const Color _inkDeep = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);

  /// Normalizes a product's primary comparison category so Skin Atelier enforces fair
  /// apples-to-apples comparisons (e.g. Toner vs Toner, Cleanser vs Cleanser).
  static String normalizeCompareCategory(Product p) {
    final c = p.category.toLowerCase().trim();
    if (c.contains('remover') || c.contains('micellar')) return 'Makeup Remover';
    if (c.contains('cleanser') || c.contains('wash') || c.contains('foam')) {
      return 'Cleanser';
    }
    if (c.contains('toner')) return 'Toner';
    if (c.contains('sunscreen') || c.contains('spf') || c.contains('uv')) {
      return 'Sunscreen';
    }
    if (c.contains('mask')) return 'Mask';
    if (c.contains('serum') || c.contains('essence') || c.contains('ampoule')) {
      return 'Serum';
    }
    if (c.contains('moistur') ||
        c.contains('cream') ||
        c.contains('gel') ||
        c.contains('lotion')) {
      return 'Moisturiser';
    }
    return p.category.isNotEmpty ? p.category : 'Skincare';
  }

  static bool sameCompareCategory(Product a, Product b) {
    return normalizeCompareCategory(a) == normalizeCompareCategory(b);
  }

  /// Parses volume/weight in `ml` or `g` and preserves the exact unit so we
  /// never display `/10ml` for gram products or sheet masks/wipes!
  static ({double amount, String unit})? parseSizeUnit(String sizeText) {
    final match = RegExp(
      r'(\d+(?:\.\d+)?)\s*(ml|g)\b',
      caseSensitive: false,
    ).firstMatch(sizeText);
    if (match == null) return null;
    final val = double.tryParse(match.group(1) ?? '');
    final unit = (match.group(2) ?? '').toLowerCase();
    if (val == null || val <= 0 || (unit != 'ml' && unit != 'g')) return null;
    return (amount: val, unit: unit);
  }

  static ({double costPer10, String unitLabel})? pricePer10Unit(Product p) {
    if (p.priceRM == null) return null;
    final parsed = parseSizeUnit(p.productSize);
    if (parsed == null) return null;
    return (
      costPer10: (p.priceRM! / parsed.amount) * 10,
      unitLabel: '10${parsed.unit}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final reports = products
        .map(
          (p) => IngredientAnalyzer.analyze(
            p,
            skinType: skinType,
            sensitivity: sensitivity,
          ),
        )
        .toList();
    final conflicts = IngredientAnalyzer.detectConflicts(products);
    final compareCat =
        products.isNotEmpty ? normalizeCompareCategory(products.first) : '';
    final allSameCategory = products.length >= 2 &&
        products.every((p) => normalizeCompareCategory(p) == compareCat);

    final hasProfile = skinType != null &&
        skinType!.trim().isNotEmpty &&
        skinType!.toLowerCase() != 'not sure';

    // Find winners
    int bestMatchIdx = 0;
    for (int i = 1; i < products.length; i++) {
      final scoreI = (hasProfile ? products[i].matchPercent * 100 : 0) +
          reports[i].suitabilityScore;
      final scoreBest =
          (hasProfile ? products[bestMatchIdx].matchPercent * 100 : 0) +
              reports[bestMatchIdx].suitabilityScore;
      if (scoreI > scoreBest) bestMatchIdx = i;
    }

    // Check if all products share comparable volume/weight unit (ml vs g)
    final unitEntries = products.map(pricePer10Unit).toList();
    final comparableUnits = unitEntries.every((u) => u != null) &&
        unitEntries.map((u) => u!.unitLabel).toSet().length == 1;

    int? bestValueIdx;
    double? lowestValueCost;
    for (int i = 0; i < products.length; i++) {
      final cost =
          comparableUnits ? unitEntries[i]!.costPer10 : products[i].priceRM;
      if (cost != null && (lowestValueCost == null || cost < lowestValueCost)) {
        lowestValueCost = cost;
        bestValueIdx = i;
      }
    }

    int bestGentleIdx = 0;
    for (int i = 1; i < products.length; i++) {
      if (reports[i].suitabilityScore > reports[bestGentleIdx].suitabilityScore) {
        bestGentleIdx = i;
      }
    }

    // Shared ingredients
    final ingredientSets = products
        .map(
          (p) => p.ingredients
              .map((ing) => ing.name.trim())
              .where((n) => n.isNotEmpty)
              .toSet(),
        )
        .toList();

    Set<String> sharedIngredients = {};
    if (ingredientSets.isNotEmpty) {
      sharedIngredients = Set<String>.from(ingredientSets.first);
      for (final s in ingredientSets.skip(1)) {
        sharedIngredients = sharedIngredients
            .where(
              (item) => s.any(
                (other) => other.toLowerCase() == item.toLowerCase(),
              ),
            )
            .toSet();
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
            children: [
              // FROSTED EDITORIAL HEADER
              Row(
                children: [
                  GlassCircleButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    size: 38,
                    onTap: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.tr('Compare Products', 'Banding Produk'),
                      style: AppTheme.editorial(24, color: _inkDeep),
                    ),
                  ),
                  GlassCircleButton(
                    icon: Icons.ios_share_rounded,
                    size: 36,
                    tooltip: context.tr(
                      'Copy comparison summary',
                      'Salin ringkasan perbandingan',
                    ),
                    onTap: () async {
                      final lines = <String>[
                        'Skin Atelier Product Comparison ($compareCat)',
                        'Top Pick: ${products[bestMatchIdx].brand} ${products[bestMatchIdx].name}',
                        '',
                        for (int i = 0; i < products.length; i++)
                          '${i + 1}. ${products[i].brand} ${products[i].name} — ${products[i].priceRM != null ? "RM ${products[i].priceRM!.toStringAsFixed(2)}" : "TBA"} · Suitability ${reports[i].suitabilityScore}%',
                        '',
                        conflicts.isEmpty
                            ? 'Active Layering: No conflicts detected.'
                            : 'Active Layering Warning: ${conflicts.map((c) => c.titleEn).join(", ")}',
                      ];
                      await Clipboard.setData(
                        ClipboardData(text: lines.join('\n')),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            context.tr(
                              'Comparison summary copied to share.',
                              'Ringkasan perbandingan disalin untuk dikongsi.',
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 6),
                  const LanguageToggle(),
                ],
              ),

              const SizedBox(height: 14),

              if (allSameCategory) ...[
                Center(
                  child: LiquidGlassBox(
                    radius: 999,
                    blurSigma: 22,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.compare_arrows_rounded,
                          size: 15,
                          color: _pine,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          context.tr(
                            'Same-category · $compareCat',
                            'Kategori sama · $compareCat',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _inkDeep,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // PRODUCT HEADER COLUMNS
              FadeSlideIn(
                index: 0,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: List.generate(products.length, (i) {
                    final p = products[i];
                    final isBest = i == bestMatchIdx;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: i == 0 ? 0 : 5,
                          right: i == products.length - 1 ? 0 : 5,
                        ),
                        child: Pressable(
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
                            radius: 24,
                            blurSigma: 26,
                            padding: const EdgeInsets.all(12),
                            border: isBest
                                ? Border.all(color: _pine, width: 1.6)
                                : null,
                            child: Column(
                              children: [
                                if (isBest)
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _pine,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      context.tr('Top pick', 'Pilihan #1'),
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ProductThumb(
                                  category: p.category,
                                  imageUrl: p.imageUrl,
                                  size: 54,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  p.brand.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 9.8,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                    color: _mutedOlive,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  p.name,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    height: 1.25,
                                    color: _inkDeep,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),

              const SizedBox(height: 16),

              // FOCAL EMERALD VERDICT BANNER
              FadeSlideIn(
                index: 1,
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
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                            child: const Icon(
                              Icons.workspace_premium_rounded,
                              color: AppTheme.peach,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            context.tr('Summary verdict', 'Ringkasan pilihan'),
                            style: AppTheme.editorial(21, color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _verdictLine(
                        Icons.favorite_rounded,
                        context.tr('Best skin match', 'Padanan kulit terbaik'),
                        products[bestMatchIdx].name,
                      ),
                      if (bestValueIdx != null) ...[
                        const SizedBox(height: 9),
                        _verdictLine(
                          Icons.savings_rounded,
                          comparableUnits
                              ? context.tr(
                                  'Best value (per ${unitEntries.first!.unitLabel})',
                                  'Paling berbaloi (per ${unitEntries.first!.unitLabel})',
                                )
                              : context.tr('Best value', 'Paling berbaloi'),
                          products[bestValueIdx].name,
                        ),
                      ],
                      const SizedBox(height: 9),
                      _verdictLine(
                        Icons.verified_user_rounded,
                        context.tr('Gentlest formula', 'Formula paling lembut'),
                        products[bestGentleIdx].name,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // ACTIVE COMPATIBILITY / SAFETY CARD
              FadeSlideIn(
                index: 2,
                child: LiquidGlassBox(
                  radius: 24,
                  blurSigma: 26,
                  padding: const EdgeInsets.all(16),
                  gradient: LinearGradient(
                    colors: conflicts.isEmpty
                        ? [
                            const Color(0xB8F1FAF4),
                            const Color(0x8CDCEEE1),
                          ]
                        : [
                            const Color(0xCCFFF6EE),
                            const Color(0xA6FDE8D6),
                          ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(
                    color: conflicts.isEmpty
                        ? AppTheme.success.withValues(alpha: 0.42)
                        : AppTheme.warning.withValues(alpha: 0.55),
                    width: 1.3,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            conflicts.isEmpty
                                ? Icons.verified_user_rounded
                                : Icons.warning_amber_rounded,
                            color: conflicts.isEmpty
                                ? AppTheme.success
                                : AppTheme.warning,
                            size: 21,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              conflicts.isEmpty
                                  ? context.tr(
                                      'Active ingredient check: Clean',
                                      'Semakan bahan aktif: Selamat',
                                    )
                                  : context.tr(
                                      'Active advisory (${conflicts.length})',
                                      'Amaran bahan aktif (${conflicts.length})',
                                    ),
                              style: TextStyle(
                                fontSize: 14.2,
                                fontWeight: FontWeight.w800,
                                color: conflicts.isEmpty
                                    ? AppTheme.success
                                    : AppTheme.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (conflicts.isEmpty)
                        Text(
                          context.tr(
                            'No conflicting strong actives (such as Retinoid + AHA/BHA) were detected across these compared formulas.',
                            'Tiada konflik bahan aktif kuat (seperti Retinoid + AHA/BHA) dikesan antara formula produk yang dibandingkan ini.',
                          ),
                          style: const TextStyle(
                            fontSize: 12.6,
                            color: _inkDeep,
                            height: 1.45,
                          ),
                        )
                      else
                        ...conflicts.map(
                          (c) => Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr(c.titleEn, c.titleMs),
                                  style: const TextStyle(
                                    fontSize: 13.2,
                                    fontWeight: FontWeight.w800,
                                    color: _inkDeep,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  context.tr(c.detailEn, c.detailMs),
                                  style: const TextStyle(
                                    fontSize: 12.4,
                                    color: _mutedOlive,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // SIDE-BY-SIDE COMPARISON SPECS
              FadeSlideIn(
                index: 3,
                child: LiquidGlassBox(
                  radius: 26,
                  blurSigma: 26,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.tr(
                                'Side-by-side specs',
                                'Perbandingan terperinci',
                              ),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: _inkDeep,
                              ),
                            ),
                          ),
                          Pressable(
                            onTap: () => ScoreInfoSheet.show(
                              context,
                              matchPercent: products[bestMatchIdx].matchPercent,
                              suitabilityScore:
                                  reports[bestGentleIdx].suitabilityScore,
                              hasProfile: hasProfile,
                            ),
                            child: LiquidGlassBox(
                              radius: 999,
                              blurSigma: 20,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.info_outline_rounded,
                                    size: 13.5,
                                    color: _pine,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    context.tr('How scores work', 'Cara kira'),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: _pine,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _compareRow(
                        label: context.tr('Personal match', 'Peratus padanan'),
                        values: products
                            .map((p) => (hasProfile && p.matchPercent > 0)
                                ? '${p.matchPercent}%'
                                : context.tr('Quiz needed', 'Jawab kuiz'))
                            .toList(),
                        winnerIndex: hasProfile ? bestMatchIdx : null,
                        onInfoTap: () => ScoreInfoSheet.show(
                          context,
                          matchPercent: products[bestMatchIdx].matchPercent,
                          suitabilityScore:
                              reports[bestGentleIdx].suitabilityScore,
                          hasProfile: hasProfile,
                        ),
                      ),
                      _compareRow(
                        label: context.tr('Price (RM)', 'Harga (RM)'),
                        values: products
                            .map(
                              (p) => p.priceRM != null
                                  ? 'RM ${p.priceRM!.toStringAsFixed(2)}'
                                  : 'TBA',
                            )
                            .toList(),
                        winnerIndex: _lowestPriceIndex(products),
                      ),
                      _compareRow(
                        label: comparableUnits
                            ? context.tr(
                                'Size & unit value (/${unitEntries.first!.unitLabel})',
                                'Saiz & nilai seunit (/${unitEntries.first!.unitLabel})',
                              )
                            : context.tr('Pack size', 'Saiz pek'),
                        values: List.generate(products.length, (i) {
                          final p = products[i];
                          final size = p.productSize.isEmpty ? '-' : p.productSize;
                          final u = unitEntries[i];
                          if (u == null) return size;
                          return '$size\n(RM ${u.costPer10.toStringAsFixed(2)}/${u.unitLabel})';
                        }),
                        winnerIndex: comparableUnits ? bestValueIdx : null,
                      ),
                      _compareRow(
                        label: context.tr(
                          'Formula suitability',
                          'Skor kesesuaian ramuan',
                        ),
                        values: reports
                            .map((r) => '${r.suitabilityScore} / 100')
                            .toList(),
                        winnerIndex: bestGentleIdx,
                        onInfoTap: () => ScoreInfoSheet.show(
                          context,
                          matchPercent: products[bestMatchIdx].matchPercent,
                          suitabilityScore:
                              reports[bestGentleIdx].suitabilityScore,
                          hasProfile: hasProfile,
                        ),
                      ),
                      _compareRow(
                        label: context.tr('Listed skin type', 'Jenis kulit'),
                        values: products
                            .map(
                              (p) => p.listedSkinType.isEmpty
                                  ? context.tr('All types', 'Semua jenis')
                                  : p.listedSkinType,
                            )
                            .toList(),
                      ),
                      _compareRow(
                        label: context.tr('Key actives', 'Bahan aktif utama'),
                        values: reports
                            .map(
                              (r) => r.keyActives.isEmpty
                                  ? context.tr('Basic care', 'Asas')
                                  : r.keyActives
                                      .take(3)
                                      .map((a) => a.displayName)
                                      .join(', '),
                            )
                            .toList(),
                      ),
                      _compareRow(
                        label: context.tr('Watch-outs', 'Isu sensitiviti'),
                        values: reports
                            .map(
                              (r) => r.watchOuts.isEmpty
                                  ? context.tr('None (Clean)', 'Tiada (Bersih)')
                                  : '${r.watchOuts.length} (${r.watchOuts.map((w) => w.tag).toSet().join(', ')})',
                            )
                            .toList(),
                        winnerIndex: _fewestWatchOutsIndex(reports),
                      ),
                      _compareRow(
                        label: context.tr(
                          'Total INCI & verified',
                          'Jumlah INCI & disahkan',
                        ),
                        values: reports
                            .map(
                              (r) =>
                                  '${r.totalCount} INCI\n(${r.verifiedPercent.round()}% COSMILE)',
                            )
                            .toList(),
                        isLast: true,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // SHARED INGREDIENTS
              FadeSlideIn(
                index: 4,
                child: LiquidGlassBox(
                  radius: 24,
                  blurSigma: 26,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          'Shared ingredients (${sharedIngredients.length})',
                          'Ramuan sepunya (${sharedIngredients.length})',
                        ),
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: _inkDeep,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr(
                          'Ingredients present in every product selected.',
                          'Ramuan yang terdapat dalam kesemua produk pilihan.',
                        ),
                        style: const TextStyle(
                          fontSize: 12.2,
                          color: _mutedOlive,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (sharedIngredients.isEmpty)
                        Text(
                          context.tr(
                            'No overlapping INCI ingredients detected.',
                            'Tiada pertindihan ramuan INCI dikesan.',
                          ),
                          style: const TextStyle(
                            fontSize: 12.8,
                            color: _mutedOlive,
                          ),
                        )
                      else
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: sharedIngredients
                              .take(18)
                              .map(
                                (name) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.68),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.9),
                                    ),
                                  ),
                                  child: Text(
                                    name,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: _inkDeep,
                                    ),
                                  ),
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
      ),
    );
  }

  static int? _lowestPriceIndex(List<Product> products) {
    int? idx;
    double? best;
    for (int i = 0; i < products.length; i++) {
      final p = products[i].priceRM;
      if (p != null && (best == null || p < best)) {
        best = p;
        idx = i;
      }
    }
    return idx;
  }

  static int _fewestWatchOutsIndex(List<IngredientReport> reports) {
    int idx = 0;
    for (int i = 1; i < reports.length; i++) {
      if (reports[i].watchOuts.length < reports[idx].watchOuts.length) {
        idx = i;
      }
    }
    return idx;
  }

  Widget _verdictLine(IconData icon, String title, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppTheme.peach),
        const SizedBox(width: 9),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 12.6, height: 1.38),
              children: [
                TextSpan(
                  text: '$title: ',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _compareRow({
    required String label,
    required List<String> values,
    int? winnerIndex,
    VoidCallback? onInfoTap,
    bool isLast = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.8,
                  fontWeight: FontWeight.w700,
                  color: _mutedOlive,
                ),
              ),
              if (onInfoTap != null) ...[
                const SizedBox(width: 5),
                GestureDetector(
                  onTap: onInfoTap,
                  child: const Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: _pine,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(values.length, (i) {
              final win = winnerIndex == i;
              return Expanded(
                child: Container(
                  margin: EdgeInsets.only(
                    left: i == 0 ? 0 : 4,
                    right: i == values.length - 1 ? 0 : 4,
                  ),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: win
                        ? const Color(0xFF1E4025).withValues(alpha: 0.12)
                        : Colors.white.withValues(alpha: 0.56),
                    borderRadius: BorderRadius.circular(14),
                    border: win
                        ? Border.all(
                            color: _pine.withValues(alpha: 0.42),
                          )
                        : Border.all(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                  ),
                  child: Text(
                    values[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      fontWeight: win ? FontWeight.w800 : FontWeight.w600,
                      color: win ? _pine : _inkDeep,
                    ),
                  ),
                ),
              );
            }),
          ),
          if (!isLast) ...[
            const SizedBox(height: 12),
            Divider(
              height: 1,
              color: _pine.withValues(alpha: 0.10),
            ),
          ],
        ],
      ),
    );
  }
}
