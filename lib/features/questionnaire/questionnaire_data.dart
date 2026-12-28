import 'package:flutter/material.dart';

class SkinQuizAssessment {
  final String skinType;
  final double confidencePercent;
  final String confidenceBand; // 'strong' (>=60), 'moderate' (40-59), 'mixed' (<40)
  final Map<String, int> scores;
  final bool combinationBonusApplied;

  const SkinQuizAssessment({
    required this.skinType,
    required this.confidencePercent,
    required this.confidenceBand,
    required this.scores,
    required this.combinationBonusApplied,
  });
}

class QuizOptionData {
  final String label;
  final String value;
  final String textEn;
  final String textMs;

  const QuizOptionData({
    required this.label,
    required this.value,
    required this.textEn,
    required this.textMs,
  });
}

class SituationQuestionData {
  final String key;
  final IconData icon;
  final String titleEn;
  final String titleMs;
  final String? subtitleEn;
  final String? subtitleMs;
  final List<QuizOptionData> options;

  const SituationQuestionData({
    required this.key,
    required this.icon,
    required this.titleEn,
    required this.titleMs,
    this.subtitleEn,
    this.subtitleMs,
    required this.options,
  });
}

class CategoryChoiceData {
  final String name;
  final String nameMs;
  final String descEn;
  final String descMs;

  const CategoryChoiceData({
    required this.name,
    required this.nameMs,
    required this.descEn,
    required this.descMs,
  });
}

