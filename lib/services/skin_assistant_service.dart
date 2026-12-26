import 'dart:convert';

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

/// Hybrid Conversational Skincare Advisor:
/// 1. Optional live Gemini 2.5 Flash LLM mode (user-configured API key stored
///    locally on-device — never hardcoded) with RAG grounding in SkinAI's
///    356-product Watsons Malaysia catalogue + strict skincare-only guardrails.
/// 2. Deep offline Conversational NLU engine with full intent detection,
///    negation parsing ("dont have acne"), profanity/off-topic filtering
///    ("my face have ice cream", "what should I eat today"), compliment handling
///    ("my face is pretty"), and multi-topic skincare Q&A.
class SkinAssistantService {
  static const String _geminiKeyPref = 'skinai_gemini_api_key_v1';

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

  /// Smart entry point used by the chat UI: uses Gemini 2.5 Flash if a local
  /// API key is configured & reachable; otherwise seamlessly runs the upgraded
  /// offline Conversational NLU engine.
  static Future<AssistantReply> respondSmart({
    required String query,
    required bool isMalay,
    required List<Product> products,
    List<AssistantTurn> history = const [],
    Map<String, dynamic>? answers,
    ScanRecord? activeScan,
    GuestProfile? guest,
  }) async {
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

      // Build lightweight RAG snippet of top 12 relevant Watsons products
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
You are SkinAI Skincare Advisor, a friendly, intelligent, empathetic AI skincare assistant inside the SkinAI app (UTeM FAIX Workshop II Innovation project).
Reply in ${isMalay ? 'natural Bahasa Melayu (friendly & clear)' : 'natural, friendly English'} (or match the user's language if they write in Bahasa Melayu or English).

STRICT SCOPE & GUARDRAILS:
1. You ONLY discuss skincare, skin types, facial care, INCI ingredients, skincare routines, sunscreen/UV protection, Watsons Malaysia skincare products, and SkinAI app features (AI Face Scan 87.01% CNN / 80% confidence gate, 5-Year Skin Forecast, Bottle OCR, QR Skin Passport, PDPA 100% on-device privacy).
2. If the user asks about ANYTHING outside skincare (e.g., food like "what should I eat today" or "my face have ice cream", weather, politics, math, sports, jokes, games) OR uses profanity/crude remarks ("my face have shit"): DO NOT recommend products! Politely, warmly refuse in 1-2 sentences and invite them to ask a skincare question instead.
3. NEVER diagnose medical diseases (eczema, psoriasis, fungal infection, severe burns, allergies, pregnancy prescriptions). For burns, rashes, or medical issues, give brief safe advice to pause strong actives and see a certified doctor/dermatologist.
4. Pay close attention to NEGATION and meaning! If the user says "my face dont have acne", congratulate them and DO NOT recommend acne products. If they say "my face is pretty", compliment them warmly and share simple maintenance tips.
5. Keep replies concise (under 140 words), conversational, well-structured, and never sound robotic. When recommending products, prefer real items from the Watsons Malaysia catalogue below.
6. If user age group is under_18, NEVER recommend Retinol / Retinoids.

USER PROFILE:
- Name: $nickname | Age Group: $ageGroup
- Skin Type: $skinType | Sensitivity: $sensitivity
- Concerns: $concerns | Budget: $budget
- Total verified Watsons MY facial products in app: ${facial.length}

TOP MATCHED WATSONS MALAYSIA PRODUCTS FOR THIS USER:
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
      return null; // Graceful fallback to offline Conversational NLU
    }
  }

  // ---------------------------------------------------------------------------
  // OFFLINE CONVERSATIONAL NLU ENGINE (Intent + Negation + Guardrails + Q&A)
  // ---------------------------------------------------------------------------

  static const List<String> _profanityKeywords = [
    'shit',
    'bullshit',
    'fuck',
    'fucking',
    'fck',
    'bitch',
    'asshole',
    'dick',
    'cock',
    'pussy',
    'poop',
    'crap',
    'wtf',
    'stfu',
    'babi',
    'bodoh',
    'bangang',
    'sial',
    'celaka',
    'pukimak',
    'lancau',
    'kimak',
    'taik',
    'tahi',
  ];

  static const List<String> _offTopicFoodAndGeneralWords = [
    'icecream',
    'pizza',
    'burger',
    'nasi',
    'mee',
    'kfc',
    'mcd',
    'mcdonalds',
    'sushi',
    'chicken',
    'ayam',
    'rice',
    'noodle',
    'bread',
    'roti',
    'cake',
    'kek',
    'chocolate',
    'coklat',
    'coffee',
    'kopi',
    'boba',
    'drink',
    'minum',
    'eat',
    'eating',
    'makan',
    'lunch',
    'dinner',
    'breakfast',
    'sarapan',
    'supper',
    'food',
    'makanan',
    'recipe',
    'resepi',
    'cook',
    'masak',
    'restaurant',
    'kedai makan',
    'football',
    'soccer',
    'bola',
    'movie',
    'netflix',
    'anime',
    'song',
    'music',
    'lagu',
    'weather',
    'cuaca',
    'rain',
    'hujan',
    'homework',
    'assignment',
    'math',
    'calculus',
    'coding',
    'python',
    'java',
    'game',
    'gaming',
    'valorant',
    'pubg',
    'mlbb',
    'minecraft',
    'car',
    'kereta',
    'motor',
    'bitcoin',
    'crypto',
    'stock',
    'saham',
    'politics',
    'politik',
    'president',
    'election',
    'girlfriend',
    'boyfriend',
    'crush',
    'marry',
    'kahwin',
    'joke',
    'lawak',
    'sing',
    'nyanyi',
    'poems',
    'poem',
    'story',
    'cerita',
  ];

  static const List<String> _offTopicPhrases = [
    'ice cream',
    'what should i eat',
    'makan apa',
    'nak makan',
    'world cup',
    'tell me a joke',
    'buat lawak',
    'who is the',
    'siapa perdana',
    'capital of',
    'solve this',
  ];

  static const List<String> _medicalKeywords = [
    'eczema',
    'ekzema',
    'psoriasis',
    'fungal',
    'kurap',
    'ringworm',
    'steroid',
    'hydrocortisone',
    'isotretinoin',
    'accutane',
    'tretinoin',
    'antibiotic',
    'antibiotik',
    'infection',
    'jangkitan',
    'melanoma',
    'cancer',
    'kanser',
    'prescribe',
    'prescription',
    'ubat doktor',
    'diagnose',
    'diagnosis penyakit',
    'bleeding',
    'berdarah',
    'nanah',
    'pus',
    'pregnant',
    'mengandung',
    'hamil',
    'blister',
    'melepuh',
    'swollen',
    'bengkak',
    'allergy',
    'allergic',
    'alergi',
    'hives',
  ];

  static const List<String> _burnKeywords = [
    'burn',
    'burning',
    'burnt',
    'sunburn',
    'terbakar',
    'melecur',
    'pedih',
    'sting',
    'stinging',
  ];

