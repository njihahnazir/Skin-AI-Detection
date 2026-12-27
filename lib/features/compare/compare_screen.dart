import 'package:flutter/material.dart';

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

  /// Normalizes a product's primary comparison category so SkinAI enforces fair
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
    if (c.contains('moistur') || c.contains('cream') || c.contains('gel') || c.contains('lotion')) {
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
      final cost = comparableUnits
          ? unitEntries[i]!.costPer10
          : products[i].priceRM;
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
      backgroundColor: AppTheme.cream,
      appBar: AppBar(
        title: Text(
          context.tr('Product Comparison', 'Perbandingan Produk'),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: LanguageToggle(),
          ),
        ],
      ),
      body: VerdiktAuraBackdrop(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: [
            if (allSameCategory) ...[
              Center(
                child: TagChip(
                  label: context.tr(
                    'Same-Category Comparison · $compareCat',
                    'Perbandingan Kategori Sama · $compareCat',
                  ),
                  color: AppTheme.plum,
                  icon: Icons.compare_arrows_rounded,
                ),
              ),
              const SizedBox(height: 12),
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
                      child: SoftCard(
                        padding: const EdgeInsets.all(12),
                        border: isBest
                            ? Border.all(color: AppTheme.plum, width: 1.6)
                            : null,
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
                        child: Column(
                          children: [
                            if (isBest)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: TagChip(
                                  label: context.tr('Top Pick', 'Pilihan #1'),
                                  color: AppTheme.plum,
                                  filled: true,
                                ),
                              ),
                            ProductThumb(
                              category: p.category,
                              imageUrl: p.imageUrl,
                              size: 52,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              p.brand.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.roseDeep,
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
                                fontWeight: FontWeight.w800,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),

            const SizedBox(height: 18),

            // SMART VERDICT CARD
            FadeSlideIn(
              index: 1,
              child: SoftCard(
                gradient: AppTheme.heroGradient,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.workspace_premium_rounded,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          context.tr('SkinAI Verdict', 'Kesimpulan SkinAI'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _verdictLine(
                      Icons.favorite_rounded,
                      context.tr('Best Skin Match', 'Padanan Kulit Terbaik'),
                      products[bestMatchIdx].name,
                    ),
                    if (bestValueIdx != null) ...[
                      const SizedBox(height: 8),
                      _verdictLine(
                        Icons.savings_rounded,
                        comparableUnits
                            ? context.tr(
                                'Best Value (per ${unitEntries.first!.unitLabel})',
                                'Paling Berbaloi (per ${unitEntries.first!.unitLabel})',
                              )
                            : context.tr('Best Value', 'Paling Berbaloi'),
                        products[bestValueIdx].name,
                      ),
                    ],
                    const SizedBox(height: 8),
                    _verdictLine(
                      Icons.verified_user_rounded,
                      context.tr('Gentlest Formula', 'Formula Paling Lembut'),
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
              child: SoftCard(
                color: conflicts.isEmpty
                    ? const Color(0xD9F1FBF6)
                    : const Color(0xE6FFF5EE),
                border: Border.all(
                  color: conflicts.isEmpty
                      ? AppTheme.success.withValues(alpha: 0.45)
                      : AppTheme.warning.withValues(alpha: 0.6),
                  width: 1.4,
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
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            conflicts.isEmpty
                                ? context.tr(
                                    'Active Ingredient Safety: Clean',
                                    'Keselamatan Bahan Aktif: Selamat',
                                  )
                                : context.tr(
                                    'Active Advisory (${conflicts.length})',
                                    'Amaran Bahan Aktif (${conflicts.length})',
                                  ),
                            style: TextStyle(
                              fontSize: 14.5,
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
                          fontSize: 12.8,
                          color: AppTheme.ink,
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
                                  color: AppTheme.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                context.tr(c.detailEn, c.detailMs),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.muted,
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

            const SizedBox(height: 20),

            // COMPARISON ROWS
            FadeSlideIn(
              index: 2,
              child: SoftCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr(
                              'Side-by-Side Specs',
                              'Perbandingan Sebelah-Menyebelah',
                            ),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => ScoreInfoSheet.show(
                            context,
                            matchPercent: products[bestMatchIdx].matchPercent,
                            suitabilityScore:
                                reports[bestGentleIdx].suitabilityScore,
                            hasProfile: hasProfile,
                          ),
                          child: TagChip(
                            label: context.tr('How scores work', 'Cara kira'),
                            color: AppTheme.plum,
                            icon: Icons.info_outline_rounded,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _compareRow(
                      label: context.tr('Personal Match', 'Peratus Padanan'),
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
                              'Size & Unit Value (/${unitEntries.first!.unitLabel})',
                              'Saiz & Nilai Seunit (/${unitEntries.first!.unitLabel})',
                            )
                          : context.tr('Pack Size', 'Saiz Pek'),
                      values: List.generate(products.length, (i) {
                        final p = products[i];
                        final size =
                            p.productSize.isEmpty ? '—' : p.productSize;
                        final u = unitEntries[i];
                        if (u == null) return size;
                        return '$size\n(RM ${u.costPer10.toStringAsFixed(2)}/${u.unitLabel})';
                      }),
                      winnerIndex: comparableUnits ? bestValueIdx : null,
                    ),
                    _compareRow(
                      label: context.tr(
                        'Formula Suitability',
                        'Skor Kesesuaian Ramuan',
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
                      label: context.tr('Listed Skin Type', 'Jenis Kulit'),
                      values: products
                          .map(
                            (p) => p.listedSkinType.isEmpty
                                ? context.tr('All types', 'Semua jenis')
                                : p.listedSkinType,
                          )
                          .toList(),
                    ),
                    _compareRow(
                      label: context.tr('Hero Actives', 'Bahan Aktif Utama'),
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
                      label: context.tr('Watch-Outs', 'Isu Sensitiviti'),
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
                        'Total INCI & Verified',
                        'Jumlah INCI & Disahkan',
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

            const SizedBox(height: 18),

            // SHARED INGREDIENTS
            FadeSlideIn(
              index: 3,
              child: SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'Shared Ingredients (${sharedIngredients.length})',
                        'Ramuan Sepunya (${sharedIngredients.length})',
                      ),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr(
                        'Ingredients found in every product you selected.',
                        'Ramuan yang wujud dalam kesemua produk pilihan anda.',
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.muted,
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
                          fontSize: 13,
                          color: AppTheme.muted,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: sharedIngredients
                            .take(18)
                            .map(
                              (name) => TagChip(
                                label: name,
                                color: AppTheme.plumLight,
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
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 12.5, height: 1.35),
              children: [
                TextSpan(
                  text: '$title: ',
                  style: const TextStyle(
                    color: Colors.white70,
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
                label.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: AppTheme.muted,
                ),
              ),
              if (onInfoTap != null) ...[
                const SizedBox(width: 5),
                GestureDetector(
                  onTap: onInfoTap,
                  child: const Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: AppTheme.plum,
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
                        ? AppTheme.success.withValues(alpha: 0.11)
                        : Colors.white.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(13),
                    border: win
                        ? Border.all(
                            color: AppTheme.success.withValues(alpha: 0.40),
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
                      color: win ? AppTheme.success : AppTheme.ink,
                    ),
                  ),
                ),
              );
            }),
          ),
          if (!isLast) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}