/// Holds the 8 The Raw-style situational questions (preserving the user's
/// exact English wording + natural Bahasa Melayu translations) and the
/// current baseline inference logic.
class QuestionnaireData {
  static const List<SituationQuestionData> situationQuestions = [
    SituationQuestionData(
      key: 'afternoonFeel',
      icon: Icons.wb_sunny_rounded,
      titleEn:
          "It's the middle of the afternoon. How does your face feel right now?",
      titleMs:
          'Sekarang waktu tengah hari ke petang. Macam mana rasa kulit muka anda sekarang?',
      options: [
        QuizOptionData(
          label: 'A',
          value: 'Normal',
          textEn: 'Pretty much the same as this morning',
          textMs: 'Lebih kurang sama macam pagi tadi, selesa je',
        ),
        QuizOptionData(
          label: 'B',
          value: 'Dry',
          textEn: 'Dry and tight, and a bit flaky',
          textMs: 'Kering, tegang dan ada sedikit menggelupas',
        ),
        QuizOptionData(
          label: 'C',
          value: 'Combination',
          textEn: 'A little oily on my forehead, nose and chin',
          textMs: 'Agak berminyak di dahi, hidung dan dagu (zon-T)',
        ),
        QuizOptionData(
          label: 'D',
          value: 'Oily',
          textEn: 'Oily all over my face',
          textMs: 'Berminyak di seluruh kawasan muka',
        ),
      ],
    ),
    SituationQuestionData(
      key: 'cheekTexture',
      icon: Icons.pan_tool_alt_rounded,
      titleEn:
          'Run your fingers gently over your cheek. How does your skin feel?',
      titleMs:
          'Sentuh pipi anda perlahan-lahan dengan jari. Macam mana teksturnya?',
      options: [
        QuizOptionData(
          label: 'A',
          value: 'smooth',
          textEn: 'Smooth. Nothing unusual',
          textMs: 'Licin dan lembut. Tiada apa yang pelik',
        ),
        QuizOptionData(
          label: 'B',
          value: 'tiny_bumps',
          textEn: "Tiny bumps, I can feel but can't really see it",
          textMs: 'Ada biji-biji halus yang dapat dirasa tapi kurang nampak',
        ),
        QuizOptionData(
          label: 'C',
          value: 'rough_patches',
          textEn: 'Rough and/or bumpy patches here and there',
          textMs: 'Kasar atau tidak rata di beberapa bahagian',
        ),
        QuizOptionData(
          label: 'D',
          value: 'pimples_sensitive',
          textEn: "Pimples and/or sensitive spots, I'd rather not touch it",
          textMs: 'Ada jerawat atau kawasan pedih/sensitif, takut nak sentuh',
        ),
      ],
    ),
    SituationQuestionData(
      key: 'afterWashFeel',
      icon: Icons.water_drop_rounded,
      titleEn:
          'How does your skin feel right after you wash it, before putting anything on?',
      titleMs:
          'Selepas cuci muka dan sebelum pakai apa-apa produk, macam mana rasa kulit?',
      options: [
        QuizOptionData(
          label: 'A',
          value: 'Dry',
          textEn: "Tight, like it's being pulled",
          textMs: 'Tegang macam ditarik-tarik',
        ),
        QuizOptionData(
          label: 'B',
          value: 'Combination',
          textEn: 'Okay for a few minutes, then it feels dry',
          textMs: 'Okey sekejap beberapa minit, lepas tu mula rasa kering',
        ),
        QuizOptionData(
          label: 'C',
          value: 'Normal',
          textEn: 'Just fine, not dry and not oily',
          textMs: 'Selesa — tak kering dan tak berminyak',
        ),
        QuizOptionData(
          label: 'D',
          value: 'Oily',
          textEn: 'Oily again almost straight away',
          textMs: 'Cepat kembali berminyak walaupun baru lepas cuci',
        ),
      ],
    ),
    SituationQuestionData(
      key: 'mainProblem',
      icon: Icons.healing_rounded,
      titleEn: "What's the skin problem you deal with most often?",
      titleMs: 'Apakah masalah kulit yang paling kerap anda alami?',
      options: [
        QuizOptionData(
          label: 'A',
          value: 'dry_flaky',
          textEn: 'Dry or flaky patches that come and go',
          textMs: 'Tompok kering atau mengelupas yang datang dan pergi',
        ),
        QuizOptionData(
          label: 'B',
          value: 'red_stinging',
          textEn: "Redness or stinging when something doesn't suit my skin",
          textMs: 'Merah atau pedih bila tersalah pakai produk',
        ),
        QuizOptionData(
          label: 'C',
          value: 'pimples_tzone',
          textEn: 'Pimples, usually on my chin, jaw or forehead',
          textMs: 'Jerawat, selalunya di dagu, rahang atau dahi',
        ),
        QuizOptionData(
          label: 'D',
          value: 'uneven_bumpy',
          textEn: "Uneven, bumpy skin that just won't smooth out",
          textMs: 'Tekstur kulit berbiji dan tak rata yang susah nak licin',
        ),
      ],
    ),
    SituationQuestionData(
      key: 'aircondEffect',
      icon: Icons.ac_unit_rounded,
      titleEn: 'What does strong aircond do to your skin?',
      titleMs: 'Apa kesan aircond kuat terhadap kulit anda?',
      subtitleEn: 'Places like lecture halls, office, malls, or flights.',
      subtitleMs:
          'Contohnya dalam dewan kuliah, pejabat, pusat beli-belah atau kapal terbang.',
      options: [
        QuizOptionData(
          label: 'A',
          value: 'Dry',
          textEn: 'My skin gets noticeably tight or rough',
          textMs: 'Kulit jadi ketara tegang atau kasar',
        ),
        QuizOptionData(
          label: 'B',
          value: 'Combination',
          textEn: 'Some areas dry out, others stay normal',
          textMs: 'Sesetengah kawasan jadi kering, bahagian lain kekal biasa',
        ),
        QuizOptionData(
          label: 'C',
          value: 'Normal',
          textEn: 'Nothing really, I feel fine',
          textMs: 'Tiada kesan sangat, rasa okey je',
        ),
        QuizOptionData(
          label: 'D',
          value: 'Oily',
          textEn: "I still get oily somehow. Aircond doesn't change much",
          textMs: 'Tetap berminyak juga. Aircond tak mengubah apa-apa',
        ),
      ],
    ),
    SituationQuestionData(
      key: 'poreLook',
      icon: Icons.manage_search_rounded,
      titleEn: 'Look closely in the mirror. How do your pores look?',
      titleMs: 'Tengok dekat-dekat di cermin. Macam mana rupa pori anda?',
      options: [
        QuizOptionData(
          label: 'A',
          value: 'small',
          textEn: 'Barely there, small and clean',
          textMs: 'Hampir tak kelihatan, kecil dan bersih',
        ),
        QuizOptionData(
          label: 'B',
          value: 'nose_only',
          textEn: 'Mostly only noticeable on my nose',
          textMs: 'Cuma jelas kelihatan di bahagian hidung sahaja',
        ),
        QuizOptionData(
          label: 'C',
          value: 'clogged_tzone',
          textEn: 'Visible on my forehead and nose, sometimes clogged',
          textMs: 'Kelihatan di dahi dan hidung, kadang-kadang tersumbat',
        ),
        QuizOptionData(
          label: 'D',
          value: 'visible_all',
          textEn: 'Visible on most of my face, with whiteheads or pimples',
          textMs:
              'Jelas di kebanyakan kawasan muka, bersama whitehead atau jerawat',
        ),
      ],
    ),
    SituationQuestionData(
      key: 'newProductReaction',
      icon: Icons.science_rounded,
      titleEn: 'When you try a new skincare product, what usually happens?',
      titleMs: 'Bila anda cuba produk skincare baru, apa selalunya berlaku?',
      options: [
        QuizOptionData(
          label: 'A',
          value: 'Often',
          textEn: 'My skin gets red, stings, or peels',
          textMs: 'Kulit mudah jadi merah, pedih atau mengelupas',
        ),
        QuizOptionData(
          label: 'B',
          value: 'Sometimes',
          textEn: "My skin takes a few days to settle, then it's fine",
          textMs: 'Ambil masa beberapa hari untuk serasi, lepas tu okey',
        ),
        QuizOptionData(
          label: 'C',
          value: 'Never',
          textEn: 'My skin adjusts quickly, no problem',
          textMs: 'Kulit cepat serasi tanpa sebarang masalah',
        ),
        QuizOptionData(
          label: 'D',
          value: 'Sometimes_breakout',
          textEn:
              'My skin sometimes breaks out, especially with thick or creamy products',
          textMs:
              'Kadang-kadang naik jerawat, terutamanya bila pakai krim pekat',
        ),
      ],
    ),
    SituationQuestionData(
      key: 'skinGoal',
      icon: Icons.auto_awesome_rounded,
      titleEn: 'What does your skin need most right now?',
      titleMs: 'Apa yang kulit anda paling perlukan sekarang?',
      options: [
        QuizOptionData(
          label: 'A',
          value: 'moisture',
          textEn: 'More moisture, and less drama',
          textMs: 'Lebih kelembapan dan kurang meragam',
        ),
        QuizOptionData(
          label: 'B',
          value: 'smoother',
          textEn: 'Smoother, less bumpy skin',
          textMs: 'Kulit lebih licin dan kurang berbiji',
        ),
        QuizOptionData(
          label: 'C',
          value: 'balance',
          textEn: 'Just balance, not too dry, not too oily',
          textMs: 'Keseimbangan — tak terlalu kering, tak terlalu berminyak',
        ),
        QuizOptionData(
          label: 'D',
          value: 'less_oily',
          textEn: 'Fewer breakouts and less oily',
          textMs: 'Kurangkan jerawat dan kawal minyak',
        ),
      ],
    ),
  ];

