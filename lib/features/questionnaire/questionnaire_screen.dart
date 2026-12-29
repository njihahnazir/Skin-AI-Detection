import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/supabase_analytics_service.dart';
import 'questionnaire_data.dart';
import 'quiz_result_screen.dart';

class QuestionnaireScreen extends StatefulWidget {
  const QuestionnaireScreen({super.key});

  @override
  State<QuestionnaireScreen> createState() => _QuestionnaireScreenState();
}

class _QuestionnaireScreenState extends State<QuestionnaireScreen> {
  static const int _totalSteps = 11;
  static const Color _inkDark = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);
  static const Color _emeraldBtn = Color(0xFF1C3A23);
  static const Color _emeraldIcon = Color(0xFF1F3E26);

  bool _started = false;
  int _currentStep = 0;
  int _direction = 1;
  bool _isSaving = false;

  // 8 situational answers (The Raw style)
  final Map<String, String?> _situationAnswers = {
    'afternoonFeel': null,
    'cheekTexture': null,
    'afterWashFeel': null,
    'mainProblem': null,
    'aircondEffect': null,
    'poreLook': null,
    'newProductReaction': null,
    'skinGoal': null,
  };

  // 3 practical steps
  final Map<String, String?> _skincareRoutine = {
    'Cleanser': null,
    'Moisturiser': null,
    'Sunscreen': null,
  };
  final Set<String> _selectedCategories = {'Cleanser'};
  final Set<String> _avoidIngredients = {};
  final TextEditingController _customAvoidCtrl = TextEditingController();
  String? _budget;
  String? _outdoorExposure;
  String? _sunscreenOutdoorUse;

  @override
  void dispose() {
    _customAvoidCtrl.dispose();
    super.dispose();
  }

  void _addCustomAvoid(String raw) {
    final clean = raw.trim();
    if (clean.length < 2) return;
    HapticFeedback.selectionClick();
    setState(() {
      if (!_avoidIngredients.any(
        (e) => e.toLowerCase() == clean.toLowerCase(),
      )) {
        _avoidIngredients.add(clean);
      }
      _customAvoidCtrl.clear();
    });
  }

  bool _isCurrentStepValid() {
    if (_currentStep < 8) {
      final q = QuestionnaireData.situationQuestions[_currentStep];
      return _situationAnswers[q.key] != null;
    }
    switch (_currentStep) {
      case 8:
        return _skincareRoutine.values.every((value) => value != null);
      case 9:
        return _selectedCategories.isNotEmpty && _budget != null;
      case 10:
        return _outdoorExposure != null && _sunscreenOutdoorUse != null;
      default:
        return false;
    }
  }

  String _sectionLabel(BuildContext context) {
    if (_currentStep < 8) {
      return context.tr('YOUR SKIN STORY', 'CERITA KULIT ANDA');
    }
    if (_currentStep == 8) {
      return context.tr('CURRENT SHELF', 'RUTIN SEDIA ADA');
    }
    if (_currentStep == 9) {
      return context.tr('SHOPPING PREFERENCES', 'PILIHAN BELIAN');
    }
    return context.tr('SUN & LIFESTYLE', 'TABIAT CAHAYA MATAHARI');
  }

  void _nextStep() {
    if (!_isCurrentStepValid()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Please choose an answer to continue.',
              'Sila pilih jawapan untuk meneruskan.',
            ),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    HapticFeedback.selectionClick();
    if (_currentStep < _totalSteps - 1) {
      setState(() {
        _direction = 1;
        _currentStep++;
      });
    } else {
      _saveQuestionnaire();
    }
  }

  void _previousStep() {
    HapticFeedback.selectionClick();
    if (_currentStep > 0) {
      setState(() {
        _direction = -1;
        _currentStep--;
      });
    } else {
      setState(() => _started = false);
    }
  }

  Future<void> _saveQuestionnaire() async {
    setState(() => _isSaving = true);

    final assessment = QuestionnaireData.assessSkinQuiz(
      afternoonFeel: _situationAnswers['afternoonFeel'],
      cheekTexture: _situationAnswers['cheekTexture'],
      afterWashFeel: _situationAnswers['afterWashFeel'],
      mainProblem: _situationAnswers['mainProblem'],
      aircondEffect: _situationAnswers['aircondEffect'],
      poreLook: _situationAnswers['poreLook'],
      newProductReaction: _situationAnswers['newProductReaction'],
      skinGoal: _situationAnswers['skinGoal'],
    );
    final inferredSkinType = assessment.skinType;

    final inferredConcerns = QuestionnaireData.inferConcerns(
      cheekTexture: _situationAnswers['cheekTexture'],
      mainProblem: _situationAnswers['mainProblem'],
      poreLook: _situationAnswers['poreLook'],
      newProductReaction: _situationAnswers['newProductReaction'],
      skinGoal: _situationAnswers['skinGoal'],
    );

    final inferredSensitivity = QuestionnaireData.inferSensitivity(
      newProductReaction: _situationAnswers['newProductReaction'],
      mainProblem: _situationAnswers['mainProblem'],
      cheekTexture: _situationAnswers['cheekTexture'],
    );

    final answers = <String, dynamic>{
      'skinType': inferredSkinType,
      'quizConfidence': assessment.confidencePercent,
      'quizConfidenceBand': assessment.confidenceBand,
      'skinTypeScores': assessment.scores,
      'combinationBonusApplied': assessment.combinationBonusApplied,
      'skinConcerns': inferredConcerns,
      'sensitivity': inferredSensitivity,
      'skincareRoutine': _skincareRoutine,
      'productCategories': _selectedCategories.toList(),
      'avoidIngredients': _avoidIngredients.toList(),
      'budget': _budget,
      'outdoorExposure': _outdoorExposure,
      'sunscreenOutdoorUse': _sunscreenOutdoorUse,
      'quizDetails': Map<String, String?>.from(_situationAnswers),
    };

    try {
      await QuestionnaireStorage.saveAnswers(answers);
      final guest = await GuestProfileStorage.load();
      await GuestProfileStorage.recordBoothSession(
        ageGroup: guest?.ageGroup,
        skinType: inferredSkinType,
      );
      // PDPA 2010 opt-in anonymous statistical log (zero name/photo uploaded)
      await SupabaseAnalyticsService.recordAnonymousAnalysis(
        source: 'quiz',
        skinType: inferredSkinType,
        ageGroup: guest?.ageGroup,
        confidence: assessment.confidencePercent.toDouble(),
        sensitivity: inferredSensitivity,
        concerns: inferredConcerns,
      );

      if (!mounted) return;
      final nextStep = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => QuizResultScreen(answers: answers),
        ),
      );

      if (!mounted) return;
      Navigator.pop(context, nextStep ?? 'discover');
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Unable to save your answers. Please try again.',
              'Gagal menyimpan jawapan anda. Sila cuba lagi.',
            ),
          ),
        ),
      );
    }
  }

  String _translateSimpleOption(BuildContext context, String option) {
    if (!context.isMalay) return option;
    switch (option) {
      case 'Yes':
        return 'Ya';
      case 'No':
        return 'Tidak';
      case 'Not sure':
        return 'Kurang pasti';
      case 'Below RM30':
        return 'Bawah RM30';
      case 'Above RM100':
        return 'Atas RM100';
      case 'Rarely':
        return 'Jarang';
      case 'Sometimes':
        return 'Kadang-kadang';
      case 'Often':
        return 'Kerap';
      case 'Always':
        return 'Sentiasa';
      case 'Never':
        return 'Tidak pernah';
      case 'Fragrance':
        return 'Pewangi (Fragrance)';
      case 'Alcohol':
        return 'Alkohol Pengering';
      case 'Essential oils':
        return 'Minyak Pati';
      default:
        return option;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.cream,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              // CLEAN EDITORIAL TOP BAR
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                child: Row(
                  children: [
                    GlassCircleButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      size: 38,
                      tooltip: context.tr('Back', 'Kembali'),
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.tr('Skin Quiz', 'Kuiz Kulit'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.editorial(24, color: _inkDark),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const LanguageToggle(),
                  ],
                ),
              ),
              Expanded(
                child: !_started ? _buildIntro(context) : _buildQuizFlow(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIntro(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FadeSlideIn(
                    index: 0,
                    child: LiquidGlassBox(
                      radius: 28,
                      blurSigma: 30,
                      gradient: AppTheme.emeraldGlassGradient,
                      darkSurface: true,
                      shadows: AppTheme.glowShadow,
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(
                              '2 minutes · 11 practical questions',
                              '2 minit · 11 soalan ringkas',
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFE5DAC0),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            context.tr(
                              'Understand your real-life skin in 2 minutes.',
                              'Fahami kulit sebenar anda dalam 2 minit.',
                            ),
                            style: AppTheme.editorial(27, color: Colors.white),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            context.tr(
                              'No jargon needed. Just answer how your face feels in afternoon heat, aircond, and after washing.',
                              'Tanpa istilah rumit. Cuma jawab bagaimana rasa sebenar kulit anda waktu petang, dalam aircond, dan selepas mencuci muka.',
                            ),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.80),
                              fontSize: 13.2,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Padding(
                    padding: const EdgeInsets.only(left: 2, bottom: 10),
                    child: Text(
                      context.tr('What you will get', 'Apa yang anda akan dapat'),
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: _inkDark,
                      ),
                    ),
                  ),
                  FadeSlideIn(
                    index: 1,
                    child: _introBenefit(
                      Icons.face_retouching_natural,
                      context.tr(
                        'Skin Type & Sensitivity Profile',
                        'Profil Jenis Kulit & Sensitiviti',
                      ),
                      context.tr(
                        'Calculated from 8 everyday skin situations.',
                        'Dianalisis daripada 8 situasi harian kulit anda.',
                      ),
                    ),
                  ),
                  FadeSlideIn(
                    index: 2,
                    child: _introBenefit(
                      Icons.wb_twilight_rounded,
                      context.tr(
                        'Personalised AM / PM Routine',
                        'Cadangan Rutin Pagi & Malam',
                      ),
                      context.tr(
                        'Simple daily steps matched to your concerns.',
                        'Langkah ringkas yang sesuai dengan keperluan kulit.',
                      ),
                    ),
                  ),
                  FadeSlideIn(
                    index: 3,
                    child: _introBenefit(
                      Icons.science_outlined,
                      context.tr(
                        'Watsons Product & INCI Match %',
                        'Peratus Padanan Produk & Ramuan INCI',
                      ),
                      context.tr(
                        'Ranked within your budget and category picks.',
                        'Disusun mengikut bajet dan kategori pilihan anda.',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _pillPrimaryButton(
            label: context.tr('Start Skin Quiz', 'Mula Kuiz Kulit'),
            trailingIcon: Icons.arrow_forward_rounded,
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => _started = true);
            },
          ),
        ],
      ),
    );
  }

  Widget _introBenefit(IconData icon, String title, String subtitle) {
    return LiquidGlassBox(
      radius: 24,
      blurSigma: 26,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.65),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.90),
              ),
            ),
            child: Icon(icon, color: _emeraldIcon, size: 20),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.8,
                    color: _inkDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12.2,
                    color: _mutedOlive,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuizFlow(BuildContext context) {
    final stepNum = (_currentStep + 1).toString().padLeft(2, '0');
    final totalNum = _totalSteps.toString().padLeft(2, '0');

    return Column(
      children: [
        // PROGRESS BAR
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    _sectionLabel(context),
                    style: const TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                      color: _mutedOlive,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$stepNum / $totalNum',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _emeraldBtn,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: List.generate(_totalSteps, (index) {
                  final active = index <= _currentStep;
                  return Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      height: 4.5,
                      margin: EdgeInsets.only(
                        right: index == _totalSteps - 1 ? 0 : 4,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? _emeraldBtn
                            : Colors.white.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),

        // STEP CONTENT
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (child, animation) {
              final offsetTween = Tween<Offset>(
                begin: Offset(_direction * 0.08, 0),
                end: Offset.zero,
              );
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: offsetTween.animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
                  child: child,
                ),
              );
            },
            child: SingleChildScrollView(
              key: ValueKey(_currentStep),
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
              child: _buildStepBody(context),
            ),
          ),
        ),

        // BOTTOM NAVIGATION
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Row(
            children: [
              GlassCircleButton(
                icon: Icons.arrow_back_ios_new_rounded,
                size: 52,
                tooltip: context.tr('Previous', 'Sebelumnya'),
                onTap: _isSaving ? null : _previousStep,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _pillPrimaryButton(
                  loading: _isSaving,
                  label: _currentStep == _totalSteps - 1
                      ? context.tr(
                          'See My Skin Profile',
                          'Lihat Keputusan Kulit Saya',
                        )
                      : context.tr('Continue', 'Seterusnya'),
                  trailingIcon: Icons.arrow_forward_rounded,
                  onPressed: _isSaving ? null : _nextStep,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepBody(BuildContext context) {
    if (_currentStep < 8) {
      final q = QuestionnaireData.situationQuestions[_currentStep];
      final selected = _situationAnswers[q.key];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LiquidGlassBox(
            radius: 999,
            blurSigma: 22,
            padding: const EdgeInsets.all(12),
            child: Icon(q.icon, color: _emeraldIcon, size: 22),
          ),
          const SizedBox(height: 14),
          Text(
            context.tr(q.titleEn, q.titleMs),
            style: AppTheme.editorial(25, color: _inkDark),
          ),
          if (q.subtitleEn != null) ...[
            const SizedBox(height: 8),
            Text(
              context.tr(q.subtitleEn!, q.subtitleMs ?? q.subtitleEn!),
              style: const TextStyle(
                fontSize: 13.2,
                color: _mutedOlive,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 20),
          ...q.options.map((opt) {
            final isSelected = selected == opt.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: Pressable(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _situationAnswers[q.key] = opt.value);
                  Future.delayed(const Duration(milliseconds: 220), () {
                    if (mounted && _isCurrentStepValid() && _currentStep < 8) {
                      _nextStep();
                    }
                  });
                },
                child: LiquidGlassBox(
                  radius: 24,
                  blurSigma: 26,
                  gradient: isSelected ? AppTheme.emeraldGlassGradient : null,
                  darkSurface: isSelected,
                  shadows: isSelected ? AppTheme.glowShadow : AppTheme.softShadow,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 15,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected
                              ? Colors.white.withValues(alpha: 0.22)
                              : Colors.white.withValues(alpha: 0.72),
                          border: Border.all(
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.45)
                                : Colors.white.withValues(alpha: 0.90),
                          ),
                        ),
                        child: Text(
                          opt.label,
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? Colors.white : _emeraldBtn,
                          ),
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Text(
                          context.tr(opt.textEn, opt.textMs),
                          style: TextStyle(
                            fontSize: 14.2,
                            height: 1.38,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w600,
                            color: isSelected ? Colors.white : _inkDark,
                          ),
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      );
    }

    if (_currentStep == 8) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(
              'Your current basic routine',
              'Rutin asas anda sekarang',
            ),
            style: AppTheme.editorial(25, color: _inkDark),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'Tell us what you already have on your shelf so we can spot routine gaps.',
              'Beritahu kami produk asas yang anda sudah gunakan sekarang.',
            ),
            style: const TextStyle(
              fontSize: 13.2,
              color: _mutedOlive,
              height: 1.42,
            ),
          ),
          const SizedBox(height: 18),
          ..._skincareRoutine.keys.map((product) {
            final label = product == 'Cleanser'
                ? context.tr('Cleanser', 'Pencuci Muka')
                : (product == 'Moisturiser'
                    ? context.tr('Moisturiser', 'Pelembap')
                    : context.tr('Sunscreen', 'Pelindung UV'));
            return LiquidGlassBox(
              radius: 24,
              blurSigma: 26,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ProductThumb(category: product, size: 42, radius: 13),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Do you currently use $label?',
                            'Adakah anda sedang menggunakan $label?',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.2,
                            color: _inkDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: QuestionnaireData.routineOptions.map((option) {
                      final selected = _skincareRoutine[product] == option;
                      return _glassOptionPill(
                        label: _translateSimpleOption(context, option),
                        selected: selected,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _skincareRoutine[product] = option);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          }),
        ],
      );
    }

    if (_currentStep == 9) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(
              'What are you looking to buy?',
              'Apakah produk yang anda ingin cari?',
            ),
            style: AppTheme.editorial(25, color: _inkDark),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'Pick one or more categories, your budget, and any ingredients you prefer to avoid.',
              'Pilih satu atau lebih kategori, bajet pilihan, dan bahan yang ingin dielakkan.',
            ),
            style: const TextStyle(
              fontSize: 13.2,
              color: _mutedOlive,
              height: 1.42,
            ),
          ),
          const SizedBox(height: 18),
          ...QuestionnaireData.productCategories.map((cat) {
            final selected = _selectedCategories.contains(cat.name);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Pressable(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    if (!_selectedCategories.remove(cat.name)) {
                      _selectedCategories.add(cat.name);
                    }
                  });
                },
                child: LiquidGlassBox(
                  radius: 24,
                  blurSigma: 26,
                  gradient: selected ? AppTheme.emeraldGlassGradient : null,
                  darkSurface: selected,
                  padding: const EdgeInsets.all(13),
                  child: Row(
                    children: [
                      ProductThumb(category: cat.name, size: 42, radius: 13),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(cat.name, cat.nameMs),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.2,
                                color: selected ? Colors.white : _inkDark,
                              ),
                            ),
                            Text(
                              context.tr(cat.descEn, cat.descMs),
                              style: TextStyle(
                                fontSize: 12,
                                color: selected
                                    ? Colors.white.withValues(alpha: 0.78)
                                    : _mutedOlive,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                        color: selected
                            ? Colors.white
                            : _mutedOlive.withValues(alpha: 0.55),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 14),
          LiquidGlassBox(
            radius: 24,
            blurSigma: 26,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Preferred budget per product',
                    'Bajet pilihan bagi setiap produk',
                  ),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: _inkDark,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: QuestionnaireData.budgetOptions.map((option) {
                    final selected = _budget == option;
                    return _glassOptionPill(
                      label: _translateSimpleOption(context, option),
                      selected: selected,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _budget = option);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                Text(
                  context.tr(
                    'Ingredients to avoid (optional)',
                    'Ramuan ingin dielakkan (pilihan)',
                  ),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: _inkDark,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: QuestionnaireData.avoidOptions.map((opt) {
                    final selected = _avoidIngredients.contains(opt);
                    return _glassOptionPill(
                      label: _translateSimpleOption(context, opt),
                      selected: selected,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          if (!_avoidIngredients.remove(opt)) {
                            _avoidIngredients.add(opt);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                Text(
                  context.tr(
                    'Food & Botanical Allergies (optional)',
                    'Alahan Makanan & Tumbuhan (pilihan)',
                  ),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: _inkDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                    'Skin Atelier automatically flags cosmetic derivatives (e.g. Seafood → Fish DNA/PDRN & Marine Collagen; Nuts → Almond/Shea oil).',
                    'Skin Atelier mengesan bahan terbitan secara automatik (cth. Makanan Laut → DNA Ikan/PDRN & Kolagen Marin; Kacang → Minyak Badam/Shea).',
                  ),
                  style: const TextStyle(
                    fontSize: 11.8,
                    color: _mutedOlive,
                    height: 1.38,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: QuestionnaireData.foodAllergyOptions.map((opt) {
                    final selected = _avoidIngredients.contains(opt.value);
                    return _glassOptionPill(
                      label: context.tr(opt.en, opt.ms),
                      selected: selected,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          if (!_avoidIngredients.remove(opt.value)) {
                            _avoidIngredients.add(opt.value);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text(
                  context.tr(
                    'Other specific allergy or ingredient (optional)',
                    'Alahan atau bahan khusus lain (pilihan)',
                  ),
                  style: const TextStyle(
                    fontSize: 12.6,
                    fontWeight: FontWeight.w700,
                    color: _mutedOlive,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customAvoidCtrl,
                        textInputAction: TextInputAction.done,
                        onSubmitted: _addCustomAvoid,
                        style: const TextStyle(fontSize: 13, color: _inkDark),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          hintText: context.tr(
                            'e.g. Niacinamide, Propolis, Avocado...',
                            'cth. Niacinamide, Propolis, Avokado...',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Pressable(
                      onTap: () => _addCustomAvoid(_customAvoidCtrl.text),
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: _emeraldBtn,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          context.tr('Add', 'Tambah'),
                          style: const TextStyle(
                            fontSize: 12.4,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Builder(
                  builder: (context) {
                    final presetValues = <String>{
                      ...QuestionnaireData.avoidOptions,
                      ...QuestionnaireData.foodAllergyOptions
                          .map((o) => o.value),
                    };
                    final customItems = _avoidIngredients
                        .where((e) => !presetValues.contains(e))
                        .toList();
                    if (customItems.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: customItems
                            .map(
                              (item) => Container(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  5,
                                  6,
                                  5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.danger.withValues(alpha: 0.11),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      item,
                                      style: const TextStyle(
                                        fontSize: 11.8,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.danger,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    GestureDetector(
                                      onTap: () => setState(
                                        () => _avoidIngredients.remove(item),
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 14,
                                        color: AppTheme.danger,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      );
    }

    // Step 10: Sun habits
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr(
            'Your daily sun habits',
            'Tabiat cahaya matahari harian anda',
          ),
          style: AppTheme.editorial(25, color: _inkDark),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            'Helps us match UV protection that fits Malaysian heat and outdoor hours.',
            'Membantu kami memadankan perlindungan UV yang sesuai dengan gaya hidup anda.',
          ),
          style: const TextStyle(
            fontSize: 13.2,
            color: _mutedOlive,
            height: 1.42,
          ),
        ),
        const SizedBox(height: 20),
        LiquidGlassBox(
          radius: 24,
          blurSigma: 26,
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'How often are you outdoors in the sun?',
                  'Berapa kerap anda berada di luar bawah cahaya matahari?',
                ),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: _inkDark,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: QuestionnaireData.outdoorOptions.map((option) {
                  final selected = _outdoorExposure == option;
                  return _glassOptionPill(
                    label: _translateSimpleOption(context, option),
                    selected: selected,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _outdoorExposure = option);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        LiquidGlassBox(
          radius: 24,
          blurSigma: 26,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'How often do you wear sunscreen outside?',
                  'Berapa kerap anda memakai sunscreen apabila keluar?',
                ),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: _inkDark,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: QuestionnaireData.sunscreenOptions.map((option) {
                  final selected = _sunscreenOutdoorUse == option;
                  return _glassOptionPill(
                    label: _translateSimpleOption(context, option),
                    selected: selected,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _sunscreenOutdoorUse = option);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _glassOptionPill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? _emeraldBtn : Colors.white.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? _emeraldBtn
                : Colors.white.withValues(alpha: 0.92),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.6,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : _inkDark,
          ),
        ),
      ),
    );
  }

  Widget _pillPrimaryButton({
    required String label,
    required VoidCallback? onPressed,
    IconData? trailingIcon,
    bool loading = false,
  }) {
    final enabled = onPressed != null && !loading;
    return Pressable(
      onTap: enabled ? onPressed : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: enabled ? 1 : 0.55,
        child: Container(
          height: 52,
          width: double.infinity,
          decoration: BoxDecoration(
            color: _emeraldBtn,
            borderRadius: BorderRadius.circular(999),
            boxShadow: enabled ? AppTheme.glowShadow : null,
          ),
          alignment: Alignment.center,
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (trailingIcon != null) ...[
                      const SizedBox(width: 7),
                      Icon(trailingIcon, size: 17, color: Colors.white),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
