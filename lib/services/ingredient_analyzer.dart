import '../models/product.dart';

enum WatchOutSeverity { high, medium, info }

class ActiveConflict {
  final String titleEn;
  final String titleMs;
  final String detailEn;
  final String detailMs;
  final WatchOutSeverity severity;

  const ActiveConflict({
    required this.titleEn,
    required this.titleMs,
    required this.detailEn,
    required this.detailMs,
    required this.severity,
  });
}

class KeyActiveHit {
  final String id;
  final String displayName;
  final String matchedIngredient;
  final String benefitEn;
  final String benefitMs;
  final List<String> suitedSkinTypes;
  final List<String> targetConcerns;

  const KeyActiveHit({
    required this.id,
    required this.displayName,
    required this.matchedIngredient,
    required this.benefitEn,
    required this.benefitMs,
    required this.suitedSkinTypes,
    required this.targetConcerns,
  });
}

class WatchOutHit {
  final String tag; // 'Fragrance', 'Alcohol', 'Essential oils', 'Comedogenic', 'Potent active'
  final String categoryEn;
  final String categoryMs;
  final String ingredientName;
  final String reasonEn;
  final String reasonMs;
  final WatchOutSeverity severity;

  const WatchOutHit({
    required this.tag,
    required this.categoryEn,
    required this.categoryMs,
    required this.ingredientName,
    required this.reasonEn,
    required this.reasonMs,
    required this.severity,
  });
}

class FunctionGroupCount {
  final String groupEn;
  final String groupMs;
  final int count;

  const FunctionGroupCount({
    required this.groupEn,
    required this.groupMs,
    required this.count,
  });
}

class ClassifiedIngredient {
  final ProductIngredient ingredient;
  final String groupEn;
  final String groupMs;
  final KeyActiveHit? keyActive;
  final WatchOutHit? watchOut;
  final bool isVerified;

  const ClassifiedIngredient({
    required this.ingredient,
    required this.groupEn,
    required this.groupMs,
    this.keyActive,
    this.watchOut,
    required this.isVerified,
  });
}

class IngredientReport {
  final int totalCount;
  final int verifiedCount;
  final int unverifiedCount;
  final int suitabilityScore;
  final List<FunctionGroupCount> functionGroups;
  final List<KeyActiveHit> keyActives;
  final List<WatchOutHit> watchOuts;
  final List<ClassifiedIngredient> classifiedIngredients;

  const IngredientReport({
    required this.totalCount,
    required this.verifiedCount,
    required this.unverifiedCount,
    required this.suitabilityScore,
    required this.functionGroups,
    required this.keyActives,
    required this.watchOuts,
    required this.classifiedIngredients,
  });

  double get verifiedPercent =>
      totalCount == 0 ? 0 : (verifiedCount / totalCount) * 100;
}

class _ActiveSpec {
  final String id;
  final String displayName;
  final List<String> keywords;
  final String benefitEn;
  final String benefitMs;
  final List<String> suitedSkinTypes;
  final List<String> targetConcerns;

  const _ActiveSpec({
    required this.id,
    required this.displayName,
    required this.keywords,
    required this.benefitEn,
    required this.benefitMs,
    required this.suitedSkinTypes,
    required this.targetConcerns,
  });
}

class FoodAllergyGroup {
  final String id;
  final String labelEn;
  final String labelMs;
  final List<String> userTriggers; // EN + BM keywords the user might pick or type
  final List<String> inciDerivatives; // Cosmetic INCI terms derived from this food/plant
  final String reasonEn;
  final String reasonMs;

  const FoodAllergyGroup({
    required this.id,
    required this.labelEn,
    required this.labelMs,
    required this.userTriggers,
    required this.inciDerivatives,
    required this.reasonEn,
    required this.reasonMs,
  });
}