  static const List<CategoryChoiceData> productCategories = [
    CategoryChoiceData(
      name: 'Cleanser',
      nameMs: 'Pencuci Muka',
      descEn: 'Daily gentle face wash',
      descMs: 'Cucian harian lembut',
    ),
    CategoryChoiceData(
      name: 'Moisturiser',
      nameMs: 'Pelembap',
      descEn: 'Hydration & barrier lock',
      descMs: 'Hidrasi & kunci lembapan',
    ),
    CategoryChoiceData(
      name: 'Sunscreen',
      nameMs: 'Pelindung UV',
      descEn: 'Daily UV protection',
      descMs: 'Perlindungan cahaya matahari',
    ),
    CategoryChoiceData(
      name: 'Serum',
      nameMs: 'Serum',
      descEn: 'Targeted active treatment',
      descMs: 'Rawatan bahan aktif khusus',
    ),
    CategoryChoiceData(
      name: 'Toner',
      nameMs: 'Toner',
      descEn: 'Prep, hydrate & soothe',
      descMs: 'Segar & lembapkan kulit',
    ),
  ];

  static const List<String> routineOptions = ['Yes', 'No', 'Not sure'];

  static const List<String> budgetOptions = [
    'Below RM30',
    'RM30 - RM60',
    'RM61 - RM100',
    'Above RM100',
    'Not sure',
  ];

  static const List<String> outdoorOptions = [
    'Rarely',
    'Sometimes',
    'Often',
    'Not sure',
  ];

  static const List<String> sunscreenOptions = [
    'Always',
    'Sometimes',
    'Rarely',
    'Never',
    'Not sure',
  ];

  static const List<String> avoidOptions = [
    'Fragrance',
    'Alcohol',
    'Essential oils',
  ];