  static const List<String> _complimentWords = [
    'pretty',
    'beautiful',
    'handsome',
    'gorgeous',
    'cute',
    'flawless',
    'perfect',
    'nice',
    'awesome',
    'amazing',
    'lovely',
    'cantik',
    'hensem',
    'lawa',
    'comel',
    'berseri',
    'flawless',
    'clean',
    'bersih',
  ];

  static const List<String> _rednessIrritationWords = [
    'red',
    'redness',
    'flushed',
    'rosy',
    'merah',
    'kemerahan',
    'rash',
    'ruam',
    'itch',
    'itchy',
    'gatal',
    'peeling',
    'mengelupas',
    'irritated',
    'irritation',
    'iritasi',
    'inflamed',
    'radang',
    'sensitive',
    'sensitif',
  ];

  static const List<String> _negationPatternWords = [
    "don't",
    'dont',
    "doesn't",
    'doesnt',
    'do not',
    'does not',
    'no',
    'not',
    'never',
    'without',
    'zero',
    'free of',
    'free from',
    'clear of',
    'tak ada',
    'takde',
    'tiada',
    'tidak ada',
    'tak',
    'tidak',
    'bukan',
    'xde',
    'xda',
  ];

  static const List<String> _buyOrRecommendIntentWords = [
    'buy',
    'beli',
    'recommend',
    'recommendation',
    'recommendations',
    'suggest',
    'suggestion',
    'cadang',
    'cadangkan',
    'cadangan',
    'best',
    'terbaik',
    'top',
    'pick',
    'picks',
    'pilihan',
    'find',
    'cari',
    'looking',
    'need',
    'want',
    'nak',
    'mahu',
    'shop',
    'watsons',
    'product',
    'products',
    'produk',
    'budget',
    'bajet',
    'cheap',
    'murah',
    'affordable',
    'price',
    'harga',
    'under',
    'below',
    'bawah',
    'compare',
    'banding',
    'use',
    'pakai',
    'guna',
    'suitable',
    'sesuai',
    'fix',
    'treat',
    'rawat',
    'hilangkan',
    'kurangkan',
    'help',
    'tolong',
  ];

  static bool _hasWord(String text, String word) {
    return RegExp(r'\b' + RegExp.escape(word) + r'\b').hasMatch(text);
  }

  /// Detects if a target word is preceded within ~22 characters by a negation
  /// phrase (e.g. "dont have acne", "no pimples", "tak ada jerawat", "not oily").
  static bool _isNegated(String lower, List<String> targetWords) {
    for (final target in targetWords) {
      final match = RegExp(r'\b' + RegExp.escape(target) + r'\b').firstMatch(lower);
      if (match == null) continue;
      final start = (match.start - 26).clamp(0, lower.length);
      final prefix = lower.substring(start, match.start);
      for (final neg in _negationPatternWords) {
        if (neg.contains(' ')
            ? prefix.contains(neg)
            : _hasWord(prefix, neg)) {
          return true;
        }
      }
    }
    return false;
  }

