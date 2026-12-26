import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/product.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/product_data_service.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/recommendation_service.dart';
import '../../services/skin_future_simulator.dart';
import '../product/product_detail_screen.dart';

/// Interactive "AI 5-Year Future Skin Forecast" Screen.
/// Renders a real on-device cosmetic projection of the user's snapped selfie
/// with a draggable Before (Today) vs After (+5 Years) split curtain slider,
/// timeline milestones (6M / 2Y / 5Y), and Routine vs No-SPF comparison.
class SkinFutureForecastScreen extends StatefulWidget {
  final Uint8List? initialImageBytes;
  final String skinType;
  final double? confidence;
  final VoidCallback? onExploreProducts;

  const SkinFutureForecastScreen({
    super.key,
    this.initialImageBytes,
    required this.skinType,
    this.confidence,
    this.onExploreProducts,
  });

  @override
  State<SkinFutureForecastScreen> createState() =>
      _SkinFutureForecastScreenState();
}

class _SkinFutureForecastScreenState extends State<SkinFutureForecastScreen> {
  final ImagePicker _picker = ImagePicker();

  Uint8List? _sourceBytes;
  SkinForecastImages? _sim;
  bool _isGenerating = false;
  String? _error;

  // Interactive controls
  double _splitFraction = 0.52; // Draggable curtain 0..1
  int _milestoneIndex = 2; // 0 = 6 Months, 1 = 2 Years, 2 = 5 Years
  bool _showNoRoutine = false; // Toggle Routine Glow vs No-SPF Aging

  List<Product> _starterPicks = const [];
  GuestProfile? _guest;
  Map<String, dynamic>? _answers;

  @override
  void initState() {
    super.initState();
    _sourceBytes = widget.initialImageBytes;
    _loadExtras();
    if (_sourceBytes != null) {
      _generateForecast(_sourceBytes!);
    }
  }

  Future<void> _loadExtras() async {
    final guest = await GuestProfileStorage.load();
    final answers = await QuestionnaireStorage.loadAnswers();
    final products = await ProductDataService().loadProducts();

    final ranked = RecommendationService.recommendProducts(
      products: products,
      answers: {
        if (answers != null) ...answers,
        'skinType': widget.skinType,
        'budget': 'Not sure',
        'productCategories': <String>[],
      },
      aiSkinType: widget.skinType,
      aiConfidence: widget.confidence ?? 90,
    );

    if (!mounted) return;
    setState(() {
      _guest = guest;
      _answers = answers;
      _starterPicks = ranked.take(2).toList();
    });
  }