  static const List<({String value, String en, String ms})> foodAllergyOptions = [
    (value: 'Seafood / Fish', en: 'Seafood / Fish', ms: 'Makanan Laut / Ikan'),
    (value: 'Nuts / Tree Nuts', en: 'Nuts / Tree Nuts', ms: 'Kacang / Kekacang'),
    (value: 'Bee / Honey', en: 'Bee / Honey', ms: 'Madu / Propolis'),
    (value: 'Snail / Shellfish', en: 'Snail / Shellfish', ms: 'Siput / Kerang'),
    (value: 'Soy / Legumes', en: 'Soy', ms: 'Soya'),
    (value: 'Wheat / Oat / Gluten', en: 'Wheat / Oat', ms: 'Gandum / Oat'),
    (value: 'Dairy / Milk', en: 'Dairy / Milk', ms: 'Tenusu / Susu'),
  ];

  // ---- Weighted Skin-Type Inference Engine v2 (Approved skin_scoring_proposal.md) ----

  static SkinQuizAssessment assessSkinQuiz({
    required String? afternoonFeel,
    required String? cheekTexture,
    required String? afterWashFeel,
    required String? mainProblem,
    required String? aircondEffect,
    required String? poreLook,
    required String? newProductReaction,
    required String? skinGoal,
  }) {
    final scores = <String, int>{
      'Dry': 0,
      'Normal': 0,
      'Combination': 0,
      'Oily': 0,
    };

    void addScore(String? key, int weight) {
      if (key != null && scores.containsKey(key)) {
        scores[key] = scores[key]! + weight;
      }
    }

    // Q1 Afternoon feel (weight x3 — primary sebum production signal)
    addScore(afternoonFeel, 3);

    // Q2 Cheek texture (weight x1)
    switch (cheekTexture) {
      case 'smooth':
        addScore('Normal', 1);
        break;
      case 'tiny_bumps':
        addScore('Combination', 1);
        break;
      case 'rough_patches':
        addScore('Dry', 1);
        break;
      case 'pimples_sensitive':
        addScore('Oily', 1);
        break;
    }

    // Q3 Bare-face after-wash test (weight x3 — classic dermatology check)
    addScore(afterWashFeel, 3);

    // Q4 Main recurring problem (weight x1; red_stinging affects sensitivity only)
    switch (mainProblem) {
      case 'dry_flaky':
        addScore('Dry', 1);
        break;
      case 'pimples_tzone':
      case 'uneven_bumpy':
        addScore('Combination', 1);
        break;
    }

    // Q5 Aircond moisture retention (weight x2)
    addScore(aircondEffect, 2);

    // Q6 Pore visibility (weight x2)
    switch (poreLook) {
      case 'small':
        addScore('Normal', 2);
        break;
      case 'nose_only':
        addScore('Combination', 1);
        addScore('Normal', 1);
        break;
      case 'clogged_tzone':
        addScore('Combination', 2);
        break;
      case 'visible_all':
        addScore('Oily', 2);
        break;
    }

    // Q7 Product reaction (weight x1; Often/Sometimes affect sensitivity only)
    switch (newProductReaction) {
      case 'Never':
        addScore('Normal', 1);
        break;
      case 'Sometimes_breakout':
        addScore('Oily', 1);
        break;
    }

    // Q8 Primary skin goal (weight x1; balance -> Combination)
    switch (skinGoal) {
      case 'moisture':
        addScore('Dry', 1);
        break;
      case 'balance':
        addScore('Combination', 1);
        break;
      case 'less_oily':
        addScore('Oily', 1);
        break;
    }

    // Special dermatological Combination bonus: simultaneous Dry & Oily signs
    bool combinationBonusApplied = false;
    if (scores['Dry']! >= 3 && scores['Oily']! >= 3) {
      scores['Combination'] = scores['Combination']! + 2;
      combinationBonusApplied = true;
    }

    final maxScore = scores.values.fold<int>(0, (a, b) => a > b ? a : b);
    final totalScore = scores.values.fold<int>(0, (a, b) => a + b);

    final topTypes = scores.entries
        .where((e) => e.value == maxScore)
        .map((e) => e.key)
        .toList();

    // Deterministic tie-breaker: Q1 -> Q3 -> Combination (safest baseline)
    String winner;
    if (topTypes.length == 1) {
      winner = topTypes.first;
    } else if (afternoonFeel != null && topTypes.contains(afternoonFeel)) {
      winner = afternoonFeel;
    } else if (afterWashFeel != null && topTypes.contains(afterWashFeel)) {
      winner = afterWashFeel;
    } else if (topTypes.contains('Combination')) {
      winner = 'Combination';
    } else {
      winner = topTypes.first;
    }

    final confidence =
        totalScore == 0 ? 0.0 : (maxScore / totalScore) * 100.0;
    final band = confidence >= 60
        ? 'strong'
        : (confidence >= 40 ? 'moderate' : 'mixed');

    return SkinQuizAssessment(
      skinType: winner,
      confidencePercent: double.parse(confidence.toStringAsFixed(1)),
      confidenceBand: band,
      scores: Map<String, int>.unmodifiable(scores),
      combinationBonusApplied: combinationBonusApplied,
    );
  }