  static bool _hasAnyWord(String lower, List<String> words) {
    return words.any((w) => w.contains(' ') ? lower.contains(w) : _hasWord(lower, w));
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

    if (q.isEmpty) {
      return AssistantReply(
        text: isMalay
            ? 'Sila taip soalan tentang jenis kulit, ramuan skincare, bajet produk atau rutin harian anda.'
            : 'Please type a question about your skin type, skincare ingredients, budget picks, or daily routine.',
      );
    }

    // 0. PROFANITY / RUDE / INAPPROPRIATE GUARDRAIL (runs BEFORE any skincare word!)
    if (_hasAnyWord(lower, _profanityKeywords)) {
      return AssistantReply(
        isGuardrailRefusal: true,
        text: isMalay
            ? 'Maaf, mari kita kekalkan perbualan yang sopan ya 😊 Saya di sini untuk membantu hal penjagaan kulit sahaja. Jika anda ada masalah kulit sebenar seperti jerawat, kemerahan, kulit kering atau berminyak, kongsikan dengan saya!'
            : 'Let\'s keep things friendly and respectful 😊 I\'m here to help with real skincare questions. If something is bothering your skin — like breakouts, redness, dryness, or oiliness — tell me what you\'re experiencing and I\'ll gladly help!',
        followUpChips: isMalay
            ? ['Muka saya kemerahan', 'Produk untuk kulit kering', 'Bina rutin AM/PM']
            : ['My face feels red/irritated', 'Products for dry skin', 'Build my AM/PM routine'],
      );
    }

    // 1. STRONG OFF-TOPIC / FOOD / GENERAL GUARDRAIL (blocks "my face have ice cream" & "what should I eat today"!)
    final hasOffTopic = _offTopicPhrases.any(lower.contains) ||
        _hasAnyWord(lower, _offTopicFoodAndGeneralWords);
    final mentionsFaceOrSkin = _hasAnyWord(lower, ['face', 'skin', 'muka', 'wajah', 'kulit']);
    final mentionsRealSkincareTerm = _hasAnyWord(lower, [
      'cleanser', 'moisturiser', 'moisturizer', 'sunscreen', 'spf', 'serum',
      'toner', 'niacinamide', 'retinol', 'salicylic', 'ceramide', 'hyaluronic',
      'routine', 'rutin', 'inci', 'watsons', 'acne', 'jerawat', 'oily', 'dry',
      'pencuci', 'pelembap',
    ]);

    if (hasOffTopic && !mentionsRealSkincareTerm) {
      if (mentionsFaceOrSkin &&
          (lower.contains('ice cream') || _hasWord(lower, 'icecream') || _hasAnyWord(lower, ['food', 'makanan', 'chocolate', 'cake', 'pizza', 'nasi']))) {
        return AssistantReply(
          isGuardrailRefusal: true,
          text: isMalay
              ? 'Haha, makanan untuk dimakan — bukan rutin skincare! 😄 Bilas sahaja muka dengan air suam dan pencuci muka lembut. Kalau ada soalan skincare sebenar (jenis kulit, ramuan INCI, atau produk Watsons), tanya saja saya!'
              : 'Haha, that belongs on a plate, not in a skincare routine! 😄 Just rinse it off gently with lukewarm water and a mild cleanser. Whenever you have a real skincare question — like ingredients, routines, or Watsons picks — I\'m here to help!',
          followUpChips: isMalay
              ? ['Pencuci muka lembut', 'Bina rutin AM/PM saya']
              : ['Gentle facial cleansers', 'Build my AM/PM routine'],
        );
      }

      return AssistantReply(
        isGuardrailRefusal: true,
        text: isMalay
            ? 'Maaf ya, soalan itu berada di luar skop SkinAI 😊 Saya hanya boleh membantu tentang analisis kulit, ramuan skincare (INCI), rutin harian dan cadangan produk Watsons Malaysia. Ada apa-apa tentang kulit yang anda ingin tanya?'
            : 'I\'m sorry, I can\'t help with that topic since it\'s outside SkinAI\'s skincare focus 😊 I specialize in skin types, INCI ingredients, skincare routines, and Watsons Malaysia product matches. Is there anything about your skin I can help with today?',
        followUpChips: isMalay
            ? ['Produk sesuai untuk kulit saya', 'Boleh campur Retinol & AHA?', 'Bina rutin AM/PM']
            : ['Best products for my skin', 'Can I mix Retinol & AHA?', 'Build my AM/PM routine'],
      );
    }

    // 2. STRICT MEDICAL GUARDRAIL
    if (_hasAnyWord(lower, _medicalKeywords)) {
      return AssistantReply(
        isGuardrailRefusal: true,
        text: isMalay
            ? 'Maaf, SkinAI ialah penasihat skincare bukan perubatan dan tidak boleh mendiagnosis penyakit kulit, alahan teruk, keselamatan kehamilan atau memberi ubat preskripsi. Sila berjumpa doktor atau dermatologis bertauliah untuk rawatan selamat.'
            : 'I\'m sorry — SkinAI is a non-medical skincare advisor and cannot diagnose medical skin conditions, severe allergic reactions, pregnancy safety, or prescribe medication. Please consult a certified doctor or dermatologist.',
        followUpChips: isMalay
            ? ['Pelembap lembut untuk kulit sensitif', 'Apa fungsi Ceramide?']
            : ['Gentle moisturiser for sensitive skin', 'What do Ceramides do?'],
      );
    }

    // 3. SKIN BURN / SUNBURN / STINGING SAFETY GUARDRAIL
    if (_hasAnyWord(lower, _burnKeywords)) {
      return AssistantReply(
        isGuardrailRefusal: true,
        text: isMalay
            ? '⚠️ Panduan Keselamatan Kulit Terbakar / Pedih:\n• Jika kulit melecur teruk, melepuh, luka terbuka atau sangat sakit, JANGAN sapu produk skincare — bilas lembut dengan air sejuk dan terus jumpa doktor.\n• Jika hanya pedih ringan akibat sunburn atau produk terlalu kuat:\n  1. Hentikan semua bahan aktif (Retinol, AHA/BHA, Vitamin C, skrub).\n  2. Cuci dengan air sejuk / pencuci bebas pewangi.\n  3. Tenangkan kulit dengan pelembap berasas Panthenol, Centella (Cica) atau Ceramide tanpa pewangi & alkohol.\n  4. Elakkan panas matahari dan rujuk doktor jika pedih berlarutan.'
            : '⚠️ Skin Burn / Stinging Safety Advice:\n• If your skin has a severe thermal/chemical burn, blistering, open skin, or intense pain, DO NOT apply regular skincare — rinse gently with cool water and see a doctor immediately.\n• If it\'s mild sunburn or stinging from a strong product:\n  1. Pause all strong actives right away (Retinol, AHA/BHA, Vitamin C, scrubs).\n  2. Rinse with cool water and use only a fragrance-free gentle cleanser.\n  3. Soothe with Panthenol (B5), Centella (Cica), or Ceramide barrier cream (fragrance- & alcohol-free).\n  4. Avoid direct sun and see a dermatologist if stinging continues.',
        followUpChips: isMalay
            ? ['Pelembap untuk kulit sensitif', 'Apa fungsi Ceramide?']
            : ['Moisturiser for sensitive skin', 'What do Ceramides do?'],
      );
    }

    // 4. GREETING / THANKS / WHO ARE YOU
    if (RegExp(r'^(hi|hello|hey|hai|hye|salam|assalamualaikum|good morning|good afternoon|good evening|selamat pagi|selamat petang)\b')
            .hasMatch(lower) &&
        lower.split(RegExp(r'\s+')).length <= 5) {
      final name = (guest?.nickname.isNotEmpty == true && guest!.nickname != 'Guest')
          ? ' ${guest.nickname}'
          : '';
      return AssistantReply(
        text: isMalay
            ? 'Hai$name! 👋 Saya Penasihat Skincare SkinAI. Anda boleh berbual santai dengan saya tentang jenis kulit, masalah kulit (kering, berminyak, kemerahan, kusam), semak ramuan INCI, atau minta cadangan produk Watsons ikut bajet RM anda. Apa yang anda nak tahu hari ini?'
            : 'Hi$name! 👋 I\'m your SkinAI Skincare Advisor. Feel free to chat with me naturally about your skin concerns (dryness, oiliness, redness, dullness), INCI ingredients, routines, or Watsons Malaysia picks within your RM budget. How can I help your skin today?',
        followUpChips: isMalay
            ? ['Cadangkan produk untuk kulit saya', 'Muka saya kemerahan', 'Bina rutin AM/PM']
            : ['Recommend for my skin', 'My face feels red', 'Build my AM/PM routine'],
      );
    }

    if (_hasAnyWord(lower, ['thank', 'thanks', 'tq', 'ty', 'terima kasih', 'mekasih']) &&
        lower.split(RegExp(r'\s+')).length <= 6) {
      return AssistantReply(
        text: isMalay
            ? 'Sama-sama! 😊 Semoga kulit anda sentiasa sihat dan berseri. Kalau ada apa-apa lagi tentang ramuan atau produk, tanya je bila-bila masa!'
            : 'You\'re very welcome! 😊 Wishing you healthy, glowing skin. Feel free to ask anytime if you want to check another ingredient or product!',
      );
    }

    if (lower.contains('who are you') ||
        lower.contains('what are you') ||
        lower.contains('what can you do') ||
        lower.contains('siapa awak') ||
        lower.contains('awak boleh buat apa')) {
      return AssistantReply(
        text: isMalay
            ? 'Saya Penasihat Skincare AI dalam aplikasi SkinAI! Saya boleh bantu:\n• Jawab soalan penjagaan kulit (kering, berminyak, kemerahan, pori, kusam, anti-penuaan)\n• Terangkan ramuan INCI & semak keserasian bahan aktif\n• Cadangkan produk daripada katalog ${products.where((p) => p.isFacialProduct).length} produk Watsons Malaysia mengikut bajet RM\n• Bina rutin pagi & malam (AM/PM) yang ringkas dan selamat.'
            : 'I\'m the AI Skincare Advisor inside SkinAI! I can help you:\n• Answer skincare questions (dryness, oiliness, redness, pores, dullness, anti-aging)\n• Decode INCI ingredients & check active layering conflicts\n• Recommend picks from our ${products.where((p) => p.isFacialProduct).length}-product Watsons Malaysia catalogue by skin type & RM budget\n• Build a simple, safe AM/PM routine.',
        followUpChips: isMalay
            ? ['Bina rutin AM/PM saya', 'Pencuci bawah RM30']
            : ['Build my AM/PM routine', 'Cleanser under RM30'],
      );
    }

    // 5. POSITIVE COMPLIMENT / HEALTHY SKIN STATEMENT ("my face is pretty", "muka saya cantik")
    final wantsBuy = _hasAnyWord(lower, _buyOrRecommendIntentWords);
    final hasCompliment = _hasAnyWord(lower, _complimentWords) &&
        !_isNegated(lower, _complimentWords);
    if (hasCompliment && mentionsFaceOrSkin && !wantsBuy) {
      return AssistantReply(
        text: isMalay
            ? 'Wah, seronok dengar tu — yakin dan berseri! ✨ Untuk kekalkan kulit yang cantik dan sihat jangka panjang:\n1. Jangan tinggal pelindung UV SPF 50+ setiap pagi (kunci utama elak penuaan & kusam).\n2. Guna pencuci muka lembut pH rendah & pelembap ringan setiap hari.\n3. Cuba ciri "Ramalan Kulit 5 Tahun AI" selepas imbas muka untuk lihat potensi glow anda!'
            : 'Love that confidence — glowing skin is the best accessory! ✨ To keep your skin looking healthy and radiant long-term:\n1. Never skip broad-spectrum SPF 50+ every morning (the #1 secret to youthful skin).\n2. Stick to a gentle low-pH cleanser and barrier-supporting moisturiser.\n3. Try our "AI 5-Year Skin Forecast" after a face scan to preview your long-term glow!',
        followUpChips: isMalay
            ? ['Cadangkan sunscreen ringan', 'Bina rutin kekalkan glow']
            : ['Recommend a light sunscreen', 'Build a glow maintenance routine'],
      );
    }

    // 6. NEGATION-AWARE CONCERN CHECK ("my face dont have acne", "saya tak ada jerawat")
    final negatedAcne = _hasAnyWord(lower, ['acne', 'pimple', 'pimples', 'blemish', 'breakout', 'jerawat']) &&
        _isNegated(lower, ['acne', 'pimple', 'pimples', 'blemish', 'breakout', 'jerawat']);
    final negatedOily = _hasAnyWord(lower, ['oily', 'berminyak']) &&
        _isNegated(lower, ['oily', 'berminyak']);
    final negatedDry = _hasAnyWord(lower, ['dry', 'dryness', 'kering']) &&
        _isNegated(lower, ['dry', 'dryness', 'kering']);
    final negatedRed = _hasAnyWord(lower, ['red', 'redness', 'merah', 'kemerahan']) &&
        _isNegated(lower, ['red', 'redness', 'merah', 'kemerahan']);

    final extractedPositiveSkin = _extractSkinType(lower);
    final extractedPositiveConcerns = _extractConcerns(lower);
    final wantedCat = _extractCategory(lower);
    final wantedBrand = _extractBrand(lower);
    final maxRm = _extractMaxBudget(lower);

    if ((negatedAcne || negatedOily || negatedDry || negatedRed) &&
        extractedPositiveSkin == null &&
        extractedPositiveConcerns.isEmpty &&
        wantedCat == null &&
        wantedBrand == null &&
        maxRm == null) {
      final clearOf = negatedAcne
          ? (isMalay ? 'jerawat' : 'acne')
          : (negatedOily
              ? (isMalay ? 'masalah berminyak' : 'oiliness')
              : (negatedDry
                  ? (isMalay ? 'kekeringan' : 'dryness')
                  : (isMalay ? 'kemerahan' : 'redness')));
      return AssistantReply(
        text: isMalay
            ? 'Bagus sangat kulit anda bebas daripada $clearOf! 🎉 Jadi anda tidak perlukan rawatan $clearOf yang kuat. Apa fokus utama yang anda mahu sekarang — hidrasi & kelembapan, cerahkan kulit kusam, penjagaan pori, atau perlindungan UV harian?'
            : 'That\'s awesome that your skin is clear of $clearOf! 🎉 You definitely don\'t need harsh $clearOf treatments then. What would you like to focus on instead — deep hydration, brightening dull tone, pore care, anti-aging, or daily SPF protection?',
        followUpChips: isMalay
            ? ['Nak kulit lebih cerah & glow', 'Cadangkan pelembap ringan', 'Sunscreen terbaik']
            : ['Brightening & glass skin', 'Lightweight moisturisers', 'Best daily sunscreen'],
      );
    }

    // 7. VAGUE / SINGLE-WORD INPUT ("face", "my face", "skin", "kulit", "muka", "help")
    final words = lower
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final isJustVagueSkinWord = words.length <= 3 &&
        words.every((w) => const {
              'my', 'the', 'a', 'is', 'are', 'face', 'skin', 'skincare',
              'muka', 'wajah', 'kulit', 'saya', 'aku', 'ni', 'ini', 'help',
              'tolong', 'please', 'pls', 'check', 'semak', 'about', 'tentang',
            }.contains(w));
    if (isJustVagueSkinWord) {
      return AssistantReply(
        text: isMalay
            ? 'Saya sedia bantu tentang kulit wajah anda! 😊 Ceritakan sedikit apa yang anda rasa atau cari — contohnya:\n• "Muka saya kemerahan dan sensitif"\n• "Saya nak beli pelembap untuk kulit kering bawah RM50"\n• "Boleh campur Niacinamide dengan Vitamin C?"\n• "Bina rutin pagi & malam untuk saya"'
            : 'I\'d love to help with your face! 😊 Tell me a bit more about what you\'re experiencing or looking for — for example:\n• "My face feels red and tight"\n• "Recommend a moisturiser for dry skin under RM50"\n• "Can I mix Niacinamide and Vitamin C?"\n• "Build a simple AM/PM routine"',
        followUpChips: isMalay
            ? ['Kulit saya kering', 'Muka saya berminyak', 'Muka saya kemerahan', 'Bina rutin AM/PM']
            : ['My skin is dry', 'My skin is oily', 'My face is red', 'Build my AM/PM routine'],
      );
    }

    // 8. PRIVACY / PDPA / 80% AI GATE / QR PASSPORT / 5-YEAR FORECAST FAQ
    if (_hasAnyWord(lower, [
      'privacy', 'privasi', 'pdpa', 'qr', 'passport', 'pasport', 'accuracy', 'ketepatan',
    ]) || lower.contains('80%')) {
      return AssistantReply(
        text: isMalay
            ? 'SkinAI berjalan 100% pada peranti anda (on-device) — swafoto TIDAK pernah dimuat naik ke pelayan awan (selamat PDPA). Model CNN kami mencapai ketepatan ujian 87.01% (4,077 imej) dengan pintu keselamatan ≥80%, dan Pasport Kulit QR berkod terus pada pautan tanpa pangkalan data pelayan!'
            : 'SkinAI runs 100% on-device — your facial selfies are NEVER uploaded to any cloud server (PDPA-safe). Our CNN achieves 87.01% test accuracy (4,077 images) with an ≥80% confidence gate, and your QR Skin Passport encodes results directly in the link with zero server database!',
        followUpChips: isMalay
            ? ['Cadangkan produk untuk saya', 'Bina rutin AM/PM saya']
            : ['Recommend for my skin', 'Build my AM/PM routine'],
      );
    }

    // 9. ACTIVE LAYERING / MIXING QUESTIONS
    if (_hasAnyWord(lower, ['mix', 'layer', 'layering', 'combine', 'together', 'campur', 'gabung', 'sekali'])) {
      if (_hasWord(lower, 'retinol') &&
          _hasAnyWord(lower, ['aha', 'bha', 'salicylic', 'glycolic', 'lactic', 'vitamin c'])) {
        return AssistantReply(
          text: isMalay
              ? 'Elakkan menggabungkan Retinol dengan AHA/BHA atau Vitamin C kuat pada waktu yang sama kerana mudah menyebabkan iritasi. Cara paling selamat:\n• Vitamin C → Waktu Pagi (AM) + SPF 50+\n• Retinol → Malam A\n• AHA/BHA → Malam B (selang-selikan).'
              : 'Avoid layering Retinol with strong AHA/BHA or Vitamin C in the same routine — it raises irritation risk. The safest schedule:\n• Vitamin C → Morning (AM) + SPF 50+\n• Retinol → Night A\n• AHA/BHA → Night B (alternate nights).',
        );
      }
      if (_hasWord(lower, 'niacinamide') &&
          (_hasAnyWord(lower, ['salicylic', 'bha', 'hyaluronic', 'ceramide', 'retinol', 'centella']) ||
              lower.contains('vitamin c'))) {
        return AssistantReply(
          text: isMalay
              ? 'Ya, sangat serasi & selamat! Niacinamide ialah pasangan terbaik untuk Salicylic Acid (BHA), Hyaluronic Acid, Ceramides, Centella, Retinol mahupun Vitamin C moden — ia membantu menenangkan kulit dan menguatkan skin barrier.'
              : 'Yes, totally safe! Niacinamide pairs wonderfully with Salicylic Acid (BHA), Hyaluronic Acid, Ceramides, Centella, Retinol, and modern Vitamin C — it helps calm irritation and strengthen your barrier.',
        );
      }
      return AssistantReply(
        text: isMalay
            ? 'Panduan ringkas gabungan bahan aktif:\n• Selamat digabung: Niacinamide + Hyaluronic Acid / Ceramide / BHA / Centella.\n• Asingkan Pagi & Malam: Vitamin C (Pagi) + Retinol (Malam).\n• Selang malam: Jangan tindih Retinol dengan AHA/BHA kuat.\nTip: Gunakan skrin Compare dalam SkinAI untuk semakan konflik automatik bagi 2–3 produk!'
            : 'Quick active layering guide:\n• Great together: Niacinamide + Hyaluronic Acid / Ceramides / BHA / Centella.\n• Split AM/PM: Vitamin C in the morning, Retinol at night.\n• Alternate nights: Don\'t stack Retinol + strong AHA/BHA together.\nTip: Compare 2–3 products in SkinAI Compare for automatic conflict checks!',
      );
    }

    // 10. REDNESS / IRRITATED / SENSITIVE FACE ("my face are red", "muka merah")
    final isRedness = _hasAnyWord(lower, _rednessIrritationWords) &&
        !_isNegated(lower, _rednessIrritationWords);
    if (isRedness && wantedCat == null && wantedBrand == null) {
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
        text: isMalay
            ? 'Kemerahan atau rasa merengsa pada wajah biasanya tanda *skin barrier* sedang sensitif atau terlalu kering/terdedah panas:\n1. Hentikan bahan aktif kuat (Retinol, AHA/BHA, skrub) buat beberapa hari.\n2. Pilih formula bebas pewangi & bebas alkohol pengering dengan bahan penenang seperti **Centella Asiatica (Cica), Panthenol (B5) atau Ceramide**.\n3. Wajib lindungi kulit dengan sunscreen lembut pada waktu pagi.\n${soothingPicks.isNotEmpty ? '\nPilihan menenangkan daripada katalog Watsons MY:\n$soothingPicks' : ''}\n⚠️ Jika kemerahan disertai bengkak, melepuh atau gatal melampau, rujuk doktor kulit.'
            : 'Facial redness or irritation usually means your skin barrier is stressed, over-exfoliated, or reactive:\n1. Pause strong actives (Retinol, AHA/BHA, scrubs) for a few days.\n2. Switch to fragrance-free, alcohol-free formulas with calming **Centella (Cica), Panthenol (B5), or Ceramides**.\n3. Protect daily with a gentle broad-spectrum sunscreen.\n${soothingPicks.isNotEmpty ? '\nCalming Watsons MY picks to consider:\n$soothingPicks' : ''}\n⚠️ If redness spreads, swells, or feels hot/painful, please check with a doctor.',
        followUpChips: isMalay
            ? ['Pelembap untuk kulit sensitif', 'Apa fungsi Ceramide?']
            : ['Moisturiser for sensitive skin', 'What do Ceramides do?'],
      );
    }

