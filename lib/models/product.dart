class Product {
  final String id;
  final String name;
  final String brand;
  final String category;
  final List<String> categories;
  final String productSize;
  final double? priceRM;
  final double? regularPriceRM;
  final String price;
  final String sourceUrl;
  final String imageUrl;
  final String listedSkinType;
  final String listedConcerns;
  final String description;
  final String howToUse;
  final String warnings;
  final String dataStatus;
  final String retrievedDate;
  final bool isFacialProduct;
  final List<ProductIngredient> ingredients;

  // Populated by the recommendation engine.
  final int recommendationScore;
  final int matchPercent;
  final List<String> recommendationReasons;

  const Product({
    required this.id,
    required this.name,
    required this.brand,
    required this.category,
    this.categories = const [],
    this.productSize = '',
    this.priceRM,
    this.regularPriceRM,
    this.price = 'TBA',
    required this.sourceUrl,
    this.imageUrl = '',
    this.listedSkinType = '',
    this.listedConcerns = '',
    this.description = '',
    this.howToUse = '',
    this.warnings = '',
    this.dataStatus = '',
    this.retrievedDate = '',
    this.isFacialProduct = true,
    this.ingredients = const [],
    this.recommendationScore = 0,
    this.matchPercent = 0,
    this.recommendationReasons = const [],
  });

  bool get hasPrice => priceRM != null;

  Product copyWith({
    int? recommendationScore,
    int? matchPercent,
    List<String>? recommendationReasons,
  }) {
    return Product(
      id: id,
      name: name,
      brand: brand,
      category: category,
      categories: categories,
      productSize: productSize,
      priceRM: priceRM,
      regularPriceRM: regularPriceRM,
      price: price,
      sourceUrl: sourceUrl,
      imageUrl: imageUrl,
      listedSkinType: listedSkinType,
      listedConcerns: listedConcerns,
      description: description,
      howToUse: howToUse,
      warnings: warnings,
      dataStatus: dataStatus,
      retrievedDate: retrievedDate,
      isFacialProduct: isFacialProduct,
      ingredients: ingredients,
      recommendationScore: recommendationScore ?? this.recommendationScore,
      matchPercent: matchPercent ?? this.matchPercent,
      recommendationReasons:
          recommendationReasons ?? this.recommendationReasons,
    );
  }
}

class ProductIngredient {
  final int order;
  final String name;
  final String searchKey;
  final String functions;
  final String classificationMethod;
  final String classificationConfidence;
  final bool requiresManualReview;
  final bool isSourceChecked;
  final String verificationStatus;
  final String verificationUrl;
  final String normalizedFunctionGroups;

  const ProductIngredient({
    this.order = 0,
    required this.name,
    this.searchKey = '',
    this.functions = '',
    this.classificationMethod = '',
    this.classificationConfidence = '',
    this.requiresManualReview = false,
    this.isSourceChecked = false,
    this.verificationStatus = '',
    this.verificationUrl = '',
    this.normalizedFunctionGroups = '',
  });
}
