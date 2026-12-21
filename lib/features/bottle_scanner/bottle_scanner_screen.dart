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

  static const List<({String nameEn, String nameMs, String inci})> _sampleBottles =
      [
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
            'Offline ML Kit OCR extracted ingredients from your bottle!',
            'OCR ML Kit luar talian berjaya membaca ramuan botol anda!',
          );
        });
      } else {
        setState(() {
          _statusMessage = _ocr.isNativeOcrSupported
              ? context.tr(
                  'No clear ingredient text detected. Try closer lighting or edit/paste the INCI list below.',
                  'Tiada teks ramuan jelas dikesan. Cuba pencahayaan lebih terang atau tampal senarai INCI di bawah.',
                )
              : context.tr(
                  'Photo captured! On web browsers, paste the INCI text below or tap a sample bottle to decode live.',
                  'Foto diambil! Pada pelayar web, tampal teks INCI di bawah atau tekan contoh botol untuk analisis segera.',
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
              'Please scan a bottle or paste an ingredient list first.',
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
      backgroundColor: AppTheme.cream,
      appBar: AppBar(
        title: Text(
          context.tr('Live Bottle INCI Scanner', 'Pengimbas Label Botol INCI'),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: LanguageToggle(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
        children: [
          // HERO BANNER
          SoftCard(
            gradient: AppTheme.heroGradient,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.document_scanner_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(
                              'Decode Any Skincare Bottle',
                              'Semak Mana-Mana Botol Skincare',
                            ),
                            style: AppTheme.display(20, color: Colors.white),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.tr(
                              'Snap the back ingredient label to check hero actives & irritant safety for your skin.',
                              'Tangkap gambar label ramuan belakang untuk semak bahan aktif & keselamatan kulit anda.',
                            ),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (_skinType != null)
                      _pillWhite(
                        context.tr('Skin: $_skinType', 'Kulit: $_skinType'),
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
                          ? context.tr('Offline ML Kit OCR', 'OCR ML Kit Luar Talian')
                          : context.tr('Web Live INCI Decoder', 'Penyahkod INCI Web'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // CAMERA / GALLERY BUTTONS
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isScanning
                      ? null
                      : () => _captureLabel(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_rounded, size: 20),
                  label: Text(
                    context.tr('Scan Bottle', 'Imbas Botol'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isScanning
                      ? null
                      : () => _captureLabel(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded, size: 20),
                  label: Text(
                    context.tr('From Gallery', 'Dari Galeri'),
                  ),
                ),
              ),
            ],
          ),

          if (_isScanning) ...[
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator()),
          ],

          if (_capturedBytes != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.memory(
                _capturedBytes!,
                height: 170,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ],

          if (_statusMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.plum.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _statusMessage!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.plum,
                ),
              ),
            ),
          ],

          const SizedBox(height: 16),

          // QUICK SAMPLE BOTTLES FOR BOOTH DEMO
          Text(
            context.tr(
              'Quick Demo Bottles (Tap to Test)',
              'Contoh Botol Pantas (Tekan untuk Uji)',
            ),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppTheme.muted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _sampleBottles
                .map(
                  (s) => ActionChip(
                    avatar: const Icon(
                      Icons.science_outlined,
                      size: 16,
                      color: AppTheme.plum,
                    ),
                    label: Text(
                      context.tr(s.nameEn, s.nameMs),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppTheme.divider),
                    onPressed: () => _loadSample(s),
                  ),
                )
                .toList(),
          ),

          const SizedBox(height: 14),

          // EDITABLE INCI TEXT BOX
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Detected / Pasted INCI Ingredients',
                    'Senarai Ramuan INCI Dikesan / Ditampal',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _inciController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: context.tr(
                      'e.g. Water, Glycerin, Niacinamide, Ceramide NP, Alcohol Denat., Parfum...',
                      'cth. Water, Glycerin, Niacinamide, Ceramide NP, Alcohol Denat., Parfum...',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                GradientButton(
                  label: context.tr(
                    'Decode Ingredients Now →',
                    'Analisis Ramuan Sekarang →',
                  ),
                  icon: Icons.auto_awesome,
                  onPressed: _analyzeText,
                ),
              ],
            ),
          ),

          if (report != null) ...[
            const SizedBox(height: 20),
            _buildReportSection(context, report),
          ],
        ],
      ),
    );
  }

  Widget _pillWhite(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildReportSection(BuildContext context, IngredientReport report) {
    final scoreColor = report.suitabilityScore >= 80
        ? AppTheme.success
        : (report.suitabilityScore >= 60 ? AppTheme.warning : AppTheme.danger);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SoftCard(
          child: Row(
            children: [
              SizedBox(
                width: 82,
                height: 82,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 82,
                      height: 82,
                      child: CircularProgressIndicator(
                        value: report.suitabilityScore / 100.0,
                        strokeWidth: 8,
                        backgroundColor: AppTheme.divider,
                        valueColor: AlwaysStoppedAnimation(scoreColor),
                      ),
                    ),
                    Text(
                      '${report.suitabilityScore}%',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: scoreColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Live Formula Suitability', 'Skor Kesesuaian Formula'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr(
                        '${report.totalCount} ingredients parsed • ${report.keyActives.length} hero actives • ${report.watchOuts.length} watch-outs',
                        '${report.totalCount} ramuan dikesan • ${report.keyActives.length} bahan aktif utama • ${report.watchOuts.length} amaran',
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.muted,
                        height: 1.35,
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
          SoftCard(
            color: const Color(0xFFFFF4F0),
            border: Border.all(
              color: AppTheme.danger.withValues(alpha: 0.35),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppTheme.danger,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      context.tr(
                        'Watch-Outs & Age Safety (${report.watchOuts.length})',
                        'Amaran & Keselamatan Umur (${report.watchOuts.length})',
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: AppTheme.danger,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...report.watchOuts.map(
                  (w) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${w.ingredientName} — ${context.tr(w.categoryEn, w.categoryMs)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          context.tr(w.reasonEn, w.reasonMs),
                          style: const TextStyle(
                            fontSize: 12.2,
                            color: AppTheme.muted,
                            height: 1.35,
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
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Hero Actives Detected (${report.keyActives.length})',
                    'Bahan Aktif Utama Dikesan (${report.keyActives.length})',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 10),
                ...report.keyActives.map(
                  (a) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          size: 18,
                          color: AppTheme.success,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.displayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              Text(
                                context.tr(a.benefitEn, a.benefitMs),
                                style: const TextStyle(
                                  fontSize: 12.2,
                                  color: AppTheme.muted,
                                  height: 1.35,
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
    );
  }
}
