import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/product.dart';
import 'ingredient_analyzer.dart';
import 'recommendation_service.dart';

class RoutineStepItem {
  final String id; // e.g. 'am_1_cleanser', 'pm_4_serum'
  final String period; // 'am' | 'pm'
  final String slotType; // 'remover' | 'cleanser' | 'toner' | 'serum' | 'moisturiser' | 'sunscreen'
  final int orderIndex;
  final String titleEn;
  final String titleMs;
  final String tipEn;
  final String tipMs;
  final String? productId;
  final String? productBrand;
  final String? productName;
  final String? productImageUrl;
  final String? productCategory;
  final bool isCustomProduct;

  const RoutineStepItem({
    required this.id,
    required this.period,
    required this.slotType,
    required this.orderIndex,
    required this.titleEn,
    required this.titleMs,
    required this.tipEn,
    required this.tipMs,
    this.productId,
    this.productBrand,
    this.productName,
    this.productImageUrl,
    this.productCategory,
    this.isCustomProduct = false,
  });

  bool get hasProduct => productName != null && productName!.trim().isNotEmpty;

  RoutineStepItem clearProduct() => RoutineStepItem(
        id: id,
        period: period,
        slotType: slotType,
        orderIndex: orderIndex,
        titleEn: titleEn,
        titleMs: titleMs,
        tipEn: tipEn,
        tipMs: tipMs,
      );

  RoutineStepItem withCustomProduct({
    required String name,
    String? brand,
  }) {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return clearProduct();
    final cleanBrand = brand?.trim();
    return RoutineStepItem(
      id: id,
      period: period,
      slotType: slotType,
      orderIndex: orderIndex,
      titleEn: titleEn,
      titleMs: titleMs,
      tipEn: tipEn,
      tipMs: tipMs,
      productId: 'custom_${id}_${cleanName.hashCode}',
      productBrand: (cleanBrand != null && cleanBrand.isNotEmpty)
          ? cleanBrand
          : 'My Product',
      productName: cleanName,
      productImageUrl: null,
      productCategory: slotType,
      isCustomProduct: true,
    );
  }

  RoutineStepItem withProduct(Product? product) {
    if (product == null) return clearProduct();
    return RoutineStepItem(
      id: id,
      period: period,
      slotType: slotType,
      orderIndex: orderIndex,
      titleEn: titleEn,
      titleMs: titleMs,
      tipEn: tipEn,
      tipMs: tipMs,
      productId: product.id,
      productBrand: product.brand,
      productName: product.name,
      productImageUrl: product.imageUrl,
      productCategory: product.category,
      isCustomProduct: false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'period': period,
        'slotType': slotType,
        'orderIndex': orderIndex,
        'titleEn': titleEn,
        'titleMs': titleMs,
        'tipEn': tipEn,
        'tipMs': tipMs,
        'productId': productId,
        'productBrand': productBrand,
        'productName': productName,
        'productImageUrl': productImageUrl,
        'productCategory': productCategory,
        'isCustomProduct': isCustomProduct,
      };

  factory RoutineStepItem.fromJson(Map<String, dynamic> m) => RoutineStepItem(
        id: m['id']?.toString() ?? '',
        period: m['period']?.toString() ?? 'am',
        slotType: m['slotType']?.toString() ?? 'cleanser',
        orderIndex: (m['orderIndex'] as num?)?.toInt() ?? 1,
        titleEn: m['titleEn']?.toString() ?? '',
        titleMs: m['titleMs']?.toString() ?? '',
        tipEn: m['tipEn']?.toString() ?? '',
        tipMs: m['tipMs']?.toString() ?? '',
        productId: m['productId']?.toString(),
        productBrand: m['productBrand']?.toString(),
        productName: m['productName']?.toString(),
        productImageUrl: m['productImageUrl']?.toString(),
        productCategory: m['productCategory']?.toString(),
        isCustomProduct: m['isCustomProduct'] == true,
      );
}

/// Pure dermatological AM/PM sequencing engine (no extra dataset needed —
/// uses our 356-product Watsons MY categories + INCI active intelligence).
class RoutineScheduler {
  /// Returns clean, empty basic AM & PM columns (Cleanser, Toner, Serum,
  /// Moisturiser, Sunscreen / Makeup Remover) with zero assumed skin type or
  /// pre-filled products — ideal for brand-new users who haven't taken a quiz
  /// or scan yet, or users tracking their own products!
  static List<RoutineStepItem> emptyBasicBlueprint() => defaultBlueprint();