    // 11. BROAD CONVERSATIONAL SKINCARE Q&A (Order, Sunscreen, Purging, Anti-aging, Dullness, Eye bags, Double Cleanse, Exfoliation)
    final qaReply = _answerGeneralSkincareQA(lower, isMalay, products, answers, guest);
    if (qaReply != null) return qaReply;

    // 12. SPECIFIC INGREDIENT EXPLANATIONS (when user isn't explicitly shopping for a product)
    if (!wantsBuy && wantedCat == null && wantedBrand == null && maxRm == null) {
      final ingredientResponse = _answerIngredientQuestion(lower, isMalay, guest);
      if (ingredientResponse != null) return ingredientResponse;
    }

    // 13. ROUTINE BUILDER
    if (_hasAnyWord(lower, ['routine', 'rutin', 'pagi', 'malam']) ||
        RegExp(r'\bam\s*/\s*pm\b').hasMatch(lower)) {
      final st = extractedPositiveSkin ??
          answers?['skinType']?.toString() ??
          activeScan?.skinType ??
          'Combination';
      final teenNote = guest?.isTeenOrChild == true
          ? (isMalay
              ? '\n\n🛡️ Mod Remaja (<18): Kekalkan rutin 3 langkah lembut tanpa Retinol atau asid kuat.'
              : '\n\n🛡️ Teen Mode (<18): Stick to a gentle 3-step barrier routine without Retinol or harsh acids.')
          : '';
      return AssistantReply(
        text: isMalay
            ? 'Cadangan Rutin Ringkas untuk Kulit $st:\n\n☀️ PAGI (AM):\n1. Pencuci muka lembut pH rendah\n2. Serum ringan (Niacinamide / Hidrasi)\n3. Pelembap sesuai jenis kulit\n4. Pelindung UV SPF 50+ PA++++\n\n🌙 MALAM (PM):\n1. Pencuci muka lembut (atau *double cleanse* jika bermekap/SPF kalis air)\n2. Rawatan sasaran mengikut masalah kulit\n3. Pelembap pemulih barrier (Ceramide / Panthenol)$teenNote'
            : 'Suggested Simple Routine for $st Skin:\n\n☀️ MORNING (AM):\n1. Low-pH gentle cleanser\n2. Lightweight serum (Niacinamide / Hydrating)\n3. Skin-type matched moisturiser\n4. Broad-spectrum SPF 50+ PA++++\n\n🌙 NIGHT (PM):\n1. Gentle cleanser (double cleanse if wearing makeup/waterproof SPF)\n2. Targeted treatment matched to your concerns\n3. Barrier-repair moisturiser (Ceramides / Panthenol)$teenNote',
        followUpChips: isMalay
            ? ['Pencuci bawah RM30', 'Pelembap terbaik untuk kulit $st']
            : ['Cleanser under RM30', 'Best moisturiser for $st skin'],
      );
    }

