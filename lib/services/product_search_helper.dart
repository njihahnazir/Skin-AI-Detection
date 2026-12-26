import '../models/product.dart';

class GroupedSearchResult {
  final String query;

  /// Brands or product titles starting with [query] (sorted A-Z).
  final List<Product> brandAndProductMatches;

  /// Matched category label (e.g. 'Cleanser') when user searches a BM/EN
  /// category word such as "pencuci", "pencuci muka", "pelembap", "sunscreen".
  final String? matchedCategoryEn;
  final String? matchedCategoryMs;
  final List<Product> categoryMatches;

  /// Distinct INCI ingredient names starting with [query] (sorted A-Z).
  final List<String> matchedIngredients;

  /// Products containing an ingredient starting with [query] (sorted A-Z).
  final List<Product> ingredientProductMatches;

  const GroupedSearchResult({
    required this.query,
    required this.brandAndProductMatches,
    this.matchedCategoryEn,
    this.matchedCategoryMs,
    required this.categoryMatches,
    required this.matchedIngredients,
    required this.ingredientProductMatches,
  });

  bool get isEmpty =>
      brandAndProductMatches.isEmpty &&
      categoryMatches.isEmpty &&
      ingredientProductMatches.isEmpty;

  int get totalUniqueProducts {
    final ids = <String>{};
    for (final p in brandAndProductMatches) {
      ids.add(p.id);
    }
    for (final p in categoryMatches) {
      ids.add(p.id);
    }
    for (final p in ingredientProductMatches) {
      ids.add(p.id);
    }
    return ids.length;
  }
}

/// Smart Grouped Alphabet-Prefix & Bilingual (EN/BM) Search Engine.
/// - Typing "N" returns:
///     1. Brands & Products starting with "N" (sorted A-Z)
///     2. Ingredients starting with "N" (e.g., Niacinamide...) + matching products
/// - Typing BM/EN category words like "pencuci" or "pencuci muka" automatically
///   maps to Cleanser (pelembap -> Moisturiser, pelindung uv -> Sunscreen, etc.).
class ProductSearchHelper {
  static const List<({List<String> terms, String catEn, String catMs})>
      _categoryAliases = [
    (
      terms: [
        'pencuci',
        'pencuci muka',
        'cuci muka',
        'sabun muka',
        'cleanser',
        'face wash',
        'facial wash',
        'foaming wash',
      ],
      catEn: 'Cleanser',
      catMs: 'Pencuci Muka',
    ),
    (
      terms: [
        'pelembap',
        'pelembab',
        'krim muka',
        'losyen',
        'moisturiser',
        'moisturizer',
      ],
      catEn: 'Moisturiser',
      catMs: 'Pelembap',
    ),
    (
      terms: [
        'pelindung uv',
        'pelindung matahari',
        'sunblock',
        'sunscreen',
        'spf',
      ],
      catEn: 'Sunscreen',
      catMs: 'Pelindung UV',
    ),
    (
      terms: ['serum', 'ampoule', 'essence'],
      catEn: 'Serum',
      catMs: 'Serum',
    ),
    (
      terms: ['toner', 'lotion'],
      catEn: 'Toner',
      catMs: 'Toner',
    ),
    (
      terms: ['topeng', 'topeng muka', 'mask', 'sheet mask', 'clay mask'],
      catEn: 'Mask',
      catMs: 'Topeng Muka',
    ),
    (
      terms: [
        'pencuci solekan',
        'tanggal mekap',
        'makeup remover',
        'micellar',
      ],
      catEn: 'Makeup Remover',
      catMs: 'Pencuci Solekan',
    ),
  ];