  static List<RoutineStepItem> defaultBlueprint() => const [
        // ☀️ MORNING ROUTINE (AM) — Thinnest to Thickest + Mandatory UV Shield
        RoutineStepItem(
          id: 'am_1_cleanser',
          period: 'am',
          slotType: 'cleanser',
          orderIndex: 1,
          titleEn: 'Gentle Cleanser',
          titleMs: 'Pencuci Muka Lembut',
          tipEn: 'Wash gently with lukewarm water for 30–60 sec.',
          tipMs: 'Cuci lembut dengan air suam selama 30–60 saat.',
        ),
        RoutineStepItem(
          id: 'am_2_toner',
          period: 'am',
          slotType: 'toner',
          orderIndex: 2,
          titleEn: 'Hydrating Toner',
          titleMs: 'Toner Hidrasi',
          tipEn: 'Pat gently onto slightly damp skin to boost absorption.',
          tipMs: 'Tepuk lembut pada kulit sedikit lembap untuk serapan optimum.',
        ),
        RoutineStepItem(
          id: 'am_3_serum',
          period: 'am',
          slotType: 'serum',
          orderIndex: 3,
          titleEn: 'AM Serum (Glow / Oil Control)',
          titleMs: 'Serum Pagi (Cerah / Kawal Minyak)',
          tipEn: '2–3 drops of Niacinamide, Hyaluronic, or Vitamin C.',
          tipMs: '2–3 titis Niacinamide, Hyaluronic atau Vitamin C.',
        ),
        RoutineStepItem(
          id: 'am_4_moisturiser',
          period: 'am',
          slotType: 'moisturiser',
          orderIndex: 4,
          titleEn: 'Moisturiser',
          titleMs: 'Pelembap Muka',
          tipEn: 'Locks in hydration and protects your skin barrier.',
          tipMs: 'Mengunci kelembapan dan melindungi skin barrier anda.',
        ),
        RoutineStepItem(
          id: 'am_5_sunscreen',
          period: 'am',
          slotType: 'sunscreen',
          orderIndex: 5,
          titleEn: 'Sunscreen SPF 50+ PA++++',
          titleMs: 'Pelindung UV SPF 50+ PA++++',
          tipEn: 'Final AM step! Apply 2-finger amount 15 mins before sun.',
          tipMs: 'Langkah terakhir pagi! Guna sukatan 2 jari 15 minit sebelum keluar.',
        ),

        // 🌙 NIGHT ROUTINE (PM) — Cleanse, Treat, Repair
        RoutineStepItem(
          id: 'pm_1_remover',
          period: 'pm',
          slotType: 'remover',
          orderIndex: 1,
          titleEn: 'Makeup / SPF Remover',
          titleMs: 'Pencuci Solekan / SPF',
          tipEn: 'Dissolves sunscreen, makeup & sebum before face wash.',
          tipMs: 'Melarutkan sunscreen, mekap & minyak sebelum cuci muka.',
        ),
        RoutineStepItem(
          id: 'pm_2_cleanser',
          period: 'pm',
          slotType: 'cleanser',
          orderIndex: 2,
          titleEn: 'Low-pH Face Wash',
          titleMs: 'Pencuci Muka pH Rendah',
          tipEn: 'Second cleanse to leave pores completely clear & soft.',
          tipMs: 'Cucian kedua agar pori benar-benar bersih tanpa rasa tegang.',
        ),
        RoutineStepItem(
          id: 'pm_3_toner',
          period: 'pm',
          slotType: 'toner',
          orderIndex: 3,
          titleEn: 'Soothing Toner',
          titleMs: 'Toner Penenang',
          tipEn: 'Rebalances skin pH and preps for night treatment.',
          tipMs: 'Menyeimbangkan pH kulit sebelum rawatan malam.',
        ),
        RoutineStepItem(
          id: 'pm_4_serum',
          period: 'pm',
          slotType: 'serum',
          orderIndex: 4,
          titleEn: 'PM Targeted Treatment',
          titleMs: 'Serum Rawatan Malam',
          tipEn: 'Best time for repair actives (alternate strong acids/retinol).',
          tipMs: 'Waktu terbaik untuk bahan pemulihan (selangkan asid kuat/retinol).',
        ),
        RoutineStepItem(
          id: 'pm_5_moisturiser',
          period: 'pm',
          slotType: 'moisturiser',
          orderIndex: 5,
          titleEn: 'Barrier Repair Moisturiser',
          titleMs: 'Pelembap Pemulih Barrier',
          tipEn: 'Seals moisture overnight with Ceramides or Panthenol.',
          tipMs: 'Kunci lembapan sepanjang malam dengan Ceramide atau Panthenol.',
        ),
      ];

