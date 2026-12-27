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

class ProductDetailScreen extends StatelessWidget {
  final Product product;
  final String? skinType;
  final String? sensitivity;

  const ProductDetailScreen({
    super.key,
    required this.product,
    this.skinType,
    this.sensitivity,
  });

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
            'Added to your $periodLabel routine!',
            'Ditambah ke rutin $periodLabel anda!',
          ),
        ),
        action: SnackBarAction(
          label: context.tr('Calendar →', 'Kalendar →'),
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
    );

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
      body: VerdiktAuraBackdrop(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 230,
              pinned: true,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              actions: const [
                Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: LanguageToggle(),
                ),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: SafeArea(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 24),
                        LiquidGlassBox(
                          radius: 30,
                          padding: const EdgeInsets.all(8),
                          child: ProductThumb(
                            category: product.category,
                            imageUrl: product.imageUrl,
                            size: 98,
                            radius: 24,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TagChip(
                          label: product.category,
                          color: AppTheme.plum,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 140),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // HEADER & PRICE
                  FadeSlideIn(
                    index: 0,
                    child: SoftCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.brand.toUpperCase(),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.1,
                                        color: AppTheme.roseDeep,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      product.name,
                                      style: AppTheme.display(22),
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
                                            percent:
                                                product.matchPercent.toDouble(),
                                            size: 68,
                                            stroke: 6.5,
                                            color: AppTheme.plum,
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                context.tr(
                                                  'Skin Match',
                                                  'Padanan Kulit',
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppTheme.plum,
                                                ),
                                              ),
                                              const SizedBox(width: 3),
                                              const Icon(
                                                Icons.info_outline_rounded,
                                                size: 12,
                                                color: AppTheme.plum,
                                              ),
                                            ],
                                          ),
                                        ],
                                      )
                                    : Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.plum
                                              .withValues(alpha: 0.09),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: Column(
                                          children: [
                                            const Icon(
                                              Icons.quiz_outlined,
                                              size: 18,
                                              color: AppTheme.plum,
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
                                                fontWeight: FontWeight.w800,
                                                color: AppTheme.plum,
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
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.plum,
                              ),
                            ),
                            if (hasDiscount) ...[
                              const SizedBox(width: 10),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(
                                  'RM ${product.regularPriceRM!.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppTheme.muted,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                              ),
                            ],
                            const Spacer(),
                            if (product.productSize.isNotEmpty)
                              TagChip(
                                label: product.productSize,
                                color: AppTheme.muted,
                              ),
                          ],
                        ),
                        if (product.listedSkinType.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              TagChip(
                                label:
                                    '${context.tr('For', 'Untuk')}: ${product.listedSkinType}',
                                color: AppTheme.plumLight,
                                icon: Icons.face_retouching_natural,
                              ),
                              if (hasQuizReason)
                                TagChip(
                                  label: context.tr(
                                    'Quiz Match',
                                    'Padanan Kuiz',
                                  ),
                                  color: AppTheme.plum,
                                  icon: Icons.assignment_turned_in_outlined,
                                ),
                              if (hasAiReason)
                                TagChip(
                                  label: context.tr(
                                    'AI Scan Match',
                                    'Padanan AI',
                                  ),
                                  color: AppTheme.success,
                                  icon: Icons.center_focus_strong,
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // WHY IT MATCHES YOU
                if (product.recommendationReasons.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  FadeSlideIn(
                    index: 1,
                    child: SoftCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.auto_awesome,
                                color: AppTheme.roseDeep,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  context.tr(
                                    'Why It Matches Your Skin',
                                    'Kenapa Produk Ini Sesuai',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => ScoreInfoSheet.show(
                                  context,
                                  matchPercent: product.matchPercent,
                                  suitabilityScore: report.suitabilityScore,
                                  reasons: product.recommendationReasons,
                                  hasProfile: hasProfile,
                                ),
                                child: TagChip(
                                  label: context.tr(
                                    'How % works',
                                    'Cara kira %',
                                  ),
                                  color: AppTheme.plum,
                                  icon: Icons.info_outline_rounded,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ...product.recommendationReasons.map(
                            (reason) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    reason.startsWith('AI face scan:')
                                        ? Icons.center_focus_strong
                                        : Icons.check_circle_rounded,
                                    size: 17,
                                    color: reason.startsWith('AI face scan:')
                                        ? AppTheme.success
                                        : AppTheme.plum,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      reason,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        height: 1.4,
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

                // INGREDIENT INTELLIGENCE PREVIEW CARD
                const SizedBox(height: 16),
                FadeSlideIn(
                  index: 2,
                  child: SoftCard(
                    onTap: () => _openIngredients(context),
                    gradient: AppTheme.softGradient,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.science_rounded,
                                color: AppTheme.plum,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.tr(
                                      'Ingredient Intelligence',
                                      'Analisis Pintar Ramuan',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    context.tr(
                                      '${report.totalCount} ingredients · Suitability ${report.suitabilityScore}/100',
                                      '${report.totalCount} ramuan · Kesesuaian ${report.suitabilityScore}/100',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 16,
                              color: AppTheme.plum,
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
                                  (a) => TagChip(
                                    label: a.displayName,
                                    color: AppTheme.success,
                                    icon: Icons.bolt_rounded,
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            TagChip(
                              label: report.watchOuts.isEmpty
                                  ? context.tr(
                                      '0 Watch-outs (Clean)',
                                      '0 Isu Sensitiviti',
                                    )
                                  : context.tr(
                                      '${report.watchOuts.length} Watch-out(s)',
                                      '${report.watchOuts.length} Perhatian',
                                    ),
                              color: report.watchOuts.isEmpty
                                  ? AppTheme.success
                                  : AppTheme.warning,
                            ),
                            const Spacer(),
                            Text(
                              context.tr(
                                'Tap to decode full INCI →',
                                'Tekan untuk analisis penuh →',
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.plum,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // DESCRIPTION & HOW TO USE
                if (product.description.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  FadeSlideIn(
                    index: 3,
                    child: SoftCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('About This Product', 'Tentang Produk'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            product.description,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.muted,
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
                    child: SoftCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('How To Use', 'Cara Penggunaan'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            product.howToUse,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.muted,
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
                    child: SoftCard(
                      border: Border.all(
                        color: AppTheme.warning.withValues(alpha: 0.35),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            color: AppTheme.warning,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              product.warnings,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.muted,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: LiquidGlassBox(
            radius: 20,
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GradientButton(
                  height: 46,
                  label: context.tr(
                    'Add to My AM / PM Routine',
                    'Tambah ke Rutin Pagi & Malam',
                  ),
                  icon: Icons.calendar_month_rounded,
                  onPressed: () => _addToRoutine(context),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openIngredients(context),
                        icon: const Icon(Icons.science_outlined, size: 17),
                        label: Text(context.tr('Ingredients', 'Ramuan')),
                      ),
                    ),
                    if (product.sourceUrl.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openWatsons(context),
                          icon: const Icon(Icons.open_in_new_rounded, size: 17),
                          label: Text(context.tr('Watsons ↗', 'Watsons ↗')),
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
}
