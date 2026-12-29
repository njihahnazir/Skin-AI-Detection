import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import 'skin_assistant_sheet.dart';

enum _BotMood { happy, wink, curious, excited, dragging }

/// Reusable 3D Botanical Chibi Robot avatar widget (also used in the chatbot
/// header!) modeled faithfully after the user's 3D waving robot reference,
/// harmonised with Skin Atelier's luxury botanical emerald visor & glowing mint eyes.
class SkinBotAvatar extends StatelessWidget {
  final double size;
  final double wavePhase;
  final double hoverPhase;
  final bool isBlinking;
  final bool wideEyes;

  const SkinBotAvatar({
    super.key,
    this.size = 44,
    this.wavePhase = 0.5,
    this.hoverPhase = 0.3,
    this.isBlinking = false,
    this.wideEyes = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SkinBot3DPainter(
          mood: wideEyes ? _BotMood.dragging : _BotMood.happy,
          isBlinking: isBlinking,
          wavePhase: wavePhase,
          hoverPhase: hoverPhase,
          showShadow: false,
        ),
      ),
    );
  }
}

/// Expressive, animated, freely DRAGGABLE 3D Botanical AI robot mascot ("SkinBot").
/// Users can drag it anywhere on screen and it stays where they drop it;
/// tapping opens the Skin Atelier Skincare Advisor chat!
class FloatingSkinBot extends StatefulWidget {
  const FloatingSkinBot({super.key});

  @override
  State<FloatingSkinBot> createState() => _FloatingSkinBotState();
}