  static bool _isRetinoidProduct(Product p) {
    final hay = '${p.name} ${p.ingredients.map((e) => e.name).join(' ')}'.toLowerCase();
    return hay.contains('retinol') ||
        hay.contains('retinal') ||
        hay.contains('retinoid') ||
        hay.contains('retinyl');
  }

  static bool _isNightOnlyActive(Product p) {
    final hay = '${p.name} ${p.category} ${p.ingredients.map((e) => e.name).join(' ')}'.toLowerCase();
    return _isRetinoidProduct(p) ||
        hay.contains('glycolic acid') ||
        hay.contains('peeling') ||
        hay.contains('overnight') ||
        hay.contains('sleeping mask') ||
        hay.contains('exfoliat');
  }

  static String inferSlotType(Product p) {
    final c = '${p.category} ${p.categories.join(' ')} ${p.name}'.toLowerCase();
    if (c.contains('sunscreen') || c.contains('spf') || c.contains('uv')) {
      return 'sunscreen';
    }
    if (c.contains('remover') || c.contains('micellar') || c.contains('cleansing oil') || c.contains('cleansing balm')) {
      return 'remover';
    }
    if (c.contains('cleanser') || c.contains('wash') || c.contains('foam')) {
      return 'cleanser';
    }
    if (c.contains('toner') || c.contains('lotion') && !c.contains('moistur')) {
      return 'toner';
    }
    if (c.contains('serum') || c.contains('ampoule') || c.contains('essence') || c.contains('spot treatment') || c.contains('acne treatment')) {
      return 'serum';
    }
    return 'moisturiser';
  }

  /// Determines which period(s) a product belongs to: `'am'`, `'pm'`, or `'both'`.
  static String inferPeriodForProduct(Product p) {
    final slot = inferSlotType(p);
    if (slot == 'sunscreen') return 'am';
    if (slot == 'remover' || _isNightOnlyActive(p)) return 'pm';
    return 'both';
  }

  /// Automatically builds a complete AM + PM routine matched to the user's
  /// skin profile from our 356-product Watsons MY catalogue (age-safe for <18!).
  static List<RoutineStepItem> buildAutoRoutine({
    required List<Product> products,
    Map<String, dynamic>? answers,
    String? aiSkinType,
    double? aiConfidence,
    String? ageGroup,
  }) {
    final facial = products.where((p) => p.isFacialProduct).toList();
    final isUnder18 = ageGroup == 'under_18';

    final ranked = RecommendationService.recommendProducts(
      products: facial,
      answers: {
        if (answers != null) ...answers,
        'budget': 'Not sure',
        'productCategories': <String>[],
      },
      aiSkinType: aiSkinType,
      aiConfidence: aiConfidence,
    );

    Product? pickFor(String slot, String period) {
      for (final p in ranked) {
        if (isUnder18 && _isRetinoidProduct(p)) continue;
        if (inferSlotType(p) != slot) continue;
        final inferredPeriod = inferPeriodForProduct(p);
        if (period == 'am' && inferredPeriod == 'pm') continue;
        if (period == 'pm' && inferredPeriod == 'am') continue;
        // Double-check age safety via IngredientAnalyzer for teens
        if (isUnder18) {
          final report = IngredientAnalyzer.analyze(p, ageGroup: ageGroup);
          if (report.watchOuts.any((w) => w.tag == 'Age safety (<18)')) {
            continue;
          }
        }
        return p;
      }
      return null;
    }

    return defaultBlueprint().map((step) {
      final matched = pickFor(step.slotType, step.period);
      return step.withProduct(matched);
    }).toList();
  }