/// Pure-Dart cosmetic ingredient decoder for Ingredient Analysis,
/// Product Comparison, Bottle Scanner, and RecommendationService v2.
class IngredientAnalyzer {
  /// Food & botanical cross-reactivity dictionary mapping user allergies
  /// (EN & BM) to real cosmetic INCI derivatives (e.g., Seafood -> Salmon PDRN/Sodium DNA).
  static const List<FoodAllergyGroup> foodAllergyGroups = [
    FoodAllergyGroup(
      id: 'seafood',
      labelEn: 'Seafood / Fish',
      labelMs: 'Makanan Laut / Ikan',
      userTriggers: [
        'seafood',
        'fish',
        'marine',
        'salmon',
        'ikan',
        'udang',
        'ketam',
        'sotong',
        'makanan laut',
        'pdrn',
      ],
      inciDerivatives: [
        'sodium dna',
        'pdrn',
        'salmon',
        'fish collagen',
        'marine collagen',
        'hydrolyzed collagen',
        'soluble collagen',
        'caviar',
        'chitosan',
        'algae',
        'kelp',
        'laminaria',
        'fucus',
        'spirulina',
        'seaweed',
        'pearl',
        'conchiolin',
        'chondrus crispus',
        'carrageenan',
        'squalene',
      ],
      reasonEn:
          'Marine or fish-derived cosmetic ingredient (e.g. salmon DNA/PDRN, marine collagen, or algae). Avoid if you have a seafood/fish allergy and verify with a doctor.',
      reasonMs:
          'Ramuan kosmetik terbitan ikan atau marin (cth. DNA salmon/PDRN, kolagen marin, atau rumpai laut). Elakkan jika anda alah makanan laut/ikan dan rujuk doktor.',
    ),
    FoodAllergyGroup(
      id: 'nuts',
      labelEn: 'Nuts / Tree Nuts',
      labelMs: 'Kacang / Kekacang',
      userTriggers: [
        'nut',
        'nuts',
        'tree nut',
        'peanut',
        'almond',
        'kacang',
        'kekacang',
        'badam',
        'walnut',
        'macadamia',
        'shea',
      ],
      inciDerivatives: [
        'prunus amygdalus',
        'sweet almond',
        'almond',
        'arachis hypogaea',
        'peanut',
        'macadamia',
        'butyrospermum parkii',
        'shea butter',
        'argania spinosa',
        'argan',
        'juglans regia',
        'walnut',
        'corylus avellana',
        'hazelnut',
        'bertholletia',
        'pistacia',
        'cocos nucifera',
        'coconut',
        'aleurites',
        'calophyllum',
      ],
      reasonEn:
          'Nut or tree-nut derived oil/butter (e.g. almond, peanut, macadamia, shea, or argan). Avoid if you have nut allergies and confirm with a doctor.',
      reasonMs:
          'Minyak atau mentega terbitan kekacang (cth. badam, kacang tanah, macadamia, shea, atau argan). Elakkan jika anda alah kacang dan rujuk doktor.',
    ),
    FoodAllergyGroup(
      id: 'bee',
      labelEn: 'Bee / Honey',
      labelMs: 'Madu / Propolis',
      userTriggers: [
        'bee',
        'honey',
        'propolis',
        'madu',
        'lebah',
        'beeswax',
        'royal jelly',
      ],
      inciDerivatives: [
        'propolis',
        'honey',
        'mel extract',
        'cera alba',
        'beeswax',
        'royal jelly',
        'bee venom',
      ],
      reasonEn:
          'Bee-derived ingredient (propolis, honey, beeswax, or royal jelly) that can trigger bee/pollen allergies.',
      reasonMs:
          'Bahan terbitan lebah (propolis, madu, lilin lebah, atau royal jelly) yang boleh mencetuskan alahan lebah/madu.',
    ),
    FoodAllergyGroup(
      id: 'snail',
      labelEn: 'Snail / Shellfish',
      labelMs: 'Siput / Kerang',
      userTriggers: [
        'snail',
        'siput',
        'shellfish',
        'kerang',
        'mollusk',
        'mucin',
        'dust mite',
      ],
      inciDerivatives: [
        'snail secretion',
        'snail mucin',
        'helix aspersa',
        'chitosan',
        'glucosamine',
      ],
      reasonEn:
          'Snail mucin / mollusk-derived ingredient that can cross-react with shellfish or dust-mite allergies.',
      reasonMs:
          'Bahan terbitan siput/moluska yang boleh bertindak balas silang dengan alahan kerang-kerangan atau hama debu.',
    ),
    FoodAllergyGroup(
      id: 'soy',
      labelEn: 'Soy / Legumes',
      labelMs: 'Soya',
      userTriggers: ['soy', 'soya', 'soybean', 'kacang soya', 'legume'],
      inciDerivatives: [
        'glycine soja',
        'soybean',
        'soy isoflavones',
        'hydrolyzed soy',
        'natto',
      ],
      reasonEn:
          'Soybean-derived extract or oil. Avoid if you react to soy or legumes.',
      reasonMs:
          'Ekstrak atau minyak terbitan kacang soya. Elakkan jika anda alah kepada soya.',
    ),
    FoodAllergyGroup(
      id: 'wheat',
      labelEn: 'Wheat / Oat / Gluten',
      labelMs: 'Gandum / Oat',
      userTriggers: ['wheat', 'gluten', 'gandum', 'oat', 'barley'],
      inciDerivatives: [
        'triticum vulgare',
        'wheat',
        'avena sativa',
        'oat',
        'hordeum vulgare',
        'barley',
      ],
      reasonEn:
          'Grain-derived extract or protein (wheat, oat, or barley). Avoid if you have grain/gluten sensitivity.',
      reasonMs:
          'Ekstrak atau protein terbitan bijirin (gandum, oat, atau barli). Elakkan jika anda sensitif kepada gandum/oat.',
    ),
    FoodAllergyGroup(
      id: 'dairy',
      labelEn: 'Dairy / Milk',
      labelMs: 'Tenusu / Susu',
      userTriggers: ['dairy', 'milk', 'susu', 'tenusu', 'lactose', 'whey'],
      inciDerivatives: [
        'milk protein',
        'goat milk',
        'milk extract',
        'whey',
        'casein',
        'yogurt',
        'lactose',
        'colostrum',
      ],
      reasonEn:
          'Milk or dairy-derived protein/extract. Avoid if you have dairy allergies.',
      reasonMs:
          'Protein atau ekstrak terbitan susu/tenusu. Elakkan jika anda alah kepada tenusu.',
    ),
  ];
  static const List<String> _fattyAlcohols = [
    'cetyl alcohol',
    'stearyl alcohol',
    'cetearyl alcohol',
    'behenyl alcohol',
    'arachidyl alcohol',
    'myristyl alcohol',
    'lauryl alcohol',
    'brassica alcohol',
    'batyl alcohol',
    'oleyl alcohol',
    'isostearyl alcohol',
    'octyldodecanol',
  ];