  static int _alphaCompare(Product a, Product b) {
    final brandCmp = a.brand.toLowerCase().compareTo(b.brand.toLowerCase());
    if (brandCmp != 0) return brandCmp;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  static bool _matchesCategory(Product p, String targetCat) {
    final norm = targetCat.toLowerCase();
    final all = [p.category, ...p.categories].map((c) => c.toLowerCase());
    return all.any((c) {
      if (norm == 'moisturiser') {
        return c.contains('moisturiser') || c.contains('moisturizer');
      }
      return c.contains(norm);
    });
  }

  static GroupedSearchResult searchGrouped(
    List<Product> products,
    String rawQuery,
  ) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) {
      return const GroupedSearchResult(
        query: '',
        brandAndProductMatches: [],
        categoryMatches: [],
        matchedIngredients: [],
        ingredientProductMatches: [],
      );
    }

    // 1. BRANDS & PRODUCTS STARTING WITH QUERY (Alphabet Prefix)
    final brandAndProd = <Product>[];
    final seenBrandProdIds = <String>{};

    for (final p in products) {
      final brandLower = p.brand.trim().toLowerCase();
      final nameLower = p.name.trim().toLowerCase();
      final combinedLower = '$brandLower $nameLower'.trim();

      if (brandLower.startsWith(q) ||
          nameLower.startsWith(q) ||
          combinedLower.startsWith(q)) {
        brandAndProd.add(p);
        seenBrandProdIds.add(p.id);
      }
    }
    brandAndProd.sort(_alphaCompare);

    // 2. BILINGUAL BM/EN CATEGORY MATCH (e.g. "pencuci", "pencuci muka" -> Cleanser)
    String? matchedCatEn;
    String? matchedCatMs;
    final catMatches = <Product>[];

    if (q.length >= 2) {
      for (final entry in _categoryAliases) {
        final hit = entry.terms.any(
          (term) => term == q || term.startsWith(q) || q.startsWith(term),
        );
        if (hit) {
          matchedCatEn = entry.catEn;
          matchedCatMs = entry.catMs;
          break;
        }
      }
      if (matchedCatEn != null) {
        for (final p in products) {
          if (_matchesCategory(p, matchedCatEn)) {
            catMatches.add(p);
          }
        }
        catMatches.sort(_alphaCompare);
      }
    }

    // 3. INGREDIENTS (INCI) STARTING WITH QUERY (e.g. "N" -> Niacinamide...)
    final ingredientCounts = <String, int>{};
    final ingredientCanonical = <String, String>{};
    final ingProducts = <Product>[];

    for (final p in products) {
      bool matchedThisProd = false;
      for (final ing in p.ingredients) {
        final clean = ing.name.trim();
        if (clean.isEmpty) continue;
        final lower = clean.toLowerCase();
        if (lower.startsWith(q)) {
          matchedThisProd = true;
          ingredientCounts[lower] = (ingredientCounts[lower] ?? 0) + 1;
          ingredientCanonical.putIfAbsent(lower, () => clean);
        }
      }
      if (matchedThisProd && !seenBrandProdIds.contains(p.id)) {
        ingProducts.add(p);
      }
    }

    // Rank matched ingredient chips by popularity (most common skincare actives first),
    // then alphabetically so typing "N" highlights Niacinamide right at the front!
    final sortedIngKeys = ingredientCounts.keys.toList()
      ..sort((a, b) {
        final countCmp = (ingredientCounts[b] ?? 0).compareTo(ingredientCounts[a] ?? 0);
        if (countCmp != 0) return countCmp;
        return a.compareTo(b);
      });
    final topIngredients = sortedIngKeys
        .take(10)
        .map((k) => ingredientCanonical[k]!)
        .toList();

    ingProducts.sort(_alphaCompare);

    return GroupedSearchResult(
      query: rawQuery.trim(),
      brandAndProductMatches: brandAndProd,
      matchedCategoryEn: matchedCatEn,
      matchedCategoryMs: matchedCatMs,
      categoryMatches: catMatches,
      matchedIngredients: topIngredients,
      ingredientProductMatches: ingProducts,
    );
  }
}
