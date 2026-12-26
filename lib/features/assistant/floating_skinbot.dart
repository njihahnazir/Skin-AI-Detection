import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import 'skin_assistant_sheet.dart';

enum _BotMood { happy, wink, curious, excited, dragging }

/// Expressive, animated, freely DRAGGABLE floating AI robot mascot ("SkinBot").
/// Users can drag it anywhere on screen and it stays where they drop it;
/// tapping opens the SkinAI Skincare Advisor chat!
class FloatingSkinBot extends StatefulWidget {
  const FloatingSkinBot({super.key});

  @override
  State<FloatingSkinBot> createState() => _FloatingSkinBotState();
}

class _FloatingSkinBotState extends State<FloatingSkinBot>
    with TickerProviderStateMixin {
  static const double _botSize = 68.0;

  // Position relative to the viewport (initialized lazily to bottom-right)
  Offset? _pos;
  bool _isDragging = false;
  double _dragTilt = 0.0;
  bool _showHintBubble = true;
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

    // Gentle continuous floating hover motion
    _hoverCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    // Playful arm wave & antenna bounce
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    // Cycle cute natural idle emotions every 4.5 seconds
    _moodTimer = Timer.periodic(const Duration(milliseconds: 4500), (_) {
      if (!mounted || _isDragging) return;
      const idleMoods = [
        _BotMood.happy,
        _BotMood.wink,
        _BotMood.happy,
        _BotMood.curious,
      ];
      final nextIdx = (idleMoods.indexOf(_mood) + 1) % idleMoods.length;
      setState(() => _mood = idleMoods[nextIdx]);
    });

    // Natural eye blink every 3.4 seconds
    _blinkTimer = Timer.periodic(const Duration(milliseconds: 3400), (_) {
      if (!mounted || _isDragging) return;
      setState(() => _isBlinking = true);
      Future.delayed(const Duration(milliseconds: 160), () {
        if (mounted) setState(() => _isBlinking = false);
      });
    });

    // Auto-hide initial greeting bubble after 6 seconds so it stays unobtrusive
    _hintTimer = Timer(const Duration(seconds: 6), () {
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

        // Default starting position: cozy bottom-right above the bottom nav bar
        final current = _pos ?? Offset(maxX - 4, maxY - 12);
        final clampedX = current.dx.clamp(minX, maxX);
        final clampedY = current.dy.clamp(minY, maxY);

        final isOnRightHalf = clampedX > maxW * 0.45;
        final bubbleText = _reactionText ??
            (_showHintBubble
                ? context.tr('Hi! Ask SkinBot ✨', 'Hai! Tanya SkinBot ✨')
                : null);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Cute floating speech bubble beside the robot
            if (bubbleText != null)
              Positioned(
                left: isOnRightHalf ? null : clampedX + _botSize + 6,
                right: isOnRightHalf ? (maxW - clampedX) + 6 : null,
                top: clampedY + 12,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: 1,
                    duration: const Duration(milliseconds: 250),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.deepForest,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: AppTheme.softShadow,
                      ),
                      child: Text(
                        bubbleText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Draggable, bobbing, emotive AI robot mascot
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
                    context.tr('Staying here! 😊', 'Saya duduk sini! 😊'),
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
                        : math.sin(_hoverCtrl.value * math.pi) * -6.0;
                    final scale = _isDragging ? 1.12 : 1.0;
                    final angle = _isDragging
                        ? _dragTilt
                        : (_mood == _BotMood.curious
                            ? 0.08 * math.sin(_waveCtrl.value * math.pi)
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
                              painter: _SkinBotPainter(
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

/// Custom-painted cute botanical AI skincare robot with live eyes, mouth,
/// rosy cheeks, waving arms, and leaf-tipped glowing antenna.
class _SkinBotPainter extends CustomPainter {
  final _BotMood mood;
  final bool isBlinking;
  final double wavePhase;
  final double hoverPhase;

  const _SkinBotPainter({
    required this.mood,
    required this.isBlinking,
    required this.wavePhase,
    required this.hoverPhase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;

    // 1. Soft floating ground glow shadow
    final shadowWidth = 34.0 - (hoverPhase * 5.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, size.height - 3.5),
        width: shadowWidth,
        height: 7,
      ),
      Paint()..color = const Color(0xFF283E26).withValues(alpha: 0.18),
    );

    // 2. Cute botanical antenna + glowing leaf bud on top
    final antennaSwing = (wavePhase - 0.5) * 4.0;
    final stemPath = Path()
      ..moveTo(cx, 17)
      ..quadraticBezierTo(cx + antennaSwing * 0.5, 10, cx + antennaSwing, 6);
    canvas.drawPath(
      stemPath,
      Paint()
        ..color = const Color(0xFF476343)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // Tiny leaf on antenna
    final leafCenter = Offset(cx + antennaSwing + 4.5, 6.5);
    canvas.save();
    canvas.translate(leafCenter.dx, leafCenter.dy);
    canvas.rotate(-0.45);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 9, height: 5),
      Paint()..color = const Color(0xFF74B45E),
    );
    canvas.restore();

    // Glowing antenna bulb
    canvas.drawCircle(
      Offset(cx + antennaSwing, 6),
      4.0,
      Paint()
        ..color = mood == _BotMood.excited || mood == _BotMood.dragging
            ? const Color(0xFFF5C518)
            : const Color(0xFF8CD175),
    );

    // 3. Cute little waving side arms / ear pods
    final armLift = (mood == _BotMood.happy || mood == _BotMood.excited)
        ? math.sin(wavePhase * math.pi) * 5.0
        : 0.0;
    final podPaint = Paint()..color = const Color(0xFF567852);
    // Left arm
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(7.5, 39 - armLift * 0.6),
          width: 7.5,
          height: 14,
        ),
        const Radius.circular(6),
      ),
      podPaint,
    );
    // Right waving arm
    canvas.save();
    canvas.translate(size.width - 7.5, 39 - armLift);
    canvas.rotate(-0.35 * (armLift / 5.0));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 7.5, height: 14),
        const Radius.circular(6),
      ),
      podPaint,
    );
    canvas.restore();

    // 4. Glossy rounded white-sage robot head/body shell
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(10, 15, size.width - 20, size.height - 23),
      const Radius.circular(21),
    );
    final bodyGrad = const LinearGradient(
      colors: [Color(0xFFFFFFFF), Color(0xFFE2EFE0)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ).createShader(bodyRect.outerRect);
    canvas.drawRRect(bodyRect, Paint()..shader = bodyGrad);
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..color = const Color(0xFF476343)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // 5. Dark forest-green face visor screen
    final visorRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(15.5, 22, size.width - 31, 27),
      const Radius.circular(13),
    );
    canvas.drawRRect(
      visorRect,
      Paint()..color = const Color(0xFF1F3320),
    );

    // Subtle glass shine on top-left of visor
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(18.5, 24.5, 11, 3.2),
        const Radius.circular(4),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );

    // 6. Rosy cute cheeks inside visor
    final cheekPaint = Paint()
      ..color = const Color(0xFFFF9AA8).withValues(alpha: 0.42);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(22.5, 41.5), width: 6.5, height: 3.6),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width - 22.5, 41.5), width: 6.5, height: 3.6),
      cheekPaint,
    );

    // 7. Expressive glowing mint eyes & animated mouth based on mood!
    final eyeColor = mood == _BotMood.excited
        ? const Color(0xFFFFE066)
        : const Color(0xFF9DF29B);
    final eyePaint = Paint()
      ..color = eyeColor
      ..style = PaintingStyle.fill;
    final eyeStroke = Paint()
      ..color = eyeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    final leftEye = Offset(cx - 8.5, 34);
    final rightEye = Offset(cx + 8.5, 34);

    if (isBlinking) {
      // Closed blink lines
      canvas.drawLine(
        Offset(leftEye.dx - 3.5, leftEye.dy),
        Offset(leftEye.dx + 3.5, leftEye.dy),
        eyeStroke,
      );
      canvas.drawLine(
        Offset(rightEye.dx - 3.5, rightEye.dy),
        Offset(rightEye.dx + 3.5, rightEye.dy),
        eyeStroke,
      );
    } else if (mood == _BotMood.excited) {
      // Happy curved ^ ^ joyful eyes!
      _drawHappyArcEye(canvas, leftEye, eyeStroke);
      _drawHappyArcEye(canvas, rightEye, eyeStroke);
    } else if (mood == _BotMood.wink) {
      // Left bright eye, right playful wink arc
      canvas.drawCircle(leftEye, 3.6, eyePaint);
      canvas.drawCircle(
        Offset(leftEye.dx - 1, leftEye.dy - 1),
        1.1,
        Paint()..color = Colors.white,
      );
      _drawHappyArcEye(canvas, rightEye, eyeStroke);
    } else if (mood == _BotMood.dragging) {
      // Wide surprised "wheee!" eyes
      canvas.drawCircle(leftEye, 4.4, eyePaint);
      canvas.drawCircle(rightEye, 4.4, eyePaint);
      canvas.drawCircle(
        Offset(leftEye.dx - 1.2, leftEye.dy - 1.2),
        1.4,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(rightEye.dx - 1.2, rightEye.dy - 1.2),
        1.4,
        Paint()..color = Colors.white,
      );
    } else {
      // Bright friendly glowing eyes (slight shift when curious)
      final shiftX = mood == _BotMood.curious ? 1.8 : 0.0;
      canvas.drawCircle(Offset(leftEye.dx + shiftX, leftEye.dy), 3.6, eyePaint);
      canvas.drawCircle(Offset(rightEye.dx + shiftX, rightEye.dy), 3.6, eyePaint);
      canvas.drawCircle(
        Offset(leftEye.dx + shiftX - 1.0, leftEye.dy - 1.1),
        1.1,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(rightEye.dx + shiftX - 1.0, rightEye.dy - 1.1),
        1.1,
        Paint()..color = Colors.white,
      );
    }

    // 8. Expressive mouth
    final mouthStroke = Paint()
      ..color = eyeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    if (mood == _BotMood.dragging) {
      // Cute surprised 'o' mouth!
      canvas.drawCircle(Offset(cx, 42.5), 2.5, mouthStroke);
    } else if (mood == _BotMood.curious) {
      // Small gentle curious smile
      canvas.drawLine(Offset(cx - 3, 42.5), Offset(cx + 3, 42.0), mouthStroke);
    } else {
      // Sweet happy smile curve
      final smile = Path()
        ..moveTo(cx - 5, 41.0)
        ..quadraticBezierTo(cx, 45.2, cx + 5, 41.0);
      canvas.drawPath(smile, mouthStroke);
    }

    // 9. Small botanical chin badge dot
    canvas.drawCircle(
      Offset(cx, 54.5),
      2.3,
      Paint()..color = const Color(0xFF74B45E),
    );
  }

  void _drawHappyArcEye(Canvas canvas, Offset center, Paint paint) {
    final p = Path()
      ..moveTo(center.dx - 4.0, center.dy + 1.5)
      ..quadraticBezierTo(center.dx, center.dy - 4.2, center.dx + 4.0, center.dy + 1.5);
    canvas.drawPath(p, paint);
  }

  @override
  bool shouldRepaint(covariant _SkinBotPainter old) =>
      old.mood != mood ||
      old.isBlinking != isBlinking ||
      old.wavePhase != wavePhase ||
      old.hoverPhase != hoverPhase;
}