  static String inferSkinType({
    required String? afternoonFeel,
    required String? afterWashFeel,
    required String? aircondEffect,
    required String? skinGoal,
    required String? mainProblem,
    required String? poreLook,
    String? cheekTexture,
    String? newProductReaction,
  }) {
    return assessSkinQuiz(
      afternoonFeel: afternoonFeel,
      cheekTexture: cheekTexture,
      afterWashFeel: afterWashFeel,
      mainProblem: mainProblem,
      aircondEffect: aircondEffect,
      poreLook: poreLook,
      newProductReaction: newProductReaction,
      skinGoal: skinGoal,
    ).skinType;
  }

  static List<String> inferConcerns({
    required String? cheekTexture,
    required String? mainProblem,
    required String? poreLook,
    required String? newProductReaction,
    required String? skinGoal,
  }) {
    final concerns = <String>{};

    if (cheekTexture == 'tiny_bumps' || cheekTexture == 'rough_patches') {
      concerns.add('Uneven skin appearance');
    } else if (cheekTexture == 'pimples_sensitive') {
      concerns.add('Acne');
      concerns.add('Redness');
    }

    if (mainProblem == 'dry_flaky') concerns.add('Dry-looking areas');
    if (mainProblem == 'red_stinging') concerns.add('Redness');
    if (mainProblem == 'pimples_tzone') concerns.add('Acne');
    if (mainProblem == 'uneven_bumpy') {
      concerns.add('Uneven skin appearance');
    }

    if (poreLook == 'nose_only' || poreLook == 'clogged_tzone') {
      concerns.add('Visible pores');
      concerns.add('Blackheads');
    } else if (poreLook == 'visible_all') {
      concerns.add('Visible pores');
      concerns.add('Acne');
    }

    if (newProductReaction == 'Sometimes_breakout') {
      concerns.add('Acne');
    }

    if (skinGoal == 'moisture') concerns.add('Dry-looking areas');
    if (skinGoal == 'smoother') concerns.add('Uneven skin appearance');
    if (skinGoal == 'less_oily') {
      concerns.add('Oiliness / shine');
      concerns.add('Acne');
    }

    if (concerns.isEmpty) {
      concerns.add('No particular concern');
    }

    return concerns.toList();
  }

  static String inferSensitivity({
    required String? newProductReaction,
    required String? mainProblem,
    required String? cheekTexture,
  }) {
    if (newProductReaction == 'Often' || mainProblem == 'red_stinging') {
      return 'Often';
    }
    if (newProductReaction == 'Sometimes' ||
        newProductReaction == 'Sometimes_breakout' ||
        cheekTexture == 'pimples_sensitive') {
      return 'Sometimes';
    }
    return 'Never';
  }

  static String translateConcern(String concern, bool isMalay) {
    if (!isMalay) return concern;
    switch (concern.toLowerCase()) {
      case 'uneven skin appearance':
        return 'Tekstur kulit tidak rata';
      case 'acne':
        return 'Jerawat';
      case 'redness':
        return 'Kemerahan / Iritasi';
      case 'dry-looking areas':
        return 'Kawasan kulit kering';
      case 'visible pores':
        return 'Pori jelas kelihatan';
      case 'blackheads':
        return 'Bintik hitam (Blackheads)';
      case 'oiliness / shine':
        return 'Minyak berlebihan / berkilat';
      case 'pigmentation':
        return 'Pigmentasi / Parut gelap';
      case 'no particular concern':
        return 'Tiada masalah khusus';
      default:
        return concern;
    }
  }
}
