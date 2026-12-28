import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/score_info_sheet.dart';
import '../../models/product.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/ingredient_analyzer.dart';
import '../../services/product_data_service.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/routine_storage.dart';
import '../../services/scan_history_storage.dart';
import '../ingredients/ingredient_analysis_screen.dart';
import '../routine/routine_calendar_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  final String? skinType;
  final String? sensitivity;

  const ProductDetailScreen({
    super.key,
    required this.product,
    this.skinType,
    this.sensitivity,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  static const Color _ink = Color(0xFF142117);
  static const Color _muted = Color(0xFF4E6251);
  static const Color _pine = Color(0xFF1C3A23);
  static const Color _forest = Color(0xFF254D2E);

  List<String> _avoidList = const [];
  String? _ageGroup;

  Product get product => widget.product;
  String? get skinType => widget.skinType;
  String? get sensitivity => widget.sensitivity;

  @override
  void initState() {
    super.initState();
    _loadSafetyContext();
  }

  Future<void> _loadSafetyContext() async {
    final answers = await QuestionnaireStorage.loadAnswers();
    final guest = await GuestProfileStorage.load();
    if (!mounted) return;
    final avoid = <String>[];
    final raw = answers?['avoidIngredients'];
    if (raw is List) {
      for (final e in raw) {
        final s = e.toString().trim();
        if (s.isNotEmpty && s.toLowerCase() != 'none') avoid.add(s);
      }
    }
    setState(() {
      _avoidList = avoid;
      _ageGroup = guest?.ageGroup;
    });
  }

  Future<void> _openWatsons(BuildContext context) async {
    if (product.sourceUrl.isEmpty) return;
    final uri = Uri.tryParse(product.sourceUrl);
    if (uri == null) return;
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Unable to open external browser.',
              'Tidak dapat membuka pelayar luar.',
            ),
          ),
        ),
      );
    }
  }

  void _openIngredients(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => IngredientAnalysisScreen(
          product: product,
          skinType: skinType,
          sensitivity: sensitivity,
        ),
      ),
    );
  }

  Future<void> _addToRoutine(BuildContext context) async {
    final allProducts = await ProductDataService().loadProducts();
    final answers = await QuestionnaireStorage.loadAnswers();
    final guest = await GuestProfileStorage.load();
    final scans = await ScanHistoryStorage().getScans();
    final latestScan = scans.isNotEmpty ? scans.first : null;

    final period = await RoutineStorage.addProductToRoutine(
      product: product,
      allProducts: allProducts,
      answers: answers,
      aiSkinType: latestScan?.skinType,
      aiConfidence: latestScan?.confidence,
      ageGroup: guest?.ageGroup,
    );
    if (!context.mounted) return;

    final periodLabel = period == 'am'
        ? context.tr('Morning (AM)', 'Pagi (AM)')
        : (period == 'pm'
            ? context.tr('Night (PM)', 'Malam (PM)')
            : context.tr('Morning & Night (AM/PM)', 'Pagi & Malam (AM/PM)'));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr(
            'Added to your $periodLabel routine.',
            'Ditambah ke rutin $periodLabel anda.',
          ),
        ),
        action: SnackBarAction(
          label: context.tr('Routine →', 'Rutin →'),
          textColor: const Color(0xFFD8F3D0),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RoutineCalendarScreen()),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = IngredientAnalyzer.analyze(
      product,
      skinType: skinType,
      sensitivity: sensitivity,
      avoidList: _avoidList,
      ageGroup: _ageGroup,
    );
    final allergyHits = report.watchOuts
        .where((w) => w.tag == 'Food allergy' || w.tag == 'Personal avoid')
        .toList();

    final hasDiscount = product.priceRM != null &&
        product.regularPriceRM != null &&
        product.regularPriceRM! > product.priceRM!;

    final hasAiReason = product.recommendationReasons.any(
      (r) => r.startsWith('AI face scan:'),
    );
    final hasQuizReason = product.recommendationReasons.any(
      (r) => !r.startsWith('AI face scan:'),
    );

    final hasProfile = skinType != null &&
        skinType!.trim().isNotEmpty &&
        skinType!.toLowerCase() != 'not sure';

    return Scaffold(
      backgroundColor: AppTheme.cream,
      extendBody: true,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // TRANSPARENT LIQUID GLASS HEADER
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                child: Row(
                  children: [
                    GlassCircleButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      size: 38,
                      onTap: () => Navigator.maybePop(context),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.tr('Product Details', 'Butiran Produk'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.editorial(23, color: _ink),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const LanguageToggle(),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 176),
                  children: [
                    // 1. PRODUCT PEDESTAL + CORE DETAILS
                    FadeSlideIn(
                      index: 0,
                      child: LiquidGlassBox(
                        radius: 28,
                        blurSigma: 28,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Frosted gallery pedestal for product photo
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.white.withValues(alpha: 0.72),
                                    const Color(0xFFDCECD9)
                                        .withValues(alpha: 0.34),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.82),
                                ),
                              ),
                              child: Column(
                                children: [
                                  ProductThumb(
                                    category: product.category,
                                    imageUrl: product.imageUrl,
                                    size: 112,
                                    radius: 22,
                                  ),
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _pine.withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      product.category,
                                      style: const TextStyle(
                                        fontSize: 11.2,
                                        fontWeight: FontWeight.w700,
                                        color: _forest,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        product.brand.toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.0,
                                          color: _muted,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        product.name,
                                        style: AppTheme.editorial(
                                          22,
                                          color: _ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                GestureDetector(
                                  onTap: () => ScoreInfoSheet.show(
                                    context,
                                    matchPercent: product.matchPercent,
                                    suitabilityScore: report.suitabilityScore,
                                    reasons: product.recommendationReasons,
                                    hasProfile: hasProfile,
                                  ),
                                  child: hasProfile && product.matchPercent > 0
                                      ? Column(
                                          children: [
                                            ScoreRing(
                                              percent: product.matchPercent
                                                  .toDouble(),
                                              size: 66,
                                              stroke: 6,
                                              color: _pine,
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  context.tr(
                                                    'Match',
                                                    'Padanan',
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: _forest,
                                                  ),
                                                ),
                                                const SizedBox(width: 3),
                                                const Icon(
                                                  Icons.info_outline_rounded,
                                                  size: 12,
                                                  color: _forest,
                                                ),
                                              ],
                                            ),
                                          ],
                                        )
                                      : Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 11,
                                            vertical: 9,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                _pine.withValues(alpha: 0.09),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                          ),
                                          child: Column(
                                            children: [
                                              const Icon(
                                                Icons.quiz_outlined,
                                                size: 18,
                                                color: _pine,
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                context.tr(
                                                  'Take Quiz\nfor Match %',
                                                  'Jawab Kuiz\nuntuk %',
                                                ),
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontSize: 9.8,
                                                  fontWeight: FontWeight.w700,
                                                  color: _pine,
                                                  height: 1.2,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  product.priceRM != null
                                      ? 'RM ${product.priceRM!.toStringAsFixed(2)}'
                                      : context.tr(
                                          'Price TBA',
                                          'Harga belum tersedia',
                                        ),
                                  style: const TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w800,
                                    color: _pine,
                                  ),
                                ),
                                if (hasDiscount) ...[
                                  const SizedBox(width: 10),
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 3),
                                    child: Text(
                                      'RM ${product.regularPriceRM!.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        color: _muted,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  ),
                                ],
                                const Spacer(),
                                if (product.productSize.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.65),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      product.productSize,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: _muted,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (product.listedSkinType.isNotEmpty ||
                                hasQuizReason ||
                                hasAiReason) ...[
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (product.listedSkinType.isNotEmpty)
                                    _metaPill(
                                      label:
                                          '${context.tr('For', 'Untuk')}: ${product.listedSkinType}',
                                      color: _forest,
                                    ),
                                  if (hasQuizReason)
                                    _metaPill(
                                      label: context.tr(
                                        'Quiz Match',
                                        'Padanan Kuiz',
                                      ),
                                      color: _pine,
                                    ),
                                  if (hasAiReason)
                                    _metaPill(
                                      label: context.tr(
                                        'AI Scan Match',
                                        'Padanan AI',
                                      ),
                                      color: AppTheme.success,
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // 1B. PERSONAL / FOOD ALLERGY CROSS-REACTIVITY ALERT
                    if (allergyHits.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      FadeSlideIn(
                        index: 1,
                        child: LiquidGlassBox(
                          radius: 24,
                          blurSigma: 26,
                          gradient: LinearGradient(
                            colors: [
                              AppTheme.danger.withValues(alpha: 0.14),
                              Colors.white.withValues(alpha: 0.80),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          border: Border.all(
                            color: AppTheme.danger.withValues(alpha: 0.42),
                          ),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.warning_amber_rounded,
                                    color: AppTheme.danger,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      context.tr(
                                        'Allergy Alert (${allergyHits.length} detected)',
                                        'Amaran Alahan (${allergyHits.length} dikesan)',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 14.2,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.danger,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ...allergyHits.map(
                                (w) => Padding(
                                  padding: const EdgeInsets.only(bottom: 7),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '• ${w.ingredientName}',
                                        style: const TextStyle(
                                          fontSize: 12.8,
                                          fontWeight: FontWeight.w700,
                                          color: _ink,
                                        ),
                                      ),
                                      Text(
                                        context.tr(w.reasonEn, w.reasonMs),
                                        style: const TextStyle(
                                          fontSize: 11.8,
                                          color: _muted,
                                          height: 1.36,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // 2. WHY IT MATCHES YOU (FOCAL SMOKED-EMERALD GLASS)
                    if (product.recommendationReasons.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      FadeSlideIn(
                        index: 1,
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
                                  Expanded(
                                    child: Text(
                                      context.tr(
                                        'Why It Fits Your Skin',
                                        'Kenapa Produk Ini Sesuai',
                                      ),
                                      style: AppTheme.editorial(
                                        20,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () => ScoreInfoSheet.show(
                                      context,
                                      matchPercent: product.matchPercent,
                                      suitabilityScore: report.suitabilityScore,
                                      reasons: product.recommendationReasons,
                                      hasProfile: hasProfile,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.16),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.28),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.info_outline_rounded,
                                            size: 13,
                                            color: Color(0xFFE5DAC0),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            context.tr(
                                              'How % works',
                                              'Cara kira %',
                                            ),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFFE5DAC0),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              ...product.recommendationReasons.map(
                                (reason) => Padding(
                                  padding: const EdgeInsets.only(bottom: 9),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        reason.startsWith('AI face scan:')
                                            ? Icons.center_focus_strong_rounded
                                            : Icons.check_circle_outline_rounded,
                                        size: 17,
                                        color: const Color(0xFFD8F3D0),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          reason,
                                          style: TextStyle(
                                            fontSize: 13.2,
                                            height: 1.42,
                                            color: Colors.white
                                                .withValues(alpha: 0.90),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // 3. INGREDIENT ANALYSIS PREVIEW CARD
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      index: 2,
                      child: Pressable(
                        onTap: () => _openIngredients(context),
                        child: LiquidGlassBox(
                          radius: 26,
                          blurSigma: 26,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          Colors.white.withValues(alpha: 0.70),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.90),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.science_outlined,
                                      color: _pine,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.tr(
                                            'Ingredient Breakdown',
                                            'Analisis Ramuan',
                                          ),
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                            color: _ink,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          context.tr(
                                            '${report.totalCount} ingredients · Suitability ${report.suitabilityScore}/100',
                                            '${report.totalCount} ramuan · Kesesuaian ${report.suitabilityScore}/100',
                                          ),
                                          style: const TextStyle(
                                            fontSize: 12.2,
                                            color: _muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    size: 15,
                                    color: _forest,
                                  ),
                                ],
                              ),
                              if (report.keyActives.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: report.keyActives
                                      .take(4)
                                      .map(
                                        (a) => _metaPill(
                                          label: a.displayName,
                                          color: AppTheme.success,
                                        ),
                                      )
                                      .toList(),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  _metaPill(
                                    label: report.watchOuts.isEmpty
                                        ? context.tr(
                                            '0 watch-outs',
                                            '0 isu sensitiviti',
                                          )
                                        : context.tr(
                                            '${report.watchOuts.length} watch-out(s)',
                                            '${report.watchOuts.length} perhatian',
                                          ),
                                    color: report.watchOuts.isEmpty
                                        ? AppTheme.success
                                        : AppTheme.warning,
                                  ),
                                  const Spacer(),
                                  Text(
                                    context.tr(
                                      'Inspect full INCI →',
                                      'Lihat INCI penuh →',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: _forest,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // 4. DESCRIPTION & HOW TO USE
                    if (product.description.isNotEmpty) ...[
                      const SizedBox(height: 16),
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
                                  'About This Product',
                                  'Tentang Produk',
                                ),
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: _ink,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                product.description,
                                style: const TextStyle(
                                  fontSize: 13.4,
                                  color: _muted,
                                  height: 1.55,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    if (product.howToUse.isNotEmpty) ...[
                      const SizedBox(height: 16),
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
                                context.tr('How To Use', 'Cara Penggunaan'),
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: _ink,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                product.howToUse,
                                style: const TextStyle(
                                  fontSize: 13.4,
                                  color: _muted,
                                  height: 1.55,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    if (product.warnings.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      FadeSlideIn(
                        index: 5,
                        child: LiquidGlassBox(
                          radius: 24,
                          blurSigma: 26,
                          padding: const EdgeInsets.all(16),
                          border: Border.all(
                            color: AppTheme.warning.withValues(alpha: 0.35),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                color: AppTheme.warning,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  product.warnings,
                                  style: const TextStyle(
                                    fontSize: 12.6,
                                    color: _muted,
                                    height: 1.48,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: LiquidGlassBox(
            radius: 28,
            blurSigma: 28,
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Pressable(
                  onTap: () => _addToRoutine(context),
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
                          Icons.calendar_month_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          context.tr(
                            'Add to AM / PM Routine',
                            'Tambah ke Rutin AM / PM',
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _dockSecondaryButton(
                        icon: Icons.science_outlined,
                        label: context.tr('Ingredients', 'Ramuan'),
                        onTap: () => _openIngredients(context),
                      ),
                    ),
                    if (product.sourceUrl.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: _dockSecondaryButton(
                          icon: Icons.open_in_new_rounded,
                          label: 'Watsons',
                          onTap: () => _openWatsons(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _metaPill({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.4,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _dockSecondaryButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.64),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.90),
            width: 1.15,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: _pine),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.8,
                fontWeight: FontWeight.w700,
                color: _pine,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
