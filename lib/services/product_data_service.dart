import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/product.dart';

class RetailerCatalogueInfo {
  final String sourceKey; // 'watsons' | 'partner_demo' | 'custom'
  final String retailerName;
  final String subtitleEn;
  final String subtitleMs;
  final int productCount;

  const RetailerCatalogueInfo({
    required this.sourceKey,
    required this.retailerName,
    required this.subtitleEn,
    required this.subtitleMs,
    required this.productCount,
  });

  bool get isDefaultWatsons => sourceKey == 'watsons';
}

/// Loads the active skincare product catalogue (default: Watsons Malaysia 1,162
/// products). Supports Module 2b "Replaceable Retailer Catalogue" so any
/// skincare retailer or local brand can swap in their own JSON catalogue.
class ProductDataService {
  static const String _catalogPath =
      'assets/data/skinai_watsons_catalog_v1.json';
  static const String _sourcePrefKey = 'skinai_active_catalogue_source_v1';
  static const String _customJsonPrefKey = 'skinai_custom_catalogue_json_v1';
  static const String _customNamePrefKey = 'skinai_custom_catalogue_name_v1';

  static const String sourceWatsons = 'watsons';
  static const String sourcePartnerDemo = 'partner_demo';
  static const String sourceCustom = 'custom';

  // In-memory cache so the 4.2 MB Watsons JSON (1,174+ facial products) is
  // decoded ONCE per app session instead of re-parsing on every tab switch.
  static List<Product>? _cachedWatsonsAll;
  static List<Product>? _cachedWatsonsFacial;

  static void clearCache() {
    _cachedWatsonsAll = null;
    _cachedWatsonsFacial = null;
  }

  static const String sampleCustomJsonTemplate = '''{
  "retailer": "My Skincare Store",
  "products": [
    {
      "id": "my_01",
      "brand": "THE RAW",
      "name": "Rough & Bumpy Ceramide Cleanser 100ml",
      "category": "Cleanser",
      "productSize": "100ml",
      "priceRM": 39.90,
      "listedSkinType": "Oily, Combination, Sensitive",
      "listedConcerns": "Acne, Redness, Pores",
      "ingredients": ["Water", "Glycerin", "Salicylic Acid", "Ceramide NP", "Niacinamide", "Panthenol"]
    },
    {
      "id": "my_02",
      "brand": "ZARZOU",
      "name": "Brightening & Hydrating Facial Serum 30ml",
      "category": "Serum",
      "productSize": "30ml",
      "priceRM": 59.00,
      "listedSkinType": "All skin types, Dry, Combination",
      "listedConcerns": "Dark spots, Dullness, Dryness",
      "ingredients": ["Water", "Hyaluronic Acid", "Arbutin", "Ascorbyl Glucoside", "Centella Asiatica Extract"]
    }
  ]
}''';