class _FloatingSkinBotState extends State<FloatingSkinBot>
    with TickerProviderStateMixin {
  static const double _botSize = 64.0;

  Offset? _pos;
  bool _isDragging = false;
  double _dragTilt = 0.0;
  bool _showHintBubble = false;
  String? _reactionText;

  _BotMood _mood = _BotMood.happy;
  bool _isBlinking = false;

  late final AnimationController _hoverCtrl;
  late final AnimationController _waveCtrl;
  Timer? _moodTimer;
  Timer? _blinkTimer;
  Timer? _hintTimer;
  Timer? _reactionTimer;

  @override
  void initState() {
    super.initState();

    _hoverCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);

    _moodTimer = Timer.periodic(const Duration(milliseconds: 4800), (_) {
      if (!mounted || _isDragging) return;
      const idleMoods = [
        _BotMood.happy,
        _BotMood.happy,
        _BotMood.wink,
        _BotMood.curious,
      ];
      final nextIdx = (idleMoods.indexOf(_mood) + 1) % idleMoods.length;
      setState(() => _mood = idleMoods[nextIdx]);
    });

    _blinkTimer = Timer.periodic(const Duration(milliseconds: 3600), (_) {
      if (!mounted || _isDragging) return;
      setState(() => _isBlinking = true);
      Future.delayed(const Duration(milliseconds: 150), () {
        if (mounted) setState(() => _isBlinking = false);
      });
    });

    _hintTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _showHintBubble) {
        setState(() => _showHintBubble = false);
      }
    });
  }

  @override
  void dispose() {
    _hoverCtrl.dispose();
    _waveCtrl.dispose();
    _moodTimer?.cancel();
    _blinkTimer?.cancel();
    _hintTimer?.cancel();
    _reactionTimer?.cancel();
    super.dispose();
  }

  void _showTemporaryReaction(String text) {
    _reactionTimer?.cancel();
    setState(() {
      _reactionText = text;
      _showHintBubble = false;
    });
    _reactionTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _reactionText = null);
    });
  }

  Future<void> _onTapBot() async {
    HapticFeedback.lightImpact();
    setState(() {
      _mood = _BotMood.excited;
      _showHintBubble = false;
      _reactionText = null;
    });
    await SkinAssistantSheet.show(context);
    if (!mounted) return;
    setState(() => _mood = _BotMood.happy);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final maxH = constraints.maxHeight;

        const minX = 8.0;
        const minY = 58.0;
        final maxX = math.max(minX, maxW - _botSize - 8.0);
        final maxY = math.max(minY, maxH - _botSize - 86.0);

        final current = _pos ?? Offset(maxX - 2, maxY - 8);
        final clampedX = current.dx.clamp(minX, maxX);
        final clampedY = current.dy.clamp(minY, maxY);

        final isOnRightHalf = clampedX > maxW * 0.45;
        final bubbleText = _reactionText ??
            (_showHintBubble
                ? context.tr('Hi! Ask SkinBot', 'Hai! Tanya SkinBot')
                : null);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (bubbleText != null)
              Positioned(
                left: isOnRightHalf ? null : clampedX,
                right: isOnRightHalf ? (maxW - clampedX - _botSize) : null,
                top: math.max(12.0, clampedY - 32),
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.deepForest.withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.34),
                      ),
                      boxShadow: AppTheme.softShadow,
                    ),
                    child: Text(
                      bubbleText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.0,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),

            Positioned(
              left: clampedX,
              top: clampedY,
              child: GestureDetector(
                onTap: _onTapBot,
                onPanStart: (_) {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _isDragging = true;
                    _mood = _BotMood.dragging;
                    _showHintBubble = false;
                  });
                },
                onPanUpdate: (details) {
                  setState(() {
                    final base = _pos ?? Offset(clampedX, clampedY);
                    _pos = Offset(
                      (base.dx + details.delta.dx).clamp(minX, maxX),
                      (base.dy + details.delta.dy).clamp(minY, maxY),
                    );
                    _dragTilt = (details.delta.dx * 0.025).clamp(-0.26, 0.26);
                  });
                },
                onPanEnd: (_) {
                  setState(() {
                    _isDragging = false;
                    _dragTilt = 0.0;
                    _mood = _BotMood.excited;
                  });
                  _showTemporaryReaction(
                    context.tr('Staying here!', 'Saya duduk sini!'),
                  );
                  Future.delayed(const Duration(milliseconds: 1400), () {
                    if (mounted && !_isDragging) {
                      setState(() => _mood = _BotMood.happy);
                    }
                  });
                },
                child: AnimatedBuilder(
                  animation: Listenable.merge([_hoverCtrl, _waveCtrl]),
                  builder: (context, _) {
                    final hoverDy = _isDragging
                        ? -4.0
                        : math.sin(_hoverCtrl.value * math.pi) * -5.5;
                    final scale = _isDragging ? 1.12 : 1.0;
                    final angle = _isDragging
                        ? _dragTilt
                        : (_mood == _BotMood.curious
                            ? 0.07 * math.sin(_waveCtrl.value * math.pi)
                            : 0.0);

                    return Transform.translate(
                      offset: Offset(0, hoverDy),
                      child: Transform.rotate(
                        angle: angle,
                        child: AnimatedScale(
                          scale: scale,
                          duration: const Duration(milliseconds: 160),
                          child: SizedBox(
                            width: _botSize,
                            height: _botSize,
                            child: CustomPaint(
                              painter: _SkinBot3DPainter(
                                mood: _mood,
                                isBlinking: _isBlinking,
                                wavePhase: _waveCtrl.value,
                                hoverPhase: _hoverCtrl.value,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// High-craft 3D-shaded botanical chibi robot painter:
/// - Smooth pearl-white rounded helmet with top crest
/// - Side headphone ear cups + angled botanical sage-emerald fins
/// - Floating teardrop torso with curved sage-emerald chest shield & pine belt
/// - Left resting flipper + animated waving right flipper arm
/// - Deep glossy dark-emerald glass visor with curved top-right specular reflection
/// - Luminous glowing mint-emerald happy curved eyes (`^  ^`) harmonised with Skin Atelier!
class _SkinBot3DPainter extends CustomPainter {
  final _BotMood mood;
  final bool isBlinking;
  final double wavePhase;
  final double hoverPhase;
  final bool showShadow;

  const _SkinBot3DPainter({
    required this.mood,
    required this.isBlinking,
    required this.wavePhase,
    required this.hoverPhase,
    this.showShadow = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0; // Normalized 100x100 coordinate canvas
    canvas.save();
    canvas.scale(s, s);

    // 1. Soft floating ground shadow
    if (showShadow) {
      final sw = 38.0 - (hoverPhase * 6.0);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(50, 96.5), width: sw, height: 6.5),
        Paint()
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0)
          ..color = const Color(0xFF1A3A20).withValues(alpha: 0.24),
      );
    }

    // Shared 3D pearl-white shell shading
    Shader pearlShader(Rect rect) => const RadialGradient(
          center: Alignment(-0.35, -0.45),
          radius: 1.15,
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFF3F6F2),
            Color(0xFFDCE5DB),
            Color(0xFFC2CFC1),
          ],
          stops: [0.0, 0.42, 0.78, 1.0],
        ).createShader(rect);

    // Botanical sage-emerald accent shading (replaces cyan-teal from reference!)
    Shader sageAccentShader(Rect rect) => const LinearGradient(
          colors: [Color(0xFF69A874), Color(0xFF3E774A), Color(0xFF2B5936)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect);

    // 2. FLOATING TEARDROP TORSO (behind head chin)
    final torsoPath = Path()
      ..moveTo(31, 56)
      ..cubicTo(30, 76, 39, 90, 50, 90)
      ..cubicTo(61, 90, 70, 76, 69, 56)
      ..close();
    final torsoBounds = const Rect.fromLTWH(28, 54, 44, 38);
    canvas.drawPath(torsoPath, Paint()..shader = pearlShader(torsoBounds));

    // Dark botanical waist belt stripe
    canvas.drawPath(
      Path()
        ..moveTo(33.5, 73)
        ..quadraticBezierTo(50, 77, 66.5, 73),
      Paint()
        ..color = const Color(0xFF204529)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Curved sage-emerald chest shield plate
    final shieldPath = Path()
      ..moveTo(41, 65)
      ..quadraticBezierTo(50, 62.5, 59, 65)
      ..quadraticBezierTo(60, 76, 50, 81)
      ..quadraticBezierTo(40, 76, 41, 65)
      ..close();
    canvas.drawPath(
      shieldPath,
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6)
        ..color = const Color(0xFF1A3A20).withValues(alpha: 0.22),
    );
    canvas.drawPath(
      shieldPath,
      Paint()..shader = sageAccentShader(const Rect.fromLTWH(40, 62, 20, 20)),
    );
    // Tiny specular highlight along top of chest shield
    canvas.drawArc(
      const Rect.fromLTWH(42.5, 64, 15, 6),
      math.pi * 1.1,
      math.pi * 0.8,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );

    // 3. LEFT RESTING FLIPPER ARM
    canvas.save();
    canvas.translate(30, 64);
    canvas.rotate(0.45);
    final leftArmRect = Rect.fromCenter(center: const Offset(-4, 7), width: 11, height: 22);
    canvas.drawOval(leftArmRect, Paint()..shader = pearlShader(leftArmRect));
    canvas.restore();

    // 4. RIGHT ANIMATED WAVING FLIPPER ARM!
    final waveAngle = -0.78 - (math.sin(wavePhase * math.pi) * 0.34);
    canvas.save();
    canvas.translate(68, 63);
    canvas.rotate(waveAngle);
    final rightArmRect = Rect.fromCenter(center: const Offset(9, -2), width: 22, height: 11.5);
    canvas.drawOval(rightArmRect, Paint()..shader = pearlShader(rightArmRect));
    canvas.restore();

    // 5. SIDE EAR CUPS + ANGLED BOTANICAL EAR FINS
    // Left fin
    final leftFin = Path()
      ..moveTo(18, 37)
      ..lineTo(20, 17)
      ..quadraticBezierTo(23, 14, 26, 17)
      ..lineTo(26, 37)
      ..close();
    canvas.drawPath(
      leftFin,
      Paint()..shader = sageAccentShader(const Rect.fromLTWH(18, 14, 10, 24)),
    );
    // Right fin
    final rightFin = Path()
      ..moveTo(74, 37)
      ..lineTo(74, 17)
      ..quadraticBezierTo(77, 14, 80, 17)
      ..lineTo(82, 37)
      ..close();
    canvas.drawPath(
      rightFin,
      Paint()..shader = sageAccentShader(const Rect.fromLTWH(72, 14, 10, 24)),
    );

    // Left ear cup
    final leftEarRect = Rect.fromCenter(center: const Offset(19, 44), width: 11, height: 18);
    canvas.drawOval(leftEarRect, Paint()..shader = pearlShader(leftEarRect));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(15.5, 44), width: 4, height: 9),
      Paint()..color = const Color(0xFF193520),
    );
    // Right ear cup
    final rightEarRect = Rect.fromCenter(center: const Offset(81, 44), width: 11, height: 18);
    canvas.drawOval(rightEarRect, Paint()..shader = pearlShader(rightEarRect));

    // 6. TOP HELMET CREST RIDGE
    final crestRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(39, 9, 22, 11),
      const Radius.circular(5.5),
    );
    canvas.drawRRect(crestRect, Paint()..shader = pearlShader(crestRect.outerRect));

    // 7. MAIN 3D ROUNDED PEARL-WHITE HELMET HEAD
    final headRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(21, 15, 58, 46),
      const Radius.circular(25),
    );
    // Subtle chin drop shadow onto torso
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 61), width: 42, height: 7),
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5)
        ..color = const Color(0xFF1E3B23).withValues(alpha: 0.22),
    );
    canvas.drawRRect(headRect, Paint()..shader = pearlShader(headRect.outerRect));

    // 8. GLOSSY DEEP FOREST-EMERALD GLASS VISOR (replaces blue visor!)
    final visorPath = Path()
      ..moveTo(32, 26)
      ..cubicTo(42, 23.5, 58, 23.5, 68, 26)
      ..cubicTo(74.5, 29, 75.5, 44, 69, 51.5)
      ..cubicTo(62, 56, 56, 54, 50, 53)
      ..cubicTo(44, 54, 38, 56, 31, 51.5)
      ..cubicTo(24.5, 44, 25.5, 29, 32, 26)
      ..close();

    // Subtle inset white bevel rim around visor
    canvas.drawPath(
      visorPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.82)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    final visorGrad = const RadialGradient(
      center: Alignment(0.0, 0.15),
      radius: 0.85,
      colors: [
        Color(0xFF286939), // luminous inner emerald glow
        Color(0xFF174725), // deep botanical forest
        Color(0xFF0C2A15), // glossy dark pine edge
      ],
      stops: [0.0, 0.58, 1.0],
    ).createShader(const Rect.fromLTWH(25, 23, 50, 34));
    canvas.drawPath(visorPath, Paint()..shader = visorGrad);

    // Signature glossy curved glass glare on top-right of visor!
    canvas.save();
    canvas.clipPath(visorPath);
    final glarePath = Path()
      ..moveTo(52, 24)
      ..quadraticBezierTo(67, 24, 71, 37)
      ..quadraticBezierTo(60, 36, 52, 24)
      ..close();
    canvas.drawPath(
      glarePath,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.38),
            Colors.white.withValues(alpha: 0.04),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ).createShader(const Rect.fromLTWH(50, 23, 24, 18)),
    );
    canvas.restore();

    // 9. GLOWING LUMINOUS MINT-EMERALD EYES (harmonised with Skin Atelier!)
    const eyeGlowColor = Color(0xFF6EF59A);
    const eyeCoreColor = Color(0xFFECFFF2);

    final glowPaint = Paint()
      ..color = eyeGlowColor.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.2
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.2);

    final corePaint = Paint()
      ..color = eyeCoreColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;

    const leftCenter = Offset(40.5, 40.0);
    const rightCenter = Offset(59.5, 40.0);

    void drawHappyArch(Offset c) {
      final arch = Path()
        ..moveTo(c.dx - 5.2, c.dy + 2.0)
        ..quadraticBezierTo(c.dx, c.dy - 5.0, c.dx + 5.2, c.dy + 2.0);
      canvas.drawPath(arch, glowPaint);
      canvas.drawPath(arch, corePaint);
    }

    void drawOpenGlowEye(Offset c, double rx, double ry) {
      final r = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
      canvas.drawOval(
        r,
        Paint()
          ..color = eyeGlowColor.withValues(alpha: 0.85)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
      );
      canvas.drawOval(r, Paint()..color = eyeCoreColor);
    }

    if (isBlinking) {
      canvas.drawLine(
        Offset(leftCenter.dx - 4.8, leftCenter.dy),
        Offset(leftCenter.dx + 4.8, leftCenter.dy),
        glowPaint,
      );
      canvas.drawLine(
        Offset(leftCenter.dx - 4.8, leftCenter.dy),
        Offset(leftCenter.dx + 4.8, leftCenter.dy),
        corePaint,
      );
      canvas.drawLine(
        Offset(rightCenter.dx - 4.8, rightCenter.dy),
        Offset(rightCenter.dx + 4.8, rightCenter.dy),
        glowPaint,
      );
      canvas.drawLine(
        Offset(rightCenter.dx - 4.8, rightCenter.dy),
        Offset(rightCenter.dx + 4.8, rightCenter.dy),
        corePaint,
      );
    } else if (mood == _BotMood.dragging) {
      // Wide glowing excited eyes when dragged!
      drawOpenGlowEye(leftCenter, 4.6, 5.4);
      drawOpenGlowEye(rightCenter, 4.6, 5.4);
    } else if (mood == _BotMood.wink) {
      drawOpenGlowEye(leftCenter, 4.0, 4.6);
      drawHappyArch(rightCenter);
    } else if (mood == _BotMood.curious) {
      drawOpenGlowEye(Offset(leftCenter.dx + 1.5, leftCenter.dy), 3.9, 4.5);
      drawOpenGlowEye(Offset(rightCenter.dx + 1.5, rightCenter.dy), 3.9, 4.5);
    } else {
      // Signature joyful glowing mint curved eyes (^  ^) matching the uploaded mascot!
      drawHappyArch(leftCenter);
      drawHappyArch(rightCenter);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SkinBot3DPainter old) =>
      old.mood != mood ||
      old.isBlinking != isBlinking ||
      old.wavePhase != wavePhase ||
      old.hoverPhase != hoverPhase ||
      old.showShadow != showShadow;
}
