import 'dart:async';
import 'dart:convert';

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

  static const Color _pine = Color(0xFF1C3A23);
  static const Color _inkDeep = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);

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
        visualCues: prediction.visualCues,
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

      Uint8List? previewBytes = bytes;
      if (kIsWeb && savedPath.startsWith('data:image/')) {
        final commaIdx = savedPath.indexOf(',');
        if (commaIdx > 0) {
          try {
            previewBytes = base64Decode(savedPath.substring(commaIdx + 1));
          } catch (_) {}
        }
      }

      if (!mounted) return;
      setState(() {
        _savedImagePath = savedPath;
        _capturedImageBytes = previewBytes;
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
            'Scan selected for Discover recommendations.',
            'Imbasan dipilih untuk cadangan produk di tab Teroka.',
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
          'Step 1 of 3 · Capturing frame...',
          'Langkah 1 daripada 3 · Merakam imej wajah...',
        );
      case 2:
        return context.tr(
          'Step 2 of 3 · Detecting and cropping face...',
          'Langkah 2 daripada 3 · Mengesan dan memotong wajah...',
        );
      case 3:
        return context.tr(
          'Step 3 of 3 · Classifying skin type on-device...',
          'Langkah 3 daripada 3 · Mengelas jenis kulit pada peranti...',
        );
      default:
        return '';
    }
  }

  Widget _prepPill(IconData icon, String label) {
    return LiquidGlassBox(
      radius: 999,
      blurSigma: 22,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _pine),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _inkDeep,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pinePrimaryButton({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    bool loading = false,
    double height = 52,
  }) {
    final enabled = onPressed != null && !loading;
    return Pressable(
      onTap: enabled ? onPressed : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: enabled ? 1.0 : 0.55,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: _pine,
            borderRadius: BorderRadius.circular(999),
            boxShadow: enabled ? AppTheme.glowShadow : null,
          ),
          alignment: Alignment.center,
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      label,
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
    );
  }

  Widget _frostedSecondaryButton({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    double height = 46,
  }) {
    final enabled = onPressed != null;
    return Pressable(
      onTap: enabled ? onPressed : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: enabled ? 1.0 : 0.5,
        child: LiquidGlassBox(
          radius: 999,
          blurSigma: 22,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: SizedBox(
            height: height,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: _pine),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _inkDeep,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 124),
            children: [
              // EDITORIAL HEADER ROW
              FadeSlideIn(
                index: 0,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('Face Scan', 'Imbasan Wajah'),
                            style: AppTheme.editorial(26, color: _inkDeep),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.tr(
                              'Private on-device skin classification',
                              'Klasifikasi jenis kulit pada peranti',
                            ),
                            style: const TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w500,
                              color: _mutedOlive,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    const LanguageToggle(),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // PREP TIPS PILLS
              FadeSlideIn(
                index: 1,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _prepPill(
                        Icons.wb_sunny_outlined,
                        context.tr('Even lighting', 'Cahaya sekata'),
                      ),
                      const SizedBox(width: 8),
                      _prepPill(
                        Icons.face_retouching_natural,
                        context.tr('Clean skin', 'Tanpa mekap tebal'),
                      ),
                      const SizedBox(width: 8),
                      _prepPill(
                        Icons.center_focus_strong,
                        context.tr('Centre in oval', 'Wajah di tengah oval'),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // CAMERA VIEWPORT
              FadeSlideIn(
                index: 2,
                child: _buildCameraViewport(context),
              ),

              const SizedBox(height: 16),

              if (_isCapturing)
                LiquidGlassBox(
                  radius: 22,
                  blurSigma: 26,
                  margin: const EdgeInsets.only(bottom: 14),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.3,
                          color: _pine,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          _stageText(context),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.2,
                            color: _inkDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // PRIMARY CAPTURE CTA
              _pinePrimaryButton(
                label: _isCapturing
                    ? context.tr('Analysing skin...', 'Sedang menganalisis...')
                    : context.tr('Capture & analyse', 'Tangkap & analisis'),
                icon: Icons.camera_alt_rounded,
                loading: _isCapturing,
                onPressed: _isCapturing ? null : _captureAndAnalyze,
              ),

              const SizedBox(height: 10),

              // SECONDARY PHOTO ACTIONS
              Row(
                children: [
                  Expanded(
                    child: _frostedSecondaryButton(
                      onPressed: _isCapturing
                          ? null
                          : () => _pickFromDevice(ImageSource.gallery),
                      icon: Icons.photo_library_rounded,
                      label: context.tr('Upload photo', 'Muat naik foto'),
                    ),
                  ),
                  if (kIsWeb || _cameraError != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: _frostedSecondaryButton(
                        onPressed: _isCapturing
                            ? null
                            : () => _pickFromDevice(ImageSource.camera),
                        icon: Icons.photo_camera_front_rounded,
                        label: context.tr('Device camera', 'Kamera peranti'),
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 18),

              if (_noFaceDetected) _buildNoFaceCard(context),
              if (_scanErrorMessage != null) _buildErrorCard(context),
              if (_prediction != null) _buildPredictionCard(context),

              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  context.tr(
                    'On-device PyTorch/ONNX CNN model (87.01% test accuracy across 4 skin types). Educational estimate only, not a medical diagnosis.',
                    'Model CNN PyTorch/ONNX pada peranti (ketepatan ujian 87.01% bagi 4 jenis kulit). Anggaran pendidikan sahaja, bukan diagnosis perubatan.',
                  ),
                  style: const TextStyle(
                    fontSize: 11.4,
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

  Widget _buildCameraViewport(BuildContext context) {
    final controller = _cameraController;

    if (_isInitializing) {
      return LiquidGlassBox(
        radius: 28,
        blurSigma: 26,
        child: SizedBox(
          height: 390,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: _pine),
                const SizedBox(height: 14),
                Text(
                  context.tr(
                    'Starting front camera...',
                    'Memulakan kamera hadapan...',
                  ),
                  style: const TextStyle(color: _mutedOlive, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_cameraError != null) {
      return LiquidGlassBox(
        radius: 28,
        blurSigma: 26,
        padding: const EdgeInsets.all(24),
        child: SizedBox(
          height: 330,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.7),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                child: const Icon(
                  Icons.no_photography_outlined,
                  size: 30,
                  color: _pine,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                context.tr('Camera unavailable', 'Kamera tidak tersedia'),
                style: AppTheme.editorial(22, color: _inkDeep),
              ),
              const SizedBox(height: 8),
              Text(
                _cameraError!,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _mutedOlive, fontSize: 12.8),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: 180,
                child: _pinePrimaryButton(
                  height: 44,
                  icon: Icons.refresh_rounded,
                  label: context.tr('Retry camera', 'Cuba semula'),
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
      return const SizedBox(height: 390);
    }

    return Container(
      height: 410,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.85),
          width: 1.4,
        ),
        boxShadow: AppTheme.softShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CameraPreview(controller),

            // Subtle vignette around edges
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.92,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.42),
                    ],
                  ),
                ),
              ),
            ),

            // Animated oval face guide + scanning line
            IgnorePointer(
              child: Center(
                child: SizedBox(
                  width: 232,
                  height: 300,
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
                                  alpha: 0.72 + 0.25 * _scanAnim.value,
                                ),
                                width: 2.4,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 18,
                            right: 18,
                            top: 30 + (236 * _scanAnim.value),
                            child: Container(
                              height: 2.4,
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
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.52),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Text(
                    context.tr(
                      'Align your face inside the oval',
                      'Letakkan wajah di dalam bingkai bujur',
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
    return LiquidGlassBox(
      radius: 24,
      blurSigma: 26,
      padding: const EdgeInsets.all(16),
      border: Border.all(color: AppTheme.warning.withValues(alpha: 0.45)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.face_retouching_off,
            color: AppTheme.warning,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('No face detected', 'Tiada wajah dikesan'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: _inkDeep,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                    'Move into brighter lighting, look directly at the camera, and keep your full face inside the oval.',
                    'Cuba di kawasan lebih terang, pandang terus ke kamera, dan pastikan seluruh wajah di dalam bingkai.',
                  ),
                  style: const TextStyle(
                    fontSize: 12.8,
                    color: _mutedOlive,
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
    return LiquidGlassBox(
      radius: 24,
      blurSigma: 26,
      padding: const EdgeInsets.all(16),
      border: Border.all(color: AppTheme.danger.withValues(alpha: 0.45)),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppTheme.danger),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _scanErrorMessage!,
              style: const TextStyle(fontSize: 13, color: _inkDeep),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // FOCAL EMERALD SCAN RESULT HERO
          LiquidGlassBox(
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
                    if (_savedImagePath != null)
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.45),
                            width: 1.2,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(17),
                          child: PlatformScanImage(
                            imagePath: _savedImagePath!,
                            width: 68,
                            height: 80,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    if (_savedImagePath != null) const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('Scan result', 'Keputusan imbasan'),
                            style: const TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFE5DAC0),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            context.tr('${style.en} skin', 'Kulit ${style.ms}'),
                            style: AppTheme.editorial(25, color: Colors.white),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.24),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  eligible
                                      ? Icons.verified_outlined
                                      : Icons.info_outline,
                                  size: 13,
                                  color: eligible
                                      ? const Color(0xFFD8F3D0)
                                      : AppTheme.peach,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    eligible
                                        ? context.tr(
                                            '≥80% eligible for ranking',
                                            '≥80% layak susunan produk',
                                          )
                                        : context.tr(
                                            '<80% quiz ranking only',
                                            '<80% guna susunan kuiz',
                                          ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ScoreRing(
                      percent: pred.confidence,
                      size: 68,
                      stroke: 6.5,
                      color: AppTheme.peach,
                      trackColor: Colors.white.withValues(alpha: 0.18),
                      center: Text(
                        '${pred.confidence.round()}%',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Text(
                    context.tr(style.descEn, style.descMs),
                    style: TextStyle(
                      fontSize: 12.8,
                      height: 1.45,
                      color: Colors.white.withValues(alpha: 0.90),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // SUPPORTING VISUAL CUES (MODULE 1B: REDNESS, ACNE/BLEMISH, DARK SPOTS)
          if (pred.visualCues != null) ...[
            _buildVisualCuesCard(context, pred.visualCues!),
            const SizedBox(height: 14),
          ],

          // PROBABILITY BREAKDOWN & NEXT ACTIONS
          LiquidGlassBox(
            radius: 24,
            blurSigma: 26,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Class probability breakdown',
                    'Taburan kebarangkalian kelas',
                  ),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: _inkDeep,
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

                const SizedBox(height: 8),

                // ROUTINE PREVIEW TILE (VISUAL ILLUSTRATION ONLY)
                Pressable(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SkinFutureForecastScreen(
                          initialImageBytes: _capturedImageBytes,
                          skinType: pred.skinType,
                          confidence: pred.confidence,
                          onExploreProducts: widget.onNextDiscoverTap,
                          onStartQuiz: widget.onNextQuizTap,
                        ),
                      ),
                    );
                  },
                  child: LiquidGlassBox(
                    radius: 20,
                    blurSigma: 24,
                    gradient: AppTheme.emeraldGlassGradient,
                    darkSurface: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.auto_fix_high_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr(
                                  '5-Year Routine Preview',
                                  'Pratonton Rutin 5 Tahun',
                                ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                context.tr(
                                  'Visual illustration comparing consistent care vs no SPF',
                                  'Ilustrasi visual rutin konsisten lawan tanpa SPF',
                                ),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.78),
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: Colors.white70,
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                if (widget.onNextDiscoverTap != null) ...[
                  _pinePrimaryButton(
                    height: 48,
                    label: context.tr(
                      'View matched products',
                      'Lihat produk padan',
                    ),
                    icon: Icons.shopping_bag_rounded,
                    onPressed: widget.onNextDiscoverTap,
                  ),
                  const SizedBox(height: 8),
                ],
                if (widget.onNextQuizTap != null) ...[
                  _frostedSecondaryButton(
                    onPressed: widget.onNextQuizTap,
                    icon: Icons.quiz_rounded,
                    label: context.tr(
                      'Update 2-min skin quiz',
                      'Kemaskini kuiz kulit 2 minit',
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                _frostedSecondaryButton(
                  onPressed: _isSelectedForRecs ? null : _useForRecommendations,
                  icon: _isSelectedForRecs
                      ? Icons.check_circle
                      : Icons.auto_awesome,
                  label: _isSelectedForRecs
                      ? context.tr(
                          'Selected for Discover matches',
                          'Dipilih untuk cadangan Teroka',
                        )
                      : context.tr(
                          'Use this scan for recommendations',
                          'Guna imbasan ini untuk cadangan',
                        ),
                ),
                const SizedBox(height: 8),
                _frostedSecondaryButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SkinPassportScreen(),
                      ),
                    );
                  },
                  icon: Icons.qr_code_2_rounded,
                  label: context.tr(
                    'Open QR Skin Passport',
                    'Buka Pasport Kulit QR',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisualCuesCard(BuildContext context, VisualSkinCues cues) {
    Widget cueRow({
      required String label,
      required int score,
      required Color color,
    }) {
      final level = context.tr(
        VisualSkinCues.levelEn(score),
        VisualSkinCues.levelMs(score),
      );
      return Padding(
        padding: const EdgeInsets.only(bottom: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _inkDeep,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$level · $score%',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (score / 100).clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: Colors.white.withValues(alpha: 0.65),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ],
        ),
      );
    }

    return LiquidGlassBox(
      radius: 24,
      blurSigma: 26,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(
              'Supporting visual cues',
              'Petunjuk visual sokongan',
            ),
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: _inkDeep,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.tr(
              'Surface tone and texture estimate combined with your Skin Quiz.',
              'Anggaran tona dan tekstur permukaan untuk digabung dengan Kuiz Kulit.',
            ),
            style: const TextStyle(
              fontSize: 12,
              color: _mutedOlive,
              height: 1.38,
            ),
          ),
          const SizedBox(height: 14),
          cueRow(
            label: context.tr('Redness', 'Kemerahan'),
            score: cues.rednessScore,
            color: const Color(0xFFC85B4F),
          ),
          cueRow(
            label: context.tr('Acne / Blemish activity', 'Aktiviti Jerawat / Cela'),
            score: cues.blemishScore,
            color: const Color(0xFFD08335),
          ),
          cueRow(
            label: context.tr('Dark spots / Uneven tone', 'Bintik Gelap / Tona Tidak Sekata'),
            score: cues.darkSpotScore,
            color: const Color(0xFF5D6A4E),
          ),
          Text(
            cues.isTrainedModel
                ? context.tr(
                    'Predicted by on-device Skin Concerns CNN · Supporting info, not a medical diagnosis.',
                    'Diramal oleh model CNN Masalah Kulit dalam peranti · Info sokongan, bukan diagnosis perubatan.',
                  )
                : context.tr(
                    'Supporting visual surface estimate only; not a medical diagnosis.',
                    'Anggaran visual permukaan sokongan sahaja; bukan diagnosis perubatan.',
                  ),
            style: const TextStyle(
              fontSize: 11.2,
              fontStyle: FontStyle.italic,
              color: _mutedOlive,
            ),
          ),
        ],
      ),
    );
  }
}