    // 14. EXPLICIT PRODUCT RECOMMENDATION / SHOPPING INTENT ONLY!
    // Never fall through blindly just because "face" appeared!
    final hasValidShoppingTrigger = wantsBuy ||
        wantedCat != null ||
        wantedBrand != null ||
        maxRm != null ||
        extractedPositiveSkin != null ||
        extractedPositiveConcerns.isNotEmpty;

    if (hasValidShoppingTrigger) {
      return _recommendFromCatalogue(
        lower: lower,
        isMalay: isMalay,
        products: products,
        answers: answers,
        activeScan: activeScan,
        guest: guest,
        querySkinType: extractedPositiveSkin,
        queryConcerns: extractedPositiveConcerns,
        wantedCat: wantedCat,
        queryBrand: wantedBrand,
        maxRm: maxRm,
      );
    }

    // 15. SMART FALLBACK: If sentence mentions face/skin but intent is unclear,
    // ask a natural clarifying question instead of dumping random products!
    if (mentionsFaceOrSkin) {
      return AssistantReply(
        text: isMalay
            ? 'Saya faham anda sedang bercakap tentang kulit wajah, tetapi saya perlukan sedikit lagi butiran supaya jawapan saya tepat 😊 Adakah kulit anda rasa kering, berminyak, berjerawat, kusam, atau anda mahu cadangan produk / semak ramuan tertentu?'
            : 'I hear you\'re asking about your skin, and I want to give you an accurate answer 😊 Could you share a bit more detail — for example, is your skin feeling dry, oily, dull, or breaking out? Or are you looking for a specific product, ingredient, or routine?',
        followUpChips: isMalay
            ? ['Produk untuk kulit kering', 'Produk untuk kulit berminyak', 'Bina rutin AM/PM']
            : ['Products for dry skin', 'Products for oily skin', 'Build my AM/PM routine'],
      );
    }