  static const List<_ActiveSpec> _activeSpecs = [
    _ActiveSpec(
      id: 'niacinamide',
      displayName: 'Niacinamide (Vitamin B3)',
      keywords: ['niacinamide', 'nicotinamide'],
      benefitEn:
          'Balances excess sebum, refines visible pores and strengthens skin barrier.',
      benefitMs:
          'Mengawal minyak berlebihan, mengecilkan penampakan pori dan menguatkan penghadang kulit.',
      suitedSkinTypes: ['Oily', 'Combination', 'Normal', 'Dry'],
      targetConcerns: [
        'visible pores',
        'oiliness / shine',
        'acne',
        'uneven skin appearance',
        'pigmentation',
        'redness',
      ],
    ),
    _ActiveSpec(
      id: 'hyaluronic_acid',
      displayName: 'Hyaluronic Acid',
      keywords: [
        'hyaluronic acid',
        'sodium hyaluronate',
        'hydrolyzed hyaluronic',
        'sodium acetylated hyaluronate',
      ],
      benefitEn:
          'Draws multi-level water hydration into dehydrated skin without heaviness.',
      benefitMs:
          'Menarik lembapan mendalam ke dalam kulit tanpa rasa berat atau melekit.',
      suitedSkinTypes: ['Dry', 'Combination', 'Normal', 'Oily'],
      targetConcerns: ['dry-looking areas', 'uneven skin appearance'],
    ),
    _ActiveSpec(
      id: 'ceramide',
      displayName: 'Ceramides',
      keywords: [
        'ceramide np',
        'ceramide ap',
        'ceramide eop',
        'ceramide ns',
        'ceramide ng',
        'ceramide',
      ],
      benefitEn:
          'Replenishes essential skin lipids to repair dryness and reduce sensitivity.',
      benefitMs:
          'Menggantikan lipid semula jadi kulit untuk memulihkan kekeringan dan kurangkan sensitiviti.',
      suitedSkinTypes: ['Dry', 'Combination', 'Normal'],
      targetConcerns: ['dry-looking areas', 'redness'],
    ),
    _ActiveSpec(
      id: 'salicylic_acid',
      displayName: 'Salicylic Acid (BHA)',
      keywords: ['salicylic acid', 'betaine salicylate', 'capryloyl salicylic'],
      benefitEn:
          'Oil-soluble exfoliant that unclogs pores, clears blackheads and calms breakouts.',
      benefitMs:
          'Pengelupas larut minyak yang membersihkan pori tersumbat, bintik hitam dan jerawat.',
      suitedSkinTypes: ['Oily', 'Combination'],
      targetConcerns: [
        'acne',
        'blackheads',
        'visible pores',
        'oiliness / shine',
      ],
    ),
    _ActiveSpec(
      id: 'aha',
      displayName: 'AHA (Alpha Hydroxy Acid)',
      keywords: [
        'glycolic acid',
        'lactic acid',
        'mandelic acid',
      ],
      benefitEn:
          'Gently resurfaces rough, bumpy texture for smoother and brighter skin.',
      benefitMs:
          'Melicinkan tekstur kulit kasar atau berbiji supaya lebih halus dan sekata.',
      suitedSkinTypes: ['Normal', 'Combination', 'Dry', 'Oily'],
      targetConcerns: ['uneven skin appearance', 'pigmentation'],
    ),
    _ActiveSpec(
      id: 'retinoid',
      displayName: 'Retinoid (Vitamin A)',
      keywords: [
        'retinol',
        'retinal',
        'retinyl palmitate',
        'hydroxypinacolone retinoate',
      ],
      benefitEn:
          'Accelerates skin renewal to refine pores, texture and post-blemish marks.',
      benefitMs:
          'Mempercepat pembaharuan sel untuk menghaluskan pori, tekstur dan kesan parut.',
      suitedSkinTypes: ['Oily', 'Combination', 'Normal'],
      targetConcerns: [
        'uneven skin appearance',
        'visible pores',
        'acne',
        'pigmentation',
      ],
    ),
    _ActiveSpec(
      id: 'vitamin_c',
      displayName: 'Vitamin C',
      keywords: [
        'ascorbic acid',
        '3-o-ethyl ascorbic',
        'ethyl ascorbic',
        'ascorbyl glucoside',
        'sodium ascorbyl phosphate',
        'magnesium ascorbyl phosphate',
        'ascorbyl tetraisopalmitate',
      ],
      benefitEn:
          'Antioxidant brightener that evens out dull tone and defends against UV stress.',
      benefitMs:
          'Antioksidan pencerah yang menyekatakan tona kusam dan melindungi daripada radikal bebas.',
      suitedSkinTypes: ['Normal', 'Combination', 'Dry', 'Oily'],
      targetConcerns: ['pigmentation', 'uneven skin appearance'],
    ),
    _ActiveSpec(
      id: 'centella',
      displayName: 'Centella Asiatica (Cica)',
      keywords: [
        'centella asiatica',
        'madecassoside',
        'asiaticoside',
        'madecassic acid',
        'asiatic acid',
      ],
      benefitEn:
          'Calms redness, irritation and reactive flare-ups while supporting barrier healing.',
      benefitMs:
          'Meredakan kemerahan, pedih dan iritasi sambil mempercepat pemulihan kulit.',
      suitedSkinTypes: ['Dry', 'Combination', 'Normal', 'Oily'],
      targetConcerns: ['redness', 'acne'],
    ),
    _ActiveSpec(
      id: 'panthenol',
      displayName: 'Panthenol (Pro-Vitamin B5)',
      keywords: ['panthenol'],
      benefitEn:
          'Deeply soothes tight, irritated skin and locks in lasting softness.',
      benefitMs:
          'Menenangkan kulit tegang atau merengsa dan mengekalkan kelembutan.',
      suitedSkinTypes: ['Dry', 'Combination', 'Normal', 'Oily'],
      targetConcerns: ['dry-looking areas', 'redness'],
    ),
    _ActiveSpec(
      id: 'allantoin',
      displayName: 'Allantoin',
      keywords: ['allantoin'],
      benefitEn:
          'Comforting skin-protector that softens rough patches and reduces stinging.',
      benefitMs:
          'Melembutkan bahagian kulit kasar dan mengurangkan rasa pedih.',
      suitedSkinTypes: ['Dry', 'Combination', 'Normal', 'Oily'],
      targetConcerns: ['redness', 'dry-looking areas'],
    ),
    _ActiveSpec(
      id: 'zinc_pca',
      displayName: 'Zinc PCA',
      keywords: ['zinc pca', 'zinc gluconate'],
      benefitEn:
          'Regulates T-zone shine and helps keep blemish-prone pores calm.',
      benefitMs:
          'Mengawal kilatan minyak di zon-T dan membantu menenangkan kulit berjerawat.',
      suitedSkinTypes: ['Oily', 'Combination'],
      targetConcerns: ['oiliness / shine', 'acne', 'visible pores'],
    ),
    _ActiveSpec(
      id: 'tea_tree',
      displayName: 'Tea Tree (Melaleuca)',
      keywords: ['melaleuca alternifolia', 'tea tree'],
      benefitEn:
          'Botanical purifier that targets blemishes and congested spots.',
      benefitMs:
          'Ekstrak semula jadi yang membantu merawat jerawat dan pori tersumbat.',
      suitedSkinTypes: ['Oily', 'Combination'],
      targetConcerns: ['acne', 'oiliness / shine'],
    ),
    _ActiveSpec(
      id: 'azelaic',
      displayName: 'Azelaic Acid',
      keywords: ['azelaic acid', 'potassium azeloyl diglycinate'],
      benefitEn:
          'Calms redness, decongests bumps and fades uneven marks gently.',
      benefitMs:
          'Mengurangkan kemerahan, biji halus dan tona tidak sekata secara lembut.',
      suitedSkinTypes: ['Oily', 'Combination', 'Normal'],
      targetConcerns: ['redness', 'acne', 'uneven skin appearance', 'pigmentation'],
    ),
    _ActiveSpec(
      id: 'arbutin',
      displayName: 'Alpha-Arbutin',
      keywords: ['alpha-arbutin', 'arbutin'],
      benefitEn: 'Targets dark spots and uneven tone without harsh irritation.',
      benefitMs: 'Memudarkan bintik gelap dan tona tidak sekata secara lembut.',
      suitedSkinTypes: ['Normal', 'Combination', 'Dry', 'Oily'],
      targetConcerns: ['pigmentation', 'uneven skin appearance'],
    ),
    _ActiveSpec(
      id: 'tranexamic',
      displayName: 'Tranexamic Acid',
      keywords: ['tranexamic acid'],
      benefitEn: 'Helps fade stubborn discoloration and post-acne marks.',
      benefitMs: 'Membantu memudarkan parut gelap dan pigmentasi degil.',
      suitedSkinTypes: ['Normal', 'Combination', 'Dry', 'Oily'],
      targetConcerns: ['pigmentation', 'uneven skin appearance'],
    ),
    _ActiveSpec(
      id: 'peptides',
      displayName: 'Peptides',
      keywords: [
        'palmitoyl tripeptide',
        'palmitoyl tetrapeptide',
        'palmitoyl pentapeptide',
        'acetyl hexapeptide',
        'copper tripeptide',
        'oligopeptide',
      ],
      benefitEn: 'Supports skin bounce, smoothness and barrier resilience.',
      benefitMs: 'Menyokong keanjalan, kehalusan dan daya tahan kulit.',
      suitedSkinTypes: ['Dry', 'Normal', 'Combination'],
      targetConcerns: ['uneven skin appearance', 'dry-looking areas'],
    ),
    _ActiveSpec(
      id: 'squalane',
      displayName: 'Squalane',
      keywords: ['squalane'],
      benefitEn:
          'Weightless skin-identical emollient that seals moisture without clogging pores.',
      benefitMs:
          'Pelembap ringan seakan lipid kulit yang mengunci lembapan tanpa menyumbat pori.',
      suitedSkinTypes: ['Dry', 'Combination', 'Normal'],
      targetConcerns: ['dry-looking areas'],
    ),
    _ActiveSpec(
      id: 'urea',
      displayName: 'Urea',
      keywords: ['hydroxyethyl urea', 'urea'],
      benefitEn:
          'Hydrates and gently softens dry, flaky patches (excludes preservative ureas).',
      benefitMs:
          'Melembapkan dan melembutkan kawasan kulit kering atau mengelupas.',
      suitedSkinTypes: ['Dry', 'Combination', 'Normal'],
      targetConcerns: ['dry-looking areas', 'uneven skin appearance'],
    ),
  ];

