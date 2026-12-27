import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/platform_scan_image.dart';
import '../../services/face_scan_service.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/scan_history_storage.dart';
import '../../services/supabase_analytics_service.dart';
import '../future_forecast/skin_future_forecast_screen.dart';
import '../passport/skin_passport_screen.dart';

class FaceScanScreen extends StatefulWidget {
  final bool isActive;
  final VoidCallback? onNextQuizTap;
  final VoidCallback? onNextDiscoverTap;

  const FaceScanScreen({
    super.key,
    required this.isActive,
    this.onNextQuizTap,
    this.onNextDiscoverTap,
  });

  @override
  State<FaceScanScreen> createState() => _FaceScanScreenState();
}

class _FaceScanScreenState extends State<FaceScanScreen>
    with SingleTickerProviderStateMixin {
  CameraController? _cameraController;
  late final AnimationController _scanAnim;

  final FaceScanService _faceScanService = FaceScanService();
  final ScanHistoryStorage _historyStorage = ScanHistoryStorage();
  final ImagePicker _imagePicker = ImagePicker();

  bool _isInitializing = true;
  bool _isCapturing = false;
  int _analysisStage = 0; // 0 idle, 1 capture, 2 detect/crop, 3 cnn

  String? _cameraError;
  bool _noFaceDetected = false;
  String? _scanErrorMessage;
  String? _savedImagePath;
  Uint8List? _capturedImageBytes;

  SkinTypePrediction? _prediction;
  ScanRecord? _latestRecord;
  bool _isSelectedForRecs = false;

  @override
  void initState() {
    super.initState();
    _scanAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    if (widget.isActive) {
      _initializeCamera();
    }
  }

  @override
  void didUpdateWidget(covariant FaceScanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!oldWidget.isActive && widget.isActive) {
      _initializeCamera();
    } else if (oldWidget.isActive && !widget.isActive) {
      final controller = _cameraController;
      _cameraController = null;
      _isInitializing = true;
      _cameraError = null;

      if (controller != null) {
        unawaited(controller.dispose());
      }
    }
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw Exception('No camera was found on this device.');
      }

      final selectedCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        selectedCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );

      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _isInitializing = false;
      });
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _cameraError = error.description ?? error.code;
        _isInitializing = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _cameraError = error.toString();
        _isInitializing = false;
      });
    }
  }

  Future<void> _analyzePickedOrCaptured({
    String? filePath,
    Uint8List? bytes,
  }) async {
    setState(() {
      _isCapturing = true;
      _analysisStage = 1;
      _noFaceDetected = false;
      _scanErrorMessage = null;
      _savedImagePath = null;
      _prediction = null;
      _latestRecord = null;
      _isSelectedForRecs = false;
    });

    try {
      final outcome = await _faceScanService.analyzePhoto(
        filePath: filePath,
        imageBytes: bytes,
        onStageChanged: (stage) {
          if (mounted) setState(() => _analysisStage = stage);
        },
      );

      if (!mounted) return;
      if (outcome.noFaceDetected || outcome.prediction == null) {
        setState(() => _noFaceDetected = true);
        return;
      }

      final prediction = outcome.prediction!;
      final savedPath = outcome.savedImagePath ?? '';
      final record = ScanRecord(
        imagePath: savedPath,
        skinType: prediction.skinType,
        confidence: prediction.confidence,
        scannedAt: DateTime.now(),
        probabilities: prediction.probabilities,
      );

      await _historyStorage.addScan(record);
      final guest = await GuestProfileStorage.load();
      await GuestProfileStorage.recordBoothSession(
        ageGroup: guest?.ageGroup,
        skinType: prediction.skinType,
      );
      // PDPA 2010 opt-in anonymous statistical log (zero face photo uploaded!)
      unawaited(
        SupabaseAnalyticsService.recordAnonymousAnalysis(
          source: 'ai_scan',
          skinType: prediction.skinType,
          ageGroup: guest?.ageGroup,
          confidence: prediction.confidence,
        ),
      );

      if (!mounted) return;
      setState(() {
        _savedImagePath = savedPath;
        _capturedImageBytes = bytes;
        _prediction = prediction;
        _latestRecord = record;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _scanErrorMessage = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isCapturing = false;
          _analysisStage = 0;
        });
      }
    }
  }

  Future<void> _captureAndAnalyze() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      await _pickFromDevice(ImageSource.camera);
      return;
    }

    if (_isCapturing) return;

    try {
      setState(() {
        _isCapturing = true;
        _analysisStage = 1;
      });
      final XFile image = await controller.takePicture();
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      await _analyzePickedOrCaptured(
        filePath: kIsWeb ? null : image.path,
        bytes: bytes,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isCapturing = false;
        _analysisStage = 0;
        _scanErrorMessage = error.toString();
      });
    }
  }

  Future<void> _pickFromDevice(ImageSource source) async {
    if (_isCapturing) return;
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 90,
        maxWidth: 1280,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      await _analyzePickedOrCaptured(
        filePath: kIsWeb ? null : picked.path,
        bytes: bytes,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _scanErrorMessage = error.toString());
    }
  }

  Future<void> _useForRecommendations() async {
    final rec = _latestRecord;
    if (rec == null) return;
    await _historyStorage.setSelectedScan(rec);
    if (!mounted) return;
    setState(() => _isSelectedForRecs = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr(
            'AI scan selected for Discover recommendations!',
            'Imbasan AI dipilih untuk cadangan produk di tab Produk!',
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _scanAnim.dispose();
    final controller = _cameraController;
    if (controller != null) {
      unawaited(controller.dispose());
    }
    unawaited(_faceScanService.dispose());
    super.dispose();
  }

  String _stageText(BuildContext context) {
    switch (_analysisStage) {
      case 1:
        return context.tr(
          'Step 1/3 · Capturing high-res frame...',
          'Langkah 1/3 · Merakam imej wajah...',
        );
      case 2:
        return context.tr(
          'Step 2/3 · Detecting & cropping facial region (ML Kit)...',
          'Langkah 2/3 · Mengesan & memotong kawasan wajah (ML Kit)...',
        );
      case 3:
        return context.tr(
          'Step 3/3 · Classifying skin type (ONNX CNN)...',
          'Langkah 3/3 · Mengelas jenis kulit (Model CNN ONNX)...',
        );
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.cream,
      appBar: AppBar(
        title: Text(
          context.tr('AI Facial Analysis', 'Analisis Wajah AI'),
          style: AppTheme.editorial(23),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: LanguageToggle(),
          ),
        ],
      ),
      body: VerdiktAuraBackdrop(
        child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 120),
        children: [
          // PREP TIPS STRIP
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TagChip(
                  label: context.tr('Even Lighting', 'Cahaya Sekata'),
                  color: AppTheme.plum,
                  icon: Icons.wb_sunny_outlined,
                ),
                const SizedBox(width: 8),
                TagChip(
                  label: context.tr('Bare / Clean Skin', 'Tanpa Mekap Tebal'),
                  color: AppTheme.roseDeep,
                  icon: Icons.face_retouching_natural,
                ),
                const SizedBox(width: 8),
                TagChip(
                  label: context.tr('Centre Inside Oval', 'Wajah Di Tengah Oval'),
                  color: AppTheme.success,
                  icon: Icons.center_focus_strong,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          _buildCameraViewport(context),

          const SizedBox(height: 18),

          if (_isCapturing)
            SoftCard(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      _stageText(context),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          GradientButton(
            label: _isCapturing
                ? context.tr('Analysing Skin...', 'Sedang Menganalisis...')
                : context.tr('Capture & Analyse Skin', 'Tangkap & Analisis Kulit'),
            icon: Icons.camera_alt_rounded,
            loading: _isCapturing,
            onPressed: _isCapturing ? null : _captureAndAnalyze,
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isCapturing
                      ? null
                      : () => _pickFromDevice(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded, size: 18),
                  label: Text(
                    context.tr('Upload Face Photo', 'Muat Naik Foto Wajah'),
                  ),
                ),
              ),
              if (kIsWeb || _cameraError != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isCapturing
                        ? null
                        : () => _pickFromDevice(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_front_rounded, size: 18),
                    label: Text(
                      context.tr('Device Camera', 'Kamera Peranti'),
                    ),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 20),

          if (_noFaceDetected) _buildNoFaceCard(context),
          if (_scanErrorMessage != null) _buildErrorCard(context),
          if (_prediction != null) _buildPredictionCard(context),

          const SizedBox(height: 16),
          Text(
            context.tr(
              'Note: AI skin-type classification uses an on-device PyTorch/ONNX CNN model (87.01% test accuracy across 4 classes). Results are educational estimates and not a medical diagnosis.',
              'Nota: Klasifikasi kulit AI menggunakan model CNN PyTorch/ONNX pada peranti (ketepatan ujian 87.01% bagi 4 kelas). Keputusan adalah anggaran pendidikan dan bukan diagnosis perubatan.',
            ),
            style: const TextStyle(
              fontSize: 11.5,
              color: AppTheme.muted,
              height: 1.45,
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildCameraViewport(BuildContext context) {
    final controller = _cameraController;

    if (_isInitializing) {
      return SoftCard(
        padding: EdgeInsets.zero,
        radius: 28,
        child: SizedBox(
          height: 410,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 14),
                Text(
                  context.tr('Starting front camera...', 'Memulakan kamera hadapan...'),
                  style: const TextStyle(color: AppTheme.muted, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_cameraError != null) {
      return SoftCard(
        radius: 28,
        padding: const EdgeInsets.all(26),
        child: SizedBox(
          height: 360,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppTheme.softGradient,
                ),
                child: const Icon(
                  Icons.no_photography_outlined,
                  size: 32,
                  color: AppTheme.plum,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.tr('Camera Unavailable', 'Kamera Tidak Tersedia'),
                style: AppTheme.display(22),
              ),
              const SizedBox(height: 8),
              Text(
                _cameraError!,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppTheme.muted, fontSize: 13),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 180,
                child: GradientButton(
                  height: 46,
                  label: context.tr('Retry Camera', 'Cuba Semula'),
                  onPressed: () {
                    setState(() {
                      _isInitializing = true;
                      _cameraError = null;
                    });
                    _initializeCamera();
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox(height: 410);
    }

    return Container(
      height: 420,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: AppTheme.softShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CameraPreview(controller),

            // Subtle dark vignette around edges
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.9,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.42),
                    ],
                  ),
                ),
              ),
            ),

            // Animated oval face guide + scanning laser bar
            IgnorePointer(
              child: Center(
                child: SizedBox(
                  width: 236,
                  height: 306,
                  child: AnimatedBuilder(
                    animation: _scanAnim,
                    builder: (context, _) {
                      return Stack(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(150),
                              border: Border.all(
                                color: Colors.white.withValues(
                                  alpha: 0.75 + 0.25 * _scanAnim.value,
                                ),
                                width: 2.6,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 18,
                            right: 18,
                            top: 32 + (240 * _scanAnim.value),
                            child: Container(
                              height: 2.5,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.white.withValues(alpha: 0.0),
                                    AppTheme.rose,
                                    Colors.white.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),

            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.58),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    context.tr(
                      'Align your face inside the oval guide',
                      'Pastikan wajah berada di dalam bingkai bujur',
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoFaceCard(BuildContext context) {
    return SoftCard(
      border: Border.all(color: AppTheme.warning.withValues(alpha: 0.4)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.face_retouching_off, color: AppTheme.warning, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('No Face Detected', 'Tiada Wajah Dikesan'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                    'Move into brighter lighting, look directly at the camera, and keep your full face inside the oval.',
                    'Cuba di kawasan lebih terang, pandang terus ke kamera dan pastikan seluruh wajah di dalam bingkai.',
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(BuildContext context) {
    return SoftCard(
      border: Border.all(color: AppTheme.danger.withValues(alpha: 0.4)),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppTheme.danger),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _scanErrorMessage!,
              style: const TextStyle(fontSize: 13, color: AppTheme.ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPredictionCard(BuildContext context) {
    final pred = _prediction!;
    final style = SkinTypeStyle.of(pred.skinType);
    final eligible = pred.confidence >= 80;

    final sortedProbs = pred.probabilities.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return FadeSlideIn(
      child: SoftCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (_savedImagePath != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: PlatformScanImage(
                      imagePath: _savedImagePath!,
                      width: 72,
                      height: 84,
                      fit: BoxFit.cover,
                    ),
                  ),
                if (_savedImagePath != null) const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('DETECTED SKIN TYPE', 'JENIS KULIT DIKESAN'),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: AppTheme.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr('${style.en} Skin', 'Kulit ${style.ms}'),
                        style: AppTheme.display(25, color: style.color),
                      ),
                      const SizedBox(height: 6),
                      TagChip(
                        label: eligible
                            ? context.tr(
                                '≥80% Eligible for AI Ranking',
                                '≥80% Layak Susunan AI',
                              )
                            : context.tr(
                                '<80% Quiz Ranking Only',
                                '<80% Guna Susunan Kuiz',
                              ),
                        color: eligible ? AppTheme.success : AppTheme.warning,
                        icon: eligible
                            ? Icons.verified_outlined
                            : Icons.info_outline,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ScoreRing(
                  percent: pred.confidence,
                  size: 72,
                  stroke: 7,
                  color: style.color,
                ),
              ],
            ),

            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: style.tint.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                context.tr(style.descEn, style.descMs),
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: AppTheme.ink,
                ),
              ),
            ),

            const SizedBox(height: 18),
            Text(
              context.tr(
                '4-Class CNN Probability Distribution',
                'Taburan Kebarangkalian 4 Kelas CNN',
              ),
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            ...sortedProbs.map((entry) {
              final s = SkinTypeStyle.of(entry.key);
              final isTop =
                  entry.key.toLowerCase() == pred.skinType.toLowerCase();
              return LabeledBar(
                label: context.tr(s.en, s.ms),
                percent: entry.value,
                color: s.color,
                highlight: isTop,
              );
            }),

            const SizedBox(height: 10),
            // AI 5-YEAR FUTURE SKIN FORECAST SPOTLIGHT CTA
            SoftCard(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SkinFutureForecastScreen(
                      initialImageBytes: _capturedImageBytes,
                      skinType: pred.skinType,
                      confidence: pred.confidence,
                      onExploreProducts: widget.onNextDiscoverTap,
                    ),
                  ),
                );
              },
              gradient: AppTheme.heroGradient,
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.auto_fix_high_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'AI 5-Year Future Skin Forecast ✨',
                            'Ramalan Kulit 5 Tahun AI ✨',
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.8,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.tr(
                            'Preview smoother, brighter & −5 yrs look on your selfie',
                            'Lihat simulasi kulit licin, cerah & 5 thn lebih muda',
                          ),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Colors.white70,
                    size: 15,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (widget.onNextDiscoverTap != null) ...[
              GradientButton(
                height: 48,
                label: context.tr(
                  'Next Step: View Matched Products →',
                  'Seterusnya: Lihat Produk Padan →',
                ),
                icon: Icons.shopping_bag_rounded,
                onPressed: widget.onNextDiscoverTap,
              ),
              const SizedBox(height: 8),
            ],
            if (widget.onNextQuizTap != null) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: widget.onNextQuizTap,
                  icon: const Icon(Icons.quiz_rounded, size: 18),
                  label: Text(
                    context.tr(
                      'Next / Update 2-Min Skin Quiz',
                      'Seterusnya / Kemaskini Kuiz Kulit 2 Minit',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              child: _isSelectedForRecs
                  ? OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.check_circle, size: 18),
                      label: Text(
                        context.tr(
                          'Selected for Discover Recommendations',
                          'Dipilih untuk Cadangan Produk',
                        ),
                      ),
                    )
                  : OutlinedButton.icon(
                      onPressed: _useForRecommendations,
                      icon: const Icon(Icons.auto_awesome, size: 18),
                      label: Text(
                        context.tr(
                          'Use This Scan for Recommendations',
                          'Guna Imbasan Ini untuk Cadangan Produk',
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SkinPassportScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                label: Text(
                  context.tr(
                    'Generate QR Digital Skin Passport',
                    'Jana Pasport Kulit Digital QR',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
