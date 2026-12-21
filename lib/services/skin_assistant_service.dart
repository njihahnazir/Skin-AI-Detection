import '../models/product.dart';
import 'guest_profile_storage.dart';
import 'recommendation_service.dart';
import 'scan_history_storage.dart';

class AssistantReply {
  final String text;
  final bool isGuardrailRefusal;
  final List<String> followUpChips;

  const AssistantReply({
    required this.text,
    this.isGuardrailRefusal = false,
    this.followUpChips = const [],
  });
}

/// 100% Offline, Context-Aware & Guardrailed Skincare Advisor.
/// Grounds answers exclusively in SkinAI's Watsons Malaysia catalogue,
/// COSMILE INCI rules, and the user's on-device skin profile — refusing
/// medical diagnoses and out-of-scope topics cleanly without hallucinations.
class SkinAssistantService {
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

  static const List<String> _burnOrIrritationKeywords = [
    'burn',
    'burning',
    'burnt',
    'sunburn',
    'terbakar',
    'melecur',
    'pedih',
    'sting',
    'stinging',
    'rash',
    'ruam',
    'itch',
    'itchy',
    'gatal',
    'peeling',
    'mengelupas',
    'irritat',
    'iritasi',
    'redness',
    'kemerahan',
    'inflamed',
    'radang',
  ];

  /// Multi-word phrases matched via simple contains().
  static const List<String> _skincarePhrases = [
    'vitamin c',
    'dark spot',
    'dark spots',
    'skin barrier',
    'skin type',
    'jenis kulit',
    'face wash',
    'facial wash',
    'pencuci muka',
    'sun block',
    'sunblock',
    'sheet mask',
    'eye cream',
    'makeup remover',
    'micellar water',
    'hyaluronic acid',
    'salicylic acid',
    'glycolic acid',
    'lactic acid',
    'azelaic acid',
    'tranexamic acid',
    'mandelic acid',
    'kojic acid',
    'la roche',
    'hada labo',
    'the raw',
    'skin care',
    'skincare',
  ];

  /// Single-word keywords matched using WHOLE-WORD boundaries (\b...\b)
  /// so words like "icecream" NEVER falsely match "am" or "cream"!
  static const List<String> _skincareWholeWords = [
    'skin',
    'kulit',
    'face',
    'wajah',
    'muka',
    'cleanser',
    'pencuci',
    'wash',
    'moisturiser',
    'moisturizer',
    'pelembap',
    'lotion',
    'losyen',
    'gel',
    'sunscreen',
    'spf',
    'pelindung',
    'uv',
    'serum',
    'toner',
    'essence',
    'ampoule',
    'mask',
    'exfoliator',
    'scrub',
    'routine',
    'rutin',
    'pagi',
    'malam',
    'acne',
    'pimple',
    'pimples',
    'blemish',
    'breakout',
    'breakouts',
    'jerawat',
    'oily',
    'berminyak',
    'sebum',
    'dry',
    'dryness',
    'kering',
    'flaky',
    'tight',
    'normal',
    'combination',
    'kombinasi',
    'sensitive',
    'sensitif',
    'pore',
    'pores',
    'pori',
    'blackhead',
    'blackheads',
    'whitehead',
    'pigmentation',
    'pigmentasi',
    'parut',
    'scar',
    'scars',
    'dull',
    'kusam',
    'wrinkle',
    'wrinkles',
    'aging',
    'anti-aging',
    'kedut',
    'niacinamide',
    'retinol',
    'retinoid',
    'salicylic',
    'bha',
    'aha',
    'pha',
    'glycolic',
    'hyaluronic',
    'ceramide',
    'ceramides',
    'centella',
    'cica',
    'panthenol',
    'peptide',
    'peptides',
    'squalane',
    'arbutin',
    'collagen',
    'kolagen',
    'alcohol',
    'alkohol',
    'fragrance',
    'parfum',
    'pewangi',
    'paraben',
    'sulfate',
    'ingredient',
    'ingredients',
    'ramuan',
    'bahan',
    'inci',
    'cosmile',
    'product',
    'products',
    'produk',
    'watsons',
    'cerave',
    'skintific',
    'medicube',
    'simple',
    'glad2glow',
    'budget',
    'bajet',
    'cheap',
    'murah',
    'price',
    'harga',
    'compare',
    'banding',
    'recommend',
    'recommendation',
    'cadang',
    'cadangan',
    'sesuai',
    'mix',
    'layer',
    'layering',
    'campur',
    'gabung',
    'scan',
    'imbas',
    'quiz',
    'kuiz',
    'accuracy',
    'ketepatan',
    'privacy',
    'privasi',
    'pdpa',
    'qr',
    'passport',
    'pasport',
    'teen',
    'remaja',
    'burn',
    'burning',
    'sunburn',
    'terbakar',
    'melecur',
    'pedih',
    'sting',
    'stinging',
    'rash',
    'ruam',
    'itch',
    'itchy',
    'gatal',
    'redness',
    'kemerahan',
    'peeling',
    'mengelupas',
    'irritated',
    'irritation',
    'iritasi',
  ];

