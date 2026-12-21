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
  ];

  static const List<String> _skincareScopeKeywords = [
    'skin',
    'kulit',
    'cleanser',
    'pencuci',
    'moistur',
    'pelembap',
    'sunscreen',
    'spf',
    'pelindung',
    'serum',
    'toner',
    'routine',
    'rutin',
    'am',
    'pm',
    'pagi',
    'malam',
    'acne',
    'jerawat',
    'oily',
    'berminyak',
    'dry',
    'kering',
    'normal',
    'combination',
    'kombinasi',
    'sensitive',
    'sensitif',
    'pore',
    'pori',
    'blackhead',
    'niacinamide',
    'retinol',
    'salicylic',
    'bha',
    'aha',
    'glycolic',
    'hyaluronic',
    'ceramide',
    'centella',
    'cica',
    'vitamin c',
    'alcohol',
    'alkohol',
    'fragrance',
    'pewangi',
    'paraben',
    'ingredient',
    'ramuan',
    'inci',
    'product',
    'produk',
    'watsons',
    'budget',
    'bajet',
    'rm',
    'cheap',
    'murah',
    'price',
    'harga',
    'compare',
    'banding',
    'recommend',
    'cadang',
    'sesuai',
    'mix',
    'layer',
    'campur',
    'gabung',
    'scan',
    'imbas',
    'quiz',
    'kuiz',
    'ai',
    '80%',
    'accuracy',
    'ketepatan',
    'privacy',
    'privasi',
    'pdpa',
    'qr',
    'passport',
    'age',
    'umur',
    'teen',
    'remaja',
    'hello',
    'hi',
    'hai',
    'salam',
    'help',
    'tolong',
    'apa',
    'how',
    'macam mana',
  ];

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

    // 1. STRICT MEDICAL GUARDRAIL
    if (_medicalKeywords.any(lower.contains)) {
      return AssistantReply(
        isGuardrailRefusal: true,
        text: isMalay
            ? 'Maaf, SkinAI ialah penasihat skincare bukan perubatan dan tidak boleh mendiagnosis penyakit kulit, kehamilan atau mencadangkan ubat preskripsi. Sila rujuk doktor kulit (dermatologis) bertauliah untuk keadaan kulit perubatan.'
            : 'I\'m sorry — SkinAI is a non-medical skincare advisor and cannot diagnose medical skin conditions, pregnancy safety, or prescribe treatments. Please consult a certified dermatologist for medical concerns.',
        followUpChips: isMalay
            ? ['Cadangkan produk lembut', 'Bina rutin AM/PM saya']
            : ['Recommend gentle picks', 'Build my AM/PM routine'],
      );
    }

    // 2. GREETING
    if (RegExp(r'^(hi|hello|hey|hai|salam|assalamualaikum)\b').hasMatch(lower) &&
        lower.split(' ').length <= 4) {
      final name = (guest?.nickname.isNotEmpty == true && guest!.nickname != 'Guest')
          ? ' ${guest.nickname}'
          : '';
      return AssistantReply(
        text: isMalay
            ? 'Hai$name! Saya Pembantu SkinAI. Saya boleh bantu cadangkan produk Watsons mengikut profil kulit & bajet anda, terangkan ramuan INCI, semak keserasian bahan aktif, atau bina rutin pagi & malam.'
            : 'Hi$name! I\'m your SkinAI Advisor. I can recommend Watsons products matched to your skin & budget, decode INCI ingredients, check active layering conflicts, or build your AM/PM routine.',
        followUpChips: isMalay
            ? ['Produk sesuai untuk saya', 'Pencuci bawah RM30', 'Bina rutin AM/PM']
            : ['Best match for my skin', 'Cleanser under RM30', 'Build my AM/PM routine'],
      );
    }

    // 3. STRICT OUT-OF-SCOPE GUARDRAIL
    final inScope = _skincareScopeKeywords.any(lower.contains);
    if (!inScope) {
      return AssistantReply(
        isGuardrailRefusal: true,
        text: isMalay
            ? 'Maaf, soalan tersebut berada di luar skop data SkinAI. Saya hanya dilatih untuk menjawab tentang analisis jenis kulit, ramuan INCI, keserasian bahan aktif, rutin skincare dan katalog produk Watsons dalam sistem SkinAI.'
            : 'I\'m sorry, that topic is outside SkinAI\'s knowledge scope. I can only answer questions about your skin profile, INCI ingredients, active compatibility, skincare routines, and our verified Watsons Malaysia catalogue.',
        followUpChips: isMalay
            ? ['Cadangkan produk saya', 'Boleh campur Retinol & AHA?', 'Privasi foto & AI 80%']
            : ['Recommend for my skin', 'Can I mix Retinol & AHA?', 'How does the 80% AI gate work?'],
      );
    }

    // 4. PRIVACY / PDPA / AI 80% GATE / QR PASSPORT FAQ
    if (lower.contains('privacy') ||
        lower.contains('privasi') ||
        lower.contains('pdpa') ||
        lower.contains('80%') ||
        lower.contains('qr') ||
        lower.contains('passport') ||
        lower.contains('accuracy') ||
        lower.contains('ketepatan')) {
      return AssistantReply(
        text: isMalay
            ? 'SkinAI berjalan 100% secara luar talian (on-device) — swafoto anda TIDAK pernah dimuat naik ke pelayan awan (selamat PDPA). Model CNN kami mencapai ketepatan ujian 87.01% (4,077 imej) dan menggunakan pintu keselamatan ≥80%: jika keyakinan imbasan bawah 80%, sistem kekal bergantung pada kuiz 8-senario anda. Pasport QR juga berkod terus pada pautan tanpa pangkalan data pelayan!'
            : 'SkinAI runs 100% on-device — your facial selfies are NEVER uploaded to any cloud server (PDPA-safe). Our CNN achieves 87.01% test accuracy (4,077 images) and enforces an ≥80% confidence gate: scans below 80% automatically fall back to your 8-scenario quiz. Even your QR Skin Passport encodes results directly in the link with zero server database!',
        followUpChips: isMalay
            ? ['Produk sesuai untuk saya', 'Bina rutin AM/PM saya']
            : ['Recommend for my skin', 'Build my AM/PM routine'],
      );
    }

    // 5. ACTIVE LAYERING / MIXING QUESTIONS
    if (lower.contains('mix') ||
        lower.contains('layer') ||
        lower.contains('campur') ||
        lower.contains('gabung')) {
      if (lower.contains('retinol') &&
          (lower.contains('aha') ||
              lower.contains('bha') ||
              lower.contains('salicylic') ||
              lower.contains('glycolic'))) {
        return AssistantReply(
          text: isMalay
              ? 'Elakkan menggabungkan Retinol dengan AHA/BHA (Salicylic/Glycolic Acid) pada malam yang sama kerana berisiko menyebabkan iritasi dan kulit mengelupas. Sebaiknya selang-selikan pada malam berbeza dan pakai pelindung UV setiap pagi.'
              : 'Avoid layering Retinol with AHA/BHA (Salicylic or Glycolic Acid) on the same night — it increases barrier irritation. Alternate them on separate nights and wear SPF 50+ every morning.',
        );
      }
      if (lower.contains('niacinamide') &&
          (lower.contains('salicylic') ||
              lower.contains('bha') ||
              lower.contains('vitamin c') ||
              lower.contains('hyaluronic'))) {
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

    // 6. SPECIFIC INGREDIENT EXPLANATIONS
    final ingredientResponse = _answerIngredientQuestion(lower, isMalay, guest);
    if (ingredientResponse != null) {
      return ingredientResponse;
    }

    // 7. ROUTINE BUILDER
    if (lower.contains('routine') ||
        lower.contains('rutin') ||
        lower.contains('pagi') ||
        lower.contains('malam')) {
      final st = answers?['skinType']?.toString() ?? activeScan?.skinType ?? 'Combination';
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

    // 8. LIVE PRODUCT RECOMMENDATION FROM WATSONS CATALOGUE (CATEGORY / BUDGET / PROFILE)
    return _recommendFromCatalogue(
      lower: lower,
      isMalay: isMalay,
      products: products,
      answers: answers,
      activeScan: activeScan,
      guest: guest,
    );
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

    // Detect requested category
    String? wantedCat;
    if (lower.contains('cleanser') || lower.contains('pencuci')) {
      wantedCat = 'Cleanser';
    } else if (lower.contains('moistur') || lower.contains('pelembap')) {
      wantedCat = 'Moisturiser';
    } else if (lower.contains('sunscreen') ||
        lower.contains('spf') ||
        lower.contains('pelindung')) {
      wantedCat = 'Sunscreen';
    } else if (lower.contains('serum')) {
      wantedCat = 'Serum';
    } else if (lower.contains('toner')) {
      wantedCat = 'Toner';
    }

    // Detect max budget in RM (e.g. "under RM30", "bawah 40")
    double? maxRm;
    final rmMatch = RegExp(r'(?:rm\s*|bawah\s*|under\s*|below\s*)(\d{2,3})')
        .firstMatch(lower);
    if (rmMatch != null) {
      maxRm = double.tryParse(rmMatch.group(1) ?? '');
    }

    final effectiveAnswers = <String, dynamic>{
      if (answers != null) ...answers,
      if (wantedCat != null) 'productCategories': [wantedCat],
    };

    var ranked = RecommendationService.recommendProducts(
      products: facial,
      answers: effectiveAnswers,
      aiSkinType: activeScan?.skinType,
      aiConfidence: activeScan?.confidence,
    );

    if (maxRm != null) {
      ranked = ranked
          .where((p) => p.priceRM != null && p.priceRM! <= maxRm!)
          .toList();
    }

    if (ranked.isEmpty) {
      return AssistantReply(
        text: isMalay
            ? 'Tiada produk dalam katalog 31 item Watsons kami yang menepati penapis tepat itu. Cuba longgarkan had harga atau buka tab Produk untuk lihat pilihan hampir padan.'
            : 'No item in our 31-product Watsons catalogue matched that exact filter. Try relaxing your price cap or explore the Discover tab for close matches.',
      );
    }

    final top3 = ranked.take(3).toList();
    final skinLabel =
        answers?['skinType']?.toString() ?? activeScan?.skinType ?? 'your';
    final header = isMalay
        ? 'Berdasarkan profil kulit $skinLabel${maxRm != null ? ' (≤ RM${maxRm.toStringAsFixed(0)})' : ''}, ini ${top3.length} pilihan terbaik Watsons Malaysia:'
        : 'Based on your $skinLabel skin profile${maxRm != null ? ' (≤ RM${maxRm.toStringAsFixed(0)})' : ''}, here are the top ${top3.length} Watsons Malaysia picks:';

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
          ? ['Bina rutin AM/PM saya', 'Alkohol dalam skincare selamat?']
          : ['Build my AM/PM routine', 'Is alcohol in skincare safe?'],
    );
  }
}