  static const List<String> _essentialOilTerms = [
    'limonene',
    'linalool',
    'citral',
    'geraniol',
    'eugenol',
    'citronellol',
    'farnesol',
    'coumarin',
    'benzyl salicylate',
    'hexyl cinnamal',
    'lavandula',
    'lavender oil',
    'citrus aurantium',
    'citrus limon',
    'eucalyptus globulus',
    'mentha piperita',
    'peppermint oil',
    'rosemary leaf oil',
    'rosmarinus officinalis leaf oil',
  ];

  static const List<String> _comedogenicTerms = [
    'isopropyl myristate',
    'isopropyl palmitate',
    'ethylhexyl palmitate',
    'myristyl myristate',
    'cocos nucifera oil',
    'coconut oil',
    'theobroma cacao seed butter',
    'cocoa butter',
    'lanolin',
    'acetylated lanolin',
  ];

  static IngredientReport analyze(
    Product product, {
    String? skinType,
    String? sensitivity,
    List<String> avoidList = const [],
    String? ageGroup,
  }) {
    final items = product.ingredients;
    final classified = <ClassifiedIngredient>[];
    final activesById = <String, KeyActiveHit>{};
    final watchOuts = <WatchOutHit>[];
    final groupCounter = <String, int>{};
    final groupMsMap = <String, String>{};

    var verifiedCount = 0;

    for (final ing in items) {
      final lowerName =
          '${ing.name} ${ing.searchKey}'.toLowerCase().trim();
      final lowerFunc =
          '${ing.functions} ${ing.normalizedFunctionGroups}'.toLowerCase();

      final isVerified = ing.isSourceChecked && !ing.requiresManualReview;
      if (isVerified) verifiedCount++;

      final activeHit = _detectActive(ing.name, lowerName);
      if (activeHit != null && !activesById.containsKey(activeHit.id)) {
        activesById[activeHit.id] = activeHit;
      }

      final watchOut = _detectWatchOut(
        ing.name,
        lowerName,
        lowerFunc,
        skinType: skinType,
        sensitivity: sensitivity,
        ageGroup: ageGroup,
        avoidList: avoidList,
      );
      if (watchOut != null) {
        watchOuts.add(watchOut);
      }

      final group = _classifyGroup(lowerName, lowerFunc, activeHit != null);
      groupCounter[group.en] = (groupCounter[group.en] ?? 0) + 1;
      groupMsMap[group.en] = group.ms;

      classified.add(
        ClassifiedIngredient(
          ingredient: ing,
          groupEn: group.en,
          groupMs: group.ms,
          keyActive: activeHit,
          watchOut: watchOut,
          isVerified: isVerified,
        ),
      );
    }

    final functionGroups = groupCounter.entries
        .map(
          (e) => FunctionGroupCount(
            groupEn: e.key,
            groupMs: groupMsMap[e.key] ?? e.key,
            count: e.value,
          ),
        )
        .toList()
      ..sort((a, b) => b.count.compareTo(a.count));

    final keyActives = activesById.values.toList();
    final suitability = _calculateSuitability(
      totalCount: items.length,
      keyActives: keyActives,
      watchOuts: watchOuts,
      skinType: skinType,
      sensitivity: sensitivity,
      avoidList: avoidList,
    );

    return IngredientReport(
      totalCount: items.length,
      verifiedCount: verifiedCount,
      unverifiedCount: items.length - verifiedCount,
      suitabilityScore: suitability,
      functionGroups: functionGroups,
      keyActives: keyActives,
      watchOuts: watchOuts,
      classifiedIngredients: classified,
    );
  }

