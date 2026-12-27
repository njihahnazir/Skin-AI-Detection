import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../services/bottle_ocr_service.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/ingredient_analyzer.dart';
import '../../services/questionnaire_storage.dart';

/// Live Bottle INCI Label Scanner:
/// - On Android/iOS: captures a real skincare bottle back label & decodes it
///   100% offline via Google ML Kit Text Recognition + IngredientAnalyzer.
/// - On Web / all devices: supports camera/gallery photo reference, instant
///   INCI paste/edit, and 3 real sample bottle labels for live booth demos.
class BottleScannerScreen extends StatefulWidget {
  const BottleScannerScreen({super.key});

  @override
  State<BottleScannerScreen> createState() => _BottleScannerScreenState();
}

class _BottleScannerScreenState extends State<BottleScannerScreen> {
  final BottleOcrService _ocr = BottleOcrService();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _inciController = TextEditingController();

  bool _isScanning = false;
  Uint8List? _capturedBytes;
  String? _statusMessage;

  String? _skinType;
  String? _sensitivity;
  List<String> _avoidList = const [];
  GuestProfile? _guest;

  IngredientReport? _report;

  static const Color _pine = Color(0xFF1C3A23);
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
    if (!mounted) return;
    setState(() {
      _skinType = answers?['skinType']?.toString();
      _sensitivity = answers?['sensitivity']?.toString();
      final rawAvoid = answers?['avoidIngredients'];
      if (rawAvoid is List) {
        _avoidList = rawAvoid.map((e) => e.toString()).toList();
      }
      _guest = guest;
    });
  }

  @override
  void dispose() {
    _ocr.dispose();
    _inciController.dispose();
    super.dispose();
  }

  Future<void> _captureLabel(ImageSource source) async {
    try {
      setState(() {
        _isScanning = true;
        _statusMessage = null;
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
      String extracted = '';
      if (_ocr.isNativeOcrSupported) {
        extracted = await _ocr.extractTextFromPath(picked.path);
      }

      if (!mounted) return;
      setState(() {
        _capturedBytes = bytes;
        _isScanning = false;
      });

      if (extracted.isNotEmpty) {
        _inciController.text = extracted;
        _analyzeText();
        setState(() {
          _statusMessage = context.tr(
            'Offline OCR extracted the ingredients from your bottle.',
            'OCR luar talian berjaya membaca ramuan botol anda.',
          );
        });
      } else {
        setState(() {
          _statusMessage = _ocr.isNativeOcrSupported
              ? context.tr(
                  'No clear ingredient text detected. Try closer lighting or paste the INCI list below.',
                  'Tiada teks ramuan jelas dikesan. Cuba pencahayaan lebih terang atau tampal senarai INCI di bawah.',
                )
              : context.tr(
                  'Photo captured. On web browsers, paste the INCI text below or tap a sample bottle.',
                  'Foto diambil. Pada pelayar web, tampal teks INCI di bawah atau tekan contoh botol.',
                );
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _statusMessage = context.tr(
          'Could not read label image. You can paste the ingredient list below.',
          'Tidak dapat membaca imej label. Anda boleh tampal senarai ramuan di bawah.',
        );
      });
    }
  }

  void _analyzeText() {
    final text = _inciController.text.trim();
    if (text.isEmpty) {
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
    setState(() => _report = report);
  }

  void _loadSample(({String nameEn, String nameMs, String inci}) sample) {
    HapticFeedback.selectionClick();
    _inciController.text = sample.inci;
    _analyzeText();
    setState(() {
      _statusMessage = context.tr(
        'Loaded sample: ${sample.nameEn}',
        'Contoh dimuatkan: ${sample.nameMs}',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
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
                      context.tr('Label Scanner', 'Imbas Label'),
                      style: AppTheme.editorial(24, color: _inkDeep),
                    ),
                  ),
                  const LanguageToggle(),
                ],
              ),

              const SizedBox(height: 16),

              // FOCAL EMERALD HERO BANNER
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
                              Icons.document_scanner_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              context.tr(
                                'Decode any ingredient label',
                                'Semak label ramuan botol',
                              ),
                              style: AppTheme.editorial(22, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        context.tr(
                          'Snap the back INCI list or paste ingredients to check key actives and skin watch-outs.',
                          'Tangkap gambar label INCI belakang atau tampal ramuan untuk semak bahan aktif dan amaran kulit.',
                        ),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.82),
                          fontSize: 12.6,
                          height: 1.42,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (_skinType != null)
                            _pillWhite(
                              context.tr(
                                'Skin: $_skinType',
                                'Kulit: $_skinType',
                              ),
                            ),
                          if (_guest != null)
                            _pillWhite(
                              context.tr(
                                'Age: ${_guest!.ageShortLabel(false)}',
                                'Umur: ${_guest!.ageShortLabel(true)}',
                              ),
                            ),
                          _pillWhite(
                            _ocr.isNativeOcrSupported
                                ? context.tr(
                                    'Offline OCR',
                                    'OCR Luar Talian',
                                  )
                                : context.tr(
                                    'Web INCI Decoder',
                                    'Penyahkod INCI Web',
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // CAMERA / GALLERY PILL BUTTONS
              FadeSlideIn(
                index: 1,
                child: Row(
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
                                  context.tr('Scan bottle', 'Imbas botol'),
                                  style: const TextStyle(
                                    fontSize: 13.5,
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
                                      fontSize: 13.5,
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
              ),

              if (_isScanning) ...[
                const SizedBox(height: 16),
                const Center(child: CircularProgressIndicator(color: _pine)),
              ],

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

              if (_statusMessage != null) ...[
                const SizedBox(height: 12),
                LiquidGlassBox(
                  radius: 20,
                  blurSigma: 22,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 17,
                        color: _pine,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _statusMessage!,
                          style: const TextStyle(
                            fontSize: 12.4,
                            fontWeight: FontWeight.w600,
                            color: _inkDeep,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),

              // SAMPLE BOTTLES
              Text(
                context.tr(
                  'Sample labels to test',
                  'Contoh label untuk diuji',
                ),
                style: const TextStyle(
                  fontSize: 12.8,
                  fontWeight: FontWeight.w700,
                  color: _mutedOlive,
                ),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _sampleBottles
                    .map(
                      (s) => Pressable(
                        onTap: () => _loadSample(s),
                        child: LiquidGlassBox(
                          radius: 999,
                          blurSigma: 22,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.science_outlined,
                                size: 15,
                                color: _pine,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                context.tr(s.nameEn, s.nameMs),
                                style: const TextStyle(
                                  fontSize: 12,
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

              const SizedBox(height: 16),

              // EDITABLE INCI TEXT BOX
              FadeSlideIn(
                index: 2,
                child: LiquidGlassBox(
                  radius: 24,
                  blurSigma: 26,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          'INCI ingredient list',
                          'Senarai ramuan INCI',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: _inkDeep,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _inciController,
                        maxLines: 4,
                        style: const TextStyle(
                          fontSize: 13,
                          color: _inkDeep,
                        ),
                        decoration: InputDecoration(
                          hintText: context.tr(
                            'e.g. Water, Glycerin, Niacinamide, Ceramide NP, Alcohol Denat., Parfum...',
                            'cth. Water, Glycerin, Niacinamide, Ceramide NP, Alcohol Denat., Parfum...',
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Pressable(
                        onTap: _analyzeText,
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
                                Icons.science_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                context.tr(
                                  'Decode ingredients',
                                  'Analisis ramuan',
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
                  ),
                ),
              ),

              if (report != null) ...[
                const SizedBox(height: 18),
                _buildReportSection(context, report),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _pillWhite(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.24),
        ),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.4,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildReportSection(BuildContext context, IngredientReport report) {
    final scoreColor = report.suitabilityScore >= 80
        ? AppTheme.success
        : (report.suitabilityScore >= 60 ? AppTheme.warning : AppTheme.danger);

    return FadeSlideIn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LiquidGlassBox(
            radius: 24,
            blurSigma: 26,
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                ScoreRing(
                  percent: report.suitabilityScore.toDouble(),
                  size: 78,
                  stroke: 7.5,
                  color: scoreColor,
                  center: Text(
                    '${report.suitabilityScore}%',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: scoreColor,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          'Formula suitability',
                          'Kesesuaian formula',
                        ),
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: _inkDeep,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr(
                          '${report.totalCount} ingredients · ${report.keyActives.length} key actives · ${report.watchOuts.length} watch-outs',
                          '${report.totalCount} ramuan · ${report.keyActives.length} bahan aktif · ${report.watchOuts.length} amaran',
                        ),
                        style: const TextStyle(
                          fontSize: 12.4,
                          color: _mutedOlive,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (report.watchOuts.isNotEmpty) ...[
            const SizedBox(height: 14),
            LiquidGlassBox(
              radius: 24,
              blurSigma: 26,
              padding: const EdgeInsets.all(16),
              gradient: const LinearGradient(
                colors: [Color(0xCCFFF4F0), Color(0xA6FDE5DC)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: AppTheme.danger.withValues(alpha: 0.38),
                width: 1.25,
              ),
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
                            'Watch-outs & age safety (${report.watchOuts.length})',
                            'Amaran & keselamatan umur (${report.watchOuts.length})',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.2,
                            color: AppTheme.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...report.watchOuts.map(
                    (w) => Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${w.ingredientName} · ${context.tr(w.categoryEn, w.categoryMs)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: _inkDeep,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.tr(w.reasonEn, w.reasonMs),
                            style: const TextStyle(
                              fontSize: 12.2,
                              color: _mutedOlive,
                              height: 1.38,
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
          if (report.keyActives.isNotEmpty) ...[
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
                      'Key actives detected (${report.keyActives.length})',
                      'Bahan aktif utama (${report.keyActives.length})',
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: _inkDeep,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...report.keyActives.map(
                    (a) => Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.check_circle_outline_rounded,
                              size: 17,
                              color: AppTheme.success,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.displayName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.2,
                                    color: _inkDeep,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  context.tr(a.benefitEn, a.benefitMs),
                                  style: const TextStyle(
                                    fontSize: 12.2,
                                    color: _mutedOlive,
                                    height: 1.38,
                                  ),
                                ),
                              ],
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
      ),
    );
  }
}