    // 16. POLITE OUT-OF-SCOPE GUARDRAIL FOR EVERYTHING ELSE
    return AssistantReply(
      isGuardrailRefusal: true,
      text: isMalay
          ? 'Maaf ya, soalan itu berada di luar skop SkinAI 😊 Saya hanya boleh menjawab tentang penjagaan kulit, jenis kulit, ramuan INCI, rutin harian dan produk Watsons Malaysia. Cuba tanya saya tentang kulit atau produk skincare!'
          : 'I\'m sorry, that topic is outside SkinAI\'s skincare scope 😊 I can only help with skin analysis, INCI ingredients, skincare routines, and our verified Watsons Malaysia catalogue. Ask me anything about your skin!',
      followUpChips: isMalay
          ? ['Cadangkan produk untuk saya', 'Boleh campur Retinol & AHA?', 'Bina rutin AM/PM']
          : ['Recommend for my skin', 'Can I mix Retinol & AHA?', 'Build my AM/PM routine'],
    );
  }

  static AssistantReply? _answerGeneralSkincareQA(
    String lower,
    bool isMalay,
    List<Product> products,
    Map<String, dynamic>? answers,
    GuestProfile? guest,
  ) {
    // Skincare order / steps
    if (_hasAnyWord(lower, ['order', 'sequence', 'turutan', 'susunan']) ||
        (lower.contains('step') && _hasAnyWord(lower, ['skincare', 'routine', 'rutin', 'first', 'before', 'after', 'serum', 'toner', 'moisturiser']))) {
      return AssistantReply(
        text: isMalay
            ? 'Turutan skincare paling mudah diingat ialah **dari tekstur paling cair ke paling pekat**:\n1. Pencuci muka (Cleanser)\n2. Toner / Essence\n3. Serum / Rawatan sasaran\n4. Pelembap (Moisturiser)\n5. Pelindung UV SPF 50+ (Waktu pagi sahaja — langkah terakhir sebelum mekap!)'
            : 'The golden rule of skincare order is **thinnest to thickest texture**:\n1. Cleanser\n2. Toner / Essence\n3. Serum / Targeted Treatment\n4. Moisturiser\n5. Sunscreen SPF 50+ (Morning only — always the last skincare step before makeup!)',
      );
    }

    // Sunscreen how-to / reapplication / 2-finger rule
    if (_hasAnyWord(lower, ['reapply', 'two finger', '2 finger', 'indoors', 'dalam rumah', 'berapa banyak']) &&
        _hasAnyWord(lower, ['sunscreen', 'spf', 'sunblock', 'pelindung'])) {
      return AssistantReply(
        text: isMalay
            ? 'Tip memakai pelindung UV (Sunscreen) yang betul:\n• **Sukatan:** Guna peraturan **2 jari** (telunjuk + tengah) untuk muka dan leher.\n• **Ulang sapu:** Setiap 2–3 jam jika berada di luar atau berpeluh.\n• **Dalam rumah:** Tetap disyorkan jika duduk berhampiran tingkap kerana sinaran UVA menembusi kaca!'
            : 'Sunscreen essentials:\n• **How much:** Use the **2-finger rule** (index + middle finger) for face and neck.\n• **Reapply:** Every 2–3 hours when outdoors or sweating.\n• **Indoors:** Still helpful near sunny windows since UVA rays pass through glass!',
      );
    }

    // Purging vs Breakout
    if (_hasAnyWord(lower, ['purge', 'purging'])) {
      return AssistantReply(
        text: isMalay
            ? '**Purging vs Breakout — cara bezakan:**\n• **Purging:** Hanya berlaku dengan bahan pempercepat sel (AHA, BHA, Retinol), muncul di kawasan biasa anda naik jerawat, dan biasanya surut dalam 4–6 minggu.\n• **Breakout / Iritasi:** Muncul di kawasan baru yang biasanya bersih, terasa gatal/pedih, atau berpunca daripada produk tanpa bahan aktif (seperti pelembap/pencuci) → hentikan penggunaan.'
            : '**Purging vs Breakout — how to tell:**\n• **Purging:** Only happens with cell-turnover actives (AHA, BHA, Retinol), appears in your usual breakout zones, and clears within 4–6 weeks.\n• **Breakout / Reaction:** Appears in new areas, feels itchy/stinging, or happens with non-active products (like a cleanser/moisturiser) → stop using that product.',
      );
    }

    // Double cleansing
    if (lower.contains('double cleans') ||
        (_hasAnyWord(lower, ['makeup', 'mekap', 'micellar']) && _hasAnyWord(lower, ['remove', 'buang', 'cuci', 'cleanse']))) {
      return AssistantReply(
        text: isMalay
            ? '**Double Cleansing (Waktu Malam):**\nLangkah 1: Guna *Micellar Water* atau *Cleansing Oil/Balm* untuk melarutkan mekap, sunscreen kalis air & sebum.\nLangkah 2: Ikuti dengan pencuci muka pH rendah berasaskan air supaya pori bersih tanpa rasa tegang.'
            : '**Double Cleansing (Night Routine):**\nStep 1: Use Micellar Water or a Cleansing Oil/Balm to dissolve makeup, waterproof SPF, and excess oil.\nStep 2: Follow with a gentle water-based low-pH cleanser so pores stay clear without stripping your barrier.',
      );
    }

    // Exfoliation frequency
    if (_hasAnyWord(lower, ['exfoliate', 'exfoliation', 'scrub', 'skrub']) &&
        !_hasAnyWord(lower, ['buy', 'beli', 'recommend', 'cadang'])) {
      return AssistantReply(
        text: isMalay
            ? 'Pengelupasan (*exfoliation*) tidak perlu dilakukan setiap hari! Memadai **1–3 kali seminggu** menggunakan AHA (untuk kulit kusam/kering) atau BHA/Salicylic Acid (untuk pori tersumbat/berminyak). Terlalu kerap mengelupas boleh merosakkan *skin barrier*.'
            : 'You don\'t need to exfoliate daily! **1–3 times per week** is plenty — use AHA (glycolic/lactic) for dull/dry texture or BHA (salicylic acid) for clogged pores/oiliness. Over-exfoliating damages your moisture barrier.',
      );
    }

    // Dark circles / eye bags
    if (lower.contains('dark circle') ||
        lower.contains('eye bag') ||
        lower.contains('under eye') ||
        lower.contains('mata panda') ||
        lower.contains('lingkaran gelap')) {
      return AssistantReply(
        text: isMalay
            ? 'Untuk lingkaran gelap bawah mata (*dark circles*):\n• Pilih krim mata berasas **Caffeine** (kurangkan sembap), **Niacinamide / Vitamin C** (cerahkan tona), atau **Peptides / Hyaluronic Acid** (lembapkan garis halus).\n• Tidur cukup 7–8 jam, elak menggosok mata dan pakai sunscreen di sekitar kawasan mata.'
            : 'For dark circles and puffy under-eyes:\n• Look for eye creams with **Caffeine** (de-puffing), **Niacinamide / Vitamin C** (brightening pigment), or **Peptides / Hyaluronic Acid** (hydrating fine lines).\n• Pair with consistent sleep, gentle makeup removal (no rubbing!), and daily UV protection.',
      );
    }

    // Wrinkles / anti-aging / 5 years younger
    if (_hasAnyWord(lower, ['wrinkle', 'wrinkles', 'aging', 'anti-aging', 'kedut', 'berkedut', 'tua', 'younger', 'muda', 'sagging', 'kendur', 'forecast', '5 years', '5 tahun'])) {
      final teenNote = guest?.isTeenOrChild == true
          ? (isMalay
              ? '\n🛡️ Mod Remaja (<18): Untuk umur bawah 18, fokus utama hanyalah **SPF 50+ + pelembap** — belum perlu Retinol!'
              : '\n🛡️ Teen Mode (<18): Under 18, **daily SPF 50+ + hydration** is all you need — no Retinol needed!')
          : (isMalay
              ? '\n• Waktu malam: Peptida (*Peptides*), Bakuchiol atau Retinol dos rendah (2–3x seminggu) membantu merangsang kolagen.'
              : '\n• At night: Peptides, Bakuchiol, or beginner-strength Retinol (2–3×/week) support collagen & firmness.');
      return AssistantReply(
        text: isMalay
            ? 'Kunci utama kulit kekal anjal & nampak 5 tahun lebih muda:\n• **Sunscreen SPF 50+ setiap pagi** (80% penuaan kulit pramatang berpunca daripada sinaran UV!).\n• **Hidrasi & Ceramide** supaya kulit kekal gebu dan garis halus kurang kelihatan.$teenNote\n\n✨ Tip: Cuba ciri **"Ramalan Kulit 5 Tahun AI"** selepas Imbasan Muka untuk lihat simulasi *Before vs After* pada wajah anda sendiri!'
            : 'The #1 science-backed way to stay smooth & youthful:\n• **Broad-spectrum SPF 50+ every morning** (~80% of visible premature aging comes from UV exposure!).\n• **Barrier hydration (Ceramides + Hyaluronic Acid)** to plump fine lines.$teenNote\n\n✨ Tip: Try our **"AI 5-Year Skin Forecast"** right after Face Scan to preview your Before vs After routine glow!',
        followUpChips: isMalay
            ? ['Sunscreen terbaik', 'Pelembap Ceramide']
            : ['Best daily sunscreen', 'Ceramide moisturisers'],
      );
    }

    // Dullness / brightening / dark spots (when asking "how/why" rather than pure product list)
    if (_hasAnyWord(lower, ['dull', 'kusam', 'brighten', 'brightening', 'cerah', 'cerahkan', 'glow', 'glowing', 'whitening', 'putih', 'pigmentation', 'pigmentasi', 'parut']) &&
        !_isNegated(lower, ['dull', 'kusam', 'pigmentation', 'parut']) &&
        !_hasAnyWord(lower, ['buy', 'beli', 'under', 'bawah', 'rm']) &&
        _extractCategory(lower) == null &&
        _extractBrand(lower) == null) {
      final picks = _quickPickLines(
        products: products,
        answers: {
          if (answers != null) ...answers,
          'budget': 'Not sure',
          'productCategories': <String>[],
          'skinConcerns': ['Pigmentation', 'Uneven skin appearance'],
        },
        limit: 2,
      );
      return AssistantReply(
        text: isMalay
            ? 'Untuk menyerikan kulit kusam & pudarkan parut/tona tidak sekata:\n1. **Bahan pencerah terbukti:** Niacinamide, Vitamin C (waktu pagi), Alpha Arbutin atau Tranexamic Acid.\n2. **Wajib SPF 50+ setiap pagi** — tanpa sunscreen, bintik gelap cepat kembali.\n3. Kekalkan hidrasi supaya kulit nampak *glass-skin* semula jadi.\n${picks.isNotEmpty ? '\nPilihan pencerah daripada katalog Watsons MY:\n$picks' : ''}'
            : 'To brighten dullness and fade uneven dark spots safely:\n1. **Proven brighteners:** Niacinamide, Vitamin C (AM), Alpha Arbutin, or Tranexamic Acid.\n2. **Daily SPF 50+ is non-negotiable** — UV rays immediately darken existing spots.\n3. Keep skin hydrated for a natural luminous glow.\n${picks.isNotEmpty ? '\nBrightening picks from our Watsons MY catalogue:\n$picks' : ''}',
        followUpChips: isMalay
            ? ['Serum pencerah bawah RM50', 'Bina rutin AM/PM saya']
            : ['Brightening serum under RM50', 'Build my AM/PM routine'],
      );
    }

    return null;
  }

  static AssistantReply? _answerIngredientQuestion(
    String lower,
    bool isMalay,
    GuestProfile? guest,
  ) {
    if (_hasWord(lower, 'retinol') || _hasWord(lower, 'retinoid')) {
      final teenWarn = guest?.isTeenOrChild == true
          ? (isMalay
              ? '\n\n🛡️ Amaran Umur (<18): Retinol TIDAK digalakkan untuk umur bawah 18 tahun kerana terlalu kuat untuk kulit muda.'
              : '\n\n🛡️ Age Alert (<18): Retinol is NOT recommended for under-18 skin without dermatologist advice.')
          : '';
      return AssistantReply(
        text: (isMalay
                ? 'Retinol (Vitamin A) membantu mempercepat pembaharuan sel, menghaluskan tekstur dan mengurangkan garis halus. Gunakan hanya pada waktu malam (mulakan 2–3× seminggu) dan wajib pakai sunscreen pada waktu pagi.'
                : 'Retinol (Vitamin A) speeds up skin cell turnover, smooths texture, and targets early aging signs. Use at night only (start 2–3×/week) and always wear SPF 50+ the next morning.') +
            teenWarn,
      );
    }
    if (_hasWord(lower, 'niacinamide')) {
      return AssistantReply(
        text: isMalay
            ? 'Niacinamide (Vitamin B3) ialah bahan serba boleh yang mengawal minyak berlebihan, mengecilkan tampilan pori, mencerahkan tona tidak sekata dan menguatkan skin barrier — selamat untuk hampir semua jenis kulit & peringkat umur.'
            : 'Niacinamide (Vitamin B3) is a gentle multi-tasker that balances oil, refines visible pores, brightens uneven tone, and strengthens your skin barrier — suitable for almost all skin types and ages.',
      );
    }
    if (_hasWord(lower, 'alcohol') || _hasWord(lower, 'alkohol')) {
      return AssistantReply(
        text: isMalay
            ? 'SkinAI membezakan 2 jenis alkohol dalam INCI:\n• **Alkohol Lemak** (Cetyl / Cetearyl / Stearyl Alcohol): SELAMAT & melembapkan kulit.\n• **Alkohol Pengering** (Alcohol Denat. / Ethanol): boleh mengeringkan atau memedihkan kulit kering/sensitif.'
            : 'SkinAI separates 2 types of alcohol in INCI labels:\n• **Fatty Alcohols** (Cetyl / Cetearyl / Stearyl Alcohol): SAFE & moisturising.\n• **Drying Alcohols** (Alcohol Denat. / Ethanol): can feel drying or stinging on dry/sensitive skin.',
      );
    }
    if (_hasWord(lower, 'salicylic') || _hasWord(lower, 'bha')) {
      return AssistantReply(
        text: isMalay
            ? 'Salicylic Acid (BHA) larut minyak — ia meresap masuk ke dalam pori untuk menyingkirkan sebum tersumbat, blackhead dan jerawat. Sangat bagus untuk kulit Berminyak & Kombinasi (guna 2–3× seminggu).'
            : 'Salicylic Acid (BHA) is oil-soluble — it penetrates pores to dissolve excess sebum, blackheads, and breakouts. Great for Oily & Combination skin (start 2–3×/week).',
      );
    }
    if (_hasWord(lower, 'aha') || _hasWord(lower, 'glycolic') || _hasWord(lower, 'lactic')) {
      return AssistantReply(
        text: isMalay
            ? 'AHA (Glycolic / Lactic Acid) ialah pengelupas larut air yang menanggalkan sel kulit mati di permukaan supaya kulit lebih licin dan cerah. Guna 1–2× seminggu pada waktu malam & wajib pakai SPF waktu pagi.'
            : 'AHAs (Glycolic / Lactic Acid) are water-soluble exfoliants that lift dead surface cells for smoother, brighter skin. Use 1–2×/week at night and always wear SPF the next morning.',
      );
    }
    if (_hasWord(lower, 'ceramide') || _hasWord(lower, 'ceramides')) {
      return AssistantReply(
        text: isMalay
            ? 'Ceramides ialah lipid semula jadi yang membaiki dan mengunci kelembapan pada lapisan pelindung kulit (skin barrier). Sangat disyorkan untuk kulit kering, sensitif dan semua peringkat umur.'
            : 'Ceramides are skin-identical lipids that repair your moisture barrier and lock in hydration. Highly recommended for dry, sensitive, or over-exfoliated skin of all ages.',
      );
    }
    if (_hasWord(lower, 'hyaluronic')) {
      return AssistantReply(
        text: isMalay
            ? 'Hyaluronic Acid / Sodium Hyaluronate ialah humektan yang menarik dan mengikat air ke dalam kulit supaya kekal anjal dan lembap tanpa rasa melekit. Sapukan pada kulit sedikit lembap sebelum pelembap!'
            : 'Hyaluronic Acid / Sodium Hyaluronate is a lightweight humectant that draws water into the skin for plump hydration without greasiness. Apply on slightly damp skin before moisturiser!',
      );
    }
    if (_hasWord(lower, 'centella') || _hasWord(lower, 'cica') || _hasWord(lower, 'panthenol')) {
      return AssistantReply(
        text: isMalay
            ? 'Centella Asiatica (Cica) dan Panthenol (Vitamin B5) ialah bahan penenang terbaik untuk meredakan kemerahan, memulihkan iritasi dan menyokong *skin barrier* — amat sesuai untuk kulit sensitif atau berjerawat.'
            : 'Centella Asiatica (Cica) and Panthenol (Vitamin B5) are soothing powerhouses that calm redness, repair stressed skin barriers, and hydrate gently — ideal for sensitive or acne-prone skin.',
      );
    }
    if (lower.contains('vitamin c') || _hasWord(lower, 'arbutin') || _hasWord(lower, 'tranexamic')) {
      return AssistantReply(
        text: isMalay
            ? 'Vitamin C, Alpha Arbutin dan Tranexamic Acid ialah antioksidan pencerah yang membantu memudarkan bintik gelap, parut jerawat dan kulit kusam. Paling efektif dipakai pada waktu pagi sebelum pelindung UV (SPF 50+).'
            : 'Vitamin C, Alpha Arbutin, and Tranexamic Acid are brightening actives that fade dark spots, post-acne marks, and dullness. They shine brightest when paired with daily SPF 50+ in the morning.',
      );
    }
    if (_hasWord(lower, 'fragrance') || _hasWord(lower, 'parfum') || _hasWord(lower, 'pewangi')) {
      return AssistantReply(
        text: isMalay
            ? 'Pewangi tambahan (Parfum / Fragrance) memberi bau wangi tetapi merupakan antara punca utama iritasi pada kulit sensitif. Pilih elak "Fragrance" dalam Kuiz SkinAI untuk penapisan automatik!'
            : 'Added Fragrance / Parfum makes products smell nice, but is a common irritant for reactive skin. Select "Fragrance" in your SkinAI Avoid List to penalise fragranced picks automatically!',
      );
    }
    return null;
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
    if (_hasAnyWord(lower, ['dark spot', 'dark spots', 'pigmentation', 'pigmentasi', 'parut', 'scar', 'dull', 'kusam', 'brightening', 'cerah']) &&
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

  static String? _extractBrand(String lower) {
    const knownBrands = [
      'cerave',
      'la roche',
      'skintific',
      'medicube',
      'simple',
      'glad2glow',
      'hada labo',
      'the raw',
      'cosmoderm',
      'wardah',
      'safi',
      'cetaphil',
      'eucerin',
    ];
    for (final b in knownBrands) {
      if (lower.contains(b)) return b;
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
          ? ['Bina rutin AM/PM saya', 'Pencuci bawah RM40', 'Turutan pakai skincare']
          : ['Build my AM/PM routine', 'Cleanser under RM40', 'Correct skincare order'],
    );
  }
}
