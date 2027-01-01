import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skinai_app/features/compare/compare_screen.dart';
import 'package:skinai_app/features/questionnaire/questionnaire_data.dart';
import 'package:skinai_app/models/product.dart';
import 'package:skinai_app/services/bottle_match_helper.dart';
import 'package:skinai_app/services/guest_profile_storage.dart';
import 'package:skinai_app/services/ingredient_analyzer.dart';
import 'package:skinai_app/services/passport_codec.dart';
import 'package:skinai_app/services/product_data_service.dart';
import 'package:skinai_app/services/product_search_helper.dart';
import 'package:skinai_app/services/recommendation_service.dart';
import 'package:skinai_app/services/routine_storage.dart';
import 'package:skinai_app/services/scan_history_storage.dart';
import 'package:skinai_app/services/skin_assistant_service.dart';
import 'package:skinai_app/services/skin_future_simulator.dart';
import 'package:skinai_app/services/supabase_analytics_service.dart';
import 'package:skinai_app/services/visual_skin_cue_analyzer.dart';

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

    test('handles team edge cases: negation, profanity, food-on-face, compliment, redness & vague "face"', () async {
      final products = await ProductDataService().loadProducts();

      // 1. Vague single word "face" -> must ask clarifying question, NOT dump products
      final vague = SkinAssistantService.respond(
        query: 'face',
        isMalay: false,
        products: products,
      );
      expect(vague.text, isNot(contains('1. ')));
      expect(vague.text.toLowerCase(), contains('more'));

      // 2. "my face have ice cream" -> off-topic food refusal, NOT toners
      final iceCreamFace = SkinAssistantService.respond(
        query: 'my face have ice cream',
        isMalay: false,
        products: products,
      );
      expect(iceCreamFace.isGuardrailRefusal, isTrue);
      expect(iceCreamFace.text, isNot(contains('1. ')));

      // 3. "my face got shit" -> profanity guardrail, NOT toners
      final rude = SkinAssistantService.respond(
        query: 'my face got shit',
        isMalay: false,
        products: products,
      );
      expect(rude.isGuardrailRefusal, isTrue);
      expect(rude.text, isNot(contains('1. ')));

      // 4. "my face dont have acne" -> negation-aware, MUST NOT recommend acne products
      final noAcne = SkinAssistantService.respond(
        query: 'my face dont have acne',
        isMalay: false,
        products: products,
      );
      expect(noAcne.text.toLowerCase(), contains('clear of acne'));
      expect(noAcne.text.toLowerCase(), isNot(contains('spot treatment')));

      // 5. "my face is pretty" -> warm compliment + maintenance, NOT random toners
      final pretty = SkinAssistantService.respond(
        query: 'my face is pretty',
        isMalay: false,
        products: products,
      );
      expect(pretty.isGuardrailRefusal, isFalse);
      expect(pretty.text.toLowerCase(), contains('spf'));
      expect(pretty.text, isNot(contains('Watsons Malaysia catalogue')));

      // 6. "my face are red" -> redness/barrier calming guidance
      final red = SkinAssistantService.respond(
        query: 'my face are red',
        isMalay: false,
        products: products,
      );
      expect(red.text.toLowerCase(), contains('redness'));
      expect(red.text.toLowerCase(), contains('centella'));

      // 7. "what should I eat today" -> polite out-of-scope refusal
      final food = SkinAssistantService.respond(
        query: 'what should I eat today',
        isMalay: false,
        products: products,
      );
      expect(food.isGuardrailRefusal, isTrue);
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

  group('AI 5-Year Future Skin Forecast Simulator', () {
    test('generates Today, +5Y Routine Glow, and +5Y No-SPF projection images', () async {
      final canvas = img.Image(width: 96, height: 96);
      for (var y = 0; y < 96; y++) {
        for (var x = 0; x < 96; x++) {
          // Warm skin-tone patch with mild noise
          final delta = ((x + y) % 5) * 4;
          canvas.setPixelRgba(x, y, 210 - delta, 165 - delta, 140 - delta, 255);
        }
      }
      final inputJpg = Uint8List.fromList(img.encodeJpg(canvas, quality: 90));
      final sim = await SkinFutureSimulator.simulate(
        sourceBytes: inputJpg,
        skinType: 'Combination',
      );
      expect(sim.todayBytes, isNotEmpty);
      expect(sim.routine5YearBytes, isNotEmpty);
      expect(sim.noRoutine5YearBytes, isNotEmpty);
      expect(sim.width, 96);
      expect(sim.height, 96);
      // Projected images must actually differ from Today
      expect(sim.routine5YearBytes, isNot(equals(sim.todayBytes)));
      expect(sim.noRoutine5YearBytes, isNot(equals(sim.todayBytes)));
    });
  });

  group('Grouped Alphabet & Bilingual (BM/EN) Search Helper', () {
    test('typing "n" groups Brands/Products starting with N and Ingredients starting with N', () async {
      final products = await ProductDataService().loadProducts();
      final res = ProductSearchHelper.searchGrouped(products, 'n');

      expect(res.isEmpty, isFalse);
      expect(res.matchedIngredients, isNotEmpty);
      expect(
        res.matchedIngredients.every((ing) => ing.toLowerCase().startsWith('n')),
        isTrue,
      );
      expect(
        res.matchedIngredients.any((ing) => ing.toLowerCase() == 'niacinamide'),
        isTrue,
      );
      expect(
        res.brandAndProductMatches.every(
          (p) =>
              p.brand.toLowerCase().startsWith('n') ||
              p.name.toLowerCase().startsWith('n'),
        ),
        isTrue,
      );
    });

    test('typing Malay "pencuci muka" maps cleanly to Cleanser category', () async {
      final products = await ProductDataService().loadProducts();
      final res = ProductSearchHelper.searchGrouped(products, 'pencuci muka');

      expect(res.matchedCategoryEn, 'Cleanser');
      expect(res.categoryMatches, isNotEmpty);
    });

    test('unknown query returns isEmpty == true for friendly Not-Found UX', () async {
      final products = await ProductDataService().loadProducts();
      final res = ProductSearchHelper.searchGrouped(products, 'zzzznotfound');
      expect(res.isEmpty, isTrue);
    });
  });

  group('AM/PM Routine Auto-Scheduler & Glow Streak', () {
    test('builds exact AM (SPF step 5) & PM (no Retinol for under_18) sequence + streak', () async {
      final products = await ProductDataService().loadProducts();
      final steps = RoutineScheduler.buildAutoRoutine(
        products: products,
        answers: {'skinType': 'Combination', 'sensitivity': 'Sometimes'},
        ageGroup: 'under_18',
      );

      final am = steps.where((s) => s.period == 'am').toList();
      final pm = steps.where((s) => s.period == 'pm').toList();
      expect(am.length, 5);
      expect(pm.length, 5);
      expect(am.last.slotType, 'sunscreen');
      expect(pm.any((s) => s.slotType == 'sunscreen'), isFalse);

      // Under-18 Teen-Safe check: no auto-assigned Retinol product
      for (final s in steps) {
        expect((s.productName ?? '').toLowerCase(), isNot(contains('retinol')));
      }

      // Glow Streak calculation
      final now = DateTime(2026, 12, 26);
      final streak = RoutineScheduler.calculateGlowStreak(
        {
          '2026-12-26': ['am_1_cleanser'],
          '2026-12-25': ['am_1_cleanser', 'pm_2_cleanser'],
          '2026-12-24': ['pm_5_moisturiser'],
        },
        now: now,
      );
      expect(streak, 3);
    });

    test('emptyBasicBlueprint starts cleanly empty (0 active) & Add/Change/Remove works cleanly', () {
      final emptySteps = RoutineScheduler.emptyBasicBlueprint();
      expect(emptySteps.length, 10);
      expect(emptySteps.every((s) => !s.hasProduct && !s.isActive), isTrue);

      final custom = emptySteps.first.withCustomProduct(
        brand: 'Aiken',
        name: 'Prebiotic Hydra Cleanser',
      );
      expect(custom.hasProduct, isTrue);
      expect(custom.isActive, isTrue);
      expect(custom.isCustomProduct, isTrue);
      expect(custom.productBrand, 'Aiken');
      expect(custom.productName, 'Prebiotic Hydra Cleanser');

      final removed = custom.removeFromRoutine();
      expect(removed.hasProduct, isFalse);
      expect(removed.isActive, isFalse);
      expect(removed.isCustomProduct, isFalse);

      // JSON round-trip preserves isActive
      final restored = RoutineStepItem.fromJson(removed.toJson());
      expect(restored.isActive, isFalse);
    });
  });

  group('Skin Atelier v3.9 — Same-Category Product Comparison & Unit-Aware Cost', () {
    Product makeItem(String id, String cat, String size, double? rm) => Product(
          id: id,
          name: 'Item $id',
          brand: 'Brand',
          category: cat,
          productSize: size,
          priceRM: rm,
          regularPriceRM: rm,
          listedSkinType: 'All',
          listedConcerns: '',
          description: '',
          howToUse: '',
          warnings: '',
          sourceUrl: '',
          isFacialProduct: true,
          ingredients: const [],
        );

    test('enforces same-category comparison (Toner vs Toner ok, Toner vs Cleanser blocked)', () {
      final toner1 = makeItem('T1', 'Toner', '100ml', 20.0);
      final toner2 = makeItem('T2', 'Toner', '200ml', 30.0);
      final wash = makeItem('C1', 'Facial Wash', '100ml', 18.0);
      final cleanser = makeItem('C2', 'Cleanser', '150ml', 25.0);

      expect(CompareScreen.sameCompareCategory(toner1, toner2), isTrue);
      expect(CompareScreen.sameCompareCategory(wash, cleanser), isTrue);
      expect(CompareScreen.sameCompareCategory(toner1, wash), isFalse);
    });

    test('calculates unit-aware cost per 10ml, per 10g, and null for sheet masks/wipes', () {
      final toner = makeItem('T1', 'Toner', '100ml', 20.0);
      final cream = makeItem('M1', 'Moisturiser', '50g', 45.0);
      final wipes = makeItem('W1', 'Makeup Remover', '10s', 11.90);

      final uToner = CompareScreen.pricePer10Unit(toner);
      expect(uToner, isNotNull);
      expect(uToner!.unitLabel, '10ml');
      expect(uToner.costPer10, closeTo(2.0, 0.01));

      final uCream = CompareScreen.pricePer10Unit(cream);
      expect(uCream, isNotNull);
      expect(uCream!.unitLabel, '10g');
      expect(uCream.costPer10, closeTo(9.0, 0.01));

      expect(CompareScreen.pricePer10Unit(wipes), isNull);
    });
  });

  group('Skin Atelier v3.8 — Multi-Turn BM/Manglish Chatbot, Honest QR & PDPA Supabase', () {
    test('multi-turn BM/Manglish conversation explains oily care FIRST and remembers "pstu sya kna buat apa"', () async {
      await SkinAssistantService.ensureKnowledgeBaseLoaded();
      final products = await ProductDataService().loadProducts();

      // Turn 1: Even with UI on English (isMalay: false), BM/Manglish query gets a BM care guide (NOT a raw product dump!)
      const turn1Query =
          'hi, boleh explain tk mcm mna nk jaga muka yg kulit berminyak';
      final turn1Reply = SkinAssistantService.respond(
        query: turn1Query,
        isMalay: false,
        products: products,
      );
      expect(turn1Reply.isGuardrailRefusal, isFalse);
      expect(turn1Reply.text.toLowerCase(), contains('kulit berminyak'));
      expect(turn1Reply.text, isNot(contains('GLAD2GLOW')));

      // Turn 2: Follow-up "pstu sya kna buat apa" must remember Oily skin context and NOT refuse!
      final turn2Reply = SkinAssistantService.respond(
        query: 'pstu sya kna buat apa',
        isMalay: false,
        products: products,
        history: [
          const AssistantTurn(isUser: true, text: turn1Query),
          AssistantTurn(isUser: false, text: turn1Reply.text),
        ],
      );
      expect(turn2Reply.isGuardrailRefusal, isFalse);
      expect(turn2Reply.text.toLowerCase(), contains('kulit berminyak'));
      expect(turn2Reply.text.toLowerCase(), contains('pagi'));
    });

    test('new-user QR Passport encodes ONLY Name & Age (analyzed == false, zero fake skin/products)', () {
      final guest = GuestProfile(
        nickname: 'Aina',
        ageGroup: '18_25',
        updatedAt: DateTime(2026, 12, 26),
      );
      final payload = PassportCodec.buildPayload(guest: guest);
      expect(payload['analyzed'], isFalse);
      expect(payload['name'], 'Aina');
      expect(payload['age'], '18_25');
      expect(payload.containsKey('skin'), isFalse);
      expect(payload['top'], isEmpty);
    });

    test('PDPA 2010 Supabase payload contains ONLY anonymous statistical keys (zero PII)', () {
      final payload = SupabaseAnalyticsService.buildAnonymousPayload(
        source: 'ai_scan',
        skinType: 'Oily',
        ageGroup: '18_25',
        confidence: 92.4,
        sensitivity: 'Sometimes',
        concerns: const ['Visible pores', 'Blackheads'],
        platformOverride: 'web_pwa',
      );
      expect(payload['analysis_source'], 'ai_scan');
      expect(payload['skin_type'], 'Oily');
      expect(payload['age_group'], '18_25');
      expect(payload['confidence_pct'], 92.4);
      // Strictly NO PII or biometrics keys ever present!
      for (final forbidden in [
        'name',
        'nickname',
        'email',
        'phone',
        'photo',
        'image',
        'imagePath',
        'device_id',
      ]) {
        expect(payload.containsKey(forbidden), isFalse);
      }
    });
  });

  group('Skin Atelier v4.4 — Proposal 100% (Module 1b Visual Cues & Module 2b Replaceable Catalogue)', () {
    test('VisualSkinCueAnalyzer distinguishes calm even skin from flushed redness & dark spots', () {
      // 1. Calm even warm-beige face image
      final calm = img.Image(width: 120, height: 120);
      img.fill(calm, color: img.ColorRgb8(212, 180, 155));
      final calmCues = VisualSkinCueAnalyzer.analyzeSync(
        Uint8List.fromList(img.encodeJpg(calm)),
      );

      // 2. Flushed reddish cheeks + localized dark spots
      final flushed = img.Image(width: 120, height: 120);
      img.fill(flushed, color: img.ColorRgb8(226, 145, 134));
      for (var dy = 48; dy < 58; dy++) {
        for (var dx = 42; dx < 52; dx++) {
          flushed.setPixelRgb(dx, dy, 128, 92, 82);
        }
        for (var dx = 70; dx < 80; dx++) {
          flushed.setPixelRgb(dx, dy, 132, 95, 84);
        }
      }
      final flushedCues = VisualSkinCueAnalyzer.analyzeSync(
        Uint8List.fromList(img.encodeJpg(flushed)),
      );

      expect(flushedCues.rednessScore, greaterThan(calmCues.rednessScore));
      expect(flushedCues.darkSpotScore, greaterThan(calmCues.darkSpotScore));
      expect(flushedCues.detectedConcerns, contains('Redness'));
    });

    test('ScanRecord serializes VisualSkinCues and stays backwards-compatible when absent', () {
      final record = ScanRecord(
        imagePath: 'scan.jpg',
        skinType: 'Combination',
        confidence: 88.5,
        scannedAt: DateTime(2026, 12, 27),
        probabilities: const {'Combination': 88.5},
        visualCues: const VisualSkinCues(
          rednessScore: 54,
          blemishScore: 49,
          darkSpotScore: 28,
        ),
      );
      final restored = ScanRecord.fromJson(record.toJson());
      expect(restored.visualCues, isNotNull);
      expect(restored.visualCues!.rednessScore, 54);
      expect(restored.visualCues!.detectedConcerns, containsAll(['Redness', 'Acne']));

      // Old scan JSON without visualCues must still parse cleanly
      final legacy = ScanRecord.fromJson({
        'imagePath': 'old.jpg',
        'skinType': 'Dry',
        'confidence': 84.0,
        'scannedAt': DateTime(2026, 12, 1).toIso8601String(),
      });
      expect(legacy.visualCues, isNull);
    });

    test('RecommendationService fuses visualConcerns with quiz answers', () {
      const soothingProduct = Product(
        id: 'p_red',
        name: 'Centella Calming Gel',
        brand: 'TEST',
        category: 'Moisturiser',
        categories: ['Moisturiser'],
        priceRM: 35.0,
        price: '35.00',
        sourceUrl: '',
        listedSkinType: 'All skin types',
        listedConcerns: 'Redness, Sensitivity',
        description: 'Calms redness and irritation.',
        isFacialProduct: true,
      );
      const plainProduct = Product(
        id: 'p_plain',
        name: 'Basic Cream',
        brand: 'TEST',
        category: 'Moisturiser',
        categories: ['Moisturiser'],
        priceRM: 35.0,
        price: '35.00',
        sourceUrl: '',
        listedSkinType: 'All skin types',
        listedConcerns: '',
        description: 'Standard cream.',
        isFacialProduct: true,
      );

      final ranked = RecommendationService.recommendProducts(
        products: const [plainProduct, soothingProduct],
        answers: const {'skinType': 'Combination', 'budget': 'Not sure'},
        visualConcerns: const ['Redness'],
      );
      expect(ranked.first.id, 'p_red');
      expect(
        ranked.first.recommendationReasons.any((r) => r.contains('Visual scan cue')),
        isTrue,
      );
    });

    test('ProductDataService switches to Partner Demo, imports custom retailer JSON, and restores Watsons', () async {
      SharedPreferences.setMockInitialValues({});
      final service = ProductDataService();

      // 1. Switch to built-in 12-item Partner Demo catalogue
      await ProductDataService.usePartnerDemo();
      final partnerItems = await service.loadProducts();
      final partnerInfo = await service.getActiveCatalogueInfo();
      expect(partnerItems.length, 12);
      expect(partnerInfo.sourceKey, ProductDataService.sourcePartnerDemo);

      // 2. Import Custom Retailer JSON
      final importedCount = await service.importCustomJson(
        ProductDataService.sampleCustomJsonTemplate,
      );
      expect(importedCount, 2);
      final customItems = await service.loadProducts();
      final customInfo = await service.getActiveCatalogueInfo();
      expect(customItems.length, 2);
      expect(customItems.first.brand, 'THE RAW');
      expect(customItems.first.ingredients.length, greaterThanOrEqualTo(5));
      expect(customInfo.retailerName, 'My Skincare Store');

      // 3. Restore default Watsons Malaysia catalogue (1,162 facial products)
      await ProductDataService.useWatsonsDefault();
      final restored = await service.loadProducts();
      expect(restored.length, greaterThanOrEqualTo(1100));
    });
  });

  group('Skin Atelier v4.5 — Smart Bottle Scanner, Personal Allergies & Passport Visual Cues', () {
    test('BottleMatchHelper matches front-of-bottle brand/name against catalogue', () async {
      SharedPreferences.setMockInitialValues({});
      final products = await ProductDataService().loadProducts();
      final outcome = BottleMatchHelper.classifyAndMatch(
        'SIMPLE Kind to Skin Soothing Facial Toner 200ml',
        products,
      );
      expect(outcome.mode, BottleScanMode.catalogueMatch);
      expect(outcome.matchedProducts, isNotEmpty);
      expect(outcome.matchedProducts.first.brand.toUpperCase(), contains('SIMPLE'));
    });

    test('BottleMatchHelper detects outside-catalogue front label and guides user to back INCI', () async {
      SharedPreferences.setMockInitialValues({});
      final products = await ProductDataService().loadProducts();
      final outcome = BottleMatchHelper.classifyAndMatch(
        'DRUNK ELEPHANT Protini Polypeptide Cream 50ml',
        products,
      );
      expect(outcome.mode, BottleScanMode.outsideCatalogueFront);
    });

    test('BottleMatchHelper detects back-of-bottle INCI list for ANY bottle worldwide', () async {
      SharedPreferences.setMockInitialValues({});
      final products = await ProductDataService().loadProducts();
      final outcome = BottleMatchHelper.classifyAndMatch(
        'Ingredients: Aqua, Glycerin, Butylene Glycol, Niacinamide, Ceramide NP, Panthenol, Phenoxyethanol.',
        products,
      );
      expect(outcome.mode, BottleScanMode.inciList);
    });

    test('IngredientAnalyzer flags custom personal allergen even for normally helpful actives like Niacinamide', () {
      final report = IngredientAnalyzer.analyzeRawInciText(
        'Ingredients: Water, Glycerin, Niacinamide, Panthenol, Ceramide NP',
        skinType: 'Combination',
        sensitivity: 'Never',
        avoidList: const ['Niacinamide'],
      );
      expect(
        report.watchOuts.any(
          (w) =>
              w.tag == 'Personal avoid' &&
              w.severity == WatchOutSeverity.high &&
              w.ingredientName.toLowerCase().contains('niacinamide'),
        ),
        isTrue,
      );
    });

    test('PassportCodec includes optional vc visual cues when activeScan has visualCues', () {
      final scan = ScanRecord(
        imagePath: 'face.jpg',
        skinType: 'Oily',
        confidence: 91.2,
        scannedAt: DateTime(2026, 12, 28),
        visualCues: const VisualSkinCues(
          rednessScore: 48,
          blemishScore: 55,
          darkSpotScore: 30,
        ),
      );
      final payload = PassportCodec.buildPayload(
        activeScan: scan,
        answers: const {'skinType': 'Oily', 'sensitivity': 'Sometimes'},
      );
      expect(payload['vc'], isA<Map>());
      expect((payload['vc'] as Map)['r'], 48);
      expect((payload['vc'] as Map)['b'], 55);
      expect((payload['vc'] as Map)['d'], 30);
    });
  });

  group('Skin Atelier v4.6 — Food & Botanical Cross-Reactivity Allergy Engine', () {
    test('Seafood / Fish allergy (EN & BM) flags Sodium DNA (PDRN) and Marine Collagen as high-risk', () {
      final reportEn = IngredientAnalyzer.analyzeRawInciText(
        'Ingredients: Water, Glycerin, Sodium DNA, Hydrolyzed Marine Collagen, Niacinamide',
        skinType: 'Combination',
        sensitivity: 'Never',
        avoidList: const ['Seafood / Fish'],
      );
      expect(
        reportEn.watchOuts.any(
          (w) =>
              w.tag == 'Food allergy' &&
              w.severity == WatchOutSeverity.high &&
              w.ingredientName.toLowerCase().contains('sodium dna'),
        ),
        isTrue,
      );
      expect(
        reportEn.watchOuts.any(
          (w) =>
              w.tag == 'Food allergy' &&
              w.ingredientName.toLowerCase().contains('marine collagen'),
        ),
        isTrue,
      );

      // Malay free-text trigger ("ikan" / "makanan laut") also triggers cross-reactivity
      final reportBm = IngredientAnalyzer.analyzeRawInciText(
        'Ingredients: Aqua, Sodium DNA, Glycerin',
        skinType: 'Normal',
        avoidList: const ['ikan'],
      );
      expect(
        reportBm.watchOuts.any((w) => w.tag == 'Food allergy'),
        isTrue,
      );
    });

    test('Nuts / Tree Nuts allergy (EN & BM "kacang") flags Almond Oil and Shea Butter', () {
      final report = IngredientAnalyzer.analyzeRawInciText(
        'Ingredients: Aqua, Prunus Amygdalus Dulcis (Sweet Almond) Oil, Butyrospermum Parkii (Shea) Butter, Glycerin',
        skinType: 'Dry',
        avoidList: const ['kacang'],
      );
      expect(
        report.watchOuts.where((w) => w.tag == 'Food allergy').length,
        greaterThanOrEqualTo(2),
      );
    });

    test('Bee / Honey allergy flags Propolis Extract as high-risk Food allergy', () {
      final report = IngredientAnalyzer.analyzeRawInciText(
        'Ingredients: Water, Propolis Extract, Panthenol, Glycerin',
        skinType: 'Normal',
        avoidList: const ['Bee / Honey'],
      );
      expect(
        report.watchOuts.any(
          (w) =>
              w.tag == 'Food allergy' &&
              w.severity == WatchOutSeverity.high &&
              w.ingredientName.toLowerCase().contains('propolis'),
        ),
        isTrue,
      );
    });

    test('RecommendationService demotes products containing cross-reactive food allergens', () {
      const pdrnSerum = Product(
        id: 'p_pdrn',
        name: 'PDRN Pink Salmon Serum',
        brand: 'TEST',
        category: 'Serum',
        categories: ['Serum'],
        priceRM: 59.0,
        price: '59.00',
        sourceUrl: '',
        listedSkinType: 'All skin types',
        listedConcerns: 'Dullness',
        description: 'Hydrating salmon PDRN serum.',
        isFacialProduct: true,
        ingredients: [
          ProductIngredient(name: 'Water'),
          ProductIngredient(name: 'Sodium DNA'),
          ProductIngredient(name: 'Niacinamide'),
        ],
      );
      const safeSerum = Product(
        id: 'p_safe',
        name: 'Gentle Niacinamide Serum',
        brand: 'TEST',
        category: 'Serum',
        categories: ['Serum'],
        priceRM: 59.0,
        price: '59.00',
        sourceUrl: '',
        listedSkinType: 'All skin types',
        listedConcerns: 'Dullness',
        description: 'Hydrating plant-free niacinamide serum.',
        isFacialProduct: true,
        ingredients: [
          ProductIngredient(name: 'Water'),
          ProductIngredient(name: 'Glycerin'),
          ProductIngredient(name: 'Niacinamide'),
        ],
      );

      final ranked = RecommendationService.recommendProducts(
        products: const [pdrnSerum, safeSerum],
        answers: const {
          'skinType': 'Normal',
          'budget': 'Not sure',
          'avoidIngredients': ['Seafood / Fish'],
        },
      );
      expect(ranked.first.id, 'p_safe');
    });
  });

  group('Skin Atelier v4.8 — Expanded 1,162 Catalogue & Full Brand Alignment', () {
    test('SkinBot dynamically matches newly added brands (COSRX & Beauty of Joseon)', () async {
      SharedPreferences.setMockInitialValues({});
      await SkinAssistantService.ensureKnowledgeBaseLoaded();
      final products = await ProductDataService().loadProducts();
      expect(products.length, greaterThanOrEqualTo(1160));

      final cosrxReply = SkinAssistantService.respond(
        query: 'recommend COSRX serum for oily skin',
        products: products,
        answers: const {'skinType': 'Oily', 'concerns': ['Acne']},
        isMalay: false,
      );
      expect(cosrxReply.isGuardrailRefusal, isFalse);
      expect(cosrxReply.text.toUpperCase(), contains('COSRX'));
      expect(cosrxReply.text, contains('1. '));

      final bojReply = SkinAssistantService.respond(
        query: 'ada sunscreen beauty of joseon tak',
        products: products,
        answers: const {'skinType': 'Combination'},
        isMalay: true,
      );
      expect(bojReply.isGuardrailRefusal, isFalse);
      expect(bojReply.text.toUpperCase(), contains('BEAUTY OF JOSEON'));
      expect(bojReply.text, contains('1. '));

      final axisReply = SkinAssistantService.respond(
        query: 'recommend axis-y dark spot serum',
        products: products,
        answers: const {'skinType': 'Combination', 'concerns': ['Dark spots']},
        isMalay: false,
      );
      expect(axisReply.isGuardrailRefusal, isFalse);
      expect(axisReply.text.toUpperCase(), contains('AXIS-Y'));

      final axisBottle = BottleMatchHelper.classifyAndMatch(
        'AXIS-Y Dark Spot Correcting Glow Serum 5ml',
        products,
      );
      expect(axisBottle.mode, BottleScanMode.catalogueMatch);
      expect(axisBottle.matchedProducts.first.brand.toUpperCase(), 'AXIS-Y');
    });
  });
}