  Future<void> _generateForecast(Uint8List bytes) async {
    setState(() {
      _isGenerating = true;
      _error = null;
    });
    try {
      final result = await SkinFutureSimulator.simulate(
        sourceBytes: bytes,
        skinType: widget.skinType,
      );
      if (!mounted) return;
      setState(() {
        _sim = result;
        _isGenerating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isGenerating = false;
      });
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 90,
        maxWidth: 1080,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      setState(() => _sourceBytes = bytes);
      await _generateForecast(bytes);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  double get _milestoneIntensity {
    switch (_milestoneIndex) {
      case 0:
        return 0.40; // 6 Months
      case 1:
        return 0.72; // 2 Years
      default:
        return 1.00; // 5 Years
    }
  }

  String _milestoneLabel(BuildContext context) {
    if (_showNoRoutine) {
      return context.tr('+5 Yrs (No SPF)', '+5 Thn (Tiada Rutin)');
    }
    switch (_milestoneIndex) {
      case 0:
        return context.tr('+6 Months Glow', '+6 Bulan');
      case 1:
        return context.tr('+2 Years Radiant', '+2 Tahun');
      default:
        return context.tr('+5 Years (−5 Yrs Look)', '+5 Thn (Muda 5 Thn)');
    }
  }

  @override
  Widget build(BuildContext context) {
    final metrics = SkinFutureSimulator.metricsForSkinType(widget.skinType);
    final style = SkinTypeStyle.of(widget.skinType);
    final isTeen = _guest?.isTeenOrChild == true;

    return Scaffold(
      backgroundColor: AppTheme.cream,
      appBar: AppBar(
        title: Text(
          context.tr('AI 5-Year Skin Forecast', 'Ramalan Kulit 5 Tahun AI'),
          style: AppTheme.display(20),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: LanguageToggle(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          // HEADER HERO BADGE
          FadeSlideIn(
            index: 0,
            child: SoftCard(
              gradient: AppTheme.heroGradient,
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.auto_fix_high_rounded,
                      color: Colors.white,
                      size: 25,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'AI FUTURE SKIN TIME-MACHINE',
                            'SIMULASI MASA DEPAN KULIT AI',
                          ),
                          style: const TextStyle(
                            color: AppTheme.peach,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          context.tr(
                            'Preview your smoother, brighter & younger look in 5 years',
                            'Lihat simulasi kulit lebih licin, cerah & awet muda dalam 5 tahun',
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // INTERACTIVE BEFORE / AFTER VISUAL SIMULATOR CARD
          FadeSlideIn(
            index: 1,
            child: SoftCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_sourceBytes == null)
                    _buildNoPhotoPrompt(context)
                  else if (_isGenerating)
                    SizedBox(
                      height: 320,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(),
                            const SizedBox(height: 16),
                            Text(
                              context.tr(
                                'Generating on-device 5-year AI skin projection...',
                                'Menjana ramalan kulit 5 tahun AI pada peranti...',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppTheme.plum,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              context.tr(
                                'Smoothing texture • Lifting dullness • Protecting eyes & hair',
                                'Menghaluskan tekstur • Mencerahkan kusam • Mengekalkan kejelasan mata',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (_error != null)
                    EmptyState(
                      icon: Icons.error_outline,
                      title: context.tr('Simulation Error', 'Ralat Simulasi'),
                      message: _error!,
                      actionLabel: context.tr('Upload Another Photo', 'Muat Naik Foto Lain'),
                      onAction: () => _pickPhoto(ImageSource.gallery),
                    )
                  else if (_sim != null) ...[
                    // MODE TOGGLE: WITH ROUTINE vs WITHOUT SPF
                    Row(
                      children: [
                        Expanded(
                          child: _scenarioToggle(
                            label: context.tr(
                              '✨ With SkinAI Routine',
                              '✨ Dengan Rutin SkinAI',
                            ),
                            active: !_showNoRoutine,
                            accent: AppTheme.plum,
                            onTap: () => setState(() => _showNoRoutine = false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _scenarioToggle(
                            label: context.tr(
                              '⚠️ Without Routine / SPF',
                              '⚠️ Tanpa Rutin / SPF',
                            ),
                            active: _showNoRoutine,
                            accent: AppTheme.warning,
                            onTap: () => setState(() => _showNoRoutine = true),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // DRAGGABLE SPLIT-CURTAIN PHOTO VIEWPORT
                    _buildSplitComparisonViewport(context, _sim!),

                    const SizedBox(height: 12),

                    // TIMELINE MILESTONES (when viewing With Routine)
                    if (!_showNoRoutine) ...[
                      Row(
                        children: [
                          _milestoneChip(
                            context,
                            index: 0,
                            label: context.tr('6 Months', '6 Bulan'),
                          ),
                          const SizedBox(width: 8),
                          _milestoneChip(
                            context,
                            index: 1,
                            label: context.tr('2 Years', '2 Tahun'),
                          ),
                          const SizedBox(width: 8),
                          _milestoneChip(
                            context,
                            index: 2,
                            label: context.tr('5 Years ✨', '5 Tahun ✨'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],

                    Row(
                      children: [
                        const Icon(
                          Icons.swipe_rounded,
                          size: 16,
                          color: AppTheme.muted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            context.tr(
                              'Drag the slider left or right to compare Today vs Future.',
                              'Leret bar kiri atau kanan untuk bandingkan Hari Ini vs Masa Depan.',
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.gallery),
                          icon: const Icon(Icons.photo_camera_front_rounded, size: 16),
                          label: Text(
                            context.tr('Change Photo', 'Tukar Foto'),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // PROJECTED 5-YEAR TRANSFORMATION METRICS
          FadeSlideIn(
            index: 2,
            child: SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.tr(
                            'Projected 5-Year Skin Gains',
                            'Unjuran Peningkatan Kulit 5 Tahun',
                          ),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TagChip(
                        label: context.tr('${style.en} Skin', 'Kulit ${style.ms}'),
                        color: style.color,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _showNoRoutine
                        ? context.tr(
                            'Skipping daily SPF 50+ & moisturiser accelerates UV dullness, enlarged pores, and premature fine lines.',
                            'Mengabaikan SPF 50+ dan pelembap harian mempercepatkan kulit kusam, pori jelas dan garis halus pramatang.',
                          )
                        : context.tr(
                            'With consistent cleansing, barrier moisturising & daily SPF 50+, dull texture becomes visibly smoother, brighter & firmer (up to −5 years perceived skin age).',
                            'Dengan rutin pembersihan, pelembap barrier & SPF 50+ konsisten, kulit kusam menjadi lebih licin, cerah sekata & tegang (kelihatan hingga 5 tahun lebih muda).',
                          ),
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.muted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...metrics.map((m) {
                    final targetVal = _showNoRoutine
                        ? (m.currentScore - 11).clamp(35, 95)
                        : (m.currentScore +
                                ((m.projected5YrScore - m.currentScore) *
                                        _milestoneIntensity)
                                    .round())
                            .clamp(40, 98);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.tr(m.labelEn, m.labelMs),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                _showNoRoutine
                                    ? '$targetVal% (−11%)'
                                    : '$targetVal% • ${context.tr(m.gainLabelEn, m.gainLabelMs)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: _showNoRoutine
                                      ? AppTheme.warning
                                      : AppTheme.success,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: targetVal / 100.0),
                              duration: const Duration(milliseconds: 650),
                              curve: Curves.easeOutCubic,
                              builder: (_, v, __) => LinearProgressIndicator(
                                value: v,
                                minHeight: 8.5,
                                backgroundColor: AppTheme.sand,
                                valueColor: AlwaysStoppedAnimation(
                                  _showNoRoutine
                                      ? AppTheme.warning
                                      : AppTheme.plum,
                                ),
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

          // HOW TO ACHIEVE THIS 5-YEAR GLOW (KEY ACTIVES)
          FadeSlideIn(
            index: 3,
            child: SoftCard(
              gradient: AppTheme.softGradient,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'How to Reach Your 5-Year Glow Goal',
                      'Cara Capai Sasaran Kulit 5 Tahun Anda',
                    ),
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _goalBullet(
                    Icons.wb_sunny_rounded,
                    context.tr(
                      'Daily SPF 50+ PA++++: Prevents 80% of premature wrinkles & uneven dark spots.',
                      'SPF 50+ PA++++ Harian: Mencegah 80% kedutan pramatang & bintik gelap.',
                    ),
                  ),
                  _goalBullet(
                    Icons.auto_awesome_rounded,
                    context.tr(
                      'Niacinamide + Hydrators (Hyaluronic / Ceramides): Smooths texture & boosts glass-skin glow.',
                      'Niacinamide + Hidrasi (Hyaluronic / Ceramide): Melicinkan tekstur & menyerikan tona kusam.',
                    ),
                  ),
                  _goalBullet(
                    Icons.shield_outlined,
                    isTeen
                        ? context.tr(
                            'Teen-Safe (<18): Keep it gentle — no Retinol needed to maintain smooth youthful skin!',
                            'Selamat Remaja (<18): Kekalkan rutin lembut — tidak perlu Retinol untuk kulit anjal!',
                          )
                        : context.tr(
                            'Night Collagen Support: Peptides or gentle beginner Retinol (2–3×/wk) keep skin firm & youthful.',
                            'Sokongan Kolagen Malam: Peptida atau Retinol lembut (2–3×/minggu) mengekalkan ketegangan kulit.',
                          ),
                  ),
                ],
              ),
            ),
          ),

          // RECOMMENDED STARTER PICKS FROM WATSONS CATALOG
          if (_starterPicks.isNotEmpty) ...[
            const SizedBox(height: 16),
            SectionHeader(
              title: context.tr(
                'Start Your 5-Year Plan (Watsons MY)',
                'Mulakan Pelan 5 Tahun Anda (Watsons MY)',
              ),
            ),
            ..._starterPicks.map(
              (p) => SoftCard(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProductDetailScreen(
                        product: p,
                        skinType: widget.skinType,
                        sensitivity: _answers?['sensitivity']?.toString(),
                      ),
                    ),
                  );
                },
                child: Row(
                  children: [
                    ProductThumb(
                      category: p.category,
                      imageUrl: p.imageUrl,
                      size: 54,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.brand.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.roseDeep,
                            ),
                          ),
                          Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            p.priceRM != null
                                ? 'RM ${p.priceRM!.toStringAsFixed(2)} • ${p.matchPercent}% match'
                                : '${p.matchPercent}% match',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppTheme.muted),
                  ],
                ),
              ),
            ),
          ],

          if (widget.onExploreProducts != null) ...[
            const SizedBox(height: 8),
            GradientButton(
              label: context.tr(
                'Explore All Matched Products →',
                'Lihat Semua Produk Padan →',
              ),
              icon: Icons.shopping_bag_rounded,
              onPressed: () {
                Navigator.pop(context);
                widget.onExploreProducts!();
              },
            ),
          ],

          const SizedBox(height: 16),
          Text(
            context.tr(
              'Educational AI Cosmetic Projection: Visualises projected texture smoothing, brightness, and UV protection benefits of a consistent skincare routine. 100% processed locally on your device (never uploaded). Individual real-world results vary.',
              'Unjuran Kosmetik Visual AI (Pendidikan): Menggambarkan potensi kulit lebih licin, cerah dan terlindung UV dengan rutin skincare konsisten. 100% diproses pada peranti anda (tidak dimuat naik). Hasil sebenar berbeza bagi setiap individu.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11.2,
              color: AppTheme.muted,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoPhotoPrompt(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
      child: Column(
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppTheme.softGradient,
            ),
            child: const Icon(
              Icons.face_retouching_natural_rounded,
              size: 38,
              color: AppTheme.plum,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            context.tr(
              'Snap or Upload a Selfie First',
              'Tangkap atau Muat Naik Swafoto Dahulu',
            ),
            textAlign: TextAlign.center,
            style: AppTheme.display(20, color: AppTheme.plum),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'We\'ll project how your skin can look smoother, brighter, and up to 5 years younger with a consistent SkinAI routine — 100% privately on your device.',
              'Kami akan tunjukkan simulasi kulit anda menjadi lebih licin, cerah dan kelihatan 5 tahun lebih muda dengan rutin SkinAI — 100% peribadi pada peranti anda.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: AppTheme.muted, height: 1.45),
          ),
          const SizedBox(height: 18),
          GradientButton(
            height: 48,
            label: context.tr('Take Selfie Now', 'Ambil Swafoto Sekarang'),
            icon: Icons.camera_alt_rounded,
            onPressed: () => _pickPhoto(ImageSource.camera),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _pickPhoto(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_rounded, size: 18),
              label: Text(
                context.tr('Upload Face Photo from Gallery', 'Muat Naik Foto dari Galeri'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSplitComparisonViewport(
    BuildContext context,
    SkinForecastImages sim,
  ) {
    final aspect = (sim.width / sim.height).clamp(0.68, 1.15);
    final futureBytes =
        _showNoRoutine ? sim.noRoutine5YearBytes : sim.routine5YearBytes;
    final futureOpacity = _showNoRoutine ? 1.0 : _milestoneIntensity;

    return LayoutBuilder(
      builder: (context, constraints) {
        final boxW = constraints.maxWidth;
        final boxH = (boxW / aspect).clamp(280.0, 430.0);
        final splitX = boxW * _splitFraction;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (details) {
            setState(() {
              _splitFraction = (details.localPosition.dx / boxW).clamp(0.06, 0.94);
            });
          },
          onTapDown: (details) {
            setState(() {
              _splitFraction = (details.localPosition.dx / boxW).clamp(0.06, 0.94);
            });
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: SizedBox(
              width: boxW,
              height: boxH,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // BASE LAYER (RIGHT SIDE): FUTURE SKIN PROJECTION
                  Image.memory(
                    sim.todayBytes,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                  Opacity(
                    opacity: futureOpacity,
                    child: Image.memory(
                      futureBytes,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                  ),

                  // TOP CLIPPED LAYER (LEFT SIDE): TODAY (BEFORE)
                  ClipRect(
                    clipper: _LeftSplitClipper(_splitFraction),
                    child: Image.memory(
                      sim.todayBytes,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                  ),

                  // DIVIDER LINE + DRAG HANDLE
                  Positioned(
                    left: splitX - 1.5,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: 3,
                      color: Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                  Positioned(
                    left: splitX - 20,
                    top: boxH / 2 - 20,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: AppTheme.heroGradient,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: AppTheme.softShadow,
                      ),
                      child: const Icon(
                        Icons.compare_arrows_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),

                  // TOP LABELS
                  Positioned(
                    left: 12,
                    top: 12,
                    child: _overlayPill(
                      context.tr('TODAY', 'HARI INI'),
                      Colors.black.withValues(alpha: 0.58),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    top: 12,
                    child: _overlayPill(
                      _milestoneLabel(context),
                      _showNoRoutine
                          ? AppTheme.warning.withValues(alpha: 0.92)
                          : AppTheme.plum.withValues(alpha: 0.88),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _overlayPill(String text, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _scenarioToggle({
    required String label,
    required bool active,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? accent : AppTheme.cream,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? accent : AppTheme.line),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.8,
            fontWeight: FontWeight.w800,
            color: active ? Colors.white : AppTheme.ink,
          ),
        ),
      ),
    );
  }

  Widget _milestoneChip(
    BuildContext context, {
    required int index,
    required String label,
  }) {
    final active = _milestoneIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _milestoneIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppTheme.plum.withValues(alpha: 0.14) : AppTheme.cream,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? AppTheme.plum : AppTheme.line,
              width: active ? 1.5 : 1.0,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: active ? AppTheme.plum : AppTheme.muted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _goalBullet(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.plum),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12.8,
                color: AppTheme.ink,
                height: 1.42,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeftSplitClipper extends CustomClipper<Rect> {
  final double fraction;
  const _LeftSplitClipper(this.fraction);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(covariant _LeftSplitClipper oldClipper) =>
      oldClipper.fraction != fraction;
}
