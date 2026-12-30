import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/product.dart';
import 'guest_profile_storage.dart';
import 'recommendation_service.dart';
import 'scan_history_storage.dart';

class AssistantTurn {
  final bool isUser;
  final String text;

  const AssistantTurn({required this.isUser, required this.text});
}

class AssistantReply {
  final String text;
  final bool isGuardrailRefusal;
  final List<String> followUpChips;
  final bool poweredByGemini;

  const AssistantReply({
    required this.text,
    this.isGuardrailRefusal = false,
    this.followUpChips = const [],
    this.poweredByGemini = false,
  });
}

class KnowledgeBaseEntry {
  final String id;
  final String? relatedSkinType;
  final List<String> relatedConcerns;
  final List<String> triggers;
  final String titleEn;
  final String titleMs;
  final String answerEn;
  final String answerMs;
  final String nextStepEn;
  final String nextStepMs;
  final String whyEn;
  final String whyMs;
  final List<String> chipsEn;
  final List<String> chipsMs;

  const KnowledgeBaseEntry({
    required this.id,
    this.relatedSkinType,
    this.relatedConcerns = const [],
    required this.triggers,
    required this.titleEn,
    required this.titleMs,
    required this.answerEn,
    required this.answerMs,
    required this.nextStepEn,
    required this.nextStepMs,
    required this.whyEn,
    required this.whyMs,
    this.chipsEn = const [],
    this.chipsMs = const [],
  });

  factory KnowledgeBaseEntry.fromJson(Map<String, dynamic> m) =>
      KnowledgeBaseEntry(
        id: m['id']?.toString() ?? '',
        relatedSkinType: m['related_skin_type']?.toString(),
        relatedConcerns: (m['related_concerns'] is List)
            ? (m['related_concerns'] as List).map((e) => e.toString()).toList()
            : const [],
        triggers: (m['triggers'] is List)
            ? (m['triggers'] as List)
                .map((e) => e.toString().toLowerCase())
                .toList()
            : const [],
        titleEn: m['title_en']?.toString() ?? '',
        titleMs: m['title_ms']?.toString() ?? '',
        answerEn: m['answer_en']?.toString() ?? '',
        answerMs: m['answer_ms']?.toString() ?? '',
        nextStepEn: m['next_step_en']?.toString() ?? '',
        nextStepMs: m['next_step_ms']?.toString() ?? '',
        whyEn: m['why_en']?.toString() ?? '',
        whyMs: m['why_ms']?.toString() ?? '',
        chipsEn: (m['chips_en'] is List)
            ? (m['chips_en'] as List).map((e) => e.toString()).toList()
            : const [],
        chipsMs: (m['chips_ms'] is List)
            ? (m['chips_ms'] as List).map((e) => e.toString()).toList()
            : const [],
      );
}

class _ConversationContext {
  final KnowledgeBaseEntry? topic;
  final String? skinType;
  final bool lastBotOfferedProducts;
  final bool alreadySharedNextStep;

  const _ConversationContext({
    this.topic,
    this.skinType,
    this.lastBotOfferedProducts = false,
    this.alreadySharedNextStep = false,
  });

  bool get hasContext => topic != null || skinType != null;
}

/// Skin Atelier Multi-Turn Bilingual Conversational Skincare Advisor:
/// - Backed by a curated 36-topic Bilingual Skincare Knowledge Base JSON dataset
///   (`assets/data/skinai_knowledge_base_v1.json`) + 1,162 Watsons MY products.
/// - Auto-detects Bahasa Melayu / Manglish vs English per message.
/// - Maintains true multi-turn conversation memory across follow-up questions
///   (e.g. "pstu sya kna buat apa", "lepas tu?", "yang murah?", "kenapa?").
/// - Enforces strict non-medical, profanity, negation, and off-topic guardrails.
class SkinAssistantService {
  static const String _geminiKeyPref = 'skinai_gemini_api_key_v1';
  static const String _kbAssetPath = 'assets/data/skinai_knowledge_base_v1.json';

  static List<KnowledgeBaseEntry>? _cachedKb;

  /// Loads and caches the curated 36-topic Skincare Knowledge Base JSON dataset.
  static Future<List<KnowledgeBaseEntry>> ensureKnowledgeBaseLoaded() async {
    if (_cachedKb != null && _cachedKb!.isNotEmpty) return _cachedKb!;
    try {
      final raw = await rootBundle.loadString(_kbAssetPath);
      final decoded = jsonDecode(raw);
      final list = decoded['entries'];
      if (list is List) {
        _cachedKb = list
            .whereType<Map>()
            .map((e) =>
                KnowledgeBaseEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        return _cachedKb!;
      }
    } catch (_) {
      // Fallback to built-in core entries below if asset unavailable in test.
    }
    _cachedKb ??= _fallbackKbEntries;
    return _cachedKb!;
  }

  static List<KnowledgeBaseEntry> get _activeKb =>
      (_cachedKb != null && _cachedKb!.isNotEmpty)
          ? _cachedKb!
          : _fallbackKbEntries;

  /// Built-in core fallback entries so synchronous unit tests work seamlessly
  /// even before [ensureKnowledgeBaseLoaded] completes.
  static const List<KnowledgeBaseEntry> _fallbackKbEntries = [
    KnowledgeBaseEntry(
      id: 'oily_skin_care',
      relatedSkinType: 'Oily',
      relatedConcerns: ['Visible pores', 'Blackheads'],
      triggers: [
        'oily', 'berminyak', 'minyak', 'sebum', 'greasy', 'kilat', 'kulit berminyak'
      ],
      titleEn: 'How to Care for Oily Skin',
      titleMs: 'Cara Menjaga Kulit Berminyak',
      answerEn:
          'Caring for oily skin is about **balancing oil, not stripping your face dry**:\n1. **Wash 2x/day (AM & PM)** with a gentle low-pH gel cleanser.\n2. **Use oil-balancing actives** like **Niacinamide (2–5%)** daily and **Salicylic Acid (BHA)** 2–3 nights/week.\n3. **Never skip moisturiser** — pick an oil-free water-gel.\n4. **Wear lightweight SPF 50+** every morning.',
      answerMs:
          'Penjagaan kulit berminyak fokus pada **mengawal sebum sambil kekalkan hidrasi**:\n1. **Cuci muka 2 kali sehari (Pagi & Malam)** guna pencuci gel lembut pH rendah.\n2. **Guna bahan pengawal minyak** seperti **Niacinamide** harian atau **Salicylic Acid (BHA)** 2–3 malam seminggu.\n3. **Jangan tinggal pelembap** — pilih tekstur gel ringan bebas minyak.\n4. **Wajib pakai Sunscreen tekstur ringan SPF 50+** setiap pagi.',
      nextStepEn:
          'Here is your next step for **Oily Skin**:\n☀️ **AM:** Gel Cleanser → Niacinamide Serum → Oil-Free Gel Moisturiser → Matte SPF 50+\n🌙 **PM:** Micellar/Gel Cleanser → BHA (2–3x/week) → Light Gel Moisturiser\n\nWant Watsons MY picks for oily skin under RM40?',
      nextStepMs:
          'Langkah seterusnya untuk **Kulit Berminyak**:\n☀️ **Pagi (AM):** Pencuci Gel Lembut → Serum Niacinamide → Pelembap Gel Ringan → Sunscreen SPF 50+\n🌙 **Malam (PM):** Micellar Water + Pencuci Gel → BHA (2–3 malam/minggu) → Pelembap Gel Ringan\n\nNak saya cadangkan produk Watsons untuk kulit berminyak bawah RM40?',
      whyEn:
          'Oily skin is driven by active sebaceous glands, hot humid weather, or harsh cleansers that trigger rebound oiliness.',
      whyMs:
          'Kulit berminyak dipengaruhi cuaca panas lembap Malaysia, hormon, atau pencuci muka terlalu kuat yang membuatkan kulit hasilkan lebih banyak minyak.',
      chipsEn: ['What should I do next?', 'Oily skin picks under RM40'],
      chipsMs: ['Pstu saya kena buat apa?', 'Produk kulit berminyak bawah RM40'],
    ),
    KnowledgeBaseEntry(
      id: 'dry_skin_care',
      relatedSkinType: 'Dry',
      relatedConcerns: ['Dry-looking areas'],
      triggers: ['dry', 'kering', 'flaky', 'mengelupas', 'tegang', 'kulit kering'],
      titleEn: 'How to Care for Dry Skin',
      titleMs: 'Cara Menjaga Kulit Kering',
      answerEn:
          'Dry skin needs gentle cleansing and moisture sealing:\n1. Use a creamy non-foaming cleanser.\n2. Apply Hyaluronic Acid / Panthenol on damp skin.\n3. Seal with a rich Ceramide moisturiser.\n4. Wear moisturising SPF 50+ daily.',
      answerMs:
          'Kulit kering perlukan cucian lembut dan kunci kelembapan:\n1. Guna pencuci krim lembut tanpa buih kuat.\n2. Sapu Hyaluronic Acid / Panthenol semasa kulit sedikit lembap.\n3. Kunci lembapan dengan krim Ceramide.\n4. Pakai sunscreen melembap SPF 50+ setiap pagi.',
      nextStepEn:
          'Next step for **Dry Skin**:\n☀️ **AM:** Creamy Cleanser → Hydrating Serum → Ceramide Cream → Hydrating SPF 50+\n🌙 **PM:** Gentle Cleanser → Hydrating Serum → Rich Ceramide Cream\n\nWant Watsons dry-skin picks?',
      nextStepMs:
          'Langkah seterusnya untuk **Kulit Kering**:\n☀️ **Pagi:** Pencuci Krim → Serum Hidrasi → Krim Ceramide → Sunscreen Melembap\n🌙 **Malam:** Pencuci Lembut → Serum Hidrasi → Krim Ceramide\n\nNak cadangan produk Watsons untuk kulit kering?',
      whyEn: 'Dryness occurs when your skin barrier lacks natural ceramide lipids.',
      whyMs: 'Kulit kering berlaku apabila *skin barrier* kekurangan lipid ceramide.',
      chipsEn: ['What should I do next?', 'Products for dry skin'],
      chipsMs: ['Pstu saya kena buat apa?', 'Produk untuk kulit kering'],
    ),
    KnowledgeBaseEntry(
      id: 'ingredient_alcohol_fragrance',
      relatedSkinType: null,
      relatedConcerns: ['Redness'],
      triggers: [
        'alcohol', 'alkohol', 'fragrance', 'parfum', 'pewangi', 'paraben',
        'silicone', 'comedogenic',
      ],
      titleEn: 'Alcohol, Fragrance & INCI Safety Myths',
      titleMs: 'Fakta Alkohol, Pewangi & Keselamatan Ramuan INCI',
      answerEn:
          'Skin Atelier separates 2 types of alcohol in INCI labels:\n• **Fatty Alcohols** (Cetyl / Cetearyl / Stearyl Alcohol): SAFE & moisturising.\n• **Drying Alcohols** (Alcohol Denat. / Ethanol): can feel drying on sensitive skin.\n• **Fragrance / Parfum:** Common trigger for reactive skin.',
      answerMs:
          'Skin Atelier membezakan 2 jenis alkohol dalam label INCI:\n• **Alkohol Lemak** (Cetyl / Cetearyl / Stearyl Alcohol): SELAMAT & melembapkan.\n• **Alkohol Pengering** (Alcohol Denat. / Ethanol): boleh mengeringkan kulit sensitif.\n• **Pewangi (Fragrance / Parfum):** Punca biasa iritasi kulit sensitif.',
      nextStepEn:
          'Tap Ingredient Analysis on any Watsons product or use Bottle Label OCR in Skin Atelier to check labels automatically.',
      nextStepMs:
          'Tekan Analisis Ramuan pada produk Watsons atau guna Imbas Botol INCI dalam Skin Atelier untuk semakan automatik.',
      whyEn: 'Understanding chemical families avoids unnecessary fear while protecting sensitive skin.',
      whyMs: 'Memahami kumpulan bahan sebenar membantu memilih produk dengan lebih bijak.',
      chipsEn: ['How to care for sensitive skin?'],
      chipsMs: ['Cara jaga kulit sensitif'],
    ),
  ];

  static Future<String?> loadGeminiApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getString(_geminiKeyPref)?.trim();
    if (key == null || key.isEmpty) return null;
    return key;
  }

