import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/product.dart';

/// Loads the Watsons Malaysia JSON catalogue from Flutter assets.
class ProductDataService {
  static const String _catalogPath =
      'assets/data/skinai_watsons_catalog_v1.json';

  Future<List<Product>> loadProducts({
    bool includeNonFacial = false,
  }) async {
    final jsonString = await rootBundle.loadString(_catalogPath);
    final decoded = jsonDecode(jsonString);

    if (decoded is! Map) {
      throw const FormatException(
        'The SkinAI product catalogue root must be a JSON object.',
      );
    }

    final rawProducts = decoded['products'];
    if (rawProducts is! List) {
      throw const FormatException(
        'The SkinAI catalogue does not contain a products list.',
      );
    }

    final products = <Product>[];

    for (final rawProduct in rawProducts) {
      if (rawProduct is! Map) continue;
      final product = _parseProduct(Map<String, dynamic>.from(rawProduct));

      if (product.id.isEmpty || product.name.isEmpty) continue;
      if (!includeNonFacial && !product.isFacialProduct) continue;
      products.add(product);
    }

    return products;
  }

  Product _parseProduct(Map<String, dynamic> data) {
    final ingredients = <ProductIngredient>[];
    final rawIngredients = data['ingredients'];

    if (rawIngredients is List) {
      for (final rawIngredient in rawIngredients) {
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
          order: _intFrom(item, const ['order']),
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
    final categories = _categoriesFrom(data, rawCategory);
    final price = _numberFrom(data, const [
      'priceRM',
      'price_rm_current',
      'price_current_rm',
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

    return Product(
      id: _stringFrom(data, const ['id', 'product_id']),
      name: name,
      brand: _stringFrom(data, const ['brand']),
      category: categories.isNotEmpty ? categories.first : rawCategory,
      categories: categories,
      productSize: _stringFrom(data, const ['productSize', 'product_size']),
      priceRM: price,
      regularPriceRM: regularPrice,
      price: price == null ? 'TBA' : price.toStringAsFixed(2),
      sourceUrl: _stringFrom(data, const ['sourceUrl', 'source_url']),
      imageUrl: _stringFrom(data, const ['imageUrl', 'image_url']),
      listedSkinType: _stringFrom(
        data,
        const ['listedSkinType', 'skin_type_as_listed'],
      ),
      listedConcerns: _stringFrom(
        data,
        const ['listedConcerns', 'skin_concerns_as_listed'],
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
}