  /// Parses raw INCI text from a live bottle OCR scan or user paste and
  /// produces a complete IngredientReport using the exact same decoder.
  static IngredientReport analyzeRawInciText(
    String rawText, {
    String? skinType,
    String? sensitivity,
    List<String> avoidList = const [],
    String? ageGroup,
  }) {
    final tokens = parseRawInciTokens(rawText);
    final ingredients = <ProductIngredient>[];
    for (int i = 0; i < tokens.length; i++) {
      final name = tokens[i];
      ingredients.add(
        ProductIngredient(
          order: i + 1,
          name: name,
          searchKey: name.toLowerCase(),
          functions: '',
          normalizedFunctionGroups: '',
          verificationStatus: 'Live Bottle Scan',
          isSourceChecked: false,
          requiresManualReview: false,
        ),
      );
    }

    final synthetic = Product(
      id: 'LIVE-OCR',
      name: 'Scanned Bottle',
      brand: 'Live Label',
      category: 'Skincare',
      productSize: '',
      priceRM: null,
      regularPriceRM: null,
      listedSkinType: 'For all',
      listedConcerns: '',
      description: '',
      howToUse: '',
      warnings: '',
      sourceUrl: '',
      isFacialProduct: true,
      ingredients: ingredients,
    );

    return analyze(
      synthetic,
      skinType: skinType,
      sensitivity: sensitivity,
      avoidList: avoidList,
      ageGroup: ageGroup,
    );
  }

  /// Extracts clean ingredient names from OCR text or pasted bottle labels.
  static List<String> parseRawInciTokens(String rawText) {
    var cleaned = rawText.replaceAll('\r', ' ').replaceAll('\n', ', ');
    final headerMatch = RegExp(
      r'(ingredients?|ramuan|kandungan)\s*[:\-]\s*',
      caseSensitive: false,
    ).firstMatch(cleaned);
    if (headerMatch != null) {
      cleaned = cleaned.substring(headerMatch.end);
    }

    final parts = cleaned.split(RegExp(r'[,;•·|]+'));
    final seen = <String>{};
    final out = <String>[];
    for (var part in parts) {
      part = part.replaceAll(RegExp(r'\s+'), ' ').trim();
      part = part.replaceAll(RegExp(r'^[\.\-\*\(\)]+|[\.\-\*]+$'), '').trim();
      if (part.length < 2 || part.length > 65) continue;
      if (RegExp(r'^\d+([.,]\d+)?%?$').hasMatch(part)) continue;
      final key = part.toLowerCase();
      if (seen.add(key)) {
        out.add(part);
      }
    }
    return out;
  }

  /// Detects potential active-ingredient conflicts when layering or comparing
  /// 2-3 products in the same skincare routine.
  static List<ActiveConflict> detectConflicts(List<Product> products) {
    if (products.length < 2) return const [];

    bool hasId(IngredientReport r, String id) =>
        r.keyActives.any((a) => a.id == id);

    final reports = products.map((p) => analyze(p)).toList();
    final retinolProducts = <String>[];
    final ahaProducts = <String>[];
    final bhaProducts = <String>[];
    final vitCProducts = <String>[];

    for (int i = 0; i < products.length; i++) {
      final r = reports[i];
      final label = '${products[i].brand} ${products[i].name}';
      if (hasId(r, 'retinoid')) retinolProducts.add(label);
      if (hasId(r, 'aha')) ahaProducts.add(label);
      if (hasId(r, 'salicylic_acid')) bhaProducts.add(label);
      if (hasId(r, 'vitamin_c')) vitCProducts.add(label);
    }

    final conflicts = <ActiveConflict>[];

    if (retinolProducts.isNotEmpty &&
        (ahaProducts.isNotEmpty || bhaProducts.isNotEmpty)) {
      conflicts.add(
        const ActiveConflict(
          titleEn: 'Retinoid + Exfoliating Acid (AHA/BHA)',
          titleMs: 'Retinoid + Asid Pengelupas (AHA/BHA)',
          detailEn:
              'Layering Retinol with AHA/BHA in the same routine can over-exfoliate and irritate the skin barrier. Use on alternate nights.',
          detailMs:
              'Menggunakan Retinol bersama AHA/BHA dalam rutin yang sama boleh merengsakan lapisan kulit. Selang-selikan pada malam berbeza.',
          severity: WatchOutSeverity.high,
        ),
      );
    }

    if (retinolProducts.isNotEmpty && vitCProducts.isNotEmpty) {
      conflicts.add(
        const ActiveConflict(
          titleEn: 'Retinoid + Vitamin C Separation Tip',
          titleMs: 'Tip Pengasingan Retinoid + Vitamin C',
          detailEn:
              'Using Vitamin C in the morning (with SPF) and Retinol at night maximizes benefits while reducing stinging.',
          detailMs:
              'Gunakan Vitamin C pada waktu pagi (bersama pelindung UV) dan Retinol pada waktu malam untuk kesan terbaik tanpa pedih.',
          severity: WatchOutSeverity.medium,
        ),
      );
    }

    if (ahaProducts.isNotEmpty && bhaProducts.isNotEmpty) {
      conflicts.add(
        const ActiveConflict(
          titleEn: 'Multiple Exfoliating Acids (AHA + BHA)',
          titleMs: 'Gabungan Asid Pengelupas (AHA + BHA)',
          detailEn:
              'Combining separate AHA and BHA products frequently may dry out sensitive skin. Limit to 2–3 nights per week.',
          detailMs:
              'Menggabungkan produk AHA dan BHA secara kerap boleh mengeringkan kulit sensitif. Hadkan kepada 2–3 malam seminggu.',
          severity: WatchOutSeverity.medium,
        ),
      );
    }

    return conflicts;
  }