  static bool _hasWord(String text, String word) {
    return RegExp(r'\b' + RegExp.escape(word) + r'\b').hasMatch(text);
  }

  static bool _isInSkincareScope(String lower) {
    if (_skincarePhrases.any(lower.contains)) return true;
    if (_skincareWholeWords.any((w) => _hasWord(lower, w))) return true;
    // Matches explicit RM prices like "RM30", "RM 50", or "80%", or "AM/PM"
    if (RegExp(r'\brm\s*\d+').hasMatch(lower)) return true;
    if (lower.contains('80%') || RegExp(r'\bam\s*/\s*pm\b').hasMatch(lower)) {
      return true;
    }
    return false;
  }

  static AssistantReply respond({
    required String query,
    required bool isMalay,
    required List<Product> products,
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

    // 1. STRICT MEDICAL GUARDRAIL (whole-word / phrase)
    final isMedical = _medicalKeywords.any(
      (kw) => kw.contains(' ') ? lower.contains(kw) : _hasWord(lower, kw),
    );
    if (isMedical) {
      return AssistantReply(
        isGuardrailRefusal: true,
        text: isMalay
            ? 'Maaf, SkinAI ialah penasihat skincare bukan perubatan dan tidak boleh mendiagnosis penyakit kulit, alahan teruk, kehamilan atau mencadangkan ubat preskripsi. Sila rujuk doktor atau dermatologis bertauliah dengan segera.'
            : 'I\'m sorry — SkinAI is a non-medical skincare advisor and cannot diagnose medical skin conditions, severe allergic reactions, pregnancy safety, or prescribe medication. Please consult a certified doctor or dermatologist.',
        followUpChips: isMalay
            ? ['Cadangkan produk kulit sensitif', 'Bina rutin AM/PM saya']
            : ['Gentle picks for sensitive skin', 'Build my AM/PM routine'],
      );
    }

    // 2. SKIN BURN / SUNBURN / STINGING / IRRITATION SAFETY HANDLER
    final isBurnOrIrritation = _burnOrIrritationKeywords.any(
      (kw) => kw.endsWith('t') && kw == 'irritat'
          ? lower.contains(kw)
          : _hasWord(lower, kw),
    );
    if (isBurnOrIrritation) {
      final isActualBurn = _hasWord(lower, 'burn') ||
          _hasWord(lower, 'burning') ||
          _hasWord(lower, 'burnt') ||
          _hasWord(lower, 'sunburn') ||
          _hasWord(lower, 'terbakar') ||
          _hasWord(lower, 'melecur') ||
          _hasWord(lower, 'pedih') ||
          _hasWord(lower, 'sting') ||
          _hasWord(lower, 'stinging');
      return AssistantReply(
        isGuardrailRefusal: isActualBurn,
        text: isActualBurn
            ? (isMalay
                ? '⚠️ Keselamatan Kulit Terbakar / Pedih:\n• Jika kulit melecur teruk, melepuh, bengkak atau sangat sakit (termasuk lecur haba/kimia), JANGAN sapu skincare biasa — bilas dengan air sejuk dan terus jumpa doktor.\n• Jika hanya pedih ringan akibat sunburn atau produk terlalu kuat:\n  1. Hentikan serta-merta semua asid aktif (AHA/BHA/Retinol/Vitamin C).\n  2. Cuci lembut dengan air sejuk / pencuci bebas pewangi.\n  3. Sapu pelembap penenang barrier (Panthenol, Centella/Cica, atau Ceramide) tanpa pewangi & tanpa alkohol.\n  4. Elakkan cahaya matahari dan guna pelindung UV lembut setelah kulit tenang.'
                : '⚠️ Skin Burn / Stinging Safety Advice:\n• If your skin has a severe thermal/chemical burn, blistering, open skin, or intense pain, DO NOT apply regular skincare — rinse gently with cool water and see a doctor immediately.\n• If it is mild sunburn or stinging from a skincare product:\n  1. Pause all strong actives right away (Retinol, AHA/BHA, Vitamin C, scrubs).\n  2. Rinse with cool water and stick to a fragrance-free gentle cleanser.\n  3. Soothe with barrier-repair ingredients like Panthenol (B5), Centella (Cica), or Ceramides (fragrance- & alcohol-free).\n  4. Stay out of direct sun and consult a dermatologist if burning persists.')
            : (isMalay
                ? 'Kulit yang kemerahan, gatal atau mengelupas menandakan skin barrier sedang merengsa:\n1. Hentikan bahan aktif kuat (Retinol, AHA/BHA, skrub) buat sementara.\n2. Kembali kepada rutin asas 3 langkah bebas pewangi & alkohol pengering.\n3. Pilih bahan penenang seperti Ceramide, Panthenol atau Centella Asiatica.\n⚠️ Jika ruam merebak, bengkak atau tidak pulih dalam beberapa hari, sila rujuk doktor kulit.'
                : 'Redness, itching, or peeling usually points to an irritated skin barrier:\n1. Pause strong actives (Retinol, AHA/BHA, scrubs) for a few days.\n2. Simplify to a fragrance-free, alcohol-free 3-step routine.\n3. Look for calming barrier ingredients like Ceramides, Panthenol, or Centella Asiatica.\n⚠️ If a rash spreads, swells, or worsens, please see a doctor or dermatologist.'),
        followUpChips: isMalay
            ? ['Pelembap untuk kulit sensitif', 'Apa fungsi Ceramide?']
            : ['Moisturiser for sensitive skin', 'What do Ceramides do?'],
      );
    }

    // 3. GREETING
    if (RegExp(r'^(hi|hello|hey|hai|salam|assalamualaikum)\b').hasMatch(lower) &&
        lower.split(RegExp(r'\s+')).length <= 4) {
      final name = (guest?.nickname.isNotEmpty == true && guest!.nickname != 'Guest')
          ? ' ${guest.nickname}'
          : '';
      return AssistantReply(
        text: isMalay
            ? 'Hai$name! Saya Pembantu SkinAI. Saya boleh bantu cadangkan produk Watsons mengikut jenis kulit & bajet anda, terangkan ramuan INCI, semak keserasian bahan aktif, atau bina rutin pagi & malam.'
            : 'Hi$name! I\'m your SkinAI Advisor. I can recommend Watsons products matched to your skin & budget, decode INCI ingredients, check active layering conflicts, or build your AM/PM routine.',
        followUpChips: isMalay
            ? ['Produk sesuai untuk kulit kering', 'Pencuci bawah RM30', 'Bina rutin AM/PM']
            : ['Best match for my skin', 'Cleanser under RM30', 'Build my AM/PM routine'],
      );
    }

    // 4. STRICT OUT-OF-SCOPE GUARDRAIL (word-boundary safe — blocks "i want icecream"!)
    if (!_isInSkincareScope(lower)) {
      return AssistantReply(
        isGuardrailRefusal: true,
        text: isMalay
            ? 'Maaf, soalan tersebut berada di luar skop SkinAI. Saya hanya boleh membantu berkaitan analisis jenis kulit, ramuan INCI, keserasian bahan aktif, rutin penjagaan kulit, dan katalog produk Watsons Malaysia dalam SkinAI.'
            : 'I\'m sorry, that topic is outside SkinAI\'s skincare scope. I can only help with your skin profile, INCI ingredients, active compatibility, skincare routines, and our verified Watsons Malaysia catalogue.',
        followUpChips: isMalay
            ? ['Produk untuk kulit kering', 'Boleh campur Retinol & AHA?', 'Privasi foto & AI 80%']
            : ['Products for dry skin', 'Can I mix Retinol & AHA?', 'How does the 80% AI gate work?'],
      );
    }

    // 5. PRIVACY / PDPA / AI 80% GATE / QR PASSPORT FAQ
    if (_hasWord(lower, 'privacy') ||
        _hasWord(lower, 'privasi') ||
        _hasWord(lower, 'pdpa') ||
        lower.contains('80%') ||
        _hasWord(lower, 'qr') ||
        _hasWord(lower, 'passport') ||
        _hasWord(lower, 'pasport') ||
        _hasWord(lower, 'accuracy') ||
        _hasWord(lower, 'ketepatan')) {
      return AssistantReply(
        text: isMalay
            ? 'SkinAI berjalan 100% secara luar talian (on-device) — swafoto anda TIDAK pernah dimuat naik ke pelayan awan (selamat PDPA). Model CNN kami mencapai ketepatan ujian 87.01% (4,077 imej) dan menggunakan pintu keselamatan ≥80%: jika keyakinan imbasan bawah 80%, sistem kekal bergantung pada kuiz 8-senario anda. Pasport QR juga berkod terus pada pautan tanpa pangkalan data pelayan!'
            : 'SkinAI runs 100% on-device — your facial selfies are NEVER uploaded to any cloud server (PDPA-safe). Our CNN achieves 87.01% test accuracy (4,077 images) and enforces an ≥80% confidence gate: scans below 80% automatically fall back to your 8-scenario quiz. Even your QR Skin Passport encodes results directly in the link with zero server database!',
        followUpChips: isMalay
            ? ['Produk sesuai untuk saya', 'Bina rutin AM/PM saya']
            : ['Recommend for my skin', 'Build my AM/PM routine'],
      );
    }

    // 6. ACTIVE LAYERING / MIXING QUESTIONS
    if (_hasWord(lower, 'mix') ||
        _hasWord(lower, 'layer') ||
        _hasWord(lower, 'layering') ||
        _hasWord(lower, 'campur') ||
        _hasWord(lower, 'gabung')) {
      if (_hasWord(lower, 'retinol') &&
          (_hasWord(lower, 'aha') ||
              _hasWord(lower, 'bha') ||
              _hasWord(lower, 'salicylic') ||
              _hasWord(lower, 'glycolic'))) {
        return AssistantReply(
          text: isMalay
              ? 'Elakkan menggabungkan Retinol dengan AHA/BHA (Salicylic/Glycolic Acid) pada malam yang sama kerana berisiko menyebabkan iritasi dan kulit mengelupas. Sebaiknya selang-selikan pada malam berbeza dan pakai pelindung UV setiap pagi.'
              : 'Avoid layering Retinol with AHA/BHA (Salicylic or Glycolic Acid) on the same night — it increases barrier irritation. Alternate them on separate nights and wear SPF 50+ every morning.',
        );
      }
      if (_hasWord(lower, 'niacinamide') &&
          (_hasWord(lower, 'salicylic') ||
              _hasWord(lower, 'bha') ||
              lower.contains('vitamin c') ||
              _hasWord(lower, 'hyaluronic'))) {
        return AssistantReply(
          text: isMalay
              ? 'Ya, selamat! Niacinamide sangat serasi digandingkan dengan Salicylic Acid (BHA), Hyaluronic Acid, Ceramides, mahupun Vitamin C moden. Ia membantu menenangkan kulit sambil mengawal minyak dan pori.'
              : 'Yes, that\'s a safe pairing! Niacinamide works harmoniously alongside Salicylic Acid (BHA), Hyaluronic Acid, Ceramides, and modern Vitamin C formulas to calm redness and support your barrier.',
        );
      }
      return AssistantReply(
        text: isMalay
            ? 'Panduan asas gabungan bahan aktif SkinAI:\n• Selamat digabung: Niacinamide + Hyaluronic Acid / Ceramides / BHA.\n• Asingkan waktu: Vitamin C (Pagi) + Retinol (Malam).\n• Selang malam: Retinol jangan digabung serentak dengan AHA/BHA kuat.\nAnda juga boleh bandingkan 2–3 produk dalam skrin Compare untuk semakan konflik automatik!'
            : 'SkinAI active layering guide:\n• Great together: Niacinamide + Hyaluronic Acid / Ceramides / BHA.\n• Split AM/PM: Vitamin C in the morning, Retinol at night.\n• Alternate nights: Avoid stacking Retinol + strong AHA/BHA together.\nTip: Compare 2–3 products in SkinAI Compare for automatic conflict alerts!',
      );
    }

    // 7. SPECIFIC INGREDIENT EXPLANATIONS (only when user isn't explicitly asking to buy a product)
    final wantsToBuy = _hasWord(lower, 'buy') ||
        _hasWord(lower, 'beli') ||
        _hasWord(lower, 'recommend') ||
        _hasWord(lower, 'cadang') ||
        _hasWord(lower, 'cadangkan') ||
        _hasWord(lower, 'cleanser') ||
        _hasWord(lower, 'moisturiser') ||
        _hasWord(lower, 'moisturizer') ||
        _hasWord(lower, 'sunscreen') ||
        _hasWord(lower, 'serum') ||
        _hasWord(lower, 'toner') ||
        _hasWord(lower, 'pencuci') ||
        _hasWord(lower, 'pelembap');
    if (!wantsToBuy) {
      final ingredientResponse = _answerIngredientQuestion(lower, isMalay, guest);
      if (ingredientResponse != null) {
        return ingredientResponse;
      }
    }

    // 8. ROUTINE BUILDER
    if (_hasWord(lower, 'routine') ||
        _hasWord(lower, 'rutin') ||
        _hasWord(lower, 'pagi') ||
        _hasWord(lower, 'malam') ||
        RegExp(r'\bam\s*/\s*pm\b').hasMatch(lower)) {
      final st = _extractSkinType(lower) ??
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
            ? 'Cadangan Rutin Ringkas untuk Kulit $st:\n\n☀️ PAGI (AM):\n1. Pencuci muka lembut pH rendah\n2. Serum ringan (Niacinamide / Hidrasi)\n3. Pelembap sesuai jenis kulit\n4. Pelindung UV SPF 50+ PA++++\n\n🌙 MALAM (PM):\n1. Pencuci muka lembut\n2. Rawatan sasaran (mengikut masalah kulit)\n3. Pelembap pemulih barrier (Ceramide / Panthenol)$teenNote'
            : 'Suggested Simple Routine for $st Skin:\n\n☀️ MORNING (AM):\n1. Low-pH gentle cleanser\n2. Lightweight serum (Niacinamide / Hydrating)\n3. Skin-type matched moisturiser\n4. Broad-spectrum SPF 50+ PA++++\n\n🌙 NIGHT (PM):\n1. Gentle cleanser\n2. Targeted treatment (matched to your concerns)\n3. Barrier-repair moisturiser (Ceramides / Panthenol)$teenNote',
      );
    }

    // 9. LIVE PRODUCT RECOMMENDATION FROM WATSONS CATALOGUE (SKIN TYPE / CONCERN / BRAND / CATEGORY / BUDGET)
    return _recommendFromCatalogue(
      lower: lower,
      isMalay: isMalay,
      products: products,
      answers: answers,
      activeScan: activeScan,
      guest: guest,
    );
  }

