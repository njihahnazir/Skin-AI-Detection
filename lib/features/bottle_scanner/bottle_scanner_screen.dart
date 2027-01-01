import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/profile_unlock_gate.dart';
import '../../models/product.dart';
import '../../services/bottle_match_helper.dart';
import '../../services/bottle_ocr_service.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/ingredient_analyzer.dart';
import '../../services/product_data_service.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/scan_history_storage.dart';
import '../product/product_detail_screen.dart';
import '../questionnaire/questionnaire_data.dart';

/// Smart Dual-Mode Bottle Scanner (Web Tesseract.js + Android ML Kit OCR):
/// - Locked behind ProfileUnlockGate until user completes their Skin Quiz so
///   every warning is tailored to their actual skin profile & triggers.
/// - Scans FRONT of bottle -> fuzzy matches active 1,162+ catalogue (RM price,
///   full INCI & 1-tap ProductDetailScreen).
/// - Scans BACK of bottle ("Ingredients:") -> works for ANY bottle worldwide!
/// - Supports custom Personal Avoid / Allergies (`+ Add`), proactive photo tips,
///   brightness/blur quality check, honest Retake recovery, safer alternatives,
///   and non-overclaiming Patch Test reminder.
class BottleScannerScreen extends StatefulWidget {
  final VoidCallback? onStartQuiz;
  final VoidCallback? onStartScan;

  const BottleScannerScreen({
    super.key,
    this.onStartQuiz,
    this.onStartScan,
  });

  @override
  State<BottleScannerScreen> createState() => _BottleScannerScreenState();
}

class _BottleScannerScreenState extends State<BottleScannerScreen> {
  final BottleOcrService _ocr = BottleOcrService();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _inciController = TextEditingController();
  final TextEditingController _avoidInputCtrl = TextEditingController();

  bool _loadingProfile = true;
  bool _quizDone = false;
  bool _scanDone = false;
  bool _isScanning = false;

  Uint8List? _capturedBytes;
  BottleImageQuality? _qualityCheck;
  BottleMatchOutcome? _matchOutcome;
  String? _errorNotice;

  String? _skinType;
  String? _sensitivity;
  List<String> _avoidList = [];
  GuestProfile? _guest;
  List<Product> _catalogue = const [];
  String _retailerName = 'Watsons Malaysia';

  IngredientReport? _report;
  List<Product> _saferAlternatives = const [];

