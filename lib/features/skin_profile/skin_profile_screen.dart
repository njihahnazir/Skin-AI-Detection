import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/platform_scan_image.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/product_data_service.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/routine_storage.dart';
import '../../services/scan_history_storage.dart';
import '../../services/supabase_analytics_service.dart';
import '../../services/visual_skin_cue_analyzer.dart';
import '../guest/guest_setup_sheet.dart';
import '../passport/skin_passport_screen.dart';
import '../privacy/pdpa_privacy_sheet.dart';
import '../questionnaire/questionnaire_data.dart';
import 'retailer_catalogue_sheet.dart';

class SkinProfileScreen extends StatefulWidget {
  final bool isActive;
  final VoidCallback? onRetakeQuiz;

  const SkinProfileScreen({
    super.key,
    required this.isActive,
    this.onRetakeQuiz,
  });

  @override
  State<SkinProfileScreen> createState() => SkinProfileScreenState();
}

class SkinProfileScreenState extends State<SkinProfileScreen> {
  static const Color _ink = Color(0xFF142117);
  static const Color _muted = Color(0xFF4E6251);
  static const Color _pine = Color(0xFF1C3A23);
  static const Color _forest = Color(0xFF254D2E);

  final ScanHistoryStorage _scanStorage = ScanHistoryStorage();
  Future<_ProfileBundle>? _bundleFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SkinProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _refreshProfile();
    }
  }

  void _load() {
    _bundleFuture = _fetchBundle();
  }

  void _refreshProfile() {
    setState(_load);
  }

  Future<void> refresh() async {
    _refreshProfile();
    await _bundleFuture;
  }

  Future<_ProfileBundle> _fetchBundle() async {
    final guest = await GuestProfileStorage.load();
    final boothStats = await GuestProfileStorage.loadBoothStats();
    final answers = await QuestionnaireStorage.loadAnswers();
    final scans = await _scanStorage.getScans();
    final selectedKey = await _scanStorage.getSelectedScanKey();
    final analyticsOptIn = await SupabaseAnalyticsService.loadConsent();
    final catalogueInfo = await ProductDataService().getActiveCatalogueInfo();
    return _ProfileBundle(
      guest: guest,
      boothStats: boothStats,
      answers: answers,
      scans: scans,
      selectedScanKey: selectedKey,
      analyticsOptIn: analyticsOptIn,
      catalogueInfo: catalogueInfo,
    );
  }

  Future<void> _openEditAllergiesSheet(
    BuildContext context,
    Map<String, dynamic> answers,
  ) async {
    final initial = <String>{};
    final raw = answers['avoidIngredients'];
    if (raw is List) {
      for (final e in raw) {
        final s = e.toString().trim();
        if (s.isNotEmpty && s.toLowerCase() != 'none') initial.add(s);
      }
    }
    final customCtrl = TextEditingController();
    final selected = Set<String>.from(initial);

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          void addCustom(String rawInput) {
            final clean = rawInput.trim();
            if (clean.length < 2) return;
            setSheetState(() {
              if (!selected.any((e) => e.toLowerCase() == clean.toLowerCase())) {
                selected.add(clean);
              }
              customCtrl.clear();
            });
          }

          final presetSet = <String>{
            ...QuestionnaireData.avoidOptions,
            ...QuestionnaireData.foodAllergyOptions.map((o) => o.value),
          };
          final customItems =
              selected.where((e) => !presetSet.contains(e)).toList();

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: LiquidGlassBox(
              radius: 30,
              blurSigma: 32,
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _muted.withValues(alpha: 0.30),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.tr(
                        'Food & Ingredient Allergies',
                        'Alahan Makanan & Bahan Skincare',
                      ),
                      style: AppTheme.editorial(22, color: _ink),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr(
                        'Skin Atelier automatically cross-checks cosmetic derivatives (e.g. Seafood → Fish DNA/PDRN & Marine Collagen; Nuts → Almond/Shea oil) across all recommendations, product pages, and bottle scans.',
                        'Skin Atelier menyemak bahan terbitan kosmetik secara automatik (cth. Makanan Laut → DNA Ikan/PDRN & Kolagen Marin; Kacang → Minyak Badam/Shea) di semua cadangan, halaman produk, dan imbasan botol.',
                      ),
                      style: const TextStyle(
                        fontSize: 12.2,
                        color: _muted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr(
                        'Food & Botanical Allergies',
                        'Alahan Makanan & Tumbuhan',
                      ),
                      style: const TextStyle(
                        fontSize: 13.4,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: QuestionnaireData.foodAllergyOptions.map((opt) {
                        final active = selected.contains(opt.value);
                        return Pressable(
                          onTap: () {
                            setSheetState(() {
                              if (!selected.remove(opt.value)) {
                                selected.add(opt.value);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppTheme.danger
                                  : Colors.white.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: active
                                    ? AppTheme.danger
                                    : _pine.withValues(alpha: 0.16),
                              ),
                            ),
                            child: Text(
                              context.tr(opt.en, opt.ms),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : _ink,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr(
                        'Skincare Ingredients to Avoid',
                        'Ramuan Skincare Ingin Dielakkan',
                      ),
                      style: const TextStyle(
                        fontSize: 13.4,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: QuestionnaireData.avoidOptions.map((opt) {
                        final active = selected.contains(opt);
                        return Pressable(
                          onTap: () {
                            setSheetState(() {
                              if (!selected.remove(opt)) {
                                selected.add(opt);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? _pine
                                  : Colors.white.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: active
                                    ? _pine
                                    : _pine.withValues(alpha: 0.16),
                              ),
                            ),
                            child: Text(
                              opt,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : _ink,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: customCtrl,
                            textInputAction: TextInputAction.done,
                            onSubmitted: addCustom,
                            style: const TextStyle(fontSize: 13, color: _ink),
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              hintText: context.tr(
                                'Add custom allergy (e.g. Niacinamide, Avocado)',
                                'Tambah alahan khas (cth. Niacinamide, Avokado)',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Pressable(
                          onTap: () => addCustom(customCtrl.text),
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: _pine,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              context.tr('Add', 'Tambah'),
                              style: const TextStyle(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (customItems.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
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
                                  color: AppTheme.danger.withValues(alpha: 0.12),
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
                                      onTap: () => setSheetState(
                                        () => selected.remove(item),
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
                    ],
                    const SizedBox(height: 18),
                    Pressable(
                      onTap: () => Navigator.pop(ctx, true),
                      child: Container(
                        height: 48,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: _pine,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: AppTheme.glowShadow,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          context.tr(
                            'Save Allergy Profile',
                            'Simpan Profil Alahan',
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    customCtrl.dispose();
    if (saved == true) {
      final updated = Map<String, dynamic>.from(answers);
      updated['avoidIngredients'] = selected.toList();
      await QuestionnaireStorage.saveAnswers(updated);
      if (!mounted) return;
      _refreshProfile();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Allergy & avoid preferences updated.',
              'Tetapan alahan & ramuan dielakkan telah dikemas kini.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _confirmResetAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          context.tr('Reset All App Data?', 'Tetapkan Semula Semua Data?'),
        ),
        content: Text(
          context.tr(
            'This will clear your saved skin quiz history and facial scan records so you can start fresh.',
            'Semua rekod kuiz kulit dan sejarah imbasan wajah akan dipadam supaya anda boleh bermula baharu.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('Cancel', 'Batal')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              context.tr('Reset Everything', 'Padam Semua'),
              style: const TextStyle(color: AppTheme.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await QuestionnaireStorage.deleteAllAnswers();
    await _scanStorage.clearHistory();
    await RoutineStorage.clearAll();
    if (!mounted) return;
    _refreshProfile();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr(
            'All profile & scan data cleared.',
            'Semua data profil & imbasan telah dipadam.',
          ),
        ),
      ),
    );
  }

  String _translateValue(BuildContext context, dynamic value) {
    if (value == null) return context.tr('Not provided', 'Tiada');
    if (value is List) {
      if (value.isEmpty) return context.tr('None', 'Tiada');
      return value.map((e) => _translateValue(context, e)).join(', ');
    }
    final s = value.toString().trim();
    if (s.isEmpty) return context.tr('Not provided', 'Tiada');
    if (!context.isMalay) return s;

    switch (s) {
      case 'Yes':
        return 'Ya';
      case 'No':
        return 'Tidak';
      case 'Not sure':
        return 'Kurang pasti';
      case 'Often':
        return 'Kerap';
      case 'Sometimes':
        return 'Kadang-kadang';
      case 'Rarely':
        return 'Jarang';
      case 'Never':
        return 'Tidak pernah';
      case 'Always':
        return 'Sentiasa';
      case 'Below RM30':
        return 'Bawah RM30';
      case 'Above RM100':
        return 'Atas RM100';
      default:
        return QuestionnaireData.translateConcern(s, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.cream,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // TRANSPARENT EDITORIAL HEADER
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          context.tr('My Skin Profile', 'Profil Kulit Saya'),
                          maxLines: 1,
                          style: AppTheme.editorial(26, color: _ink),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const LanguageToggle(),
                    const SizedBox(width: 6),
                    GlassCircleButton(
                      tooltip: context.tr('Refresh', 'Segar semula'),
                      size: 36,
                      icon: Icons.refresh_rounded,
                      onTap: _refreshProfile,
                    ),
                  ],
                ),
              ),

              Expanded(
                child: FutureBuilder<_ProfileBundle>(
                  future: _bundleFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError || snapshot.data == null) {
                      return EmptyState(
                        icon: Icons.error_outline,
                        title: context.tr(
                          'Unable to Load Profile',
                          'Gagal Memuatkan Profil',
                        ),
                        message: context.tr(
                          'Please try refreshing.',
                          'Sila cuba segar semula halaman ini.',
                        ),
                        actionLabel: context.tr('Refresh', 'Segar Semula'),
                        onAction: _refreshProfile,
                      );
                    }

                    final bundle = snapshot.data!;
                    final answers = bundle.answers;

                    if (answers == null) {
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 124),
                        children: [
                          EmptyState(
                            icon: Icons.person_outline_rounded,
                            title: context.tr(
                              'No Skin Profile Yet',
                              'Tiada Profil Kulit Lagi',
                            ),
                            message: context.tr(
                              'Complete the 2-minute Skin Quiz to build your personalised profile, routine, and product preferences.',
                              'Lengkapkan Kuiz Kulit 2 minit untuk membina profil peribadi, rutin, dan pilihan produk anda.',
                            ),
                            actionLabel: widget.onRetakeQuiz != null
                                ? context.tr(
                                    'Start Skin Quiz',
                                    'Mula Kuiz Kulit',
                                  )
                                : null,
                            onAction: widget.onRetakeQuiz,
                          ),
                          const SizedBox(height: 16),
                          _buildSettingsCard(
                            context,
                            bundle.analyticsOptIn,
                            bundle.catalogueInfo,
                          ),
                        ],
                      );
                    }

                    return _buildProfileContent(context, bundle);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileContent(BuildContext context, _ProfileBundle bundle) {
    final answers = bundle.answers!;
    final scans = bundle.scans;
    final quizType = answers['skinType']?.toString() ?? 'Normal';
    final quizStyle = SkinTypeStyle.of(quizType);

    final concerns = answers['skinConcerns'] is List
        ? (answers['skinConcerns'] as List).map((e) => e.toString()).toList()
        : <String>[];
    final sensitivity = answers['sensitivity']?.toString() ?? 'Never';
    final routine = answers['skincareRoutine'] is Map
        ? Map<String, dynamic>.from(answers['skincareRoutine'] as Map)
        : <String, dynamic>{};

    ScanRecord? activeScan;
    if (bundle.selectedScanKey != null) {
      for (final s in scans) {
        if (_scanStorage.scanKey(s) == bundle.selectedScanKey) {
          activeScan = s;
          break;
        }
      }
    }
    activeScan ??= scans.isNotEmpty ? scans.first : null;

    final confirmedByAi = activeScan != null &&
        activeScan.confidence >= 80 &&
        activeScan.skinType.toLowerCase() == quizType.toLowerCase();

    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 124),
        children: [
          // 1. SMOKED-EMERALD SKIN PROFILE SUMMARY HERO
          FadeSlideIn(
            index: 0,
            child: LiquidGlassBox(
              radius: 28,
              blurSigma: 30,
              gradient: AppTheme.emeraldGlassGradient,
              darkSurface: true,
              shadows: AppTheme.glowShadow,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Icon(
                          quizStyle.icon,
                          color: Colors.white,
                          size: 27,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(
                                'PERSONAL SKIN PROFILE',
                                'PROFIL KULIT PERIBADI',
                              ),
                              style: const TextStyle(
                                color: Color(0xFFE5DAC0),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              context.tr(
                                '${quizStyle.en} Skin',
                                'Kulit ${quizStyle.ms}',
                              ),
                              style: AppTheme.editorial(
                                26,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (confirmedByAi)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFFD8F3D0)
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.verified_outlined,
                                size: 13,
                                color: Color(0xFFD8F3D0),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                context.tr('AI Matched', 'Disahkan AI'),
                                style: const TextStyle(
                                  fontSize: 10.8,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    context.tr(quizStyle.descEn, quizStyle.descMs),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.80),
                      fontSize: 12.8,
                      height: 1.45,
                    ),
                  ),
                  if (activeScan != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.20),
                        ),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: PlatformScanImage(
                              imagePath: activeScan.imagePath,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              fallback: Container(
                                width: 44,
                                height: 44,
                                color: Colors.white24,
                                child: const Icon(
                                  Icons.face_outlined,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr(
                                    'AI Scan: ${SkinTypeStyle.of(activeScan.skinType).en} (${activeScan.confidence.toStringAsFixed(1)}%)',
                                    'Imbasan AI: ${SkinTypeStyle.of(activeScan.skinType).ms} (${activeScan.confidence.toStringAsFixed(1)}%)',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  confirmedByAi
                                      ? context.tr(
                                          'Matches your Skin Quiz result.',
                                          'Sepadan dengan keputusan Kuiz Kulit anda.',
                                        )
                                      : context.tr(
                                          'Stored separately alongside your Quiz profile.',
                                          'Disimpan berasingan bersama profil Kuiz anda.',
                                        ),
                                  style: TextStyle(
                                    color:
                                        Colors.white.withValues(alpha: 0.75),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // 2. CONCERNS & SENSITIVITY METER
          FadeSlideIn(
            index: 1,
            child: LiquidGlassBox(
              radius: 24,
              blurSigma: 26,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Concerns & Sensitivity',
                      'Fokus Masalah & Sensitiviti',
                    ),
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: concerns
                        .map(
                          (c) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _pine.withValues(alpha: 0.09),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              QuestionnaireData.translateConcern(
                                c,
                                context.isMalay,
                              ),
                              style: const TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w700,
                                color: _forest,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    context.tr('Sensitivity Level', 'Tahap Sensitiviti'),
                    style: const TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                      color: _muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildSensitivityMeter(context, sensitivity),
                  if (activeScan?.visualCues != null) ...[
                    const Divider(height: 24),
                    Text(
                      context.tr(
                        'Supporting Visual Scan Cues',
                        'Petunjuk Visual Imbasan Muka',
                      ),
                      style: const TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: _muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _visualCuePill(
                          context.tr('Redness', 'Kemerahan'),
                          activeScan!.visualCues!.rednessScore,
                          const Color(0xFFC85B4F),
                        ),
                        _visualCuePill(
                          context.tr('Acne / Blemish', 'Jerawat / Cela'),
                          activeScan.visualCues!.blemishScore,
                          const Color(0xFFD08335),
                        ),
                        _visualCuePill(
                          context.tr('Dark Spots', 'Bintik Gelap'),
                          activeScan.visualCues!.darkSpotScore,
                          const Color(0xFF5D6A4E),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // 3. CURRENT SHELF ROUTINE
          FadeSlideIn(
            index: 2,
            child: LiquidGlassBox(
              radius: 24,
              blurSigma: 26,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Current Basic Shelf',
                      'Rutin Asas Sedia Ada',
                    ),
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...routine.entries.map((e) {
                    final using = e.value?.toString() == 'Yes';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.52),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.76),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            using
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked,
                            size: 19,
                            color: using ? AppTheme.success : _muted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              e.key,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.4,
                                color: _ink,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: (using ? AppTheme.success : _muted)
                                  .withValues(alpha: 0.11),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _translateValue(context, e.value),
                              style: TextStyle(
                                fontSize: 11.2,
                                fontWeight: FontWeight.w700,
                                color: using ? AppTheme.success : _muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // 4. PREFERENCES & LIFESTYLE
          FadeSlideIn(
            index: 3,
            child: LiquidGlassBox(
              radius: 24,
              blurSigma: 26,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Shopping & Sun Lifestyle',
                      'Pilihan Belian & Gaya Hidup',
                    ),
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _infoRow(
                    Icons.shopping_bag_outlined,
                    context.tr('Target Categories', 'Kategori Pilihan'),
                    _translateValue(context, answers['productCategories']),
                  ),
                  _infoRow(
                    Icons.payments_outlined,
                    context.tr('Budget per Product', 'Bajet Setiap Produk'),
                    _translateValue(context, answers['budget']),
                  ),
                  if (answers['avoidIngredients'] is List &&
                      (answers['avoidIngredients'] as List).isNotEmpty)
                    _infoRow(
                      Icons.block_rounded,
                      context.tr(
                        'Allergies & Avoided Triggers',
                        'Alahan & Ramuan Dielakkan',
                      ),
                      _translateValue(context, answers['avoidIngredients']),
                    )
                  else
                    _infoRow(
                      Icons.block_rounded,
                      context.tr(
                        'Allergies & Avoided Triggers',
                        'Alahan & Ramuan Dielakkan',
                      ),
                      context.tr(
                        'None set (tap below to add seafood, nut, or ingredient allergies)',
                        'Tiada (tekan bawah untuk tambah alahan makanan laut, kacang, atau bahan)',
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _openEditAllergiesSheet(context, answers),
                        icon: const Icon(
                          Icons.health_and_safety_outlined,
                          size: 17,
                        ),
                        label: Text(
                          context.tr(
                            'Edit Food & Ingredient Allergies',
                            'Ubah Alahan Makanan & Bahan',
                          ),
                        ),
                      ),
                    ),
                  ),
                  _infoRow(
                    Icons.wb_sunny_outlined,
                    context.tr('Outdoor Exposure', 'Pendedahan Cahaya Luar'),
                    _translateValue(context, answers['outdoorExposure']),
                  ),
                  _infoRow(
                    Icons.shield_outlined,
                    context.tr('Sunscreen Habit', 'Kekerapan Sunscreen'),
                    _translateValue(context, answers['sunscreenOutdoorUse']),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // 5. GUEST AGE-SAFETY & BOOTH INSIGHTS
          if (bundle.guest != null || bundle.boothStats.totalSessions > 0) ...[
            FadeSlideIn(
              index: 4,
              child: LiquidGlassBox(
                radius: 24,
                blurSigma: 26,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'Guest Age-Safety & Booth Insights',
                        'Keselamatan Umur & Statistik Pameran',
                      ),
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (bundle.guest != null) ...[
                      _infoRow(
                        Icons.person_outline_rounded,
                        context.tr('Guest Nickname', 'Nama Panggilan Tetamu'),
                        bundle.guest!.nickname,
                      ),
                      _infoRow(
                        Icons.cake_outlined,
                        context.tr('Age Group', 'Kumpulan Umur'),
                        bundle.guest!.ageLabel(context.isMalay),
                      ),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _pine.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          bundle.guest!.ageGuidance(context.isMalay),
                          style: const TextStyle(
                            fontSize: 12.2,
                            color: _ink,
                            height: 1.42,
                          ),
                        ),
                      ),
                    ],
                    if (bundle.boothStats.totalSessions > 0) ...[
                      const Divider(height: 22),
                      Text(
                        context.tr(
                          'Anonymous Booth Sessions: ${bundle.boothStats.totalSessions} (zero personal data stored)',
                          'Sesi Pameran Tanpa Nama: ${bundle.boothStats.totalSessions} (tiada data peribadi disimpan)',
                        ),
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                          color: _muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // 6. SETTINGS & DATA (INCLUDING PDPA OPT-IN SWITCH & RETAILER CATALOGUE)
          FadeSlideIn(
            index: 5,
            child: _buildSettingsCard(
              context,
              bundle.analyticsOptIn,
              bundle.catalogueInfo,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSensitivityMeter(BuildContext context, String sensitivity) {
    final level = sensitivity == 'Often'
        ? 3
        : (sensitivity == 'Sometimes' ? 2 : 1);
    final activeColor = level == 3
        ? AppTheme.danger
        : (level == 2 ? AppTheme.warning : AppTheme.success);
    final labels = [
      context.tr('Low (Resilient)', 'Rendah'),
      context.tr('Moderate', 'Sederhana'),
      context.tr('High (Reactive)', 'Tinggi'),
    ];

    return Column(
      children: [
        Row(
          children: List.generate(3, (i) {
            final active = i < level;
            return Expanded(
              child: Container(
                height: 8,
                margin: EdgeInsets.only(right: i == 2 ? 0 : 6),
                decoration: BoxDecoration(
                  color: active
                      ? activeColor
                      : Colors.white.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(3, (i) {
            final current = (i + 1) == level;
            return Text(
              labels[i],
              style: TextStyle(
                fontSize: 11.4,
                fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                color: current ? activeColor : _muted,
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: _forest),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 11.4, color: _muted),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13.4,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _visualCuePill(String label, int score, Color color) {
    final level = context.tr(
      VisualSkinCues.levelEn(score),
      VisualSkinCues.levelMs(score),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$label: $level ($score%)',
        style: TextStyle(
          fontSize: 11.4,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildSettingsCard(
    BuildContext context,
    bool analyticsOptIn,
    RetailerCatalogueInfo? catalogueInfo,
  ) {
    return LiquidGlassBox(
      radius: 24,
      blurSigma: 26,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('Settings & Privacy', 'Tetapan & Privasi'),
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.translate_rounded, size: 20, color: _forest),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr('App Language', 'Bahasa Aplikasi'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.8,
                    color: _ink,
                  ),
                ),
              ),
              const LanguageToggle(),
            ],
          ),
          const Divider(height: 24),
          InkWell(
            onTap: () async {
              final changed = await RetailerCatalogueSheet.show(context);
              if (changed && mounted) {
                _refreshProfile();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      context.tr(
                        'Active retailer catalogue updated. Pull to refresh Home or Discover.',
                        'Katalog peruncit aktif dikemas kini. Tarik untuk segar semula Laman Utama atau Teroka.',
                      ),
                    ),
                  ),
                );
              }
            },
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.storefront_outlined,
                    size: 20,
                    color: _forest,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'Retailer Catalogue (B2B)',
                            'Katalog Peruncit (B2B)',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.4,
                            color: _ink,
                          ),
                        ),
                        Text(
                          catalogueInfo != null
                              ? '${catalogueInfo.retailerName} · ${catalogueInfo.productCount} ${context.tr('products', 'produk')}'
                              : 'Watsons Malaysia',
                          style: const TextStyle(
                            fontSize: 11.4,
                            color: _muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: _muted,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 24),
          Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 20,
                color: AppTheme.success,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'Anonymous Research Stats (PDPA)',
                        'Statistik Kajian Tanpa Nama (PDPA)',
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.4,
                        color: _ink,
                      ),
                    ),
                    Text(
                      context.tr(
                        'Opt-in only · Zero photo or name shared',
                        'Opt-in sahaja · Tiada gambar atau nama dikongsi',
                      ),
                      style: const TextStyle(
                        fontSize: 11.2,
                        color: _muted,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: analyticsOptIn,
                activeThumbColor: _pine,
                onChanged: (v) async {
                  await SupabaseAnalyticsService.saveConsent(v);
                  if (!mounted) return;
                  _refreshProfile();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => PdpaPrivacySheet.show(context),
              icon: const Icon(Icons.policy_outlined, size: 18),
              label: Text(
                context.tr(
                  'Privacy Policy & Legal Notice (PDPA 2010)',
                  'Polisi Privasi & Notis Undang-Undang (PDPA 2010)',
                ),
              ),
            ),
          ),
          if (widget.onRetakeQuiz != null) ...[
            const Divider(height: 24),
            Pressable(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SkinPassportScreen(
                      onStartQuiz: widget.onRetakeQuiz,
                    ),
                  ),
                );
              },
              child: Container(
                height: 46,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: _pine,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: AppTheme.glowShadow,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.qr_code_2_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      context.tr(
                        'Open QR Digital Skin Passport',
                        'Buka Pasport Kulit Digital QR',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final current = await GuestProfileStorage.load();
                  if (!context.mounted) return;
                  final updated = await GuestSetupSheet.show(
                    context,
                    initialProfile: current,
                  );
                  if (updated != null && mounted) _refreshProfile();
                },
                icon: const Icon(Icons.badge_outlined, size: 18),
                label: Text(
                  context.tr(
                    'Edit Guest Nickname & Age Group',
                    'Ubah Nama Panggilan & Kumpulan Umur',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: widget.onRetakeQuiz,
                icon: const Icon(Icons.quiz_outlined, size: 18),
                label: Text(
                  context.tr('Retake Skin Quiz', 'Jawab Semula Kuiz Kulit'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: _confirmResetAllData,
              icon: const Icon(
                Icons.delete_sweep_outlined,
                color: AppTheme.danger,
                size: 19,
              ),
              label: Text(
                context.tr('Reset All App Data', 'Padam Semua Data Aplikasi'),
                style: const TextStyle(color: AppTheme.danger),
              ),
            ),
          ),
          const Divider(height: 22),
          Text(
            context.tr(
              'Skin Atelier · Workshop II Academic System\nAI-based skincare product recommendation with ingredient analysis and comparison.',
              'Skin Atelier · Sistem Akademik Workshop II\nCadangan produk penjagaan kulit berasaskan AI dengan analisis ramuan dan perbandingan.',
            ),
            style: const TextStyle(
              fontSize: 11.4,
              color: _muted,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileBundle {
  final GuestProfile? guest;
  final BoothStats boothStats;
  final Map<String, dynamic>? answers;
  final List<ScanRecord> scans;
  final String? selectedScanKey;
  final bool analyticsOptIn;
  final RetailerCatalogueInfo? catalogueInfo;

  const _ProfileBundle({
    required this.guest,
    required this.boothStats,
    required this.answers,
    required this.scans,
    required this.selectedScanKey,
    this.analyticsOptIn = false,
    this.catalogueInfo,
  });
}
