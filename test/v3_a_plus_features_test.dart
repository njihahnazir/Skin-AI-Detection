import 'package:flutter_test/flutter_test.dart';
import 'package:skinai_app/features/questionnaire/questionnaire_data.dart';
import 'package:skinai_app/models/product.dart';
import 'package:skinai_app/services/guest_profile_storage.dart';
import 'package:skinai_app/services/ingredient_analyzer.dart';
import 'package:skinai_app/services/passport_codec.dart';
import 'package:skinai_app/services/product_data_service.dart';
import 'package:skinai_app/services/skin_assistant_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Weighted Skin Quiz Scoring v2', () {
    test('strong combination match calculates >=60% confidence', () {
      final res = QuestionnaireData.assessSkinQuiz(
        afternoonFeel: 'Combination',
        cheekTexture: 'tiny_bumps',
        afterWashFeel: 'Combination',
        mainProblem: 'pimples_tzone',
        aircondEffect: 'Combination',
        poreLook: 'clogged_tzone',
        newProductReaction: 'Never',
        skinGoal: 'balance',
      );
      expect(res.skinType, 'Combination');
      expect(res.confidencePercent, greaterThanOrEqualTo(60));
      expect(res.confidenceBand, 'strong');
    });

    test('applies special Combination +2 bonus when Dry >= 3 and Oily >= 3', () {
      final res = QuestionnaireData.assessSkinQuiz(
        afternoonFeel: 'Oily',
        cheekTexture: 'rough_patches',
        afterWashFeel: 'Dry',
        mainProblem: 'dry_flaky',
        aircondEffect: 'Dry',
        poreLook: 'visible_all',
        newProductReaction: 'Sometimes_breakout',
        skinGoal: 'moisture',
      );
      expect(res.combinationBonusApplied, isTrue);
      expect(res.scores['Combination'], greaterThanOrEqualTo(2));
      expect(res.skinType, 'Dry');
      expect(res.confidenceBand, 'moderate');
    });

    test('deterministic tie-breaker prefers Q1 answer over alphabetical bias', () {
      final res = QuestionnaireData.assessSkinQuiz(
        afternoonFeel: 'Oily', // Q1 = Oily (+3)
        cheekTexture: null,
        afterWashFeel: 'Dry', // Q3 = Dry (+3)
        mainProblem: null,
        aircondEffect: null,
        poreLook: null,
        newProductReaction: null,
        skinGoal: null,
      );
      expect(res.skinType, 'Oily');
    });
  });

  group('Age-Safe IngredientAnalyzer, Raw INCI & Conflict Detection', () {
    test('flags Retinol as high severity watch-out for under_18 guests', () {
      final report = IngredientAnalyzer.analyzeRawInciText(
        'Ingredients: Aqua, Glycerin, Retinol, Niacinamide, Phenoxyethanol.',
        skinType: 'Combination',
        ageGroup: 'under_18',
      );
      expect(report.totalCount, 5);
      expect(
        report.watchOuts.any(
          (w) => w.tag == 'Age safety (<18)' && w.severity == WatchOutSeverity.high,
        ),
        isTrue,
      );
      expect(report.keyActives.any((a) => a.id == 'niacinamide'), isTrue);
    });

    test('detects Retinoid + AHA/BHA layering conflict across compared products', () {
      Product makeProd(String id, String ingName) => Product(
            id: id,
            name: 'Test $id',
            brand: 'Brand',
            category: 'Serum',
            productSize: '30ml',
            priceRM: 35.0,
            regularPriceRM: 35.0,
            listedSkinType: 'All',
            listedConcerns: '',
            description: '',
            howToUse: '',
            warnings: '',
            sourceUrl: '',
            isFacialProduct: true,
            ingredients: [
              ProductIngredient(
                order: 1,
                name: ingName,
                searchKey: ingName.toLowerCase(),
                functions: '',
                normalizedFunctionGroups: '',
                verificationStatus: 'Test',
                isSourceChecked: false,
                requiresManualReview: false,
              ),
            ],
          );

      final conflicts = IngredientAnalyzer.detectConflicts([
        makeProd('P1', 'Retinol'),
        makeProd('P2', 'Glycolic Acid'),
      ]);
      expect(conflicts, isNotEmpty);
      expect(conflicts.first.severity, WatchOutSeverity.high);
    });
  });

  group('Guardrailed SkinAssistantService', () {
    test('refuses medical diagnosis / prescription queries politely', () {
      final reply = SkinAssistantService.respond(
        query: 'Can you prescribe hydrocortisone steroid cream for my eczema?',
        isMalay: false,
        products: const [],
      );
      expect(reply.isGuardrailRefusal, isTrue);
      expect(reply.text.toLowerCase(), contains('dermatologist'));
    });

    test('refuses unrelated out-of-scope queries including icecream', () {
      final football = SkinAssistantService.respond(
        query: 'Who won the world cup football match yesterday?',
        isMalay: false,
        products: const [],
      );
      expect(football.isGuardrailRefusal, isTrue);

      final icecream = SkinAssistantService.respond(
        query: 'i want icecream',
        isMalay: false,
        products: const [],
      );
      expect(icecream.isGuardrailRefusal, isTrue);
      expect(icecream.text.toLowerCase(), contains('outside'));
    });

    test('gives burn safety & medical escalation advice for "my skin burn"', () {
      final reply = SkinAssistantService.respond(
        query: 'my skin burn',
        isMalay: false,
        products: const [],
      );
      expect(reply.isGuardrailRefusal, isTrue);
      expect(reply.text.toLowerCase(), contains('doctor'));
      expect(reply.text.toLowerCase(), contains('cool water'));
    });

    test('recommends real dry-skin Watsons items for "i want to buy for my skin dry"', () async {
      final products = await ProductDataService().loadProducts();
      final reply = SkinAssistantService.respond(
        query: 'i want to buy for my skin dry',
        isMalay: false,
        products: products,
        // Even with restrictive saved quiz filters, direct chat query must still match!
        answers: {
          'skinType': 'Oily',
          'budget': 'Below RM30',
          'productCategories': ['Sunscreen'],
        },
      );
      expect(reply.isGuardrailRefusal, isFalse);
      expect(reply.text, contains('1. '));
      expect(reply.text.toLowerCase(), contains('dry skin'));
    });

    test('answers skincare ingredient questions accurately', () {
      final reply = SkinAssistantService.respond(
        query: 'Is alcohol safe in skincare?',
        isMalay: false,
        products: const [],
      );
      expect(reply.isGuardrailRefusal, isFalse);
      expect(reply.text, contains('Fatty Alcohols'));
    });
  });

  group('Zero-Database QR PassportCodec', () {
    test('encodes and decodes guest skin passport cleanly without server', () {
      final guest = GuestProfile(
        nickname: 'Aina',
        ageGroup: '18_25',
        updatedAt: DateTime(2026, 12, 21),
      );
      final payload = PassportCodec.buildPayload(
        guest: guest,
        answers: {
          'skinType': 'Combination',
          'quizConfidence': 86.0,
          'sensitivity': 'Sometimes',
          'skinConcerns': ['Visible pores'],
        },
      );
      final url = PassportCodec.encodeToUrl(payload);
      expect(url, startsWith(PassportCodec.basePassportUrl));
      final encoded = url.split('#p=').last;
      final decoded = PassportCodec.decodeFromEncoded(encoded);
      expect(decoded, isNotNull);
      expect(decoded!['name'], 'Aina');
      expect(decoded['skin'], 'Combination');
      expect(decoded['age'], '18_25');
    });
  });
}