  Future<String> _getActiveSourceKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_sourcePrefKey) ?? sourceWatsons;
    } catch (_) {
      return sourceWatsons;
    }
  }

  Future<RetailerCatalogueInfo> getActiveCatalogueInfo() async {
    final source = await _getActiveSourceKey();
    final products = await loadProducts();
    if (source == sourcePartnerDemo) {
      return RetailerCatalogueInfo(
        sourceKey: sourcePartnerDemo,
        retailerName: 'Clean Botanical Boutique MY',
        subtitleEn: 'Built-in B2B partner demo catalogue',
        subtitleMs: 'Katalog demo rakan kongsi B2B terbina dalam',
        productCount: products.length,
      );
    }
    if (source == sourceCustom) {
      String customName = 'Custom Retailer';
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getString(_customNamePrefKey)?.trim();
        if (saved != null && saved.isNotEmpty) customName = saved;
      } catch (_) {}
      return RetailerCatalogueInfo(
        sourceKey: sourceCustom,
        retailerName: customName,
        subtitleEn: 'Imported custom JSON retailer catalogue',
        subtitleMs: 'Katalog JSON peruncit tersuai yang diimport',
        productCount: products.length,
      );
    }
    return RetailerCatalogueInfo(
      sourceKey: sourceWatsons,
      retailerName: 'Watsons Malaysia',
      subtitleEn: 'Default retail skincare catalogue',
      subtitleMs: 'Katalog runcit penjagaan kulit asal',
      productCount: products.length,
    );
  }

  static Future<void> useWatsonsDefault() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sourcePrefKey, sourceWatsons);
  }

  static Future<void> usePartnerDemo() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sourcePrefKey, sourcePartnerDemo);
  }

  /// Validates and imports a custom retailer JSON catalogue (either a root
  /// object `{"retailer": "...", "products": [...]}` or a direct JSON array).
  /// Returns the parsed product count.
  Future<int> importCustomJson(
    String rawJson, {
    String? retailerName,
  }) async {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Please paste a valid JSON catalogue.');
    }

    final decoded = jsonDecode(trimmed);
    String resolvedName = (retailerName ?? '').trim();
    List<dynamic> rawList;

    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map) {
      final map = Map<String, dynamic>.from(decoded);
      if (resolvedName.isEmpty) {
        resolvedName = _stringFrom(
          map,
          const ['retailer', 'store', 'name', 'brand'],
        );
      }
      final items = map['products'];
      if (items is! List) {
        throw const FormatException(
          'JSON object must include a "products" array.',
        );
      }
      rawList = items;
    } else {
      throw const FormatException(
        'JSON must be an array of products or an object with "products".',
      );
    }

    final parsed = _parseProductList(rawList, includeNonFacial: true);
    if (parsed.isEmpty) {
      throw const FormatException(
        'No valid products found. Each item needs at least a "name".',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_customJsonPrefKey, trimmed);
    await prefs.setString(
      _customNamePrefKey,
      resolvedName.isEmpty ? 'Custom Retailer' : resolvedName,
    );
    await prefs.setString(_sourcePrefKey, sourceCustom);
    return parsed.length;
  }

  Future<List<Product>> loadProducts({
    bool includeNonFacial = false,
  }) async {
    final source = await _getActiveSourceKey();

    if (source == sourcePartnerDemo) {
      return _parseProductList(
        _partnerDemoRawProducts,
        includeNonFacial: includeNonFacial,
      );
    }

    if (source == sourceCustom) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final rawCustom = prefs.getString(_customJsonPrefKey);
        if (rawCustom != null && rawCustom.trim().isNotEmpty) {
          final decoded = jsonDecode(rawCustom);
          final list = decoded is List
              ? decoded
              : (decoded is Map ? decoded['products'] : null);
          if (list is List) {
            final customProducts = _parseProductList(
              list,
              includeNonFacial: includeNonFacial,
            );
            if (customProducts.isNotEmpty) return customProducts;
          }
        }
      } catch (_) {
        // Fall through cleanly to default Watsons catalogue if custom JSON is corrupted
      }
    }

    if (includeNonFacial && _cachedWatsonsAll != null) {
      return _cachedWatsonsAll!;
    }
    if (!includeNonFacial && _cachedWatsonsFacial != null) {
      return _cachedWatsonsFacial!;
    }

    final jsonString = await rootBundle.loadString(_catalogPath);
    final decoded = jsonDecode(jsonString);

    if (decoded is! Map) {
      throw const FormatException(
        'The Skin Atelier product catalogue root must be a JSON object.',
      );
    }

    final rawProducts = decoded['products'];
    if (rawProducts is! List) {
      throw const FormatException(
        'The Skin Atelier catalogue does not contain a products list.',
      );
    }

    final allParsed = _parseProductList(
      rawProducts,
      includeNonFacial: true,
    );
    _cachedWatsonsAll = List<Product>.unmodifiable(allParsed);
    _cachedWatsonsFacial = List<Product>.unmodifiable(
      allParsed.where((p) => p.isFacialProduct),
    );
    return includeNonFacial ? _cachedWatsonsAll! : _cachedWatsonsFacial!;
  }

  List<Product> _parseProductList(
    List<dynamic> rawProducts, {
    required bool includeNonFacial,
  }) {
    final products = <Product>[];
    var autoIdx = 1;

    for (final rawProduct in rawProducts) {
      if (rawProduct is! Map) continue;
      final map = Map<String, dynamic>.from(rawProduct);
      final product = _parseProduct(map, fallbackId: 'custom_$autoIdx');
      autoIdx++;

      if (product.id.isEmpty || product.name.isEmpty) continue;
      if (!includeNonFacial && !product.isFacialProduct) continue;
      products.add(product);
    }

    return products;
  }

  Product _parseProduct(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    final ingredients = <ProductIngredient>[];
    final rawIngredients = data['ingredients'];

    if (rawIngredients is List) {
      var orderCounter = 1;
      for (final rawIngredient in rawIngredients) {
        if (rawIngredient is String) {
          final clean = rawIngredient.trim();
          if (clean.isEmpty) continue;
          ingredients.add(
            ProductIngredient(
              order: orderCounter++,
              name: clean,
              searchKey: clean.toLowerCase(),
              functions: '',
              classificationMethod: 'custom_list',
              classificationConfidence: 'listed',
              requiresManualReview: false,
              isSourceChecked: false,
              verificationStatus: 'retailer_supplied',
              verificationUrl: '',
              normalizedFunctionGroups: '',
            ),
          );
          continue;
        }
        if (rawIngredient is! Map) continue;
        final item = Map<String, dynamic>.from(rawIngredient);

        final preliminary = _stringFrom(
          item,
          const ['preliminary_functions', 'preliminaryFunctions'],
        );
        final verified = _stringFrom(
          item,
          const ['verified_functions', 'verifiedFunctions'],
        );
        final functions = _firstNonEmpty([
          _stringFrom(item, const ['functions']),
          verified,
          preliminary,
        ]);

        final confidence = _stringFrom(item, const [
          'classificationConfidence',
          'classification_confidence',
          'verification_status',
          'verificationStatus',
        ]);

        final manualReview = _hasAnyKey(item, const [
          'requiresManualReview',
          'requires_manual_review',
        ])
            ? _boolFrom(item, const [
                'requiresManualReview',
                'requires_manual_review',
              ])
            : _needsManualReview(functions, confidence);

        ingredients.add(ProductIngredient(
          order: _intFrom(item, const ['order']) > 0
              ? _intFrom(item, const ['order'])
              : orderCounter++,
          name: _stringFrom(item, const ['name', 'ingredient_name_as_captured']),
          searchKey: _stringFrom(item, const ['searchKey', 'search_key']),
          functions: functions,
          classificationMethod: _stringFrom(
            item,
            const ['classificationMethod', 'classification_method'],
          ),
          classificationConfidence: confidence,
          requiresManualReview: manualReview,
          isSourceChecked: _boolFrom(item, const [
            'isSourceChecked',
            'function_source_checked',
          ]),
          verificationStatus: _stringFrom(item, const [
            'verificationStatus',
            'verification_status',
          ]),
          verificationUrl: _stringFrom(item, const [
            'verificationUrl',
            'verification_url',
          ]),
          normalizedFunctionGroups: _stringFrom(item, const [
            'normalizedFunctionGroups',
            'normalized_function_groups',
          ]),
        ));
      }
    }

    final name = _stringFrom(data, const ['name', 'product_name']);
    final rawCategory = _stringFrom(data, const ['category']);
    final categories = _categoriesFrom(data, rawCategory.isEmpty ? 'Serum' : rawCategory);
    final price = _numberFrom(data, const [
      'priceRM',
      'price_rm_current',
      'price_current_rm',
      'price',
    ]);
    final regularPrice = _numberFrom(data, const [
      'regularPriceRM',
      'price_rm_regular',
      'price_regular_rm',
    ]);

    final facialKeys = const [
      'isFacialProduct',
      'is_face_product',
      'facial_product',
    ];
    final isFacial = _hasAnyKey(data, facialKeys)
        ? _boolFrom(data, facialKeys)
        : !_looksNonFacial(name, rawCategory);

    final idVal = _stringFrom(data, const ['id', 'product_id']);
    final brandVal = _stringFrom(data, const ['brand']);

    return Product(
      id: idVal.isNotEmpty ? idVal : fallbackId,
      name: name,
      brand: brandVal.isNotEmpty ? brandVal : 'House Brand',
      category: categories.isNotEmpty ? categories.first : 'Skincare',
      categories: categories,
      productSize: _stringFrom(data, const ['productSize', 'product_size', 'size']),
      priceRM: price,
      regularPriceRM: regularPrice,
      price: price == null ? 'TBA' : price.toStringAsFixed(2),
      sourceUrl: _stringFrom(data, const ['sourceUrl', 'source_url']),
      imageUrl: _stringFrom(data, const ['imageUrl', 'image_url']),
      listedSkinType: _stringFrom(
        data,
        const ['listedSkinType', 'skin_type_as_listed', 'skinType'],
      ),
      listedConcerns: _stringFrom(
        data,
        const ['listedConcerns', 'skin_concerns_as_listed', 'concerns'],
      ),
      description: _stringFrom(
        data,
        const ['description', 'product_description'],
      ),
      howToUse: _stringFrom(data, const ['howToUse', 'how_to_use']),
      warnings: _stringFrom(data, const ['warnings']),
      dataStatus: _stringFrom(data, const ['dataStatus', 'data_status']),
      retrievedDate: _stringFrom(
        data,
        const ['retrievedDate', 'retrieved_date', 'price_retrieved_date'],
      ),
      isFacialProduct: isFacial,
      ingredients: ingredients,
    );
  }

  List<String> _categoriesFrom(
    Map<String, dynamic> data,
    String rawCategory,
  ) {
    final raw = data['categories'] ?? data['category_tags'];
    if (raw is List) {
      return raw
          .map((v) => _normaliseCategory(v.toString()))
          .where((v) => v.isNotEmpty)
          .toSet()
          .toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return raw
          .split(RegExp(r'[/;|]'))
          .map(_normaliseCategory)
          .where((v) => v.isNotEmpty)
          .toSet()
          .toList();
    }
    return rawCategory
        .split(RegExp(r'[/;|]'))
        .map(_normaliseCategory)
        .where((v) => v.isNotEmpty)
        .toSet()
        .toList();
  }

  String _normaliseCategory(String value) {
    final cleaned = value.trim();
    if (cleaned.toLowerCase() == 'moisturizer') return 'Moisturiser';
    return cleaned;
  }

  bool _looksNonFacial(String name, String category) {
    final value = '$name $category'.toLowerCase();
    return value.contains('body lotion') ||
        value.contains('body wash') ||
        value.contains('body cream') ||
        value.contains('hand cream');
  }

  bool _needsManualReview(String functions, String confidence) {
    final value = '$functions $confidence'.toLowerCase();
    return value.contains('unclassified') ||
        value.contains('manual review') ||
        value.contains('pending external source check') ||
        value.contains('low confidence');
  }

  String _stringFrom(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value != null) return value.toString().trim();
    }
    return '';
  }

  String _firstNonEmpty(List<String> values) {
    for (final value in values) {
      if (value.trim().isNotEmpty) return value.trim();
    }
    return '';
  }

  double? _numberFrom(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is num) return value.toDouble();
      if (value is String) {
        final parsed = double.tryParse(value.trim());
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  int _intFrom(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is int) return value;
      if (value is num) return value.toInt();
    }
    return 0;
  }

  bool _boolFrom(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is bool) return value;
      if (value is num) return value != 0;
      if (value is String) {
        final normal = value.toLowerCase().trim();
        if (normal == 'true' || normal == '1' || normal == 'yes') return true;
        if (normal == 'false' || normal == '0' || normal == 'no') return false;
      }
    }
    return false;
  }

  bool _hasAnyKey(Map<String, dynamic> data, List<String> keys) {
    return keys.any(data.containsKey);
  }

  /// Built-in 12-item Partner Demo Catalogue for live B2B commercialization demos.
  static const List<Map<String, dynamic>> _partnerDemoRawProducts = [
    {
      'id': 'partner_01',
      'brand': 'THE RAW',
      'name': 'Hydrating Ceramide Gel Cleanser 100ml',
      'category': 'Cleanser',
      'productSize': '100ml',
      'priceRM': 35.90,
      'listedSkinType': 'Dry, Normal, Combination, Sensitive',
      'listedConcerns': 'Dryness, Redness, Sensitive barrier',
      'description': 'Low-pH fragrance-free cleanser with ceramides and glycerin.',
      'ingredients': ['Water', 'Glycerin', 'Cocamidopropyl Betaine', 'Ceramide NP', 'Panthenol', 'Allantoin'],
    },
    {
      'id': 'partner_02',
      'brand': 'THE RAW',
      'name': 'Salicylic Acid 2% Acne Foaming Wash 100ml',
      'category': 'Cleanser',
      'productSize': '100ml',
      'priceRM': 39.90,
      'listedSkinType': 'Oily, Combination',
      'listedConcerns': 'Acne, Pores, Oiliness',
      'description': 'BHA cleanser designed to unclog pores and reduce breakouts.',
      'ingredients': ['Water', 'Salicylic Acid', 'Niacinamide', 'Glycerin', 'Centella Asiatica Extract'],
    },
    {
      'id': 'partner_03',
      'brand': 'KAYMAN BEAUTY',
      'name': 'Rosa Glow Treatment Essence Toner 120ml',
      'category': 'Toner',
      'productSize': '120ml',
      'priceRM': 79.00,
      'listedSkinType': 'All skin types, Combination, Dry',
      'listedConcerns': 'Dark spots, Dullness, Uneven tone',
      'description': 'Alpha arbutin brightening essence toner for post-acne marks.',
      'ingredients': ['Water', 'Alpha-Arbutin', 'Glycerin', 'Betaine', 'Panthenol'],
    },
    {
      'id': 'partner_04',
      'brand': 'BOUGAS BEAUTY',
      'name': 'Calming Centella Soothing Toner 100ml',
      'category': 'Toner',
      'productSize': '100ml',
      'priceRM': 49.00,
      'listedSkinType': 'Sensitive, Oily, Combination',
      'listedConcerns': 'Redness, Acne, Irritation',
      'description': 'Alcohol-free calming toner rich in cica and madecassoside.',
      'ingredients': ['Water', 'Centella Asiatica Extract', 'Madecassoside', 'Sodium Hyaluronate', 'Allantoin'],
    },
    {
      'id': 'partner_05',
      'brand': 'ZARZOU',
      'name': 'Repairing & Soothing Cica Serum 30ml',
      'category': 'Serum',
      'productSize': '30ml',
      'priceRM': 59.00,
      'listedSkinType': 'Oily, Combination, Sensitive',
      'listedConcerns': 'Acne, Redness, Post-blemish marks',
      'description': 'Niacinamide and centella serum to calm redness and blemishes.',
      'ingredients': ['Water', 'Niacinamide', 'Centella Asiatica Extract', 'Rosehip Seed Oil', 'Panthenol'],
    },
    {
      'id': 'partner_06',
      'brand': 'ZARZOU',
      'name': 'Brightening & Hydrating Vitamin C Serum 30ml',
      'category': 'Serum',
      'productSize': '30ml',
      'priceRM': 59.00,
      'listedSkinType': 'Dry, Normal, Combination',
      'listedConcerns': 'Dark spots, Dullness, Dryness',
      'description': 'Gentle vitamin C + arbutin serum for radiant even skin tone.',
      'ingredients': ['Water', 'Hyaluronic Acid', 'Alpha-Arbutin', 'Ascorbyl Glucoside', 'Glycerin'],
    },
    {
      'id': 'partner_07',
      'brand': 'THE RAW',
      'name': 'Niacinamide 5% + Zinc Oil Control Serum 30ml',
      'category': 'Serum',
      'productSize': '30ml',
      'priceRM': 42.90,
      'listedSkinType': 'Oily, Combination',
      'listedConcerns': 'Acne, Oiliness, Pores, Dark spots',
      'description': 'Balances excess sebum and visibly refines enlarged pores.',
      'ingredients': ['Water', 'Niacinamide', 'Zinc PCA', 'Butylene Glycol', 'Allantoin'],
    },
    {
      'id': 'partner_08',
      'brand': 'HYGR',
      'name': 'Barrier Ceramide Cloud Moisturiser 50ml',
      'category': 'Moisturiser',
      'productSize': '50ml',
      'priceRM': 54.00,
      'listedSkinType': 'Dry, Sensitive, Normal',
      'listedConcerns': 'Dryness, Redness, Flaky skin',
      'description': 'Rich yet breathable ceramide cream for deep barrier repair.',
      'ingredients': ['Water', 'Squalane', 'Ceramide NP', 'Ceramide EOP', 'Glycerin', 'Panthenol', 'Cholesterol'],
    },
    {
      'id': 'partner_09',
      'brand': 'THE RAW',
      'name': 'Weightless Centella Water Gel Cream 50ml',
      'category': 'Moisturiser',
      'productSize': '50ml',
      'priceRM': 45.90,
      'listedSkinType': 'Oily, Combination, Sensitive',
      'listedConcerns': 'Oiliness, Acne, Redness',
      'description': 'Oil-free cooling gel moisturiser built for Malaysian humidity.',
      'ingredients': ['Water', 'Glycerin', 'Centella Asiatica Extract', 'Niacinamide', 'Sodium Hyaluronate', 'Panthenol'],
    },
    {
      'id': 'partner_10',
      'brand': 'KAYMAN BEAUTY',
      'name': 'Suntella UV Milk SPF 50+ PA++++ 50ml',
      'category': 'Sunscreen',
      'productSize': '50ml',
      'priceRM': 69.00,
      'listedSkinType': 'All skin types, Oily, Sensitive',
      'listedConcerns': 'Dark spots, Redness, Sun protection',
      'description': 'Zero white-cast calming sunscreen with centella and ceramides.',
      'ingredients': ['Water', 'Ethylhexyl Triazone', 'Centella Asiatica Extract', 'Ceramide NP', 'Niacinamide', 'Glycerin'],
    },
    {
      'id': 'partner_11',
      'brand': 'BOUGAS BEAUTY',
      'name': 'Daily Dewy Hydrating Sunscreen SPF 50 50ml',
      'category': 'Sunscreen',
      'productSize': '50ml',
      'priceRM': 65.00,
      'listedSkinType': 'Dry, Normal, Combination',
      'listedConcerns': 'Dryness, Dark spots, Anti-aging',
      'description': 'Lightweight hydrating UV filter that layers cleanly under makeup.',
      'ingredients': ['Water', 'Dibutyl Adipate', 'Sodium Hyaluronate', 'Tocopherol', 'Panthenol'],
    },
    {
      'id': 'partner_12',
      'brand': 'HYGR',
      'name': 'Overnight Mugwort & Cica Calming Mask 60ml',
      'category': 'Mask',
      'productSize': '60ml',
      'priceRM': 49.00,
      'listedSkinType': 'All skin types, Sensitive, Combination',
      'listedConcerns': 'Redness, Acne, Dryness',
      'description': 'Soothing overnight gel mask to calm visibly stressed skin.',
      'ingredients': ['Water', 'Artemisia Vulgaris Extract', 'Centella Asiatica Extract', 'Panthenol', 'Glycerin', 'Allantoin'],
    },
  ];
}