  static const Color _pine = Color(0xFF1C3A23);
  static const Color _forest = Color(0xFF254D2E);
  static const Color _inkDeep = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);

  static const List<({String nameEn, String nameMs, String inci})>
      _sampleBottles = [
    (
      nameEn: 'Gentle Ceramide Cleanser',
      nameMs: 'Pencuci Lembut Ceramide',
      inci:
          'Ingredients: Water, Glycerin, Cocamidopropyl Betaine, Niacinamide, Ceramide NP, Ceramide AP, Panthenol, Sodium Hyaluronate, Allantoin, Tocopherol, Phenoxyethanol.',
    ),
    (
      nameEn: 'Retinol + AHA Night Serum',
      nameMs: 'Serum Malam Retinol + AHA',
      inci:
          'Ingredients: Aqua, Propanediol, Alcohol Denat., Glycolic Acid, Retinol, Parfum, Limonene, Linalool, Tocopheryl Acetate, Phenoxyethanol.',
    ),
    (
      nameEn: 'Calming Centella Gel SPF50',
      nameMs: 'Gel Penenang Centella SPF50',
      inci:
          'Ingredients: Water, Butylene Glycol, Ethylhexyl Triazone, Centella Asiatica Extract, Madecassoside, Niacinamide, Sodium Hyaluronate, Squalane, Panthenol, Glycerin.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  Future<void> _loadContext() async {
    final answers = await QuestionnaireStorage.loadAnswers();
    final guest = await GuestProfileStorage.load();
    final scans = await ScanHistoryStorage().getScans();
    final catalogService = ProductDataService();
    final products = await catalogService.loadProducts();
    final info = await catalogService.getActiveCatalogueInfo();

    if (!mounted) return;
    final avoid = <String>[];
    final rawAvoid = answers?['avoidIngredients'];
    if (rawAvoid is List) {
      for (final e in rawAvoid) {
        final s = e.toString().trim();
        if (s.isNotEmpty && s.toLowerCase() != 'none') avoid.add(s);
      }
    }

    setState(() {
      _quizDone = answers != null;
      _scanDone = scans.isNotEmpty;
      _skinType = answers?['skinType']?.toString();
      _sensitivity = answers?['sensitivity']?.toString();
      _avoidList = avoid;
      _guest = guest;
      _catalogue = products;
      _retailerName = info.retailerName;
      _loadingProfile = false;
    });
  }

  @override
  void dispose() {
    _ocr.dispose();
    _inciController.dispose();
    _avoidInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAvoidList() async {
    final answers = await QuestionnaireStorage.loadAnswers();
    if (answers == null) return;
    final updated = Map<String, dynamic>.from(answers);
    updated['avoidIngredients'] = List<String>.from(_avoidList);
    await QuestionnaireStorage.saveAnswers(updated);
  }

  Future<void> _addPersonalAvoid(String raw) async {
    final clean = raw.trim();
    if (clean.length < 2) return;
    if (_avoidList.any((e) => e.toLowerCase() == clean.toLowerCase())) {
      _avoidInputCtrl.clear();
      return;
    }
    setState(() {
      _avoidList = [..._avoidList, clean];
    });
    _avoidInputCtrl.clear();
    await _saveAvoidList();
    if (_inciController.text.trim().isNotEmpty && _report != null) {
      _analyzeText(silent: true);
    }
  }

  Future<void> _removePersonalAvoid(String item) async {
    setState(() {
      _avoidList = _avoidList.where((e) => e != item).toList();
    });
    await _saveAvoidList();
    _rerunActiveAnalysis();
  }

  Future<void> _toggleFoodAllergy(String value) async {
    HapticFeedback.selectionClick();
    final exists = _avoidList.any((e) => e.toLowerCase() == value.toLowerCase());
    setState(() {
      if (exists) {
        _avoidList =
            _avoidList.where((e) => e.toLowerCase() != value.toLowerCase()).toList();
      } else {
        _avoidList = [..._avoidList, value];
      }
    });
    await _saveAvoidList();
    _rerunActiveAnalysis();
  }

  void _rerunActiveAnalysis() {
    if (_inciController.text.trim().isNotEmpty && _report != null) {
      _analyzeText(silent: true);
    } else if (_matchOutcome?.mode == BottleScanMode.catalogueMatch &&
        (_matchOutcome?.matchedProducts.isNotEmpty ?? false)) {
      final top = _matchOutcome!.matchedProducts.first;
      if (top.ingredients.isNotEmpty) {
        final rep = IngredientAnalyzer.analyze(
          top,
          skinType: _skinType,
          sensitivity: _sensitivity,
          avoidList: _avoidList,
          ageGroup: _guest?.ageGroup,
        );
        final hasHigh =
            rep.watchOuts.any((w) => w.severity == WatchOutSeverity.high);
        setState(() {
          _report = rep;
          _saferAlternatives = hasHigh
              ? BottleMatchHelper.findSaferAlternatives(
                  catalogue: _catalogue,
                  skinType: _skinType,
                  sensitivity: _sensitivity,
                  avoidList: _avoidList,
                  ageGroup: _guest?.ageGroup,
                  preferredCategory: top.category,
                )
              : const [];
        });
      }
    }
  }

  Future<void> _captureLabel(ImageSource source) async {
    try {
      setState(() {
        _isScanning = true;
        _errorNotice = null;
        _matchOutcome = null;
        _report = null;
        _saferAlternatives = const [];
      });

      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 1800,
      );
      if (picked == null) {
        if (mounted) setState(() => _isScanning = false);
        return;
      }

      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _capturedBytes = bytes;
      });

      // Run real on-device OCR + fast quality check (native <canvas> on Web to avoid
      // freezing mobile browsers on 12MP photos; Google ML Kit on Android)
      final ocrRes = await _ocr.extractWithQuality(
        filePath: picked.path,
        imageBytes: bytes,
      );

      if (!mounted) return;
      if (ocrRes.quality != null) {
        setState(() {
          _qualityCheck = ocrRes.quality;
        });
      }
      if (ocrRes.error != null && ocrRes.error!.isNotEmpty && ocrRes.text.isEmpty) {
        setState(() {
          _isScanning = false;
          _errorNotice = ocrRes.error;
        });
        return;
      }

      final extracted = ocrRes.text;
      final outcome = BottleMatchHelper.classifyAndMatch(extracted, _catalogue);

      setState(() {
        _isScanning = false;
        _matchOutcome = outcome;
      });

      if (outcome.mode == BottleScanMode.inciList) {
        _inciController.text = extracted;
        _analyzeText(silent: true);
      } else if (outcome.mode == BottleScanMode.catalogueMatch &&
          outcome.matchedProducts.isNotEmpty) {
        // Also run IngredientAnalyzer on the top matched catalogue product
        final top = outcome.matchedProducts.first;
        if (top.ingredients.isNotEmpty) {
          final rep = IngredientAnalyzer.analyze(
            top,
            skinType: _skinType,
            sensitivity: _sensitivity,
            avoidList: _avoidList,
            ageGroup: _guest?.ageGroup,
          );
          final hasHigh =
              rep.watchOuts.any((w) => w.severity == WatchOutSeverity.high);
          setState(() {
            _report = rep;
            _saferAlternatives = hasHigh
                ? BottleMatchHelper.findSaferAlternatives(
                    catalogue: _catalogue,
                    skinType: _skinType,
                    sensitivity: _sensitivity,
                    avoidList: _avoidList,
                    ageGroup: _guest?.ageGroup,
                    preferredCategory: top.category,
                  )
                : const [];
          });
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _errorNotice = context.tr(
          'Could not read the bottle photo clearly. Please retake in bright lighting or paste the ingredient list below.',
          'Tidak dapat membaca gambar botol dengan jelas. Sila ambil gambar semula di kawasan terang atau tampal senarai ramuan di bawah.',
        );
      });
    }
  }

  void _analyzeText({bool silent = false}) {
    final text = _inciController.text.trim();
    if (text.isEmpty) {
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Scan a bottle or paste an ingredient list first.',
                'Sila imbas botol atau tampal senarai ramuan dahulu.',
              ),
            ),
          ),
        );
      }
      return;
    }

    HapticFeedback.mediumImpact();
    final report = IngredientAnalyzer.analyzeRawInciText(
      text,
      skinType: _skinType,
      sensitivity: _sensitivity,
      avoidList: _avoidList,
      ageGroup: _guest?.ageGroup,
    );

    final hasHigh =
        report.watchOuts.any((w) => w.severity == WatchOutSeverity.high);
    final alts = (hasHigh || report.suitabilityScore < 65)
        ? BottleMatchHelper.findSaferAlternatives(
            catalogue: _catalogue,
            skinType: _skinType,
            sensitivity: _sensitivity,
            avoidList: _avoidList,
            ageGroup: _guest?.ageGroup,
          )
        : const <Product>[];

    setState(() {
      _report = report;
      _saferAlternatives = alts;
      _errorNotice = null;
    });
  }

  void _loadSample(({String nameEn, String nameMs, String inci}) sample) {
    HapticFeedback.selectionClick();
    _inciController.text = sample.inci;
    setState(() {
      _capturedBytes = null;
      _qualityCheck = null;
      _matchOutcome = BottleMatchOutcome(
        mode: BottleScanMode.inciList,
        rawText: sample.inci,
        confidencePercent: 95,
      );
    });
    _analyzeText(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              // FROSTED EDITORIAL HEADER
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
                        context.tr('Bottle Scanner', 'Imbas Botol'),
                        style: AppTheme.editorial(24, color: _inkDeep),
                      ),
                    ),
                    const LanguageToggle(),
                  ],
                ),
              ),

              Expanded(
                child: _loadingProfile
                    ? const Center(
                        child: CircularProgressIndicator(color: _pine),
                      )
                    : !_quizDone
                        ? ProfileUnlockGate(
                            icon: Icons.document_scanner_rounded,
                            titleEn: 'Bottle Label & INCI Scanner',
                            titleMs: 'Pengimbas Label & Ramuan Botol',
                            previewEn:
                                'Snap the front of a bottle to match our catalogue, or snap the back ingredient list of any skincare bottle worldwide to check if it suits your skin.',
                            previewMs:
                                'Imbas depan botol untuk padan dengan katalog kami, atau imbas senarai bahan di belakang mana-mana botol skincare untuk semak kesesuaian pada kulit anda.',
                            highlights: const [
                              (
                                en: 'Flags personal allergies, fragrance, drying alcohol & age (<18) watch-outs',
                                ms: 'Mengesan alergi peribadi, pewangi, alkohol pengering & amaran umur (<18)',
                              ),
                              (
                                en: 'Works for bottles inside or outside our Watsons MY catalogue',
                                ms: 'Berfungsi untuk botol di dalam atau di luar katalog Watsons MY kami',
                              ),
                              (
                                en: 'Suggests gentler alternatives from our catalogue when a bottle clashes',
                                ms: 'Mencadangkan alternatif lebih lembut jika botol mempunyai bahan berisiko',
                              ),
                            ],
                            quizDone: _quizDone,
                            scanDone: _scanDone,
                            requireFaceScan: false,
                            onStartQuiz: widget.onStartQuiz,
                            onStartScan: widget.onStartScan,
                          )
                        : _buildUnlockedScanner(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnlockedScanner(BuildContext context) {
    final report = _report;
    final outcome = _matchOutcome;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
      children: [
        // 1. CLEAR 2-MODE HERO CARD
        FadeSlideIn(
          index: 0,
          child: LiquidGlassBox(
            radius: 28,
            blurSigma: 30,
            gradient: AppTheme.emeraldGlassGradient,
            darkSurface: true,
            shadows: AppTheme.glowShadow,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Check any skincare bottle',
                    'Semak mana-mana botol skincare',
                  ),
                  style: AppTheme.editorial(22, color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr(
                    'Front label matches our ${_catalogue.length}-product $_retailerName catalogue. Back "Ingredients:" list works for any bottle worldwide.',
                    'Label depan memadankan katalog ${_catalogue.length} produk $_retailerName. Senarai "Ingredients:" di belakang berfungsi untuk mana-mana botol di dunia.',
                  ),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 12.4,
                    height: 1.42,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (_skinType != null)
                      _pillWhite(
                        context.tr('Skin: $_skinType', 'Kulit: $_skinType'),
                      ),
                    if (_sensitivity != null)
                      _pillWhite(
                        context.tr(
                          'Sensitivity: $_sensitivity',
                          'Sensitif: $_sensitivity',
                        ),
                      ),
                    if (_guest != null)
                      _pillWhite(
                        context.tr(
                          'Age: ${_guest!.ageShortLabel(false)}',
                          'Umur: ${_guest!.ageShortLabel(true)}',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. PROACTIVE PRE-CAPTURE PHOTO GUIDE (BEFORE TAKING PHOTO!)
        FadeSlideIn(
          index: 1,
          child: LiquidGlassBox(
            radius: 22,
            blurSigma: 24,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Before you snap for accurate reading:',
                    'Sebelum ambil gambar supaya teks jelas dibaca:',
                  ),
                  style: const TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w700,
                    color: _inkDeep,
                  ),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _guideChip(
                      Icons.wb_sunny_outlined,
                      context.tr('Bright light, no glare', 'Cahaya terang, tiada silau'),
                    ),
                    _guideChip(
                      Icons.center_focus_weak_rounded,
                      context.tr('Hold close & flat', 'Pegang dekat & rata'),
                    ),
                    _guideChip(
                      Icons.flip_rounded,
                      context.tr('Back "Ingredients" for all brands', 'Belakang "Ingredients" semua jenama'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 3. PERSONAL ALLERGIES / CUSTOM AVOID LIST
        FadeSlideIn(
          index: 2,
          child: LiquidGlassBox(
            radius: 22,
            blurSigma: 24,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Personal allergies / ingredients to avoid',
                    'Alergi peribadi / bahan yang mahu dielakkan',
                  ),
                  style: const TextStyle(
                    fontSize: 12.6,
                    fontWeight: FontWeight.w700,
                    color: _inkDeep,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  context.tr(
                    'Tap a food/botanical allergy or add any trigger (e.g. Seafood → PDRN/Fish DNA, Nuts → Almond/Shea, Niacinamide).',
                    'Tekan alahan makanan/tumbuhan atau tambah bahan pencetus (cth. Makanan Laut → DNA Ikan/PDRN, Kacang → Badam/Shea, Niacinamide).',
                  ),
                  style: const TextStyle(
                    fontSize: 11.4,
                    color: _mutedOlive,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: QuestionnaireData.foodAllergyOptions.map((opt) {
                    final active = _avoidList.any(
                      (e) => e.toLowerCase() == opt.value.toLowerCase(),
                    );
                    return Pressable(
                      onTap: () => _toggleFoodAllergy(opt.value),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppTheme.danger
                              : Colors.white.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: active
                                ? AppTheme.danger
                                : _pine.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Text(
                          context.tr(opt.en, opt.ms),
                          style: TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : _inkDeep,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                if (_avoidList.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _avoidList
                        .map(
                          (item) => Container(
                            padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
                            decoration: BoxDecoration(
                              color: AppTheme.danger.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.danger,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () => _removePersonalAvoid(item),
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
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _avoidInputCtrl,
                        textInputAction: TextInputAction.done,
                        onSubmitted: _addPersonalAvoid,
                        style: const TextStyle(fontSize: 12.6, color: _inkDeep),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          hintText: context.tr(
                            'e.g. Niacinamide, Parfum, Snail...',
                            'cth. Niacinamide, Parfum, Snail...',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Pressable(
                      onTap: () => _addPersonalAvoid(_avoidInputCtrl.text),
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
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 4. CAMERA / GALLERY PRIMARY BUTTONS
        Row(
          children: [
            Expanded(
              child: Pressable(
                onTap: _isScanning
                    ? null
                    : () => _captureLabel(ImageSource.camera),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: _isScanning ? 0.55 : 1.0,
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
                          size: 18,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          context.tr('Take photo', 'Ambil gambar'),
                          style: const TextStyle(
                            fontSize: 13.4,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Pressable(
                onTap: _isScanning
                    ? null
                    : () => _captureLabel(ImageSource.gallery),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: _isScanning ? 0.55 : 1.0,
                  child: LiquidGlassBox(
                    radius: 999,
                    blurSigma: 22,
                    child: SizedBox(
                      height: 48,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.photo_library_rounded,
                            size: 18,
                            color: _pine,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            context.tr('From gallery', 'Dari galeri'),
                            style: const TextStyle(
                              fontSize: 13.4,
                              fontWeight: FontWeight.w700,
                              color: _inkDeep,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        // 5. CAPTURED PHOTO PREVIEW + LIVE OCR PROGRESS
        if (_capturedBytes != null) ...[
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.85),
                width: 1.4,
              ),
              boxShadow: AppTheme.softShadow,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(23),
              child: Image.memory(
                _capturedBytes!,
                height: 170,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ],

        if (_isScanning) ...[
          const SizedBox(height: 14),
          LiquidGlassBox(
            radius: 22,
            blurSigma: 24,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: _pine,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.tr(
                      'Reading text from your bottle on-device...',
                      'Sedang membaca teks pada botol secara tempatan...',
                    ),
                    style: const TextStyle(
                      fontSize: 12.8,
                      fontWeight: FontWeight.w600,
                      color: _inkDeep,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // 6. SPECIFIC OUTCOME HANDLING (PATH A / B / C / D — ZERO FAKE OUTPUT!)
        if (!_isScanning && _errorNotice != null) ...[
          const SizedBox(height: 14),
          _buildRetakeCard(
            context,
            title: context.tr(
              'Unable to read bottle text',
              'Gagal membaca teks botol',
            ),
            message: _errorNotice!,
          ),
        ] else if (!_isScanning && outcome != null) ...[
          if (outcome.mode == BottleScanMode.unreadable) ...[
            const SizedBox(height: 14),
            _buildRetakeCard(
              context,
              title: context.tr(
                'Text not clear enough to read',
                'Teks tidak cukup jelas untuk dibaca',
              ),
              message: (_qualityCheck?.hasIssue == true)
                  ? context.tr(
                      _qualityCheck!.adviceEn(),
                      _qualityCheck!.adviceMs(),
                    )
                  : context.tr(
                      'No readable product name or INCI ingredients were detected. Hold closer in bright light without flash glare, or paste the ingredients below.',
                      'Tiada nama produk atau senarai ramuan INCI yang jelas dikesan. Pegang lebih dekat dalam cahaya terang tanpa silau, atau tampal senarai ramuan di bawah.',
                    ),
            ),
          ] else if (outcome.mode == BottleScanMode.outsideCatalogueFront) ...[
            const SizedBox(height: 14),
            LiquidGlassBox(
              radius: 24,
              blurSigma: 26,
              padding: const EdgeInsets.all(16),
              border: Border.all(
                color: AppTheme.warning.withValues(alpha: 0.48),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.flip_camera_android_rounded,
                        color: AppTheme.warning,
                        size: 22,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Bottle not in $_retailerName catalogue',
                            'Botol tiada dalam katalog $_retailerName',
                          ),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: _inkDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr(
                      'We read the front label, but this product isn\'t listed in our ${_catalogue.length}-item catalogue yet. Flip the bottle and snap the back "Ingredients:" list so Skin Atelier can still check every ingredient for your skin.',
                      'Kami berjaya membaca label depan, tetapi produk ini belum tersenarai dalam katalog ${_catalogue.length} produk kami. Pusingkan botol dan imbas senarai "Ingredients:" di belakang supaya Skin Atelier tetap dapat menyemak setiap ramuan untuk kulit anda.',
                    ),
                    style: const TextStyle(
                      fontSize: 12.4,
                      color: _mutedOlive,
                      height: 1.42,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Pressable(
                    onTap: () => _captureLabel(ImageSource.camera),
                    child: Container(
                      height: 44,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: _pine,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.document_scanner_rounded,
                            size: 17,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            context.tr(
                              'Scan back "Ingredients" label',
                              'Imbas label "Ingredients" belakang',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (outcome.mode == BottleScanMode.catalogueMatch &&
              outcome.matchedProducts.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildMatchedProductsCard(context, outcome.matchedProducts),
          ],
        ],

        // 7. INGREDIENT SAFETY REPORT (WHEN READABLE!)
        if (report != null) ...[
          const SizedBox(height: 16),
          _buildReportSection(context, report),
        ],

        // 8. SAFER ALTERNATIVES FROM ACTIVE CATALOGUE (WHEN RISKY BOTTLE DETECTED)
        if (_saferAlternatives.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildSaferAlternativesCard(context),
        ],

        const SizedBox(height: 18),

        // 9. MANUAL / EDITABLE INCI PASTE BOX
        LiquidGlassBox(
          radius: 24,
          blurSigma: 26,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'Or paste / edit INCI ingredient list',
                  'Atau tampal / sunting senarai ramuan INCI',
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.6,
                  color: _inkDeep,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _inciController,
                maxLines: 4,
                style: const TextStyle(fontSize: 12.8, color: _inkDeep),
                decoration: InputDecoration(
                  hintText: context.tr(
                    'e.g. Water, Glycerin, Niacinamide, Ceramide NP, Alcohol Denat., Parfum...',
                    'cth. Water, Glycerin, Niacinamide, Ceramide NP, Alcohol Denat., Parfum...',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Pressable(
                onTap: () => _analyzeText(),
                child: Container(
                  height: 46,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: _pine,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.science_rounded,
                        size: 17,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        context.tr('Analyse ingredients', 'Analisis ramuan'),
                        style: const TextStyle(
                          fontSize: 13.4,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // 10. DECLUTTERED DEMO SAMPLES AT BOTTOM (HIDDEN ONCE USER UPLOADS OWN PHOTO!)
        if (_capturedBytes == null) ...[
          const SizedBox(height: 18),
          Text(
            context.tr(
              'No bottle nearby? Try a sample label',
              'Tiada botol di tangan? Uji contoh label',
            ),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _mutedOlive,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _sampleBottles
                .map(
                  (s) => Pressable(
                    onTap: () => _loadSample(s),
                    child: LiquidGlassBox(
                      radius: 999,
                      blurSigma: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.science_outlined,
                            size: 14,
                            color: _pine,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            context.tr(s.nameEn, s.nameMs),
                            style: const TextStyle(
                              fontSize: 11.6,
                              fontWeight: FontWeight.w600,
                              color: _inkDeep,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildRetakeCard(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return LiquidGlassBox(
      radius: 24,
      blurSigma: 26,
      padding: const EdgeInsets.all(16),
      border: Border.all(color: AppTheme.danger.withValues(alpha: 0.45)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppTheme.danger,
                size: 21,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: _inkDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: const TextStyle(
              fontSize: 12.4,
              color: _mutedOlive,
              height: 1.42,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Pressable(
                  onTap: () => _captureLabel(ImageSource.camera),
                  child: Container(
                    height: 42,
                    decoration: BoxDecoration(
                      color: _pine,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      context.tr('Retake photo', 'Ambil semula'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.6,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _captureLabel(ImageSource.gallery),
                  child: Text(
                    context.tr('Pick clearer photo', 'Pilih foto lain'),
                    style: const TextStyle(fontSize: 12.2),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMatchedProductsCard(
    BuildContext context,
    List<Product> matches,
  ) {
    return LiquidGlassBox(
      radius: 24,
      blurSigma: 26,
      padding: const EdgeInsets.all(16),
      border: Border.all(color: AppTheme.success.withValues(alpha: 0.48)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: AppTheme.success,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr(
                    'Matched in $_retailerName catalogue',
                    'Sepadan dalam katalog $_retailerName',
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: _inkDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...matches.map(
            (p) => InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProductDetailScreen(
                      product: p,
                      skinType: _skinType,
                      sensitivity: _sensitivity,
                    ),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                child: Row(
                  children: [
                    ProductThumb(
                      category: p.category,
                      imageUrl: p.imageUrl,
                      size: 48,
                      radius: 12,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.brand.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 9.8,
                              fontWeight: FontWeight.w700,
                              color: _forest,
                            ),
                          ),
                          Text(
                            p.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w700,
                              color: _inkDeep,
                            ),
                          ),
                          if (p.priceRM != null)
                            Text(
                              'RM ${p.priceRM!.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _pine,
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
      ),
    );
  }

  Widget _buildReportSection(BuildContext context, IngredientReport report) {
    final scoreColor = report.suitabilityScore >= 75
        ? AppTheme.success
        : (report.suitabilityScore >= 55 ? AppTheme.warning : AppTheme.danger);
    final highCount =
        report.watchOuts.where((w) => w.severity == WatchOutSeverity.high).length;
    final recognizedCount = report.classifiedIngredients
        .where((c) =>
            c.keyActive != null ||
            c.watchOut != null ||
            c.groupEn != 'Other / Base')
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LiquidGlassBox(
          radius: 26,
          blurSigma: 26,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ScoreRing(
                    percent: report.suitabilityScore.toDouble(),
                    size: 72,
                    stroke: 6.5,
                    color: scoreColor,
                    center: Text(
                      '${report.suitabilityScore}%',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: scoreColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          highCount > 0
                              ? context.tr(
                                  'Caution: $highCount high watch-out',
                                  'Amaran: $highCount risiko tinggi',
                                )
                              : (report.watchOuts.isEmpty
                                  ? context.tr(
                                      'No listed triggers flagged',
                                      'Tiada pencetus tersenarai dikesan',
                                    )
                                  : context.tr(
                                      'Mild watch-outs found',
                                      'Ada beberapa perhatian ringan',
                                    )),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _inkDeep,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.tr(
                            '${report.totalCount} ingredients read ($recognizedCount recognised in dictionary) · ${report.keyActives.length} key actives.',
                            '${report.totalCount} ramuan dibaca ($recognizedCount dikenali dalam kamus) · ${report.keyActives.length} bahan aktif.',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: _mutedOlive,
                            height: 1.38,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: _pine.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  context.tr(
                    'Patch-test reminder: Labels do not list exact % concentrations, and personal allergies vary. Always patch test behind the ear or jawline first.',
                    'Peringatan patch test: Label tidak menyatakan kepekatan (%) sebenar dan alergi setiap individu berbeza. Sentiasa uji sedikit di belakang telinga atau rahang dahulu.',
                  ),
                  style: const TextStyle(
                    fontSize: 11.4,
                    color: _mutedOlive,
                    height: 1.38,
                  ),
                ),
              ),
            ],
          ),
        ),

        if (report.watchOuts.isNotEmpty) ...[
          const SizedBox(height: 12),
          LiquidGlassBox(
            radius: 24,
            blurSigma: 26,
            padding: const EdgeInsets.all(16),
            border: Border.all(
              color: (highCount > 0 ? AppTheme.danger : AppTheme.warning)
                  .withValues(alpha: 0.45),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Watch-outs for your profile (${report.watchOuts.length})',
                    'Amaran untuk profil anda (${report.watchOuts.length})',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: _inkDeep,
                  ),
                ),
                const SizedBox(height: 10),
                ...report.watchOuts.map((w) {
                  final col = w.severity == WatchOutSeverity.high
                      ? AppTheme.danger
                      : AppTheme.warning;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: col.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: col.withValues(alpha: 0.24)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${w.ingredientName} · ${context.tr(w.categoryEn, w.categoryMs)}',
                          style: TextStyle(
                            fontSize: 12.6,
                            fontWeight: FontWeight.w800,
                            color: col,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          context.tr(w.reasonEn, w.reasonMs),
                          style: const TextStyle(
                            fontSize: 12,
                            color: _inkDeep,
                            height: 1.38,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],

        if (report.keyActives.isNotEmpty) ...[
          const SizedBox(height: 12),
          LiquidGlassBox(
            radius: 24,
            blurSigma: 26,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Key actives detected (${report.keyActives.length})',
                    'Bahan aktif utama dikesan (${report.keyActives.length})',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: _inkDeep,
                  ),
                ),
                const SizedBox(height: 10),
                ...report.keyActives.map(
                  (a) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.56),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.80),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.displayName,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _inkDeep,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.tr(a.benefitEn, a.benefitMs),
                          style: const TextStyle(
                            fontSize: 12,
                            color: _mutedOlive,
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
        ],
      ],
    );
  }

  Widget _buildSaferAlternativesCard(BuildContext context) {
    return LiquidGlassBox(
      radius: 24,
      blurSigma: 26,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(
              'Gentler alternatives in $_retailerName',
              'Alternatif lebih lembut di $_retailerName',
            ),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: _inkDeep,
            ),
          ),
          const SizedBox(height: 8),
          ..._saferAlternatives.map(
            (p) => InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProductDetailScreen(
                      product: p,
                      skinType: _skinType,
                      sensitivity: _sensitivity,
                    ),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    ProductThumb(
                      category: p.category,
                      imageUrl: p.imageUrl,
                      size: 42,
                      radius: 10,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.brand.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 9.8,
                              fontWeight: FontWeight.w700,
                              color: _forest,
                            ),
                          ),
                          Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.6,
                              fontWeight: FontWeight.w700,
                              color: _inkDeep,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (p.priceRM != null)
                      Text(
                        'RM ${p.priceRM!.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _pine,
                        ),
                      ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: _mutedOlive,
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

  Widget _guideChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.85)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: _forest),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.2,
              fontWeight: FontWeight.w600,
              color: _inkDeep,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillWhite(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}
