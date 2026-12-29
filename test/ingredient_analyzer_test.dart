import 'package:flutter_test/flutter_test.dart';
import 'package:skinai_app/models/product.dart';
import 'package:skinai_app/services/ingredient_analyzer.dart';

void main() {
  group('IngredientAnalyzer', () {
    test('Detects hero actives and distinguishes fatty vs drying alcohols', () {
      const product = Product(
        id: 'T1',
        name: 'Barrier Calming Serum',
        brand: 'Skin Atelier Lab',
        category: 'Serum',
        sourceUrl: '',
        ingredients: [
          ProductIngredient(
            order: 1,
            name: 'Aqua',
            functions: 'Solvent',
            isSourceChecked: true,
          ),
          ProductIngredient(
            order: 2,
            name: 'Niacinamide',
            functions: 'Smoothing; Skin conditioning',
            isSourceChecked: true,
          ),
          ProductIngredient(
            order: 3,
            name: 'Centella Asiatica Extract',
            functions: 'Soothing',
            isSourceChecked: true,
          ),
          ProductIngredient(
            order: 4,
            name: 'Cetearyl Alcohol',
            functions: 'Emollient',
            isSourceChecked: true,
          ),
        ],
      );

      final report = IngredientAnalyzer.analyze(
        product,
        skinType: 'Combination',
        sensitivity: 'Often',
      );

      expect(report.totalCount, 4);
      expect(report.verifiedCount, 4);
      expect(report.keyActives.map((a) => a.id), containsAll(['niacinamide', 'centella']));
      // Cetearyl alcohol is a fatty alcohol (emollient), so no drying-alcohol watch-out.
      expect(report.watchOuts, isEmpty);
      expect(report.suitabilityScore, greaterThanOrEqualTo(85));
    });

    test('Flags fragrance and drying alcohol for sensitive skin', () {
      const product = Product(
        id: 'T2',
        name: 'Astringent Splash',
        brand: 'Skin Atelier Lab',
        category: 'Toner',
        sourceUrl: '',
        ingredients: [
          ProductIngredient(order: 1, name: 'Aqua', functions: 'Solvent'),
          ProductIngredient(order: 2, name: 'Alcohol Denat.', functions: 'Solvent'),
          ProductIngredient(order: 3, name: 'Parfum', functions: 'Fragrance'),
        ],
      );

      final report = IngredientAnalyzer.analyze(
        product,
        skinType: 'Dry',
        sensitivity: 'Often',
      );

      expect(report.watchOuts.length, 2);
      expect(
        report.watchOuts.map((w) => w.tag),
        containsAll(['Alcohol', 'Fragrance']),
      );
      expect(report.suitabilityScore, lessThan(70));
    });
  });
}
