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
  String? _budget;
  String? _outdoorExposure;
  String? _sunscreenOutdoorUse;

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
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          context.tr('Skin Quiz', 'Kuiz Kulit'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: LanguageToggle(),
          ),
        ],
      ),
      body: SafeArea(
        child: !_started ? _buildIntro(context) : _buildQuizFlow(context),
      ),
    );
  }

  Widget _buildIntro(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SoftCard(
                    gradient: AppTheme.heroGradient,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(
                            Icons.auto_awesome,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          context.tr(
                            'Understand your real-life skin in 2 minutes.',
                            'Fahami kulit sebenar anda dalam masa 2 minit.',
                          ),
                          style: AppTheme.display(28, color: Colors.white),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          context.tr(
                            'No jargon needed — just answer how your face actually feels in afternoon heat, aircond, and after cleansing.',
                            'Tanpa istilah rumit — cuma jawab bagaimana rasa sebenar kulit anda waktu petang, dalam aircond dan selepas mencuci muka.',
                          ),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13.5,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    context.tr("What you'll unlock", 'Apa yang anda akan dapat'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _introBenefit(
                    Icons.face_retouching_natural,
                    context.tr(
                      'Skin Type & Sensitivity Profile',
                      'Profil Jenis Kulit & Tahap Sensitiviti',
                    ),
                    context.tr(
                      'Inferred from 8 everyday skin situations.',
                      'Dianalisis daripada 8 situasi harian kulit anda.',
                    ),
                  ),
                  _introBenefit(
                    Icons.wb_twilight_rounded,
                    context.tr(
                      'Personalised AM / PM Routine',
                      'Cadangan Rutin Pagi & Malam',
                    ),
                    context.tr(
                      'Simple steps matched to your concerns.',
                      'Langkah ringkas yang sesuai dengan keperluan kulit.',
                    ),
                  ),
                  _introBenefit(
                    Icons.science_rounded,
                    context.tr(
                      'Watsons Product & INCI Match %',
                      'Peratus Padanan Produk & Ramuan INCI',
                    ),
                    context.tr(
                      'Ranked within your budget and category picks.',
                      'Disusun mengikut bajet dan kategori pilihan anda.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          GradientButton(
            label: context.tr('Start Skin Quiz →', 'Mula Kuiz Kulit →'),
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
    return SoftCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppTheme.rose.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppTheme.plum, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.muted,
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
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    _sectionLabel(context),
                    style: const TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.roseDeep,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$stepNum / $totalNum',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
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
                        color: active ? AppTheme.plum : AppTheme.line,
                        borderRadius: BorderRadius.circular(8),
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
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 24),
              child: _buildStepBody(context),
            ),
          ),
        ),

        // BOTTOM NAVIGATION
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
          child: Row(
            children: [
              OutlinedButton(
                onPressed: _isSaving ? null : _previousStep,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(54, 54),
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                  backgroundColor: Colors.white,
                ),
                child: const Icon(Icons.arrow_back_rounded, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GradientButton(
                  height: 54,
                  loading: _isSaving,
                  label: _currentStep == _totalSteps - 1
                      ? context.tr(
                          'Reveal My Skin Story →',
                          'Lihat Keputusan Kulit Saya →',
                        )
                      : context.tr('Continue', 'Seterusnya'),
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
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppTheme.softGradient,
            ),
            child: Icon(q.icon, color: AppTheme.plum, size: 25),
          ),
          const SizedBox(height: 16),
          Text(
            context.tr(q.titleEn, q.titleMs),
            style: AppTheme.display(25),
          ),
          if (q.subtitleEn != null) ...[
            const SizedBox(height: 10),
            Text(
              context.tr(q.subtitleEn!, q.subtitleMs ?? q.subtitleEn!),
              style: const TextStyle(
                fontSize: 13.5,
                color: AppTheme.muted,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 24),
          ...q.options.map((opt) {
            final isSelected = selected == opt.value;
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _situationAnswers[q.key] = opt.value);
                Future.delayed(const Duration(milliseconds: 220), () {
                  if (mounted && _isCurrentStepValid() && _currentStep < 8) {
                    _nextStep();
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppTheme.plum.withValues(alpha: 0.07)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isSelected ? AppTheme.plum : AppTheme.line,
                    width: isSelected ? 1.8 : 1.1,
                  ),
                  boxShadow: isSelected ? AppTheme.softShadow : null,
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected ? AppTheme.plum : AppTheme.cream,
                      ),
                      child: Text(
                        opt.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: isSelected ? Colors.white : AppTheme.plum,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        context.tr(opt.textEn, opt.textMs),
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.38,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    if (isSelected) ...[
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppTheme.plum,
                        size: 20,
                      ),
                    ],
                  ],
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
            style: AppTheme.display(25),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'Tell us what you already have on your shelf so we can spot routine gaps.',
              'Beritahu kami produk asas yang anda sudah gunakan sekarang.',
            ),
            style: const TextStyle(fontSize: 13.5, color: AppTheme.muted),
          ),
          const SizedBox(height: 22),
          ..._skincareRoutine.keys.map((product) {
            final label = product == 'Cleanser'
                ? context.tr('Cleanser', 'Pencuci Muka')
                : (product == 'Moisturiser'
                    ? context.tr('Moisturiser', 'Pelembap')
                    : context.tr('Sunscreen', 'Pelindung UV'));
            return SoftCard(
              margin: const EdgeInsets.only(bottom: 14),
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
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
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
                      return ChoiceChip(
                        label: Text(_translateSimpleOption(context, option)),
                        selected: selected,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() => _skincareRoutine[product] = option);
                        },
                        selectedColor: AppTheme.plum,
                        backgroundColor: AppTheme.cream,
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : AppTheme.ink,
                          fontWeight: FontWeight.w700,
                        ),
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
            style: AppTheme.display(25),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'Pick one or more categories, your budget, and any ingredients you prefer to avoid.',
              'Pilih satu atau lebih kategori, bajet pilihan, dan bahan yang ingin dielakkan.',
            ),
            style: const TextStyle(fontSize: 13.5, color: AppTheme.muted),
          ),
          const SizedBox(height: 20),
          ...QuestionnaireData.productCategories.map((cat) {
            final selected = _selectedCategories.contains(cat.name);
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  if (!_selectedCategories.remove(cat.name)) {
                    _selectedCategories.add(cat.name);
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.plum.withValues(alpha: 0.07)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: selected ? AppTheme.plum : AppTheme.line,
                    width: selected ? 1.6 : 1,
                  ),
                ),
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
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            context.tr(cat.descEn, cat.descMs),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color: selected ? AppTheme.plum : AppTheme.line,
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 18),
          Text(
            context.tr(
              'Preferred budget per product',
              'Bajet pilihan bagi setiap produk',
            ),
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: QuestionnaireData.budgetOptions.map((option) {
              final selected = _budget == option;
              return ChoiceChip(
                label: Text(_translateSimpleOption(context, option)),
                selected: selected,
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() => _budget = option);
                },
                selectedColor: AppTheme.plum,
                backgroundColor: Colors.white,
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : AppTheme.ink,
                  fontWeight: FontWeight.w700,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          Text(
            context.tr(
              'Ingredients to avoid (optional)',
              'Ramuan ingin dielakkan (pilihan)',
            ),
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: QuestionnaireData.avoidOptions.map((opt) {
              final selected = _avoidIngredients.contains(opt);
              return FilterChip(
                label: Text(_translateSimpleOption(context, opt)),
                selected: selected,
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() {
                    if (!_avoidIngredients.remove(opt)) {
                      _avoidIngredients.add(opt);
                    }
                  });
                },
                selectedColor: AppTheme.rose.withValues(alpha: 0.3),
                backgroundColor: Colors.white,
                checkmarkColor: AppTheme.plum,
              );
            }).toList(),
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
            'Last one — your daily sun habits',
            'Terakhir — tabiat cahaya matahari harian anda',
          ),
          style: AppTheme.display(25),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            'Helps us match UV protection that fits Malaysian heat & outdoor hours.',
            'Membantu kami memadankan perlindungan UV yang sesuai dengan gaya hidup anda.',
          ),
          style: const TextStyle(fontSize: 13.5, color: AppTheme.muted),
        ),
        const SizedBox(height: 22),
        SoftCard(
          margin: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'How often are you outdoors in the sun?',
                  'Berapa kerap anda berada di luar bawah cahaya matahari?',
                ),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: QuestionnaireData.outdoorOptions.map((option) {
                  final selected = _outdoorExposure == option;
                  return ChoiceChip(
                    label: Text(_translateSimpleOption(context, option)),
                    selected: selected,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _outdoorExposure = option);
                    },
                    selectedColor: AppTheme.plum,
                    backgroundColor: AppTheme.cream,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : AppTheme.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'How often do you wear sunscreen outside?',
                  'Berapa kerap anda memakai sunscreen apabila keluar?',
                ),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: QuestionnaireData.sunscreenOptions.map((option) {
                  final selected = _sunscreenOutdoorUse == option;
                  return ChoiceChip(
                    label: Text(_translateSimpleOption(context, option)),
                    selected: selected,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _sunscreenOutdoorUse = option);
                    },
                    selectedColor: AppTheme.plum,
                    backgroundColor: AppTheme.cream,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : AppTheme.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