  static KeyActiveHit? _detectActive(String rawName, String lowerName) {
    // Exclude diazolidinyl urea / imidazolidinyl urea from moisturizing Urea.
    final isPreservativeUrea = lowerName.contains('diazolidinyl urea') ||
        lowerName.contains('imidazolidinyl urea');

    for (final spec in _activeSpecs) {
      if (spec.id == 'urea' && isPreservativeUrea) continue;
      for (final kw in spec.keywords) {
        if (lowerName.contains(kw)) {
          return KeyActiveHit(
            id: spec.id,
            displayName: spec.displayName,
            matchedIngredient: rawName,
            benefitEn: spec.benefitEn,
            benefitMs: spec.benefitMs,
            suitedSkinTypes: spec.suitedSkinTypes,
            targetConcerns: spec.targetConcerns,
          );
        }
      }
    }
    return null;
  }

  static bool _isFattyAlcohol(String lowerName) {
    return _fattyAlcohols.any(lowerName.contains);
  }

  static bool _isDryingAlcohol(String lowerName) {
    if (_isFattyAlcohol(lowerName)) return false;
    if (lowerName.contains('benzyl alcohol') ||
        lowerName.contains('phenethyl alcohol') ||
        lowerName.contains('polyvinyl alcohol') ||
        lowerName.contains('cinnamyl alcohol') ||
        lowerName.contains('anise alcohol')) {
      return false;
    }
    if (lowerName.contains('alcohol denat') ||
        lowerName.contains('sd alcohol') ||
        lowerName.contains('isopropyl alcohol') ||
        lowerName.contains('denatured alcohol')) {
      return true;
    }
    final tokens = lowerName
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.isNotEmpty)
        .toList();
    return (tokens.length <= 2 &&
        (tokens.contains('alcohol') || tokens.contains('ethanol')));
  }

  static WatchOutHit? _detectWatchOut(
    String rawName,
    String lowerName,
    String lowerFunc, {
    String? skinType,
    String? sensitivity,
    String? ageGroup,
    List<String> avoidList = const [],
  }) {
    final isSensitive =
        sensitivity == 'Often' || sensitivity == 'Sometimes';
    final normalizedSkin = (skinType ?? '').toLowerCase();
    final isTeen = ageGroup == 'under_18';

    // 0. Personal Allergy & Food/Botanical Cross-Reactivity Check (highest priority)
    for (final rawAvoid in avoidList) {
      final avoid = rawAvoid.toLowerCase().trim();
      if (avoid.length < 3) continue;
      if (avoid == 'none' || avoid == 'no preference' || avoid == 'not sure') {
        continue;
      }

      // 0a. Food / Botanical cross-reactivity mapping (e.g. Seafood -> Sodium DNA/PDRN, Nuts -> Almond/Shea)
      for (final group in foodAllergyGroups) {
        final userMatchesGroup =
            avoid == group.labelEn.toLowerCase() ||
            avoid == group.labelMs.toLowerCase() ||
            group.userTriggers.any((t) => avoid.contains(t));
        if (!userMatchesGroup) continue;
        final hitDerivative = group.inciDerivatives.any(
          (d) => lowerName.contains(d),
        );
        if (hitDerivative) {
          return WatchOutHit(
            tag: 'Food allergy',
            categoryEn: 'Food / Botanical Allergy (${group.labelEn})',
            categoryMs: 'Amaran Alahan Makanan (${group.labelMs})',
            ingredientName: rawName,
            reasonEn: group.reasonEn,
            reasonMs: group.reasonMs,
            severity: WatchOutSeverity.high,
          );
        }
      }

      // 0b. Direct skincare / custom chemical avoid check
      final hitGenericFragrance = (avoid.contains('fragrance') || avoid.contains('parfum')) &&
          (lowerName.contains('fragrance') || lowerName.contains('parfum'));
      final hitGenericAlcohol = avoid.contains('alcohol') && _isDryingAlcohol(lowerName);
      final hitGenericEssential =
          avoid.contains('essential') && _essentialOilTerms.any(lowerName.contains);
      final hitGenericParaben = avoid.contains('paraben') && lowerName.contains('paraben');
      final hitGenericSilicone = avoid.contains('silicone') &&
          (lowerName.contains('dimethicone') ||
              lowerName.contains('cyclopentasiloxane') ||
              lowerName.contains('siloxane'));
      final hitGenericSulfate = avoid.contains('sulfate') &&
          (lowerName.contains('sodium lauryl sulfate') ||
              lowerName.contains('sodium laureth sulfate'));
      final hitDirect = lowerName.contains(avoid);

      if (hitDirect ||
          hitGenericFragrance ||
          hitGenericAlcohol ||
          hitGenericEssential ||
          hitGenericParaben ||
          hitGenericSilicone ||
          hitGenericSulfate) {
        return WatchOutHit(
          tag: 'Personal avoid',
          categoryEn: 'Personal Avoid Alert: ${rawAvoid.trim()}',
          categoryMs: 'Amaran Alergi / Elak Peribadi: ${rawAvoid.trim()}',
          ingredientName: rawName,
          reasonEn:
              'Matches "$rawAvoid" on your personal avoid/allergy list. Skip this product or consult a dermatologist.',
          reasonMs:
              'Sepadan dengan "$rawAvoid" dalam senarai alergi/elak peribadi anda. Elakkan produk ini.',
          severity: WatchOutSeverity.high,
        );
      }
    }

    // Age-safe guardrail for teens / children (<18): block harsh Retinoids & flag strong acids.
    if (isTeen &&
        (lowerName.contains('retinol') ||
            lowerName.contains('retinal') ||
            lowerName.contains('retinyl') ||
            lowerName.contains('adapalene'))) {
      return WatchOutHit(
        tag: 'Age safety (<18)',
        categoryEn: 'Age Guardrail (<18): Retinoid',
        categoryMs: 'Amaran Umur (<18): Retinoid',
        ingredientName: rawName,
        reasonEn:
            'Retinoids are strong anti-aging actives generally not recommended for under-18 skin without dermatologist advice.',
        reasonMs:
            'Retinoid ialah bahan anti-penuaan kuat yang tidak digalakkan untuk umur bawah 18 tanpa nasihat doktor kulit.',
        severity: WatchOutSeverity.high,
      );
    }

    if (isTeen &&
        (lowerName.contains('glycolic acid') ||
            lowerName.contains('salicylic acid') ||
            lowerName.contains('lactic acid'))) {
      return WatchOutHit(
        tag: 'Age safety (<18)',
        categoryEn: 'Age Advisory (<18): Exfoliating Acid',
        categoryMs: 'Nasihat Umur (<18): Asid Pengelupas',
        ingredientName: rawName,
        reasonEn:
            'Strong exfoliating acids can irritate young skin barriers — start slowly and always wear sunscreen.',
        reasonMs:
            'Asid pengelupas kuat boleh merengsakan kulit remaja — mula secara perlahan dan sentiasa pakai pelindung UV.',
        severity: WatchOutSeverity.medium,
      );
    }

    if (_isDryingAlcohol(lowerName)) {
      final highRisk = isSensitive || normalizedSkin == 'dry';
      return WatchOutHit(
        tag: 'Alcohol',
        categoryEn: 'Drying Alcohol',
        categoryMs: 'Alkohol Pengering',
        ingredientName: rawName,
        reasonEn:
            'Helps lightweight dry-down, but can feel drying or stinging on dry/sensitive skin.',
        reasonMs:
            'Membantu tekstur cepat meresap, tetapi boleh mengeringkan atau memedihkan kulit kering/sensitif.',
        severity: highRisk ? WatchOutSeverity.high : WatchOutSeverity.medium,
      );
    }

    if (lowerName.contains('parfum') ||
        lowerName.contains('fragrance') ||
        (lowerFunc.contains('fragrance') &&
            !_essentialOilTerms.any(lowerName.contains) &&
            !lowerName.contains('algin'))) {
      // Note: COSMILE sometimes lists secondary 'fragrance' function on biopolymers like Algin;
      // only flag explicit fragrance/parfum or true perfuming agents.
      if (lowerName.contains('parfum') ||
          lowerName.contains('fragrance') ||
          lowerFunc.trim() == 'fragrance' ||
          lowerFunc.startsWith('fragrance;') ||
          lowerFunc.startsWith('perfuming')) {
        return WatchOutHit(
          tag: 'Fragrance',
          categoryEn: 'Added Fragrance',
          categoryMs: 'Pewangi Tambahan',
          ingredientName: rawName,
          reasonEn:
              'Common trigger for redness or stinging if your skin reacts easily.',
          reasonMs:
              'Pencetus biasa bagi kemerahan atau rasa pedih pada kulit sensitif.',
          severity:
              sensitivity == 'Often' ? WatchOutSeverity.high : WatchOutSeverity.medium,
        );
      }
    }

    if (_essentialOilTerms.any(lowerName.contains)) {
      return WatchOutHit(
        tag: 'Essential oils',
        categoryEn: 'Essential Oil / Allergen Component',
        categoryMs: 'Minyak Pati / Komponen Alergen',
        ingredientName: rawName,
        reasonEn:
            'Fragrant botanical component that may sensitise reactive skin.',
        reasonMs:
            'Komponen wangian tumbuhan yang boleh merengsakan kulit sensitif.',
        severity:
            sensitivity == 'Often' ? WatchOutSeverity.high : WatchOutSeverity.medium,
      );
    }

    if (_comedogenicTerms.any(lowerName.contains)) {
      final oilyOrCombo =
          normalizedSkin == 'oily' || normalizedSkin == 'combination';
      return WatchOutHit(
        tag: 'Comedogenic',
        categoryEn: 'Rich / Potentially Pore-Clogging',
        categoryMs: 'Kaya / Berpotensi Menyumbat Pori',
        ingredientName: rawName,
        reasonEn:
            'Rich emollient that nourishes dry skin, but may feel heavy on acne- or oil-prone zones.',
        reasonMs:
            'Emolien pekat yang bagus untuk kulit kering, tetapi mungkin berat bagi kulit berminyak/berjerawat.',
        severity:
            oilyOrCombo ? WatchOutSeverity.medium : WatchOutSeverity.info,
      );
    }

    if (sensitivity == 'Often' &&
        (lowerName.contains('retinol') ||
            lowerName.contains('retinal') ||
            lowerName.contains('glycolic acid') ||
            lowerName.contains('salicylic acid'))) {
      return WatchOutHit(
        tag: 'Potent active',
        categoryEn: 'Potent Active (Patch Test)',
        categoryMs: 'Bahan Aktif Kuat (Uji Dahulu)',
        ingredientName: rawName,
        reasonEn:
            'Effective active ingredient — introduce slowly if your skin stings easily.',
        reasonMs:
            'Bahan aktif berkesan — perkenalkan secara perlahan jika kulit mudah pedih.',
        severity: WatchOutSeverity.info,
      );
    }

    return null;
  }

  static ({String en, String ms}) _classifyGroup(
    String lowerName,
    String lowerFunc,
    bool isKeyActive,
  ) {
    if (lowerFunc.contains('uv filter') ||
        lowerFunc.contains('uv absorber') ||
        lowerFunc.contains('sunscreen') ||
        lowerName.contains('ethylhexyl methoxycinnamate') ||
        lowerName.contains('titanium dioxide') ||
        lowerName.contains('zinc oxide') ||
        lowerName.contains('butyl methoxydibenzoylmethane') ||
        lowerName.contains('ethylhexyl triazone') ||
        lowerName.contains('bis-ethylhexyloxyphenol')) {
      return (en: 'UV Filter', ms: 'Penapis UV');
    }
    if (lowerName.contains('salicylic acid') ||
        lowerName.contains('glycolic acid') ||
        lowerName.contains('lactic acid') ||
        lowerName.contains('mandelic acid') ||
        lowerName.contains('gluconolactone') ||
        lowerFunc.contains('exfoliant') ||
        lowerFunc.contains('keratolytic')) {
      return (en: 'Exfoliant', ms: 'Pengelupas Lembut');
    }
    if (lowerFunc.contains('soothing') ||
        lowerName.contains('centella') ||
        lowerName.contains('madecassoside') ||
        lowerName.contains('allantoin') ||
        lowerName.contains('panthenol') ||
        lowerName.contains('bisabolol') ||
        lowerName.contains('dipotassium glycyrrhizate')) {
      return (en: 'Soothing', ms: 'Penyenang Kulit');
    }
    if (isKeyActive) {
      return (en: 'Active / Treatment', ms: 'Bahan Aktif');
    }
    if (lowerFunc.contains('antioxidant') ||
        lowerName.contains('tocopherol') ||
        lowerName.contains('tocopheryl acetate')) {
      return (en: 'Antioxidant', ms: 'Antioksidan');
    }
    if (lowerFunc.contains('humectant') ||
        lowerName.contains('glycerin') ||
        lowerName.contains('butylene glycol') ||
        lowerName.contains('propanediol') ||
        lowerName.contains('pentylene glycol') ||
        lowerName.contains('1,2-hexanediol') ||
        lowerName.contains('hyaluronate') ||
        lowerName.contains('sorbitol') ||
        lowerName.contains('betaine') ||
        lowerName.contains('trehalose')) {
      return (en: 'Humectant', ms: 'Humektan');
    }
    if (lowerFunc.contains('occlusive') ||
        lowerName.contains('petrolatum') ||
        lowerName.contains('dimethicone') ||
        lowerName.contains('beeswax') ||
        lowerName.contains('paraffinum')) {
      return (en: 'Occlusive', ms: 'Oklusif');
    }
    if (lowerFunc.contains('emollient') ||
        _isFattyAlcohol(lowerName) ||
        lowerName.contains('triglyceride') ||
        lowerName.contains('squalane') ||
        lowerName.contains('ceramide') ||
        lowerName.contains('shea butter') ||
        lowerName.contains('butyrospermum')) {
      return (en: 'Emollient', ms: 'Emolien');
    }
    if (lowerFunc.contains('surfactant') ||
        lowerFunc.contains('cleansing') ||
        lowerFunc.contains('foaming') ||
        lowerName.contains('cocamidopropyl') ||
        lowerName.contains('sodium laureth') ||
        lowerName.contains('sodium cocoyl') ||
        lowerName.contains('decyl glucoside') ||
        lowerName.contains('lauryl glucoside')) {
      return (en: 'Cleansing / Surfactant', ms: 'Pencuci / Surfaktan');
    }
    if (lowerFunc.contains('preservative') ||
        lowerName.contains('phenoxyethanol') ||
        lowerName.contains('ethylhexylglycerin') ||
        lowerName.contains('chlorphenesin') ||
        lowerName.contains('sodium benzoate') ||
        lowerName.contains('potassium sorbate') ||
        lowerName.contains('methylparaben') ||
        lowerName.contains('propylparaben')) {
      return (en: 'Preservative', ms: 'Pengawet');
    }
    if (lowerName.contains('parfum') ||
        lowerName.contains('fragrance') ||
        _essentialOilTerms.any(lowerName.contains)) {
      return (en: 'Fragrance', ms: 'Pewangi');
    }
    if (lowerFunc.contains('solvent') ||
        lowerName == 'aqua' ||
        lowerName == 'water' ||
        lowerName.startsWith('aqua ') ||
        lowerName.startsWith('water ')) {
      return (en: 'Solvent / Base', ms: 'Pelarut / Asas');
    }
    return (en: 'Other / Stabiliser', ms: 'Penstabil / Lain');
  }

  static int _calculateSuitability({
    required int totalCount,
    required List<KeyActiveHit> keyActives,
    required List<WatchOutHit> watchOuts,
    String? skinType,
    String? sensitivity,
    List<String> avoidList = const [],
  }) {
    if (totalCount == 0) return 72;

    var score = 78;
    final normalizedSkin = (skinType ?? '').trim();
    final hasSkin = normalizedSkin.isNotEmpty &&
        normalizedSkin.toLowerCase() != 'not sure';

    var activeBonus = 0;
    for (final active in keyActives) {
      if (!hasSkin ||
          active.suitedSkinTypes.any(
            (s) => s.toLowerCase() == normalizedSkin.toLowerCase(),
          )) {
        activeBonus += 4;
      } else {
        activeBonus += 2;
      }
    }
    if (activeBonus > 16) activeBonus = 16;
    score += activeBonus;

    final avoidLower = avoidList.map((e) => e.toLowerCase()).toSet();

    for (final w in watchOuts) {
      if (avoidLower.contains(w.tag.toLowerCase())) {
        score -= 14;
        continue;
      }
      switch (w.severity) {
        case WatchOutSeverity.high:
          score -= 11;
          break;
        case WatchOutSeverity.medium:
          score -= 5;
          break;
        case WatchOutSeverity.info:
          score -= 2;
          break;
      }
    }

    if ((sensitivity == 'Often' || sensitivity == 'Sometimes') &&
        watchOuts.every((w) => w.severity == WatchOutSeverity.info)) {
      score += 4;
    }

    return score.clamp(25, 99);
  }
}