  static Future<void> saveGeminiApiKey(String? key) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = key?.trim() ?? '';
    if (trimmed.isEmpty) {
      await prefs.remove(_geminiKeyPref);
    } else {
      await prefs.setString(_geminiKeyPref, trimmed);
    }
  }

  /// Smart entry point used by the chat UI: ensures the curated 36-topic
  /// Skincare Knowledge Base JSON is loaded, optionally uses Gemini if
  /// preconfigured, and seamlessly runs our multi-turn Conversational NLU engine.
  static Future<AssistantReply> respondSmart({
    required String query,
    required bool isMalay,
    required List<Product> products,
    List<AssistantTurn> history = const [],
    Map<String, dynamic>? answers,
    ScanRecord? activeScan,
    GuestProfile? guest,
  }) async {
    await ensureKnowledgeBaseLoaded();

    final apiKey = await loadGeminiApiKey();
    if (apiKey != null && apiKey.isNotEmpty) {
      final llmReply = await _tryGeminiRespond(
        apiKey: apiKey,
        query: query,
        isMalay: isMalay,
        products: products,
        history: history,
        answers: answers,
        activeScan: activeScan,
        guest: guest,
      );
      if (llmReply != null) return llmReply;
    }

    return respond(
      query: query,
      isMalay: isMalay,
      products: products,
      history: history,
      answers: answers,
      activeScan: activeScan,
      guest: guest,
    );
  }

  static Future<AssistantReply?> _tryGeminiRespond({
    required String apiKey,
    required String query,
    required bool isMalay,
    required List<Product> products,
    required List<AssistantTurn> history,
    Map<String, dynamic>? answers,
    ScanRecord? activeScan,
    GuestProfile? guest,
  }) async {
    try {
      final facial = products.where((p) => p.isFacialProduct).toList();
      final skinType = answers?['skinType']?.toString() ??
          activeScan?.skinType ??
          'Unknown';
      final sensitivity = answers?['sensitivity']?.toString() ?? 'Unknown';
      final concerns = answers?['skinConcerns'] is List
          ? (answers!['skinConcerns'] as List).join(', ')
          : 'None specified';
      final budget = answers?['budget']?.toString() ?? 'Not specified';
      final ageGroup = guest?.ageGroup ?? 'Not specified';
      final nickname = guest?.nickname ?? 'Guest';

      final ranked = RecommendationService.recommendProducts(
        products: facial,
        answers: <String, dynamic>{
          if (answers != null) ...answers,
          'budget': 'Not sure',
          'productCategories': <String>[],
        },
        aiSkinType: activeScan?.skinType,
        aiConfidence: activeScan?.confidence,
      ).take(12).toList();

      final catalogContext = ranked.map((p) {
        final price = p.priceRM != null
            ? 'RM ${p.priceRM!.toStringAsFixed(2)}'
            : 'Price TBA';
        final keyIngs = p.ingredients.take(6).map((i) => i.name).join(', ');
        return '- ${p.brand} ${p.name} [${p.category}] | $price | Skin: ${p.listedSkinType} | Key INCI: $keyIngs';
      }).join('\n');

      final systemInstruction = '''
You are Skin Atelier Skincare Advisor, a friendly, intelligent, empathetic AI skincare assistant inside the Skin Atelier app (UTeM FAIX Workshop II Innovation project).
Match the user's language naturally (Bahasa Melayu if they write BM/Manglish, English if they write English; default ${isMalay ? 'Bahasa Melayu' : 'English'}).
Only discuss skincare, skin types, INCI ingredients, routines, and Watsons Malaysia products. Politely decline unrelated topics or medical diagnoses.
USER: $nickname ($ageGroup), Skin: $skinType, Sensitivity: $sensitivity, Concerns: $concerns, Budget: $budget.
TOP MATCHED WATSONS MALAYSIA PRODUCTS:
$catalogContext
''';

      final contents = <Map<String, dynamic>>[];
      for (final turn in history.reversed.take(6).toList().reversed) {
        contents.add({
          'role': turn.isUser ? 'user' : 'model',
          'parts': [
            {'text': turn.text}
          ],
        });
      }
      contents.add({
        'role': 'user',
        'parts': [
          {'text': query}
        ],
      });

      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${Uri.encodeQueryComponent(apiKey)}',
      );
      final resp = await http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'system_instruction': {
                'parts': [
                  {'text': systemInstruction}
                ],
              },
              'contents': contents,
              'generationConfig': {
                'temperature': 0.55,
                'maxOutputTokens': 320,
              },
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (resp.statusCode != 200) return null;
      final decoded = jsonDecode(resp.body);
      final text = decoded['candidates']?[0]?['content']?['parts']?[0]?['text']
          ?.toString()
          .trim();
      if (text == null || text.isEmpty) return null;

      final lowerOut = text.toLowerCase();
      final looksRefusal = lowerOut.contains('outside') ||
          lowerOut.contains('luar skop') ||
          lowerOut.contains('dermatologist') ||
          lowerOut.contains('doktor');

      return AssistantReply(
        text: text,
        isGuardrailRefusal: looksRefusal,
        poweredByGemini: true,
        followUpChips: isMalay
            ? ['Cadangkan produk sesuai', 'Bina rutin AM/PM saya']
            : ['Recommend products for me', 'Build my AM/PM routine'],
      );
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // LANGUAGE AUTO-DETECTION (BM / MANGLISH vs ENGLISH)
  // ---------------------------------------------------------------------------

  static const List<String> _strongMalayTokens = [
    'boleh', 'tk', 'tak', 'takde', 'xde', 'mcm', 'mna', 'macam', 'mana',
    'nk', 'nak', 'mahu', 'sya', 'saya', 'aku', 'awk', 'awak', 'pstu',
    'pastu', 'lepas tu', 'lpstu', 'lps tu', 'kna', 'kena', 'buat apa',
    'muka', 'wajah', 'kulit', 'jaga', 'berminyak', 'kering', 'jerawat',
    'pakai', 'beli', 'murah', 'berapa', 'terangkan', 'cadang', 'cadangkan',
    'cadangan', 'parut', 'kusam', 'pori', 'pelembap', 'pencuci', 'kenapa',
    'sebab', 'tolong', 'bagus', 'elok', 'sesuai', 'apa', 'yg', 'dgn',
    'utk', 'kt', 'bawah', 'pagi', 'malam', 'merah', 'kemerahan', 'bina',
    'rutin', 'turutan', 'susunan', 'jeragat', 'hilangkan', 'rawat', 'cuci',
    'cerah', 'cerahkan', 'putih', 'sensitif', 'kombinasi', 'remaja',
    'terima kasih', 'mekasih', 'salam', 'assalamualaikum', 'hai',
    'bukan', 'tiada', 'tidak', 'pedih', 'terbakar', 'mengelupas', 'gatal',
  ];

  static const List<String> _englishMarkers = [
    'how', 'what', 'why', 'can i', 'should i', 'do i', 'is it', 'my',
    'skin', 'face', 'oily', 'dry', 'acne', 'recommend', 'best', 'under',
    'moisturiser', 'moisturizer', 'cleanser', 'routine', 'mix', 'safe',
    'want', 'buy', 'next', 'then', 'please', 'help', 'pretty', 'red',
    'burn', 'eczema', 'prescribe', 'icecream', 'ice cream', 'eat',
  ];

  /// Automatically detects whether the user's message is in Bahasa Melayu /
  /// Manglish or English so natural BM questions get BM replies even when the
  /// app UI toggle is set to EN!
  static bool detectReplyIsMalay(String lower, bool uiIsMalay) {
    int msHits = 0;
    for (final tok in _strongMalayTokens) {
      if (tok.contains(' ') ? lower.contains(tok) : _hasWord(lower, tok)) {
        msHits++;
      }
    }
    int enHits = 0;
    for (final tok in _englishMarkers) {
      if (tok.contains(' ') ? lower.contains(tok) : _hasWord(lower, tok)) {
        enHits++;
      }
    }
    if (msHits >= 1 && msHits >= enHits) return true;
    // Catch Manglish sentences like "hi, boleh explain tk mcm mna nk jaga muka"
    if (msHits >= 2) return true;
    if (enHits >= 1 && msHits == 0) return false;
    return uiIsMalay;
  }

  // ---------------------------------------------------------------------------
  // KEYWORD LISTS & GUARDRAILS
  // ---------------------------------------------------------------------------

  static const List<String> _profanityKeywords = [
    'shit', 'bullshit', 'fuck', 'fucking', 'fck', 'bitch', 'asshole', 'dick',
    'cock', 'pussy', 'poop', 'crap', 'wtf', 'stfu', 'babi', 'bodoh', 'bangang',
    'sial', 'celaka', 'pukimak', 'lancau', 'kimak', 'taik', 'tahi',
  ];

  static const List<String> _offTopicFoodAndGeneralWords = [
    'icecream', 'pizza', 'burger', 'nasi', 'mee', 'kfc', 'mcd', 'mcdonalds',
    'sushi', 'chicken', 'ayam', 'rice', 'noodle', 'bread', 'roti', 'cake',
    'kek', 'chocolate', 'coklat', 'coffee', 'kopi', 'boba', 'drink',
    'eat', 'eating', 'makan', 'lunch', 'dinner', 'breakfast', 'sarapan',
    'supper', 'food', 'makanan', 'recipe', 'resepi', 'cook', 'masak',
    'restaurant', 'kedai makan', 'football', 'soccer', 'bola', 'movie',
    'netflix', 'anime', 'song', 'music', 'lagu', 'weather', 'homework',
    'assignment', 'math', 'calculus', 'coding', 'python', 'java', 'game',
    'gaming', 'valorant', 'pubg', 'mlbb', 'minecraft', 'car', 'kereta',
    'motor', 'bitcoin', 'crypto', 'stock', 'saham', 'politics', 'politik',
    'president', 'election', 'girlfriend', 'boyfriend', 'crush', 'marry',
    'kahwin', 'joke', 'lawak', 'sing', 'nyanyi', 'poems', 'poem', 'story',
    'cerita',
  ];

  static const List<String> _offTopicPhrases = [
    'ice cream', 'what should i eat', 'makan apa', 'nak makan', 'world cup',
    'tell me a joke', 'buat lawak', 'who is the', 'siapa perdana',
    'capital of', 'solve this',
  ];

  static const List<String> _medicalKeywords = [
    'eczema', 'ekzema', 'psoriasis', 'fungal', 'kurap', 'ringworm', 'steroid',
    'hydrocortisone', 'isotretinoin', 'accutane', 'tretinoin', 'antibiotic',
    'antibiotik', 'infection', 'jangkitan', 'melanoma', 'cancer', 'kanser',
    'prescribe', 'prescription', 'ubat doktor', 'diagnose',
    'diagnosis penyakit', 'bleeding', 'berdarah', 'nanah', 'pus', 'pregnant',
    'mengandung', 'hamil', 'blister', 'melepuh', 'swollen', 'bengkak',
    'allergy', 'allergic', 'alergi', 'hives',
  ];

  static const List<String> _burnKeywords = [
    'burn', 'burning', 'burnt', 'sunburn', 'terbakar', 'melecur', 'pedih',
    'sting', 'stinging',
  ];

  static const List<String> _complimentWords = [
    'pretty', 'beautiful', 'handsome', 'gorgeous', 'cute', 'flawless',
    'perfect', 'nice', 'awesome', 'amazing', 'lovely', 'cantik', 'hensem',
    'lawa', 'comel', 'berseri', 'clean', 'bersih',
  ];

  static const List<String> _rednessIrritationWords = [
    'red', 'redness', 'flushed', 'rosy', 'merah', 'kemerahan', 'rash',
    'ruam', 'itch', 'itchy', 'gatal', 'peeling', 'mengelupas', 'irritated',
    'irritation', 'iritasi', 'inflamed', 'radang', 'sensitive', 'sensitif',
  ];

  static const List<String> _negationPatternWords = [
    "don't", 'dont', "doesn't", 'doesnt', 'do not', 'does not', 'no', 'not',
    'never', 'without', 'zero', 'free of', 'free from', 'clear of', 'tak ada',
    'takde', 'tiada', 'tidak ada', 'tak', 'tidak', 'bukan', 'xde', 'xda',
  ];

  static const List<String> _educationalIntentWords = [
    'explain', 'terangkan', 'terang', 'mcm mna', 'mcm mana', 'macam mana',
    'cara', 'jaga', 'how to', 'how do', 'how should', 'tips', 'petua',
    'panduan', 'guide', 'kenapa', 'why', 'punca', 'sebab', 'apa itu',
    'what is', 'what are', 'what do', 'fungsi', 'function', 'benefit',
    'benefits', 'kebaikan', 'beza', 'difference', 'perlu', 'patut',
    'boleh tak', 'boleh tk', 'can i', 'should i', 'is it safe', 'selamat ke',
    'selamat tak', 'berapa kali', 'how often', 'how many', 'tell me about',
  ];

  static const List<String> _explicitShoppingWords = [
    'buy', 'beli', 'recommend', 'recommendation', 'recommendations',
    'suggest', 'suggestion', 'cadang', 'cadangkan', 'cadangan', 'best',
    'terbaik', 'top', 'pick', 'picks', 'pilihan', 'find', 'cari', 'shop',
    'watsons', 'product', 'products', 'produk', 'budget', 'bajet', 'cheap',
    'murah', 'affordable', 'price', 'harga', 'under', 'below', 'bawah',
    'brand', 'jenama', 'senaraikan', 'list',
  ];

  static const List<String> _nextStepFollowUpPhrases = [
    'pstu', 'pastu', 'lepas tu', 'lpstu', 'lps tu', 'selepas itu',
    'then what', 'what next', 'what should i do', 'so what do i do',
    'what do i do', 'next step', 'langkah seterusnya', 'apa patut saya buat',
    'apa patut buat', 'kna buat apa', 'kena buat apa', 'nak buat apa',
    'nk buat apa', 'buat apa lagi', 'buat apa', 'ok then', 'and then',
    'now what', 'so next', 'what else', 'apa lagi', 'step seterusnya',
    'next apa', 'lepasni', 'lepas ni',
  ];

  static const List<String> _whyMoreFollowUpPhrases = [
    'kenapa', 'sebab apa', 'why', 'explain lagi', 'terangkan lagi',
    'tell me more', 'detail lagi', 'apa punca', 'how come', 'more info',
    'lagi detail',
  ];

  static const List<String> _usageFollowUpPhrases = [
    'macam mana nak pakai', 'mcm mna nk pakai', 'cara pakai', 'how to use',
    'how to apply', 'when to apply', 'when to use', 'berapa kali sehari',
    'pagi ke malam', 'morning or night', 'pakai bila', 'guna bila',
  ];

  static const List<String> _affirmativeFollowUpWords = [
    'ok', 'okay', 'okey', 'yes', 'ya', 'ye', 'yep', 'yeah', 'sure', 'boleh',
    'nak', 'nk', 'on', 'jom', 'please', 'pls', 'tunjukkan', 'show me',
  ];

  static bool _hasWord(String text, String word) {
    return RegExp(r'\b' + RegExp.escape(word) + r'\b').hasMatch(text);
  }

  static bool _isNegated(String lower, List<String> targetWords) {
    for (final target in targetWords) {
      final match =
          RegExp(r'\b' + RegExp.escape(target) + r'\b').firstMatch(lower);
      if (match == null) continue;
      final start = (match.start - 26).clamp(0, lower.length);
      final prefix = lower.substring(start, match.start);
      for (final neg in _negationPatternWords) {
        if (neg.contains(' ') ? prefix.contains(neg) : _hasWord(prefix, neg)) {
          return true;
        }
      }
    }
    return false;
  }

  static bool _hasAnyWord(String lower, List<String> words) {
    return words
        .any((w) => w.contains(' ') ? lower.contains(w) : _hasWord(lower, w));
  }

  /// Scores all entries in the curated Knowledge Base JSON and returns the
  /// strongest match (or null if no trigger hits).
  static KnowledgeBaseEntry? _matchKnowledgeBase(String lower) {
    KnowledgeBaseEntry? best;
    int bestScore = 0;

    for (final entry in _activeKb) {
      int score = 0;
      for (final trigger in entry.triggers) {
        final matched = trigger.contains(' ')
            ? lower.contains(trigger)
            : _hasWord(lower, trigger);
        if (matched && !_isNegated(lower, [trigger])) {
          // Multi-word exact phrases score higher than single words
          score += trigger.contains(' ') ? 5 : (trigger.length >= 6 ? 3 : 2);
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = entry;
      }
    }

    return bestScore >= 2 ? best : null;
  }

  /// Extracts active conversation context from recent multi-turn [history].
  static _ConversationContext _extractConversationContext(
    List<AssistantTurn> history,
  ) {
    if (history.isEmpty) return const _ConversationContext();

    KnowledgeBaseEntry? topic;
    String? skinType;
    bool lastBotOfferedProducts = false;
    bool alreadySharedNextStep = false;

    // Inspect last bot turn first for explicit offers / stage
    for (final turn in history.reversed) {
      if (!turn.isUser) {
        final lt = turn.text.toLowerCase();
        if (lt.contains('watsons') &&
            (lt.contains('?') ||
                lt.contains('want') ||
                lt.contains('nak saya') ||
                lt.contains('nak cadangan'))) {
          lastBotOfferedProducts = true;
        }
        if (lt.contains('langkah seterusnya') ||
            lt.contains('next step') ||
            lt.contains('next action plan')) {
          alreadySharedNextStep = true;
        }
        break;
      }
    }

    // Walk backward across last 8 turns to recall active topic & skin type
    final recent = history.reversed.take(8);
    for (final turn in recent) {
      final lt = turn.text.toLowerCase();
      // Skip initial generic greeting bubble so it doesn't pollute context
      if (!turn.isUser &&
          (lt.contains('penasihat skincare skin atelier') ||
              lt.contains('penasihat skincare skinai') ||
              lt.contains("i'm your skin atelier skincare advisor") ||
              lt.contains("i'm your skinai skincare advisor"))) {
        continue;
      }
      topic ??= _matchKnowledgeBase(lt);
      skinType ??= _extractSkinType(lt);
      if (topic != null && skinType != null) break;
    }

    skinType ??= topic?.relatedSkinType;

    return _ConversationContext(
      topic: topic,
      skinType: skinType,
      lastBotOfferedProducts: lastBotOfferedProducts,
      alreadySharedNextStep: alreadySharedNextStep,
    );
  }

  static AssistantReply respond({
    required String query,
    required bool isMalay,
    required List<Product> products,
    List<AssistantTurn> history = const [],
    Map<String, dynamic>? answers,
    ScanRecord? activeScan,
    GuestProfile? guest,
  }) {
    final q = query.trim();
    final lower = q.toLowerCase();

    // Auto-detect BM/Manglish vs English per message!
    final replyMalay = detectReplyIsMalay(lower, isMalay);

    if (q.isEmpty) {
      return AssistantReply(
        text: replyMalay
            ? 'Sila taip soalan tentang jenis kulit, ramuan skincare, bajet produk atau rutin harian anda.'
            : 'Please type a question about your skin type, skincare ingredients, budget picks, or daily routine.',
      );
    }

    // 0. PROFANITY / RUDE / INAPPROPRIATE GUARDRAIL
    if (_hasAnyWord(lower, _profanityKeywords)) {
      return AssistantReply(
        isGuardrailRefusal: true,
        text: replyMalay
            ? 'Maaf, mari kita kekalkan perbualan yang sopan ya 😊 Saya di sini untuk membantu hal penjagaan kulit sahaja. Jika ada masalah kulit sebenar seperti jerawat, kemerahan, kulit kering atau berminyak, kongsikan dengan saya!'
            : 'Let\'s keep things friendly and respectful 😊 I\'m here to help with real skincare questions. If something is bothering your skin — like breakouts, redness, dryness, or oiliness — tell me what you\'re experiencing and I\'ll gladly help!',
        followUpChips: replyMalay
            ? ['Muka saya kemerahan', 'Cara jaga kulit kering', 'Bina rutin AM/PM']
            : ['My face feels red/irritated', 'How to care for dry skin', 'Build my AM/PM routine'],
      );
    }

    // 1. STRONG OFF-TOPIC / FOOD / GENERAL GUARDRAIL
    final hasOffTopic = _offTopicPhrases.any(lower.contains) ||
        _hasAnyWord(lower, _offTopicFoodAndGeneralWords);
    final mentionsFaceOrSkin =
        _hasAnyWord(lower, ['face', 'skin', 'muka', 'wajah', 'kulit']);
    final mentionsRealSkincareTerm = _hasAnyWord(lower, [
      'cleanser', 'moisturiser', 'moisturizer', 'sunscreen', 'spf', 'serum',
      'toner', 'niacinamide', 'retinol', 'salicylic', 'ceramide', 'hyaluronic',
      'routine', 'rutin', 'inci', 'watsons', 'acne', 'jerawat', 'oily', 'dry',
      'pencuci', 'pelembap',
    ]);

    if (hasOffTopic && !mentionsRealSkincareTerm) {
      if (mentionsFaceOrSkin &&
          (lower.contains('ice cream') ||
              _hasWord(lower, 'icecream') ||
              _hasAnyWord(lower, ['food', 'makanan', 'chocolate', 'cake', 'pizza', 'nasi']))) {
        return AssistantReply(
          isGuardrailRefusal: true,
          text: replyMalay
              ? 'Haha, makanan untuk dimakan — bukan rutin skincare! 😄 Bilas sahaja muka dengan air suam dan pencuci muka lembut. Kalau ada soalan skincare sebenar (jenis kulit, ramuan INCI, atau produk Watsons), tanya saja saya!'
              : 'Haha, that belongs on a plate, not in a skincare routine! 😄 Just rinse it off gently with lukewarm water and a mild cleanser. Whenever you have a real skincare question — like ingredients, routines, or Watsons picks — I\'m here to help!',
          followUpChips: replyMalay
              ? ['Pencuci muka lembut', 'Bina rutin AM/PM saya']
              : ['Gentle facial cleansers', 'Build my AM/PM routine'],
        );
      }

      return AssistantReply(
        isGuardrailRefusal: true,
        text: replyMalay
            ? 'Maaf ya, soalan itu berada di luar skop Skin Atelier 😊 Saya hanya boleh membantu tentang analisis kulit, ramuan skincare (INCI), rutin harian dan cadangan produk Watsons Malaysia. Ada apa-apa tentang kulit yang awak ingin tanya?'
            : 'I\'m sorry, I can\'t help with that topic since it\'s outside Skin Atelier\'s skincare focus 😊 I specialize in skin types, INCI ingredients, skincare routines, and Watsons Malaysia product matches. Is there anything about your skin I can help with today?',
        followUpChips: replyMalay
            ? ['Cara jaga kulit berminyak', 'Boleh campur Retinol & AHA?', 'Bina rutin AM/PM']
            : ['How to care for oily skin', 'Can I mix Retinol & AHA?', 'Build my AM/PM routine'],
      );
    }

    // 2. STRICT MEDICAL GUARDRAIL
    if (_hasAnyWord(lower, _medicalKeywords)) {
      return AssistantReply(
        isGuardrailRefusal: true,
        text: replyMalay
            ? 'Maaf, Skin Atelier ialah penasihat skincare bukan perubatan dan tidak boleh mendiagnosis penyakit kulit, alahan teruk, keselamatan kehamilan atau memberi ubat preskripsi. Sila berjumpa doktor atau dermatologis bertauliah untuk rawatan selamat.'
            : 'I\'m sorry — Skin Atelier is a non-medical skincare advisor and cannot diagnose medical skin conditions, severe allergic reactions, pregnancy safety, or prescribe medication. Please consult a certified doctor or dermatologist.',
        followUpChips: replyMalay
            ? ['Pelembap untuk kulit sensitif', 'Apa fungsi Ceramide?']
            : ['Gentle moisturiser for sensitive skin', 'What do Ceramides do?'],
      );
    }

    // 3. SKIN BURN / SUNBURN / STINGING SAFETY GUARDRAIL
    if (_hasAnyWord(lower, _burnKeywords)) {
      return AssistantReply(
        isGuardrailRefusal: true,
        text: replyMalay
            ? '⚠️ Panduan Keselamatan Kulit Terbakar / Pedih:\n• Jika kulit melecur teruk, melepuh, luka terbuka atau sangat sakit, JANGAN sapu produk skincare — bilas lembut dengan air sejuk dan terus jumpa doktor.\n• Jika hanya pedih ringan akibat sunburn atau produk terlalu kuat:\n  1. Hentikan semua bahan aktif (Retinol, AHA/BHA, Vitamin C, skrub).\n  2. Cuci dengan air sejuk / pencuci bebas pewangi.\n  3. Tenangkan kulit dengan pelembap berasas Panthenol, Centella (Cica) atau Ceramide tanpa pewangi & alkohol.\n  4. Elakkan panas matahari dan rujuk doktor jika pedih berlarutan.'
            : '⚠️ Skin Burn / Stinging Safety Advice:\n• If your skin has a severe thermal/chemical burn, blistering, open skin, or intense pain, DO NOT apply regular skincare — rinse gently with cool water and see a doctor immediately.\n• If it\'s mild sunburn or stinging from a strong product:\n  1. Pause all strong actives right away (Retinol, AHA/BHA, Vitamin C, scrubs).\n  2. Rinse with cool water and use only a fragrance-free gentle cleanser.\n  3. Soothe with Panthenol (B5), Centella (Cica), or Ceramide barrier cream (fragrance- & alcohol-free).\n  4. Avoid direct sun and see a dermatologist if stinging continues.',
        followUpChips: replyMalay
            ? ['Pelembap untuk kulit sensitif', 'Apa fungsi Ceramide?']
            : ['Moisturiser for sensitive skin', 'What do Ceramides do?'],
      );
    }

    // 4. GREETING / THANKS / WHO ARE YOU (only when short & standalone)
    final wordCount = lower.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    if (RegExp(r'^(hi|hello|hey|hai|hye|salam|assalamualaikum|good morning|good afternoon|good evening|selamat pagi|selamat petang)\b')
            .hasMatch(lower) &&
        wordCount <= 4) {
      final name = (guest?.nickname.isNotEmpty == true && guest!.nickname != 'Guest')
          ? ' ${guest.nickname}'
          : '';
      return AssistantReply(
        text: replyMalay
            ? 'Hai$name! 👋 Saya Penasihat Skincare Skin Atelier. Awak boleh berbual panjang dengan saya — tanya cara jaga kulit (berminyak, kering, jerawat, kusam), semak ramuan INCI, tanya langkah seterusnya, atau cari produk Watsons ikut bajet RM. Nak sembang tentang apa hari ini?'
            : 'Hi$name! 👋 I\'m your Skin Atelier Skincare Advisor. Feel free to have a full conversation with me — ask how to care for oily, dry, acne-prone, or dull skin, check INCI ingredients, ask follow-up questions, or find Watsons MY picks within your RM budget!',
        followUpChips: replyMalay
            ? ['Cara jaga kulit berminyak', 'Muka saya kemerahan', 'Bina rutin AM/PM']
            : ['How to care for oily skin', 'My face feels red', 'Build my AM/PM routine'],
      );
    }

    if (_hasAnyWord(lower, ['thank', 'thanks', 'tq', 'ty', 'terima kasih', 'mekasih']) &&
        wordCount <= 6) {
      return AssistantReply(
        text: replyMalay
            ? 'Sama-sama! 😊 Semoga kulit awak sentiasa sihat dan berseri. Kalau ada apa-apa soalan susulan tentang rutin, ramuan atau produk, tanya je bila-bila masa!'
            : 'You\'re very welcome! 😊 Wishing you healthy, glowing skin. Feel free to ask any follow-up anytime!',
      );
    }

    if (lower.contains('who are you') ||
        lower.contains('what are you') ||
        lower.contains('what can you do') ||
        lower.contains('siapa awak') ||
        lower.contains('awak boleh buat apa')) {
      return AssistantReply(
        text: replyMalay
            ? 'Saya Penasihat Skincare AI dalam aplikasi Skin Atelier! Saya disokong oleh **36 topik pangkalan pengetahuan skincare dwibahasa** serta **${products.where((p) => p.isFacialProduct).length} produk Watsons Malaysia** — saya boleh terangkan cara jaga kulit, sambung perbualan susulan, semak ramuan INCI dan bina rutin AM/PM awak!'
            : 'I\'m the AI Skincare Advisor inside Skin Atelier! Powered by a **36-topic curated Skincare Knowledge Base** plus **${products.where((p) => p.isFacialProduct).length} verified Watsons Malaysia products** — I can explain skincare routines, remember follow-up questions, decode INCI ingredients, and match products to your RM budget!',
        followUpChips: replyMalay
            ? ['Cara jaga kulit berminyak', 'Bina rutin AM/PM saya']
            : ['How to care for oily skin', 'Build my AM/PM routine'],
      );
    }

    // 5. MULTI-TURN CONVERSATION MEMORY & FOLLOW-UP RESOLVER!
    // Handles: "pstu sya kna buat apa", "lepas tu?", "kenapa?", "yang murah?", "ok nak!"
    final convCtx = _extractConversationContext(history);
    final extractedPositiveSkin = _extractSkinType(lower);
    final extractedPositiveConcerns = _extractConcerns(lower);
    final wantedCat = _extractCategory(lower);
    final wantedBrand = _extractBrand(lower, products);
    final maxRm = _extractMaxBudget(lower);
    final isExplicitShop = _hasAnyWord(lower, _explicitShoppingWords) || maxRm != null;
    final isEducational = _hasAnyWord(lower, _educationalIntentWords);

    final isNextStepFollowUp = _hasAnyWord(lower, _nextStepFollowUpPhrases);
    final isWhyFollowUp =
        _hasAnyWord(lower, _whyMoreFollowUpPhrases) && wordCount <= 8;
    final isUsageFollowUp = _hasAnyWord(lower, _usageFollowUpPhrases);
    final isShortAffirmative = wordCount <= 3 &&
        _hasAnyWord(lower, _affirmativeFollowUpWords) &&
        extractedPositiveSkin == null &&
        wantedCat == null;

    if (convCtx.hasContext &&
        extractedPositiveSkin == null &&
        extractedPositiveConcerns.isEmpty &&
        wantedBrand == null) {
      // A. User asks "pstu sya kna buat apa" / "what should I do next?"
      if (isNextStepFollowUp) {
        if (convCtx.topic != null && !convCtx.alreadySharedNextStep) {
          final t = convCtx.topic!;
          final teenNote = guest?.isTeenOrChild == true
              ? (replyMalay
                  ? '\n\n🛡️ Mod Remaja (<18): Kekalkan 3 langkah lembut tanpa Retinol atau asid kuat.'
                  : '\n\n🛡️ Teen Mode (<18): Keep it to 3 gentle barrier steps — skip Retinol & harsh acids.')
              : '';
          return AssistantReply(
            text: (replyMalay ? t.nextStepMs : t.nextStepEn) + teenNote,
            followUpChips: replyMalay
                ? [
                    'Ya, cadangkan produk sesuai',
                    'Pencuci bawah RM30',
                    'Kenapa boleh jadi macam tu?',
                  ]
                : [
                    'Yes, recommend matching products',
                    'Cleanser under RM30',
                    'Why does this happen?',
                  ],
          );
        }
        // Already gave next step -> advance smoothly to matched Watsons picks!
        return _recommendFromCatalogue(
          lower: lower,
          isMalay: replyMalay,
          products: products,
          answers: answers,
          activeScan: activeScan,
          guest: guest,
          querySkinType: convCtx.skinType,
          queryConcerns: convCtx.topic?.relatedConcerns ?? const [],
          wantedCat: wantedCat,
          maxRm: maxRm,
        );
      }

      // B. User says "yes / ok / nak / boleh" right after bot offered products or next step
      if (isShortAffirmative) {
        if (convCtx.lastBotOfferedProducts || convCtx.alreadySharedNextStep) {
          return _recommendFromCatalogue(
            lower: lower,
            isMalay: replyMalay,
            products: products,
            answers: answers,
            activeScan: activeScan,
            guest: guest,
            querySkinType: convCtx.skinType,
            queryConcerns: convCtx.topic?.relatedConcerns ?? const [],
            wantedCat: wantedCat,
            maxRm: maxRm ?? 45.0,
          );
        }
        if (convCtx.topic != null) {
          final t = convCtx.topic!;
          return AssistantReply(
            text: replyMalay ? t.nextStepMs : t.nextStepEn,
            followUpChips: replyMalay ? t.chipsMs : t.chipsEn,
          );
        }
      }

      // C. User asks "kenapa?" / "why?" / "explain lagi"
      if (isWhyFollowUp && convCtx.topic != null) {
        final t = convCtx.topic!;
        final whyText = replyMalay ? t.whyMs : t.whyEn;
        return AssistantReply(
          text: replyMalay
              ? '**Sebab & Punca (${t.titleMs}):**\n$whyText\n\nKalau awak nak, saya boleh susunkan langkah rutin AM/PM atau cadangkan produk Watsons yang paling sesuai!'
              : '**Why This Happens (${t.titleEn}):**\n$whyText\n\nIf you\'d like, I can walk you through the exact AM/PM steps or suggest Watsons MY picks that help!',
          followUpChips: replyMalay
              ? ['Pstu saya kena buat apa?', 'Cadangkan produk sesuai']
              : ['What should I do next?', 'Recommend matching products'],
        );
      }

      // D. User asks "macam mana nak pakai?" / "how to use?"
      if (isUsageFollowUp && convCtx.topic != null) {
        final t = convCtx.topic!;
        return AssistantReply(
          text: replyMalay
              ? '**Cara Pakai & Turutan (${t.titleMs}):**\n${t.nextStepMs}'
              : '**How & When to Apply (${t.titleEn}):**\n${t.nextStepEn}',
          followUpChips: replyMalay
              ? ['Turutan pakai skincare', 'Cadangkan produk bawah RM40']
              : ['Correct skincare order', 'Picks under RM40'],
        );
      }

      // E. User asks "produk apa bagus?" / "yang murah?" using previous topic context!
      if (isExplicitShop && wantedCat == null && maxRm == null && wordCount <= 8) {
        return _recommendFromCatalogue(
          lower: lower,
          isMalay: replyMalay,
          products: products,
          answers: answers,
          activeScan: activeScan,
          guest: guest,
          querySkinType: convCtx.skinType,
          queryConcerns: convCtx.topic?.relatedConcerns ?? const [],
          maxRm: lower.contains('murah') || lower.contains('cheap') ? 35.0 : null,
        );
      }
    }

    // 6. POSITIVE COMPLIMENT / HEALTHY SKIN STATEMENT ("my face is pretty")
    final hasCompliment = _hasAnyWord(lower, _complimentWords) &&
        !_isNegated(lower, _complimentWords);
    if (hasCompliment && mentionsFaceOrSkin && !isExplicitShop) {
      return AssistantReply(
        text: replyMalay
            ? 'Wah, seronok dengar tu — yakin dan berseri! ✨ Untuk kekalkan kulit yang cantik dan sihat jangka panjang:\n1. Jangan tinggal pelindung UV SPF 50+ setiap pagi (kunci utama elak penuaan & kusam).\n2. Guna pencuci muka lembut pH rendah & pelembap ringan setiap hari.\n3. Cuba ciri "Ramalan Kulit 5 Tahun AI" selepas imbas muka untuk lihat potensi glow awak!'
            : 'Love that confidence — glowing skin is the best accessory! ✨ To keep your skin looking healthy and radiant long-term:\n1. Never skip broad-spectrum SPF 50+ every morning (the #1 secret to youthful skin).\n2. Stick to a gentle low-pH cleanser and barrier-supporting moisturiser.\n3. Try our "AI 5-Year Skin Forecast" after a face scan to preview your long-term glow!',
        followUpChips: replyMalay
            ? ['Cadangkan sunscreen ringan', 'Bina rutin kekalkan glow']
            : ['Recommend a light sunscreen', 'Build a glow maintenance routine'],
      );
    }

    // 7. NEGATION-AWARE CONCERN CHECK ("my face dont have acne")
    final negatedAcne =
        _hasAnyWord(lower, ['acne', 'pimple', 'pimples', 'blemish', 'breakout', 'jerawat']) &&
            _isNegated(lower, ['acne', 'pimple', 'pimples', 'blemish', 'breakout', 'jerawat']);
    final negatedOily = _hasAnyWord(lower, ['oily', 'berminyak']) &&
        _isNegated(lower, ['oily', 'berminyak']);
    final negatedDry = _hasAnyWord(lower, ['dry', 'dryness', 'kering']) &&
        _isNegated(lower, ['dry', 'dryness', 'kering']);
    final negatedRed = _hasAnyWord(lower, ['red', 'redness', 'merah', 'kemerahan']) &&
        _isNegated(lower, ['red', 'redness', 'merah', 'kemerahan']);

    if ((negatedAcne || negatedOily || negatedDry || negatedRed) &&
        extractedPositiveSkin == null &&
        extractedPositiveConcerns.isEmpty &&
        wantedCat == null &&
        wantedBrand == null &&
        maxRm == null) {
      final clearOf = negatedAcne
          ? (replyMalay ? 'jerawat' : 'acne')
          : (negatedOily
              ? (replyMalay ? 'masalah berminyak' : 'oiliness')
              : (negatedDry
                  ? (replyMalay ? 'kekeringan' : 'dryness')
                  : (replyMalay ? 'kemerahan' : 'redness')));
      return AssistantReply(
        text: replyMalay
            ? 'Bagus sangat kulit awak bebas daripada $clearOf! 🎉 Jadi awak tidak perlukan rawatan $clearOf yang kuat. Apa fokus utama yang awak mahu sekarang — hidrasi & kelembapan, cerahkan kulit kusam, penjagaan pori, atau perlindungan UV harian?'
            : 'That\'s awesome that your skin is clear of $clearOf! 🎉 You definitely don\'t need harsh $clearOf treatments then. What would you like to focus on instead — deep hydration, brightening dull tone, pore care, anti-aging, or daily SPF protection?',
        followUpChips: replyMalay
            ? ['Cara cerahkan kulit kusam', 'Cadangkan pelembap ringan', 'Sunscreen terbaik']
            : ['Brightening & glass skin', 'Lightweight moisturisers', 'Best daily sunscreen'],
      );
    }

    // 8. VAGUE / SINGLE-WORD INPUT ("face", "my face", "kulit")
    final words = lower
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final isJustVagueSkinWord = words.length <= 3 &&
        words.every((w) => const {
              'my', 'the', 'a', 'is', 'are', 'face', 'skin', 'skincare',
              'muka', 'wajah', 'kulit', 'saya', 'sya', 'aku', 'ni', 'ini',
              'help', 'tolong', 'please', 'pls', 'check', 'semak', 'about',
              'tentang',
            }.contains(w));
    if (isJustVagueSkinWord) {
      return AssistantReply(
        text: replyMalay
            ? 'Saya sedia bantu tentang kulit wajah awak! 😊 Ceritakan sedikit apa yang awak rasa atau cari — contohnya:\n• "Boleh explain mcm mna nak jaga kulit berminyak?"\n• "Muka saya kemerahan dan sensitif"\n• "Saya nak beli pelembap untuk kulit kering bawah RM50"\n• "Boleh campur Niacinamide dengan Vitamin C?"'
            : 'I\'d love to help with your face! 😊 Tell me a bit more about what you\'re experiencing or looking for — for example:\n• "How do I care for oily skin?"\n• "My face feels red and tight"\n• "Recommend a moisturiser for dry skin under RM50"\n• "Can I mix Niacinamide and Vitamin C?"',
        followUpChips: replyMalay
            ? ['Cara jaga kulit berminyak', 'Cara jaga kulit kering', 'Muka saya kemerahan']
            : ['How to care for oily skin', 'How to care for dry skin', 'My face is red'],
      );
    }

    // 9. PRIVACY / PDPA / 80% AI GATE / QR PASSPORT FAQ
    if (_hasAnyWord(lower, [
          'privacy', 'privasi', 'pdpa', 'qr', 'passport', 'pasport',
          'accuracy', 'ketepatan', 'supabase', 'database',
        ]) ||
        lower.contains('80%')) {
      return AssistantReply(
        text: replyMalay
            ? 'Skin Atelier mematuhi **PDPA 2010 Malaysia**: swafoto muka dan nama TIDAK pernah dimuat naik ke pelayan awan (100% diproses pada peranti). Jika pengguna memilih *Opt-In*, hanya statistik tanpa nama (kumpulan umur & jenis kulit) direkodkan secara selamat. Model CNN kami mencapai ketepatan ujian 87.01% dengan pintu keselamatan ≥80%!'
            : 'Skin Atelier follows **Malaysia PDPA 2010**: facial selfies and personal names NEVER leave your device (100% on-device AI). Only if a user explicitly opts in are anonymous aggregate stats (age range & skin type) logged safely. Our CNN reaches 87.01% test accuracy with an ≥80% confidence gate!',
        followUpChips: replyMalay
            ? ['Cadangkan produk untuk saya', 'Bina rutin AM/PM saya']
            : ['Recommend for my skin', 'Build my AM/PM routine'],
      );
    }

    // 10. ACTIVE LAYERING / MIXING QUESTIONS
    if (_hasAnyWord(lower, ['mix', 'layer', 'layering', 'combine', 'together', 'campur', 'gabung', 'sekali'])) {
      if (_hasWord(lower, 'retinol') &&
          _hasAnyWord(lower, ['aha', 'bha', 'salicylic', 'glycolic', 'lactic', 'vitamin c'])) {
        return AssistantReply(
          text: replyMalay
              ? 'Elakkan menggabungkan Retinol dengan AHA/BHA atau Vitamin C kuat pada waktu yang sama kerana mudah menyebabkan iritasi. Cara paling selamat:\n• Vitamin C → Waktu Pagi (AM) + SPF 50+\n• Retinol → Malam A\n• AHA/BHA → Malam B (selang-selikan).'
              : 'Avoid layering Retinol with strong AHA/BHA or Vitamin C in the same routine — it raises irritation risk. The safest schedule:\n• Vitamin C → Morning (AM) + SPF 50+\n• Retinol → Night A\n• AHA/BHA → Night B (alternate nights).',
          followUpChips: replyMalay
              ? ['Turutan pakai skincare', 'Pelembap Ceramide']
              : ['Correct skincare order', 'Ceramide moisturisers'],
        );
      }
      if (_hasWord(lower, 'niacinamide') &&
          (_hasAnyWord(lower, ['salicylic', 'bha', 'hyaluronic', 'ceramide', 'retinol', 'centella']) ||
              lower.contains('vitamin c'))) {
        return AssistantReply(
          text: replyMalay
              ? 'Ya, sangat serasi & selamat! Niacinamide ialah pasangan terbaik untuk Salicylic Acid (BHA), Hyaluronic Acid, Ceramides, Centella, Retinol mahupun Vitamin C moden — ia membantu menenangkan kulit dan menguatkan *skin barrier*.'
              : 'Yes, totally safe! Niacinamide pairs wonderfully with Salicylic Acid (BHA), Hyaluronic Acid, Ceramides, Centella, Retinol, and modern Vitamin C — it helps calm irritation and strengthen your barrier.',
        );
      }
      return AssistantReply(
        text: replyMalay
            ? 'Panduan ringkas gabungan bahan aktif:\n• Selamat digabung: Niacinamide + Hyaluronic Acid / Ceramide / BHA / Centella.\n• Asingkan Pagi & Malam: Vitamin C (Pagi) + Retinol (Malam).\n• Selang malam: Jangan tindih Retinol dengan AHA/BHA kuat.\nTip: Gunakan skrin Compare dalam Skin Atelier untuk semakan konflik automatik bagi 2–3 produk!'
            : 'Quick active layering guide:\n• Great together: Niacinamide + Hyaluronic Acid / Ceramides / BHA / Centella.\n• Split AM/PM: Vitamin C in the morning, Retinol at night.\n• Alternate nights: Don\'t stack Retinol + strong AHA/BHA together.\nTip: Compare 2–3 products in Skin Atelier Compare for automatic conflict checks!',
      );
    }

    // 11. REDNESS / IRRITATED FACE (Empathetic explanation + calming Watsons picks)
    final isRedness = _hasAnyWord(lower, _rednessIrritationWords) &&
        !_isNegated(lower, _rednessIrritationWords);
    if (isRedness && wantedCat == null && wantedBrand == null && !isExplicitShop) {
      final soothingPicks = _quickPickLines(
        products: products,
        answers: {
          if (answers != null) ...answers,
          'budget': 'Not sure',
          'productCategories': <String>[],
          'sensitivity': 'Often',
          'skinConcerns': ['Redness'],
        },
        limit: 2,
      );
      return AssistantReply(
        text: replyMalay
            ? 'Kemerahan atau rasa merengsa pada wajah biasanya tanda *skin barrier* sedang sensitif atau terlalu kering/terdedah panas:\n1. Hentikan bahan aktif kuat (Retinol, AHA/BHA, skrub) buat beberapa hari.\n2. Pilih formula bebas pewangi & bebas alkohol pengering dengan bahan penenang seperti **Centella Asiatica (Cica), Panthenol (B5) atau Ceramide**.\n3. Wajib lindungi kulit dengan sunscreen lembut pada waktu pagi.\n${soothingPicks.isNotEmpty ? '\nPilihan menenangkan daripada katalog Watsons MY:\n$soothingPicks' : ''}\n⚠️ Jika kemerahan disertai bengkak, melepuh atau gatal melampau, rujuk doktor kulit.'
            : 'Facial redness or irritation usually means your skin barrier is stressed, over-exfoliated, or reactive:\n1. Pause strong actives (Retinol, AHA/BHA, scrubs) for a few days.\n2. Switch to fragrance-free, alcohol-free formulas with calming **Centella (Cica), Panthenol (B5), or Ceramides**.\n3. Protect daily with a gentle broad-spectrum sunscreen.\n${soothingPicks.isNotEmpty ? '\nCalming Watsons MY picks to consider:\n$soothingPicks' : ''}\n⚠️ If redness spreads, swells, or feels hot/painful, please check with a doctor.',
        followUpChips: replyMalay
            ? ['Pstu saya kena buat apa?', 'Pelembap untuk kulit sensitif', 'Apa fungsi Ceramide?']
            : ['What should I do next?', 'Moisturiser for sensitive skin', 'What do Ceramides do?'],
      );
    }

    // 12. EXPLAIN-FIRST CURATED KNOWLEDGE BASE MATCH (36 Bilingual Topics!)
    // Triggers BEFORE product dump whenever user asks "explain / mcm mna / cara jaga /
    // how to / what is / tips / why" OR mentions a pure knowledge topic without shopping intent!
    final kbMatch = _matchKnowledgeBase(lower);
    if (kbMatch != null &&
        (!isExplicitShop || isEducational) &&
        wantedBrand == null &&
        maxRm == null &&
        !(isExplicitShop && wantedCat != null)) {
      final title = replyMalay ? kbMatch.titleMs : kbMatch.titleEn;
      final body = replyMalay ? kbMatch.answerMs : kbMatch.answerEn;
      final teenWarn = (kbMatch.id == 'ingredient_retinol' &&
              guest?.isTeenOrChild == true)
          ? (replyMalay
              ? '\n\n🛡️ Amaran Umur (<18): Retinol TIDAK digalakkan untuk umur bawah 18 tahun.'
              : '\n\n🛡️ Age Alert (<18): Retinol is NOT recommended for under-18 skin.')
          : '';
      return AssistantReply(
        text: '**$title**\n\n$body$teenWarn',
        followUpChips: replyMalay ? kbMatch.chipsMs : kbMatch.chipsEn,
      );
    }

    // 13. ROUTINE BUILDER
    if (_hasAnyWord(lower, ['routine', 'rutin', 'pagi', 'malam']) ||
        RegExp(r'\bam\s*/\s*pm\b').hasMatch(lower)) {
      final st = extractedPositiveSkin ??
          convCtx.skinType ??
          answers?['skinType']?.toString() ??
          activeScan?.skinType ??
          'Combination';
      final teenNote = guest?.isTeenOrChild == true
          ? (replyMalay
              ? '\n\n🛡️ Mod Remaja (<18): Kekalkan rutin 3 langkah lembut tanpa Retinol atau asid kuat.'
              : '\n\n🛡️ Teen Mode (<18): Stick to a gentle 3-step barrier routine without Retinol or harsh acids.')
          : '';
      return AssistantReply(
        text: replyMalay
            ? 'Cadangan Rutin Ringkas untuk Kulit $st:\n\n☀️ PAGI (AM):\n1. Pencuci muka lembut pH rendah\n2. Serum ringan (Niacinamide / Hidrasi)\n3. Pelembap sesuai jenis kulit\n4. Pelindung UV SPF 50+ PA++++\n\n🌙 MALAM (PM):\n1. Pencuci muka lembut (atau *double cleanse* jika bermekap/SPF kalis air)\n2. Rawatan sasaran mengikut masalah kulit\n3. Pelembap pemulih barrier (Ceramide / Panthenol)$teenNote'
            : 'Suggested Simple Routine for $st Skin:\n\n☀️ MORNING (AM):\n1. Low-pH gentle cleanser\n2. Lightweight serum (Niacinamide / Hydrating)\n3. Skin-type matched moisturiser\n4. Broad-spectrum SPF 50+ PA++++\n\n🌙 NIGHT (PM):\n1. Gentle cleanser (double cleanse if wearing makeup/waterproof SPF)\n2. Targeted treatment matched to your concerns\n3. Barrier-repair moisturiser (Ceramides / Panthenol)$teenNote',
        followUpChips: replyMalay
            ? ['Pencuci bawah RM30', 'Pelembap terbaik untuk kulit $st']
            : ['Cleanser under RM30', 'Best moisturiser for $st skin'],
      );
    }

    // 14. EXPLICIT PRODUCT RECOMMENDATION / SHOPPING INTENT
    final hasValidShoppingTrigger = isExplicitShop ||
        wantedCat != null ||
        wantedBrand != null ||
        maxRm != null ||
        extractedPositiveSkin != null ||
        extractedPositiveConcerns.isNotEmpty;

    if (hasValidShoppingTrigger) {
      return _recommendFromCatalogue(
        lower: lower,
        isMalay: replyMalay,
        products: products,
        answers: answers,
        activeScan: activeScan,
        guest: guest,
        querySkinType: extractedPositiveSkin ?? convCtx.skinType,
        queryConcerns: extractedPositiveConcerns.isNotEmpty
            ? extractedPositiveConcerns
            : (convCtx.topic?.relatedConcerns ?? const []),
        wantedCat: wantedCat,
        queryBrand: wantedBrand,
        maxRm: maxRm,
      );
    }

    // 15. SMART CLARIFYING FALLBACK (if user mentions face/skin or asks a short open follow-up)
    if (mentionsFaceOrSkin || isNextStepFollowUp) {
      return AssistantReply(
        text: replyMalay
            ? 'Saya sedia bantu! 😊 Untuk cadangan paling tepat, beritahu saya jenis kulit atau masalah utama awak (contoh: berminyak, kering, jerawat, kusam, pori) — atau cuba pilih salah satu topik di bawah!'
            : 'I\'d love to help with your skin! 😊 Could you share a bit more detail — like whether your skin feels oily, dry, dull, or acne-prone — or tap one of the topics below?',
        followUpChips: replyMalay
            ? ['Cara jaga kulit berminyak', 'Cara jaga kulit kering', 'Bina rutin AM/PM']
            : ['How to care for oily skin', 'How to care for dry skin', 'Build my AM/PM routine'],
      );
    }

    // 16. POLITE OUT-OF-SCOPE GUARDRAIL FOR EVERYTHING ELSE
    return AssistantReply(
      isGuardrailRefusal: true,
      text: replyMalay
          ? 'Maaf ya, soalan itu berada di luar skop Skin Atelier 😊 Saya hanya boleh menjawab tentang penjagaan kulit, jenis kulit, ramuan INCI, rutin harian dan produk Watsons Malaysia. Cuba tanya saya tentang kulit atau produk skincare!'
          : 'I\'m sorry, that topic is outside Skin Atelier\'s skincare scope 😊 I can only help with skin analysis, INCI ingredients, skincare routines, and our verified Watsons Malaysia catalogue. Ask me anything about your skin!',
      followUpChips: replyMalay
          ? ['Cara jaga kulit berminyak', 'Boleh campur Retinol & AHA?', 'Bina rutin AM/PM']
          : ['How to care for oily skin', 'Can I mix Retinol & AHA?', 'Build my AM/PM routine'],
    );
  }

  static String? _extractSkinType(String lower) {
    if (_hasAnyWord(lower, ['dry', 'dryness', 'kering', 'flaky']) &&
        !_isNegated(lower, ['dry', 'dryness', 'kering', 'flaky'])) {
      return 'Dry';
    }
    if (_hasAnyWord(lower, ['oily', 'berminyak', 'sebum', 'greasy']) &&
        !_isNegated(lower, ['oily', 'berminyak', 'sebum', 'greasy'])) {
      return 'Oily';
    }
    if (_hasAnyWord(lower, ['combination', 'kombinasi']) &&
        !_isNegated(lower, ['combination', 'kombinasi'])) {
      return 'Combination';
    }
    if (_hasWord(lower, 'normal') && !_isNegated(lower, ['normal'])) {
      return 'Normal';
    }
    return null;
  }

  static List<String> _extractConcerns(String lower) {
    final concerns = <String>[];
    if (_hasAnyWord(lower, ['acne', 'pimple', 'pimples', 'blemish', 'breakout', 'jerawat']) &&
        !_isNegated(lower, ['acne', 'pimple', 'pimples', 'blemish', 'breakout', 'jerawat'])) {
      concerns.add('Acne');
    }
    if (_hasAnyWord(lower, ['pore', 'pores', 'pori']) &&
        !_isNegated(lower, ['pore', 'pores', 'pori'])) {
      concerns.add('Visible pores');
    }
    if (_hasAnyWord(lower, ['blackhead', 'blackheads']) &&
        !_isNegated(lower, ['blackhead', 'blackheads'])) {
      concerns.add('Blackheads');
    }
    if (_hasAnyWord(lower, [
          'dark spot', 'dark spots', 'pigmentation', 'pigmentasi', 'parut',
          'scar', 'dull', 'kusam', 'brightening', 'cerah',
        ]) &&
        !_isNegated(lower, ['dark spot', 'pigmentation', 'parut', 'dull', 'kusam'])) {
      concerns.add('Pigmentation');
    }
    if (_hasAnyWord(lower, ['dry', 'kering', 'flaky']) &&
        !_isNegated(lower, ['dry', 'kering', 'flaky'])) {
      concerns.add('Dry-looking areas');
    }
    return concerns;
  }

  static String? _extractCategory(String lower) {
    if (_hasAnyWord(lower, ['cleanser', 'pencuci', 'face wash', 'facial wash'])) {
      return 'Cleanser';
    }
    if (_hasAnyWord(lower, ['moisturiser', 'moisturizer', 'pelembap', 'lotion', 'losyen', 'cream', 'krim'])) {
      return 'Moisturiser';
    }
    if (_hasAnyWord(lower, ['sunscreen', 'spf', 'pelindung', 'sunblock'])) {
      return 'Sunscreen';
    }
    if (_hasAnyWord(lower, ['serum', 'ampoule', 'essence'])) {
      return 'Serum';
    }
    if (_hasWord(lower, 'toner')) {
      return 'Toner';
    }
    if (_hasWord(lower, 'mask')) {
      return 'Mask';
    }
    return null;
  }

  static String? _extractBrand(String lower, List<Product> products) {
    // Common Malaysian skincare brand shorthand aliases
    const aliases = <String, String>{
      'boj': 'beauty of joseon',
      'lrp': 'la roche-posay',
      'la roche': 'la roche-posay',
      'g2g': 'glad2glow',
      'the raw': 'the raw.',
      'mens biore': "men's biore",
    };
    for (final entry in aliases.entries) {
      if (RegExp('\\b${RegExp.escape(entry.key)}\\b').hasMatch(lower)) {
        return entry.value;
      }
    }

    // Dynamically match every brand in the active catalogue (longest first so
    // "garnier men" / "men's biore" match before "garnier" / "biore")
    final brands = products
        .map((p) => p.brand.trim().toLowerCase())
        .where((b) => b.length >= 3)
        .toSet()
        .toList()
      ..sort((a, b) => b.length.compareTo(a.length));

    for (final b in brands) {
      if (lower.contains(b)) return b;
      final noDot = b.replaceAll('.', '').trim();
      if (noDot.length >= 3 && noDot != b && lower.contains(noDot)) {
        return b;
      }
    }
    return null;
  }

  static double? _extractMaxBudget(String lower) {
    final rmMatch = RegExp(r'(?:rm\s*|bawah\s*|under\s*|below\s*)(\d{2,3})')
        .firstMatch(lower);
    if (rmMatch != null) {
      return double.tryParse(rmMatch.group(1) ?? '');
    }
    return null;
  }

  static String _quickPickLines({
    required List<Product> products,
    required Map<String, dynamic> answers,
    int limit = 2,
  }) {
    final facial = products.where((p) => p.isFacialProduct).toList();
    if (facial.isEmpty) return '';
    final ranked = RecommendationService.recommendProducts(
      products: facial,
      answers: answers,
    ).take(limit).toList();
    return ranked.asMap().entries.map((entry) {
      final p = entry.value;
      final priceStr =
          p.priceRM != null ? 'RM ${p.priceRM!.toStringAsFixed(2)}' : 'Price TBA';
      return '${entry.key + 1}. ${p.brand} ${p.name} — $priceStr';
    }).join('\n');
  }

  static AssistantReply _recommendFromCatalogue({
    required String lower,
    required bool isMalay,
    required List<Product> products,
    Map<String, dynamic>? answers,
    ScanRecord? activeScan,
    GuestProfile? guest,
    String? querySkinType,
    List<String> queryConcerns = const [],
    String? wantedCat,
    String? queryBrand,
    double? maxRm,
  }) {
    final facial = products.where((p) => p.isFacialProduct).toList();
    if (facial.isEmpty) {
      return AssistantReply(
        text: isMalay
            ? 'Katalog produk sedang dimuatkan. Sila buka tab Produk untuk melihat cadangan penuh.'
            : 'Product catalogue is loading. Please open the Discover tab for full recommendations.',
      );
    }

    final querySensitive =
        _hasAnyWord(lower, ['sensitive', 'sensitif']) &&
            !_isNegated(lower, ['sensitive', 'sensitif']);

    final baseAnswers = <String, dynamic>{
      if (answers != null) ...answers,
      'budget': 'Not sure',
      'productCategories': wantedCat != null ? <String>[wantedCat] : <String>[],
      if (querySkinType != null) 'skinType': querySkinType,
      if (querySensitive) 'sensitivity': 'Often',
      if (queryConcerns.isNotEmpty) 'skinConcerns': queryConcerns,
    };

    var pool = facial;
    if (queryBrand != null) {
      final brandPool = facial
          .where((p) => p.brand.toLowerCase().contains(queryBrand))
          .toList();
      if (brandPool.isNotEmpty) pool = brandPool;
    }

    var ranked = RecommendationService.recommendProducts(
      products: pool,
      answers: baseAnswers,
      aiSkinType: querySkinType ?? activeScan?.skinType,
      aiConfidence: querySkinType != null ? 95.0 : activeScan?.confidence,
    );

    if (maxRm != null) {
      ranked = ranked
          .where((p) => p.priceRM != null && p.priceRM! <= maxRm)
          .toList();
    }

    if (ranked.isEmpty && wantedCat != null) {
      final relaxed = <String, dynamic>{
        ...baseAnswers,
        'productCategories': <String>[],
      };
      ranked = RecommendationService.recommendProducts(
        products: pool,
        answers: relaxed,
        aiSkinType: querySkinType ?? activeScan?.skinType,
        aiConfidence: querySkinType != null ? 95.0 : activeScan?.confidence,
      );
      if (maxRm != null) {
        ranked = ranked
            .where((p) => p.priceRM != null && p.priceRM! <= maxRm)
            .toList();
      }
    }

    if (ranked.isEmpty) {
      return AssistantReply(
        text: isMalay
            ? 'Tiada produk dalam katalog ${facial.length} item Watsons kami yang menepati had harga tepat itu. Cuba naikkan bajet atau buka tab Produk untuk lihat pilihan hampir padan.'
            : 'No item in our ${facial.length}-product Watsons catalogue matched that exact price cap. Try raising the RM budget or explore the Discover tab for close matches.',
        followUpChips: isMalay
            ? ['Produk untuk kulit kering', 'Pencuci bawah RM50']
            : ['Products for dry skin', 'Cleanser under RM50'],
      );
    }

    final top3 = ranked.take(3).toList();
    final skinLabel = querySkinType ??
        (querySensitive
            ? (isMalay ? 'Sensitif' : 'Sensitive')
            : (answers?['skinType']?.toString() ??
                activeScan?.skinType ??
                (isMalay ? 'anda' : 'your')));
    final brandPart = queryBrand != null ? ' (${top3.first.brand})' : '';
    final catPart = wantedCat != null ? ' • $wantedCat' : '';
    final rmPart = maxRm != null ? ' • ≤ RM${maxRm.toStringAsFixed(0)}' : '';

    final header = isMalay
        ? 'Berdasarkan keperluan kulit $skinLabel$brandPart$catPart$rmPart, ini ${top3.length} pilihan terbaik daripada ${facial.length} produk Watsons Malaysia kami:'
        : 'For $skinLabel skin$brandPart$catPart$rmPart, here are the top ${top3.length} picks from our ${facial.length}-product Watsons Malaysia catalogue:';

    final lines = top3.asMap().entries.map((entry) {
      final p = entry.value;
      final priceStr =
          p.priceRM != null ? 'RM ${p.priceRM!.toStringAsFixed(2)}' : 'Price TBA';
      return '${entry.key + 1}. ${p.brand} ${p.name} — $priceStr (${p.matchPercent}% match)';
    }).join('\n');

    final teenNote = guest?.isTeenOrChild == true
        ? (isMalay
            ? '\n\n🛡️ Tip Remaja (<18): Semak tab Ramuan pada setiap produk untuk pastikan bebas bahan anti-penuaan kuat.'
            : '\n\n🛡️ Teen Tip (<18): Tap Ingredient Analysis on any pick to verify age-safe actives.')
        : '';

    return AssistantReply(
      text: '$header\n\n$lines$teenNote',
      followUpChips: isMalay
          ? ['Macam mana nak pakai?', 'Bina rutin AM/PM saya', 'Pencuci bawah RM40']
          : ['How do I use these?', 'Build my AM/PM routine', 'Cleanser under RM40'],
    );
  }
}