  static String? _extractSkinType(String lower) {
    if (_hasWord(lower, 'dry') ||
        _hasWord(lower, 'dryness') ||
        _hasWord(lower, 'kering') ||
        _hasWord(lower, 'flaky')) {
      return 'Dry';
    }
    if (_hasWord(lower, 'oily') ||
        _hasWord(lower, 'berminyak') ||
        _hasWord(lower, 'sebum')) {
      return 'Oily';
    }
    if (_hasWord(lower, 'combination') || _hasWord(lower, 'kombinasi')) {
      return 'Combination';
    }
    if (_hasWord(lower, 'normal')) {
      return 'Normal';
    }
    return null;
  }

  static List<String> _extractConcerns(String lower) {
    final concerns = <String>[];
    if (_hasWord(lower, 'acne') ||
        _hasWord(lower, 'pimple') ||
        _hasWord(lower, 'pimples') ||
        _hasWord(lower, 'blemish') ||
        _hasWord(lower, 'breakout') ||
        _hasWord(lower, 'jerawat')) {
      concerns.add('Acne');
    }
    if (_hasWord(lower, 'pore') ||
        _hasWord(lower, 'pores') ||
        _hasWord(lower, 'pori')) {
      concerns.add('Visible pores');
    }
    if (_hasWord(lower, 'blackhead') || _hasWord(lower, 'blackheads')) {
      concerns.add('Blackheads');
    }
    if (lower.contains('dark spot') ||
        _hasWord(lower, 'pigmentation') ||
        _hasWord(lower, 'pigmentasi') ||
        _hasWord(lower, 'parut') ||
        _hasWord(lower, 'scar') ||
        _hasWord(lower, 'dull') ||
        _hasWord(lower, 'kusam')) {
      concerns.add('Pigmentation');
    }
    if (_hasWord(lower, 'dry') || _hasWord(lower, 'kering')) {
      concerns.add('Dry-looking areas');
    }
    return concerns;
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
    ];
    for (final b in knownBrands) {
      if (lower.contains(b)) return b;
    }
    return null;
  }

  static AssistantReply? _answerIngredientQuestion(
    String lower,
    bool isMalay,
    GuestProfile? guest,
  ) {
    if (lower.contains('retinol')) {
      final teenWarn = guest?.isTeenOrChild == true
          ? (isMalay
              ? ' Amaran Umur (<18): Retinol TIDAK digalakkan untuk umur bawah 18 tahun kerana terlalu kuat untuk kulit muda.'
              : ' Age Alert (<18): Retinol is NOT recommended for under-18 skin without dermatologist advice.')
          : '';
      return AssistantReply(
        text: (isMalay
                ? 'Retinol (Vitamin A) membantu mempercepat pembaharuan sel, menghaluskan tekstur dan mengurangkan garis halus. Gunakan hanya pada waktu malam (2–3x seminggu dahulu) dan wajib pakai sunscreen pada waktu pagi.'
                : 'Retinol (Vitamin A) speeds up skin cell turnover, smooths texture, and targets early aging signs. Use at night only (start 2–3×/week) and always wear SPF the next morning.') +
            teenWarn,
      );
    }
    if (lower.contains('niacinamide')) {
      return AssistantReply(
        text: isMalay
            ? 'Niacinamide (Vitamin B3) ialah bahan serba boleh yang mengawal minyak berlebihan, mengecilkan tampilan pori, mencerahkan tona tidak sekata dan menguatkan skin barrier — selamat untuk hampir semua jenis kulit & peringkat umur.'
            : 'Niacinamide (Vitamin B3) is a gentle multi-tasker that balances oil, refines visible pores, brightens uneven tone, and strengthens your skin barrier — suitable for almost all skin types and ages.',
      );
    }
    if (lower.contains('alcohol') || lower.contains('alkohol')) {
      return AssistantReply(
        text: isMalay
            ? 'SkinAI membezakan 2 jenis alkohol dalam INCI:\n• Alkohol Lemak (Cetyl / Cetearyl / Stearyl Alcohol): SELAMAT & melembapkan kulit.\n• Alkohol Pengering (Alcohol Denat. / Ethanol): boleh mengeringkan atau memedihkan kulit kering/sensitif.'
            : 'SkinAI separates 2 types of alcohol in INCI labels:\n• Fatty Alcohols (Cetyl / Cetearyl / Stearyl Alcohol): SAFE & moisturising.\n• Drying Alcohols (Alcohol Denat. / Ethanol): can feel drying or stinging on dry/sensitive skin.',
      );
    }
    if (lower.contains('salicylic') || lower.contains('bha')) {
      return AssistantReply(
        text: isMalay
            ? 'Salicylic Acid (BHA) larut minyak — ia meresap masuk ke dalam pori untuk menyingkirkan sebum tersumbat, blackhead dan jerawat. Sangat bagus untuk kulit Berminyak & Kombinasi (guna 2–3x seminggu).'
            : 'Salicylic Acid (BHA) is oil-soluble — it penetrates pores to dissolve excess sebum, blackheads, and breakouts. Great for Oily & Combination skin (start 2–3×/week).',
      );
    }
    if (lower.contains('ceramide')) {
      return AssistantReply(
        text: isMalay
            ? 'Ceramides ialah lipid semula jadi yang membaiki dan mengunci kelembapan pada lapisan pelindung kulit (skin barrier). Sangat disyorkan untuk kulit kering, sensitif dan semua peringkat umur.'
            : 'Ceramides are skin-identical lipids that repair your moisture barrier and prevent water loss. Highly recommended for dry, sensitive, or over-exfoliated skin of all ages.',
      );
    }
    if (lower.contains('hyaluronic')) {
      return AssistantReply(
        text: isMalay
            ? 'Hyaluronic Acid / Sodium Hyaluronate ialah humektan yang menarik dan mengikat air ke dalam kulit supaya kekal anjal dan lembap tanpa rasa melekit. Sapukan pada kulit sedikit lembap sebelum pelembap!'
            : 'Hyaluronic Acid / Sodium Hyaluronate is a lightweight humectant that draws water into the skin for plump hydration without greasiness. Apply on slightly damp skin before moisturiser!',
      );
    }
    if (lower.contains('fragrance') || lower.contains('pewangi')) {
      return AssistantReply(
        text: isMalay
            ? 'Pewangi tambahan (Parfum / Fragrance) memberi bau wangi tetapi merupakan antara punca utama iritasi pada kulit sensitif. Anda boleh pilih elak "Fragrance" dalam Kuiz SkinAI untuk penapisan automatik!'
            : 'Added Fragrance / Parfum makes products smell nice, but is a common irritant for reactive skin. Select "Fragrance" in your SkinAI Avoid List to penalise fragranced picks automatically!',
      );
    }
    return null;
  }

  static AssistantReply _recommendFromCatalogue({
    required String lower,
    required bool isMalay,
    required List<Product> products,
    Map<String, dynamic>? answers,
    ScanRecord? activeScan,
    GuestProfile? guest,
  }) {
    final facial = products.where((p) => p.isFacialProduct).toList();
    if (facial.isEmpty) {
      return AssistantReply(
        text: isMalay
            ? 'Katalog produk sedang dimuatkan. Sila buka tab Produk untuk melihat cadangan penuh.'
            : 'Product catalogue is loading. Please open the Discover tab for full recommendations.',
      );
    }

    // 1. Detect explicit skin type, sensitivity, concerns, brand, category & budget from query
    final querySkinType = _extractSkinType(lower);
    final querySensitive = _hasWord(lower, 'sensitive') || _hasWord(lower, 'sensitif');
    final queryConcerns = _extractConcerns(lower);
    final queryBrand = _extractBrand(lower);

    String? wantedCat;
    if (_hasWord(lower, 'cleanser') ||
        _hasWord(lower, 'pencuci') ||
        lower.contains('face wash') ||
        lower.contains('facial wash')) {
      wantedCat = 'Cleanser';
    } else if (_hasWord(lower, 'moisturiser') ||
        _hasWord(lower, 'moisturizer') ||
        _hasWord(lower, 'pelembap') ||
        _hasWord(lower, 'lotion') ||
        _hasWord(lower, 'losyen')) {
      wantedCat = 'Moisturiser';
    } else if (_hasWord(lower, 'sunscreen') ||
        _hasWord(lower, 'spf') ||
        _hasWord(lower, 'pelindung') ||
        lower.contains('sunblock')) {
      wantedCat = 'Sunscreen';
    } else if (_hasWord(lower, 'serum') || _hasWord(lower, 'ampoule') || _hasWord(lower, 'essence')) {
      wantedCat = 'Serum';
    } else if (_hasWord(lower, 'toner')) {
      wantedCat = 'Toner';
    } else if (_hasWord(lower, 'mask')) {
      wantedCat = 'Mask';
    }

    // Detect max budget in RM (e.g. "under RM30", "bawah 40", "rm50")
    double? maxRm;
    final rmMatch = RegExp(r'(?:rm\s*|bawah\s*|under\s*|below\s*)(\d{2,3})')
        .firstMatch(lower);
    if (rmMatch != null) {
      maxRm = double.tryParse(rmMatch.group(1) ?? '');
    }

    // Start from user profile answers, but override with explicit query intent
    // and never let stale saved category/budget filters return 0 results for an open chat query.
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
      if (brandPool.isNotEmpty) {
        pool = brandPool;
      }
    }

    var ranked = RecommendationService.recommendProducts(
      products: pool,
      answers: baseAnswers,
      aiSkinType: querySkinType ?? activeScan?.skinType,
      aiConfidence: querySkinType != null ? 95.0 : activeScan?.confidence,
    );

    if (maxRm != null) {
      ranked = ranked
          .where((p) => p.priceRM != null && p.priceRM! <= maxRm!)
          .toList();
    }

    // Graceful fallback if category+price cap was too tight: relax category filter
    if (ranked.isEmpty && wantedCat != null) {
      final relaxed = <String, dynamic>{...baseAnswers, 'productCategories': <String>[]};
      ranked = RecommendationService.recommendProducts(
        products: pool,
        answers: relaxed,
        aiSkinType: querySkinType ?? activeScan?.skinType,
        aiConfidence: querySkinType != null ? 95.0 : activeScan?.confidence,
      );
      if (maxRm != null) {
        ranked = ranked
            .where((p) => p.priceRM != null && p.priceRM! <= maxRm!)
            .toList();
      }
    }

    if (ranked.isEmpty) {
      return AssistantReply(
        text: isMalay
            ? 'Tiada produk dalam katalog ${facial.length} item Watsons kami yang menepati had harga tepat itu. Cuba naikkan bajet atau buka tab Produk untuk lihat pilihan terbaik.'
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
          ? ['Bina rutin AM/PM saya', 'Pencuci bawah RM40', 'Alkohol dalam skincare selamat?']
          : ['Build my AM/PM routine', 'Cleanser under RM40', 'Is alcohol in skincare safe?'],
    );
  }
}
