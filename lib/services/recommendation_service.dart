import '../models/product.dart';
import 'ingredient_analyzer.dart';

class RecommendationService {
  /// Returns facial products ranked using questionnaire answers, ingredient
  /// formulation intelligence, and — when confidence is at least 80% — the
  /// selected AI-predicted skin type.
  ///
  /// Scores are heuristic catalogue- & formulation-match points, not
  /// probabilities or measurements of clinical effectiveness.
  static List<Product> recommendProducts({
    required List<Product> products,
    required Map<String, dynamic> answers,
    String? aiSkinType,
    double? aiConfidence,
    List<String> visualConcerns = const [],
  }) {
    final selectedCategories = _stringList(answers['productCategories']);
    final selectedConcerns = _stringList(answers['skinConcerns']);
    final avoidIngredients = _stringList(answers['avoidIngredients']);

    final budget = answers['budget']?.toString() ?? 'Not sure';
    final skinType = answers['skinType']?.toString() ?? 'Not sure';
    final sensitivity = answers['sensitivity']?.toString() ?? 'Not sure';
    final outdoorExposure =
        answers['outdoorExposure']?.toString() ?? 'Not sure';
    final sunscreenUse =
        answers['sunscreenOutdoorUse']?.toString() ?? 'Not sure';

    final routine = answers['skincareRoutine'] is Map
        ? Map<String, dynamic>.from(answers['skincareRoutine'] as Map)
        : <String, dynamic>{};

    final normalizedAiSkinType = aiSkinType?.trim() ?? '';
    final useAiScan = normalizedAiSkinType.isNotEmpty &&
        normalizedAiSkinType.toLowerCase() != 'not sure' &&
        (aiConfidence ?? 0) >= 80;

    final activeConcerns = selectedConcerns
        .where((c) => c.toLowerCase() != 'no particular concern')
        .toList();

    final normalizedActive =
        activeConcerns.map((c) => c.toLowerCase()).toSet();
    final extraVisualConcerns = visualConcerns
        .where(
          (c) =>
              c.trim().isNotEmpty &&
              !normalizedActive.contains(c.toLowerCase()),
        )
        .toList();

    // Calculate realistic upper-bound points for normalizing matchPercent.
    var maxPossible = 0;
    if (selectedCategories.isNotEmpty) maxPossible += 5;
    if (skinType.toLowerCase() != 'not sure') {
      maxPossible += 4;
    } else {
      maxPossible += 2;
    }
    if (useAiScan) maxPossible += 2;
    maxPossible += (activeConcerns.length.clamp(0, 3)) * 2;
    maxPossible += extraVisualConcerns.length.clamp(0, 3);
    if (sensitivity == 'Often' || sensitivity == 'Sometimes') {
      maxPossible += 4; // listing + clean-formula bonus
    }
    if (routine.values.any((v) => v.toString() == 'No') &&
        selectedCategories.isNotEmpty) {
      maxPossible += 2;
    }
    final sunscreenSelected = selectedCategories.any(
      (category) => _sameCategory(category, 'Sunscreen'),
    );
    if (sunscreenSelected) maxPossible += 3;
    maxPossible += 4; // ingredient active bonus
    if (maxPossible < 8) maxPossible = 8;

    final results = <Product>[];

    for (final product in products) {
      // Hard filter 1: facial products only.
      if (!product.isFacialProduct) continue;

      // Hard filter 2: selected product categories.
      if (selectedCategories.isNotEmpty &&
          !_matchesSelectedCategory(product, selectedCategories)) {
        continue;
      }

      // Hard filter 3: selected budget.
      if (!_matchesBudget(product, budget)) continue;

      final reasons = <String>[];
      var score = 0;

      // Selected category match: +5.
      if (selectedCategories.isNotEmpty &&
          _matchesSelectedCategory(product, selectedCategories)) {
        score += 5;
        reasons.add('Matches your selected product category');
      }

      // Listed skin type match: +4.
      final listedSkinType = product.listedSkinType.toLowerCase();
      final requestedSkinType = skinType.toLowerCase();

      if (requestedSkinType != 'not sure' &&
          requestedSkinType.isNotEmpty &&
          listedSkinType.contains(requestedSkinType)) {
        score += 4;
        reasons.add('Listed for $skinType skin');
      } else if (_isAllSkinTypes(listedSkinType)) {
        score += 2;
        reasons.add('Listed for all skin types');
      }

      // AI face-scan skin-type bonus (applied only when confidence >= 80%).
      if (useAiScan) {
        if (listedSkinType.contains(normalizedAiSkinType.toLowerCase())) {
          score += 2;
          reasons.add(
            'AI face scan: product listing includes '
            '$normalizedAiSkinType skin',
          );
        } else if (_isAllSkinTypes(listedSkinType)) {
          score += 1;
          reasons.add('AI face scan: product listing is for all skin types');
        }
      }

      // Selected skin concerns: +2 per matching concern.
      final productText = [
        product.name,
        product.listedConcerns,
        product.description,
      ].join(' ').toLowerCase();

      for (final concern in activeConcerns) {
        if (_matchesConcern(productText, concern)) {
          score += 2;
          reasons.add('Product listing mentions $concern');
        }
      }

      // Supporting visual scan cues (Redness, Acne, Dark spots): +1 each
      for (final cue in extraVisualConcerns) {
        if (_matchesConcern(productText, cue)) {
          score += 1;
          reasons.add('Visual scan cue: supports $cue');
        }
      }

      // Sensitivity wording: +2 for Often or Sometimes.
      if (sensitivity == 'Often' || sensitivity == 'Sometimes') {
        if (_mentionsSensitiveSkin(productText)) {
          score += 2;
          reasons.add('Listing mentions sensitive skin');
        }
      }

      // Existing routine: +2 if the user does not use a selected category.
      for (final entry in routine.entries) {
        final category = entry.key.toString();
        final answer = entry.value.toString();

        if (answer == 'No' &&
            selectedCategories.any(
              (selected) => _sameCategory(selected, category),
            ) &&
            _productMatchesCategory(product, category)) {
          score += 2;
          reasons.add('May fill a gap in your $category routine');
          break;
        }
      }

      // Lifestyle bonuses apply only when sunscreen is selected.
      if (sunscreenSelected && _productMatchesCategory(product, 'Sunscreen')) {
        if (outdoorExposure == 'Often') {
          score += 2;
          reasons.add('Relevant to frequent outdoor exposure');
        } else if (outdoorExposure == 'Sometimes') {
          score += 1;
          reasons.add('Relevant to occasional outdoor exposure');
        }

        if (sunscreenUse == 'Never' || sunscreenUse == 'Rarely') {
          score += 3;
          reasons.add('Supports your outdoor sunscreen routine');
        } else if (sunscreenUse == 'Sometimes') {
          score += 1;
          reasons.add('May support more consistent sunscreen use');
        }
      }

      // Ingredient formulation intelligence (v2).
      if (product.ingredients.isNotEmpty) {
        final report = IngredientAnalyzer.analyze(
          product,
          skinType: skinType,
          sensitivity: sensitivity,
          avoidList: avoidIngredients,
        );

        // Reward hero actives targeting the user's concerns (+2 each, cap +6).
        var activePoints = 0;
        for (final active in report.keyActives) {
          String? matchedConcern;
          for (final concern in activeConcerns) {
            if (active.targetConcerns.contains(concern.toLowerCase())) {
              matchedConcern = concern;
              break;
            }
          }
          if (matchedConcern != null && activePoints < 6) {
            activePoints += 2;
            reasons.add(
              'Contains ${active.displayName} for ${matchedConcern.toLowerCase()}',
            );
          }
        }
        score += activePoints;

        // If no specific concern active hit yet, reward actives suited to skin type.
        if (activePoints == 0 &&
            requestedSkinType != 'not sure' &&
            requestedSkinType.isNotEmpty) {
          final suitedActives = report.keyActives
              .where(
                (a) => a.suitedSkinTypes.any(
                  (s) => s.toLowerCase() == requestedSkinType,
                ),
              )
              .toList();
          if (suitedActives.isNotEmpty) {
            score += 2;
            final names = suitedActives
                .take(2)
                .map((a) => a.displayName)
                .join(', ');
            reasons.add('Formulated with $names for $skinType skin');
          }
        }

        // Sensitivity & avoid-ingredient checks.
        final irritantTags = {'Fragrance', 'Alcohol', 'Essential oils'};
        final hasIrritant = report.watchOuts.any(
          (w) => irritantTags.contains(w.tag),
        );

        if (sensitivity == 'Often') {
          if (hasIrritant) {
            score -= 3;
          } else {
            score += 2;
            reasons.add(
              'Free from added fragrance, drying alcohol & essential oils',
            );
          }
        } else if (sensitivity == 'Sometimes') {
          if (hasIrritant) {
            score -= 1;
          } else {
            score += 1;
            reasons.add('Gentle formula without common fragrance/alcohol triggers');
          }
        }

        if (avoidIngredients.isNotEmpty) {
          final avoidedLower =
              avoidIngredients.map((e) => e.toLowerCase()).toSet();
          final violated = report.watchOuts
              .map((w) => w.tag)
              .toSet()
              .where((tag) => avoidedLower.contains(tag.toLowerCase()))
              .toList();
          if (violated.isNotEmpty) {
            score -= 4 * violated.length;
          }
          final allergyHits = report.watchOuts
              .where((w) => w.tag == 'Food allergy' || w.tag == 'Personal avoid')
              .length;
          if (allergyHits > 0) {
            score -= 8 * allergyHits;
          }
        }
      }

      final ratio = (score / maxPossible).clamp(0.0, 1.0);
      final matchPercent = score <= 0
          ? (42 + score * 3).clamp(15, 45)
          : (52 + (ratio * 46)).round().clamp(52, 98);

      results.add(
        product.copyWith(
          recommendationScore: score,
          matchPercent: matchPercent,
          recommendationReasons: reasons,
        ),
      );
    }

    // Sort by score, then price, then product name.
    results.sort((a, b) {
      final scoreComparison = b.recommendationScore.compareTo(
        a.recommendationScore,
      );

      if (scoreComparison != 0) return scoreComparison;

      if (a.priceRM != null && b.priceRM != null) {
        final priceComparison = a.priceRM!.compareTo(b.priceRM!);
        if (priceComparison != 0) return priceComparison;
      } else if (a.priceRM != null) {
        return -1;
      } else if (b.priceRM != null) {
        return 1;
      }

      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return results;
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) return [];

    return value
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  static bool _matchesSelectedCategory(
    Product product,
    List<String> selectedCategories,
  ) {
    return selectedCategories.any(
      (selected) => _productMatchesCategory(product, selected),
    );
  }

  static bool _productMatchesCategory(Product product, String category) {
    final productCategories = [product.category, ...product.categories];

    return productCategories.any((item) => _sameCategory(item, category));
  }

  static bool _sameCategory(String first, String second) {
    String normalize(String value) {
      final text = value.toLowerCase().trim();

      if (text == 'face wash' || text == 'facial wash') {
        return 'cleanser';
      }
      if (text == 'moisturizer') return 'moisturiser';

      return text;
    }

    return normalize(first) == normalize(second);
  }

  static bool _matchesBudget(Product product, String budget) {
    if (budget == 'Not sure' || budget.isEmpty) return true;

    final price = product.priceRM;

    // Unknown prices cannot pass a selected numeric budget.
    if (price == null) return false;

    switch (budget) {
      case 'Below RM30':
        return price < 30;
      case 'RM30 - RM60':
        return price >= 30 && price <= 60;
      case 'RM61 - RM100':
        return price >= 61 && price <= 100;
      case 'Above RM100':
        return price > 100;
      default:
        return true;
    }
  }

  static bool _isAllSkinTypes(String value) {
    return value.contains('for all') ||
        value.contains('all skin types') ||
        value.trim() == 'all';
  }

  static bool _matchesConcern(String productText, String concern) {
    final normalizedConcern = concern.toLowerCase();

    final aliases = <String, List<String>>{
      'visible pores': ['visible pores', 'pores'],
      'uneven skin appearance': [
        'uneven skin',
        'uneven skin tone',
        'uneven appearance',
      ],
      'oiliness / shine': [
        'oiliness',
        'oily skin',
        'excess oil',
        'shine',
        'sebum',
      ],
      'dry-looking areas': ['dry-looking', 'dry skin', 'dryness', 'hydration'],
      'blackheads': ['blackheads', 'black head'],
      'redness': ['redness', 'red skin'],
      'pigmentation': ['pigmentation', 'dark spots', 'dark spot'],
      'acne': ['acne', 'pimple', 'blemish'],
    };

    final terms = aliases[normalizedConcern] ?? [normalizedConcern];

    return terms.any((term) => productText.contains(term));
  }

  static bool _mentionsSensitiveSkin(String text) {
    return text.contains('sensitive skin') ||
        text.contains('suitable for sensitive') ||
        text.contains('for sensitive skin');
  }
}
