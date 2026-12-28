import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/profile_unlock_gate.dart';
import '../../models/product.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/product_data_service.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/recommendation_service.dart';
import '../../services/scan_history_storage.dart';
import '../../services/skin_future_simulator.dart';
import '../product/product_detail_screen.dart';

/// Interactive "Routine Impact Preview (5-Year Visual Illustration)" Screen.
/// Locked behind ProfileUnlockGate until user completes Quiz + Face Scan.
/// Clearly framed as a non-clinical visual illustration (not an accuracy metric).
class SkinFutureForecastScreen extends StatefulWidget {
  final Uint8List? initialImageBytes;
  final String skinType;
  final double? confidence;
  final VoidCallback? onExploreProducts;
  final VoidCallback? onStartQuiz;
  final VoidCallback? onStartScan;

  const SkinFutureForecastScreen({
    super.key,
    this.initialImageBytes,
    required this.skinType,
    this.confidence,
    this.onExploreProducts,
    this.onStartQuiz,
    this.onStartScan,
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
  bool _checkingGate = true;
  bool _quizDone = false;
  bool _scanDone = false;

  static const Color _pine = Color(0xFF1C3A23);
  static const Color _inkDeep = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);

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
    final scans = await ScanHistoryStorage().getScans();
    final products = await ProductDataService().loadProducts();

    final ranked = RecommendationService.recommendProducts(
      products: products,
      answers: {
        ...?answers,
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
      _quizDone = answers != null;
      _scanDone = scans.isNotEmpty || _sourceBytes != null;
      _checkingGate = false;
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
      return context.tr('+5 yrs (No SPF)', '+5 thn (Tiada SPF)');
    }
    switch (_milestoneIndex) {
      case 0:
        return context.tr('+6 months', '+6 bulan');
      case 1:
        return context.tr('+2 years', '+2 tahun');
      default:
        return context.tr('+5 years', '+5 tahun');
    }
  }

  @override
  Widget build(BuildContext context) {
    final metrics = SkinFutureSimulator.metricsForSkinType(widget.skinType);
    final style = SkinTypeStyle.of(widget.skinType);
    final isTeen = _guest?.isTeenOrChild == true;

    final isUnlocked = _quizDone && _scanDone;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          child: !_checkingGate && !isUnlocked
              ? Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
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
                              context.tr('Routine Preview', 'Pratonton Rutin'),
                              style: AppTheme.editorial(24, color: _inkDeep),
                            ),
                          ),
                          const LanguageToggle(),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ProfileUnlockGate(
                        icon: Icons.auto_fix_high_rounded,
                        titleEn: '5-Year Routine Impact Preview',
                        titleMs: 'Pratonton Kesan Rutin 5 Tahun',
                        previewEn:
                            'See a visual illustration comparing consistent daily skincare & SPF against skipping protection over 5 years — personalised using your face photo and skin profile.',
                        previewMs:
                            'Lihat ilustrasi visual membandingkan penjagaan harian & SPF yang konsisten berbanding mengabaikannya dalam 5 tahun — disesuaikan dengan wajah dan profil kulit anda.',
                        highlights: const [
                          (
                            en: 'Interactive Before / After slider across +6 months, +2 years, and +5 years',
                            ms: 'Gelangsar Sebelum / Selepas interaktif bagi +6 bulan, +2 tahun, dan +5 tahun',
                          ),
                          (
                            en: 'Compares Consistent Routine vs. Skipping Daily SPF',
                            ms: 'Membandingkan Rutin Konsisten lawan Mengabaikan SPF Harian',
                          ),
                          (
                            en: '100% on-device visual illustration (never uploads your selfie)',
                            ms: 'Ilustrasi visual 100% dalam peranti (swafoto tidak pernah dimuat naik)',
                          ),
                        ],
                        quizDone: _quizDone,
                        scanDone: _scanDone,
                        requireFaceScan: true,
                        onStartQuiz: widget.onStartQuiz,
                        onStartScan: widget.onStartScan,
                      ),
                    ),
                  ],
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
                  children: [
                    // FROSTED EDITORIAL HEADER
                    Row(
                      children: [
                        GlassCircleButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          size: 38,
                          onTap: () => Navigator.maybePop(context),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            context.tr('Routine Preview', 'Pratonton Rutin'),
                            style: AppTheme.editorial(24, color: _inkDeep),
                          ),
                        ),
                        const LanguageToggle(),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // FOCAL EMERALD ROUTINE PREVIEW HERO (NON-CLINICAL SAFE WORDING)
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
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.auto_fix_high_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.tr(
                                          'Visual illustration only · Non-clinical',
                                          'Ilustrasi visual sahaja · Bukan klinikal',
                                        ),
                                        style: const TextStyle(
                                          color: Color(0xFFE5DAC0),
                                          fontSize: 11.4,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        context.tr(
                                          '5-Year Routine Impact',
                                          'Kesan Rutin 5 Tahun',
                                        ),
                                        style: AppTheme.editorial(
                                          20,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              context.tr(
                                'If you stay consistent with the right skincare routine for your skin, this visual preview illustrates how healthier, calmer skin could look over 5 years — compared with skipping daily care & SPF.',
                                'Jika anda konsisten menggunakan rutin yang sesuai dengan kulit anda, pratonton visual ini menggambarkan bagaimana kulit yang lebih sekata dan terjaga boleh kelihatan dalam 5 tahun — berbanding jika mengabaikan penjagaan harian & SPF.',
                              ),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.84),
                                fontSize: 12.2,
                                height: 1.44,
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
                child: LiquidGlassBox(
                  radius: 26,
                  blurSigma: 26,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_sourceBytes == null)
                        _buildNoPhotoPrompt(context)
                      else if (_isGenerating)
                        SizedBox(
                          height: 310,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(color: _pine),
                                const SizedBox(height: 16),
                                Text(
                                  context.tr(
                                    'Generating on-device 5-year projection...',
                                    'Menjana unjuran 5 tahun pada peranti...',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: _inkDeep,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  context.tr(
                                    'Smoothing texture · Lifting dullness · Preserving eye clarity',
                                    'Menghaluskan tekstur · Mencerahkan kusam · Mengekalkan kejelasan mata',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: _mutedOlive,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (_error != null)
                        EmptyState(
                          icon: Icons.error_outline,
                          title: context.tr(
                            'Simulation error',
                            'Ralat simulasi',
                          ),
                          message: _error!,
                          actionLabel: context.tr(
                            'Upload another photo',
                            'Muat naik foto lain',
                          ),
                          onAction: () => _pickPhoto(ImageSource.gallery),
                        )
                      else if (_sim != null) ...[
                        // SCENARIO TOGGLE: WITH ROUTINE vs WITHOUT SPF
                        Row(
                          children: [
                            Expanded(
                              child: _scenarioToggle(
                                icon: Icons.spa_outlined,
                                label: context.tr(
                                  'With routine',
                                  'Dengan rutin',
                                ),
                                active: !_showNoRoutine,
                                accent: _pine,
                                onTap: () =>
                                    setState(() => _showNoRoutine = false),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _scenarioToggle(
                                icon: Icons.wb_sunny_outlined,
                                label: context.tr(
                                  'Without SPF',
                                  'Tanpa SPF',
                                ),
                                active: _showNoRoutine,
                                accent: AppTheme.warning,
                                onTap: () =>
                                    setState(() => _showNoRoutine = true),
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
                                label: context.tr('5 Years', '5 Tahun'),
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
                              color: _mutedOlive,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'Drag left or right to compare today vs future.',
                                  'Leret kiri atau kanan untuk bandingkan hari ini dan masa depan.',
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: _mutedOlive,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => _pickPhoto(ImageSource.gallery),
                              icon: const Icon(
                                Icons.photo_camera_front_rounded,
                                size: 15,
                                color: _pine,
                              ),
                              label: Text(
                                context.tr('Change', 'Tukar'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _pine,
                                ),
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
                child: LiquidGlassBox(
                  radius: 24,
                  blurSigma: 26,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.tr(
                                'Projected 5-year metrics',
                                'Unjuran metrik 5 tahun',
                              ),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: _inkDeep,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: style.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              context.tr(
                                '${style.en} skin',
                                'Kulit ${style.ms}',
                              ),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: style.color,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _showNoRoutine
                            ? context.tr(
                                'Skipping daily SPF 50+ and moisturiser accelerates UV dullness, enlarged pores, and premature fine lines.',
                                'Mengabaikan SPF 50+ dan pelembap harian mempercepatkan kulit kusam, pori jelas, dan garis halus pramatang.',
                              )
                            : context.tr(
                                'With consistent cleansing, barrier moisturising, and daily SPF 50+, skin looks smoother, brighter, and firmer over time.',
                                'Dengan pembersihan, pelembap barrier, dan SPF 50+ konsisten, kulit kelihatan lebih licin, cerah sekata, dan tegang dari masa ke masa.',
                              ),
                        style: const TextStyle(
                          fontSize: 12.4,
                          color: _mutedOlive,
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
                                        color: _inkDeep,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    _showNoRoutine
                                        ? '$targetVal% (-11%)'
                                        : '$targetVal% · ${context.tr(m.gainLabelEn, m.gainLabelMs)}',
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
                                  builder: (_, v, _) =>
                                      LinearProgressIndicator(
                                    value: v,
                                    minHeight: 8.5,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.6),
                                    valueColor: AlwaysStoppedAnimation(
                                      _showNoRoutine ? AppTheme.warning : _pine,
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

              // HOW TO ACHIEVE THIS GOAL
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
                          'Key habits behind this projection',
                          'Amalan utama untuk hasil ini',
                        ),
                        style: const TextStyle(
                          fontSize: 15.2,
                          fontWeight: FontWeight.w800,
                          color: _inkDeep,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _goalBullet(
                        Icons.wb_sunny_outlined,
                        context.tr(
                          'Daily SPF 50+ PA++++: helps prevent premature photo-aging and uneven dark spots.',
                          'SPF 50+ PA++++ harian: membantu mencegah penuaan pramatang dan bintik gelap.',
                        ),
                      ),
                      _goalBullet(
                        Icons.water_drop_outlined,
                        context.tr(
                          'Niacinamide + hydrators (Hyaluronic / Ceramides): supports smoother texture and barrier comfort.',
                          'Niacinamide + hidrasi (Hyaluronic / Ceramide): menyokong tekstur licin dan kesihatan lapisan kulit.',
                        ),
                      ),
                      _goalBullet(
                        Icons.shield_outlined,
                        isTeen
                            ? context.tr(
                                'Teen-safe (<18): keep it gentle; no Retinol needed to maintain healthy skin.',
                                'Selamat remaja (<18): kekalkan rutin lembut; tidak perlu Retinol untuk kulit sihat.',
                              )
                            : context.tr(
                                'Night collagen support: peptides or gentle beginner Retinol (2–3x/wk) help maintain firmness.',
                                'Sokongan kolagen malam: peptida atau Retinol lembut (2–3x/minggu) membantu mengekalkan ketegangan kulit.',
                              ),
                      ),
                    ],
                  ),
                ),
              ),

              // RECOMMENDED STARTER PICKS FROM WATSONS CATALOG
              if (_starterPicks.isNotEmpty) ...[
                const SizedBox(height: 18),
                SectionHeader(
                  title: context.tr(
                    'Starter picks (Watsons MY)',
                    'Pilihan permulaan (Watsons MY)',
                  ),
                ),
                ..._starterPicks.map(
                  (p) => Pressable(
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
                    child: LiquidGlassBox(
                      radius: 22,
                      blurSigma: 24,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(13),
                      child: Row(
                        children: [
                          ProductThumb(
                            category: p.category,
                            imageUrl: p.imageUrl,
                            size: 54,
                            radius: 14,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.brand.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.7,
                                    color: _mutedOlive,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                    color: _inkDeep,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  p.priceRM != null
                                      ? 'RM ${p.priceRM!.toStringAsFixed(2)} · ${p.matchPercent}% match'
                                      : '${p.matchPercent}% match',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF254D2E),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: _mutedOlive,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],

              if (widget.onExploreProducts != null) ...[
                const SizedBox(height: 8),
                Pressable(
                  onTap: () {
                    Navigator.pop(context);
                    widget.onExploreProducts!();
                  },
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: _pine,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: AppTheme.glowShadow,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.shopping_bag_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          context.tr(
                            'Explore matched products',
                            'Lihat produk padan',
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  context.tr(
                    'Educational cosmetic projection processed locally on your device (never uploaded). Individual real-world results vary.',
                    'Unjuran kosmetik pendidikan ini diproses pada peranti anda (tidak dimuat naik). Hasil sebenar berbeza bagi setiap individu.',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.2,
                    color: _mutedOlive,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoPhotoPrompt(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 10),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.72),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.92),
              ),
            ),
            child: const Icon(
              Icons.face_retouching_natural_rounded,
              size: 34,
              color: _pine,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            context.tr(
              'Take or upload a selfie first',
              'Ambil atau muat naik swafoto dahulu',
            ),
            textAlign: TextAlign.center,
            style: AppTheme.editorial(21, color: _inkDeep),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'Preview projected texture and tone changes with a consistent routine, processed privately on your device.',
              'Lihat unjuran perubahan tekstur dan tona dengan rutin konsisten, diproses secara peribadi pada peranti anda.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.8,
              color: _mutedOlive,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Pressable(
            onTap: () => _pickPhoto(ImageSource.camera),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: _pine,
                borderRadius: BorderRadius.circular(999),
                boxShadow: AppTheme.glowShadow,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.camera_alt_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    context.tr('Take selfie', 'Ambil swafoto'),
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
          const SizedBox(height: 10),
          Pressable(
            onTap: () => _pickPhoto(ImageSource.gallery),
            child: LiquidGlassBox(
              radius: 999,
              blurSigma: 22,
              child: SizedBox(
                height: 46,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.photo_library_rounded,
                      size: 17,
                      color: _pine,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      context.tr(
                        'Upload from gallery',
                        'Muat naik dari galeri',
                      ),
                      style: const TextStyle(
                        fontSize: 13.2,
                        fontWeight: FontWeight.w700,
                        color: _inkDeep,
                      ),
                    ),
                  ],
                ),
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
              _splitFraction =
                  (details.localPosition.dx / boxW).clamp(0.06, 0.94);
            });
          },
          onTapDown: (details) {
            setState(() {
              _splitFraction =
                  (details.localPosition.dx / boxW).clamp(0.06, 0.94);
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
                        color: _pine,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.4),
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
                      context.tr('Today', 'Hari ini'),
                      Colors.black.withValues(alpha: 0.54),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    top: 12,
                    child: _overlayPill(
                      _milestoneLabel(context),
                      _showNoRoutine
                          ? AppTheme.warning.withValues(alpha: 0.90)
                          : _pine.withValues(alpha: 0.88),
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
        border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.2,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _scenarioToggle({
    required IconData icon,
    required String label,
    required bool active,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Pressable(
      onTap: onTap,
      child: active
          ? Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 15, color: Colors.white),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : LiquidGlassBox(
              radius: 999,
              blurSigma: 20,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: SizedBox(
                height: 40,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 15, color: _mutedOlive),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w600,
                          color: _inkDeep,
                        ),
                      ),
                    ),
                  ],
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
      child: Pressable(
        onTap: () => setState(() => _milestoneIndex = index),
        child: active
            ? Container(
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _pine,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              )
            : LiquidGlassBox(
                radius: 999,
                blurSigma: 20,
                child: SizedBox(
                  height: 36,
                  child: Center(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _inkDeep,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _goalBullet(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.65),
            ),
            child: Icon(icon, size: 15, color: _pine),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 12.6,
                  color: _inkDeep,
                  height: 1.42,
                ),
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