  /// Formats a [DateTime] as `'YYYY-MM-DD'`.
  static String dateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Calculates consecutive Glow Streak ending today (or yesterday if today not ticked yet).
  static int calculateGlowStreak(
    Map<String, List<String>> logs, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    var cursor = DateTime(today.year, today.month, today.day);
    final todayDone = (logs[dateKey(cursor)] ?? const []).isNotEmpty;
    if (!todayDone) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    var streak = 0;
    while (true) {
      final completed = logs[dateKey(cursor)] ?? const [];
      if (completed.isEmpty) break;
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }
}

/// 100% On-Device Local Storage for the user's AM/PM routine plan & calendar checkmarks.
class RoutineStorage {
  static const String _stepsKey = 'skinai_routine_steps_v1';
  static const String _logsKey = 'skinai_routine_daily_logs_v1';

  static Future<List<RoutineStepItem>?> loadSteps() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_stepsKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map>()
          .map((m) => RoutineStepItem.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveSteps(List<RoutineStepItem> steps) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _stepsKey,
      jsonEncode(steps.map((s) => s.toJson()).toList()),
    );
  }

  static Future<Map<String, List<String>>> loadLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_logsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final result = <String, List<String>>{};
      decoded.forEach((k, v) {
        if (v is List) {
          result[k.toString()] = v.map((e) => e.toString()).toList();
        }
      });
      return result;
    } catch (_) {
      return {};
    }
  }

  static Future<Map<String, List<String>>> toggleStepForDate({
    required DateTime date,
    required String stepId,
  }) async {
    final logs = await loadLogs();
    final key = RoutineScheduler.dateKey(date);
    final list = List<String>.from(logs[key] ?? const []);
    if (list.contains(stepId)) {
      list.remove(stepId);
    } else {
      list.add(stepId);
    }
    if (list.isEmpty) {
      logs.remove(key);
    } else {
      logs[key] = list;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_logsKey, jsonEncode(logs));
    return logs;
  }

  /// Adds a user-chosen Watsons product directly into the right AM/PM slot(s).
  /// Returns `'am'`, `'pm'`, or `'both'`.
  static Future<String> addProductToRoutine({
    required Product product,
    required List<Product> allProducts,
    Map<String, dynamic>? answers,
    String? aiSkinType,
    double? aiConfidence,
    String? ageGroup,
  }) async {
    var steps = await loadSteps();
    final hasAnalysis = answers != null || aiSkinType != null;
    steps ??= hasAnalysis
        ? RoutineScheduler.buildAutoRoutine(
            products: allProducts,
            answers: answers,
            aiSkinType: aiSkinType,
            aiConfidence: aiConfidence,
            ageGroup: ageGroup,
          )
        : RoutineScheduler.emptyBasicBlueprint();

    final slot = RoutineScheduler.inferSlotType(product);
    final period = RoutineScheduler.inferPeriodForProduct(product);

    final updated = steps.map((step) {
      final slotMatch = step.slotType == slot;
      final periodMatch = period == 'both' || step.period == period;
      if (slotMatch && periodMatch) {
        return step.withProduct(product);
      }
      return step;
    }).toList();

    await saveSteps(updated);
    return period;
  }

  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_stepsKey);
    await prefs.remove(_logsKey);
  }
}
