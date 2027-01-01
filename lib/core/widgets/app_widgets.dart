import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../theme/app_theme.dart';
import 'liquid_glass_shader.dart';

/// Fade + slide-up entrance. Use [index] to stagger lists.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  final double offset;
  final Duration duration;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 24,
    this.duration = const Duration(milliseconds: 520),
  });

  @override
  Widget build(BuildContext context) {
    final delayFraction = math.min(index * 0.08, 0.6);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration + Duration(milliseconds: (index * 70).clamp(0, 600)),
      curve: Interval(delayFraction, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * offset),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Scale-down on press for a tactile feel.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.97,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 120),
        child: widget.child,
      ),
    );
  }
}

/// Directional iOS 26 prismatic curved specular glass rim painter:
/// crisp white along top-left arc, whisper mint & warm champagne along sides,
/// and bright refraction catchlight at bottom-right.
class _GlassRimPainter extends CustomPainter {
  final double radius;
  final double strokeWidth;
  final bool darkSurface;

  const _GlassRimPainter({
    required this.radius,
    this.strokeWidth = 1.25,
    this.darkSurface = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final clampedR = math.min(radius, math.min(size.width, size.height) / 2);
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth / 2),
      Radius.circular(clampedR),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        colors: darkSurface
            ? [
                Colors.white.withValues(alpha: 0.48),
                const Color(0xFFECDEBA).withValues(alpha: 0.16),
                const Color(0xFFBAE0BE).withValues(alpha: 0.22),
                Colors.white.withValues(alpha: 0.34),
              ]
            : [
                Colors.white.withValues(alpha: 0.94),
                const Color(0xFFF6E8C6).withValues(alpha: 0.42),
                const Color(0xFFC6E8CC).withValues(alpha: 0.30),
                Colors.white.withValues(alpha: 0.74),
              ],
        stops: const [0.0, 0.32, 0.68, 1.0],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);

    // Subtle upper optical meniscus reflection
    final sheenRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        strokeWidth,
        strokeWidth,
        math.max(0, size.width - strokeWidth * 2),
        math.max(0, size.height * 0.38),
      ),
      Radius.circular(math.max(0, clampedR - strokeWidth)),
    );
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: darkSurface ? 0.14 : 0.34),
          Colors.white.withValues(alpha: 0.0),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(sheenRect.outerRect);
    canvas.drawRRect(sheenRect, sheenPaint);
  }

  @override
  bool shouldRepaint(covariant _GlassRimPainter old) =>
      old.radius != radius ||
      old.strokeWidth != strokeWidth ||
      old.darkSurface != darkSurface;
}

/// Elevated Apple iOS 26 "Liquid Glass" tactile card with real frosted
/// BackdropFilter translucency, prismatic specular rim & inner meniscus sheen.
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;
  final double radius;
  final BoxBorder? border;
  final bool enableBackdropBlur;

  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.onTap,
    this.color,
    this.gradient,
    this.radius = AppTheme.radiusMd,
    this.border,
    this.enableBackdropBlur = false,
  });

  @override
  Widget build(BuildContext context) {
    final useGlass = gradient == null && color == null;
    final isDarkGradient = gradient != null &&
        gradient != AppTheme.softGradient;

    final innerContent = CustomPaint(
      foregroundPainter: border == null
          ? _GlassRimPainter(
              radius: radius,
              darkSurface: isDarkGradient,
            )
          : null,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: gradient == null ? color : null,
          gradient: gradient ?? (useGlass ? AppTheme.glassSurfaceGradient : null),
          borderRadius: BorderRadius.circular(radius),
          border: border,
        ),
        child: child,
      ),
    );

    final card = Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: isDarkGradient ? AppTheme.glowShadow : AppTheme.softShadow,
      ),
      child: (enableBackdropBlur && (useGlass || isDarkGradient))
          ? ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: BackdropFilter(
                filter: LiquidGlassShaderEngine.buildBackdropFilter(
                  blurSigma: 18,
                  radius: radius,
                ),
                child: innerContent,
              ),
            )
          : innerContent,
    );
    if (onTap == null) return card;
    return Pressable(onTap: onTap, child: card);
  }
}

/// Real frosted Apple iOS 26 "Liquid Glass" surface with GLSL optical refraction
/// on Impeller GPU (Android APK) + 26px multi-layer optical frosted blur on Web.
class LiquidGlassBox extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final double blurSigma;
  final Gradient? gradient;
  final BoxBorder? border;
  final List<BoxShadow>? shadows;
  final bool darkSurface;
  final bool enableBackdropBlur;

  const LiquidGlassBox({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin,
    this.radius = AppTheme.radiusMd,
    this.blurSigma = 24,
    this.gradient,
    this.border,
    this.shadows,
    this.darkSurface = false,
    this.enableBackdropBlur = false,
  });

  @override
  Widget build(BuildContext context) {
    final surface = CustomPaint(
      foregroundPainter: border == null
          ? _GlassRimPainter(
              radius: radius,
              strokeWidth: 1.45,
              darkSurface: darkSurface,
            )
          : null,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          gradient: gradient ?? AppTheme.glassSurfaceGradient,
          borderRadius: BorderRadius.circular(radius),
          border: border,
        ),
        child: child,
      ),
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadows ?? AppTheme.softShadow,
      ),
      child: enableBackdropBlur
          ? ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final sz =
                      constraints.hasBoundedWidth && constraints.hasBoundedHeight
                          ? Size(constraints.maxWidth, constraints.maxHeight)
                          : null;
                  return BackdropFilter(
                    filter: LiquidGlassShaderEngine.buildBackdropFilter(
                      blurSigma: blurSigma,
                      size: sz,
                      radius: radius,
                    ),
                    child: surface,
                  );
                },
              ),
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: surface,
            ),
    );
  }
}

/// Signature iOS 26 true-50% circular frosted glass icon button (Nata Nova
/// Control Center style) with specular curved glass edge.
class GlassCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size;
  final Color iconColor;

  const GlassCircleButton({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.size = 38,
    this.iconColor = AppTheme.ink,
  });

  @override
  Widget build(BuildContext context) {
    final btn = Pressable(
      onTap: onTap,
      scale: 0.92,
      child: LiquidGlassBox(
        radius: 999,
        blurSigma: 22,
        shadows: [
          BoxShadow(
            color: const Color(0xFF18361E).withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.48, color: iconColor),
        ),
      ),
    );
    if (tooltip == null) return btn;
    return Tooltip(message: tooltip!, child: btn);
  }
}

/// Sunlight Eucalyptus Bokeh + Warm Morning Sunlight Shaft + Porcelain Silk Cream
/// luxury canvas behind all iOS 26 Liquid Glass panels so frosted blur & edge
/// refraction are visibly alive across every screen!
class VerdiktAuraBackdrop extends StatelessWidget {
  final Widget child;

  const VerdiktAuraBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFFFAF9F4), // morning porcelain linen
                  Color(0xFFF2EFE6), // warm oat cream
                  Color(0xFFDFE9DC), // quiet botanical sage
                  Color(0xFFC7D9C5), // celadon mist
                ],
                stops: [0.0, 0.36, 0.72, 1.0],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
        ),
        // Soft-focus botanical eucalyptus foliage bokeh & sunlit caustics
        const Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _BotanicalBokehPainter(),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _BotanicalBokehPainter extends CustomPainter {
  const _BotanicalBokehPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Warm diagonal morning sunlight shaft (top-left -> mid-right)
    final beamPaint = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 42)
      ..shader = LinearGradient(
        colors: [
          const Color(0xFFFFFAEC).withValues(alpha: 0.78),
          const Color(0xFFF6E9CD).withValues(alpha: 0.28),
          Colors.white.withValues(alpha: 0.0),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromLTWH(0, 0, w, h * 0.55));
    final beamPath = Path()
      ..moveTo(-40, h * 0.14)
      ..lineTo(w * 0.68, -40)
      ..lineTo(w * 0.96, h * 0.12)
      ..lineTo(-40, h * 0.52)
      ..close();
    canvas.drawPath(beamPath, beamPaint);

    // 2. Soft out-of-focus eucalyptus botanical leaves (gives rich refraction contrast!)
    void drawBokehLeaf({
      required Offset center,
      required double rx,
      required double ry,
      required double angleRad,
      required Color startColor,
      required Color endColor,
      double blur = 22,
    }) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angleRad);
      final rect = Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2);
      final p = Paint()
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur)
        ..shader = LinearGradient(
          colors: [startColor, endColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect);
      canvas.drawOval(rect, p);
      canvas.restore();
    }

    drawBokehLeaf(
      center: Offset(w * 0.86, h * 0.11),
      rx: 84,
      ry: 34,
      angleRad: -0.54,
      startColor: const Color(0xFF2D5A38).withValues(alpha: 0.36),
      endColor: const Color(0xFF5D9264).withValues(alpha: 0.14),
      blur: 28,
    );
    drawBokehLeaf(
      center: Offset(w * 0.94, h * 0.22),
      rx: 64,
      ry: 26,
      angleRad: 0.26,
      startColor: const Color(0xFF4D8057).withValues(alpha: 0.28),
      endColor: const Color(0xFF8BB78B).withValues(alpha: 0.10),
      blur: 26,
    );
    drawBokehLeaf(
      center: Offset(w * 0.09, h * 0.60),
      rx: 88,
      ry: 38,
      angleRad: 0.42,
      startColor: const Color(0xFF467A51).withValues(alpha: 0.28),
      endColor: const Color(0xFF94BE92).withValues(alpha: 0.10),
      blur: 28,
    );
    drawBokehLeaf(
      center: Offset(w * 0.88, h * 0.72),
      rx: 88,
      ry: 36,
      angleRad: -0.38,
      startColor: const Color(0xFF2B5938).withValues(alpha: 0.48),
      endColor: const Color(0xFF6B9C70).withValues(alpha: 0.20),
    );
    drawBokehLeaf(
      center: Offset(w * 0.20, h * 0.90),
      rx: 104,
      ry: 46,
      angleRad: -0.32,
      startColor: const Color(0xFF234D30).withValues(alpha: 0.52),
      endColor: const Color(0xFF5B8F62).withValues(alpha: 0.20),
    );

    // 3. Soft champagne-cream & mist-white luminous bokeh blooms
    canvas.drawCircle(
      Offset(w * 0.22, h * 0.31),
      92,
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 46)
        ..color = const Color(0xFFFAF1DC).withValues(alpha: 0.72),
    );
    canvas.drawCircle(
      Offset(w * 0.74, h * 0.46),
      78,
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 42)
        ..color = Colors.white.withValues(alpha: 0.58),
    );
  }

  @override
  bool shouldRepaint(covariant _BotanicalBokehPainter old) => false;
}

/// Minimalist Verdikt-style bracketed `[S]` Skin Atelier monogram emblem.
class VerdiktBracketMark extends StatelessWidget {
  final double size;
  final Color color;

  const VerdiktBracketMark({
    super.key,
    this.size = 34,
    this.color = AppTheme.plum,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BracketPainter(color: color),
        child: Center(
          child: Text(
            'S',
            style: TextStyle(
              fontSize: size * 0.48,
              fontWeight: FontWeight.w700,
              color: color,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _BracketPainter extends CustomPainter {
  final Color color;
  const _BracketPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.085
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;
    final len = w * 0.25;
    final r = w * 0.16;

    // Top-left corner
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(len, 0),
      paint,
    );
    // Top-right corner
    canvas.drawPath(
      Path()
        ..moveTo(w - len, 0)
        ..lineTo(w - r, 0)
        ..quadraticBezierTo(w, 0, w, r)
        ..lineTo(w, len),
      paint,
    );
    // Bottom-left corner
    canvas.drawPath(
      Path()
        ..moveTo(0, h - len)
        ..lineTo(0, h - r)
        ..quadraticBezierTo(0, h, r, h)
        ..lineTo(len, h),
      paint,
    );
    // Bottom-right corner
    canvas.drawPath(
      Path()
        ..moveTo(w - len, h)
        ..lineTo(w - r, h)
        ..quadraticBezierTo(w, h, w, h - r)
        ..lineTo(w, h - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _BracketPainter old) => old.color != color;
}

/// Section title with optional trailing action.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
          ),
          if (actionLabel != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.roseDeep,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small rounded label.
class TagChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final bool filled;

  const TagChip({
    super.key,
    required this.label,
    this.color = AppTheme.plum,
    this.icon,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: filled ? Colors.white : color),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: filled ? Colors.white : color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// CourseFlow crisp solid-black primary button (`12px` radius).
class GradientButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Gradient gradient;
  final bool loading;
  final double height;

  const GradientButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.gradient = AppTheme.obsidianGradient,
    this.loading = false,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Pressable(
      onTap: enabled ? onPressed : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: enabled ? 1 : 0.55,
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.24),
              width: 1.1,
            ),
            boxShadow: enabled ? AppTheme.glowShadow : null,
          ),
          child: loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: Colors.white, size: 19),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Circular progress ring with centred label (used for confidence / match %).
class ScoreRing extends StatelessWidget {
  final double percent; // 0–100
  final double size;
  final Color color;
  final double stroke;
  final Widget? center;
  final Color trackColor;

  const ScoreRing({
    super.key,
    required this.percent,
    this.size = 96,
    this.color = AppTheme.plum,
    this.stroke = 9,
    this.center,
    this.trackColor = AppTheme.sand,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: (percent.clamp(0, 100)) / 100),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(
                value: value,
                strokeWidth: stroke,
                strokeCap: StrokeCap.round,
                backgroundColor: trackColor,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
            center ??
                Text(
                  '${(value * 100).round()}%',
                  style: TextStyle(
                    fontSize: size * 0.22,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal labelled bar (e.g. probability per class).
class LabeledBar extends StatelessWidget {
  final String label;
  final double percent; // 0–100
  final Color color;
  final bool highlight;

  const LabeledBar({
    super.key,
    required this.label,
    required this.percent,
    required this.color,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
                    color: highlight ? AppTheme.ink : AppTheme.muted,
                  ),
                ),
              ),
              Text(
                '${percent.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: highlight ? color : AppTheme.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: percent.clamp(0, 100) / 100),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 9,
                backgroundColor: AppTheme.sand,
                valueColor: AlwaysStoppedAnimation(
                  highlight ? color : color.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Friendly empty / info state.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: FadeSlideIn(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppTheme.softGradient,
                ),
                child: Icon(icon, size: 42, color: AppTheme.plum),
              ),
              const SizedBox(height: 22),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTheme.display(24),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.muted,
                  height: 1.5,
                  fontSize: 14,
                ),
              ),
              if (actionLabel != null) ...[
                const SizedBox(height: 26),
                SizedBox(
                  width: 240,
                  child: GradientButton(
                    label: actionLabel!,
                    onPressed: onAction,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Product thumbnail showing real Watsons product photo when available,
/// with a luxury category-gradient icon fallback offline or when missing.
class ProductThumb extends StatelessWidget {
  final String category;
  final String? imageUrl;
  final double size;
  final double radius;

  const ProductThumb({
    super.key,
    required this.category,
    this.imageUrl,
    this.size = 64,
    this.radius = 18,
  });

  static ({IconData icon, List<Color> colors}) styleFor(String category) {
    final c = category.toLowerCase();
    if (c.contains('sunscreen')) {
      return (
        icon: Icons.wb_sunny_rounded,
        colors: const [Color(0xFFFCE2B6), Color(0xFFF3B77E)],
      );
    }
    if (c.contains('cleanser') || c.contains('wash') || c.contains('remover')) {
      return (
        icon: Icons.bubble_chart_rounded,
        colors: const [Color(0xFFC5DAF9), Color(0xFF7FA2E6)],
      );
    }
    if (c.contains('serum') || c.contains('essence') || c.contains('ampoule')) {
      return (
        icon: Icons.science_rounded,
        colors: const [Color(0xFFC9C4F8), Color(0xFF7A88E2)],
      );
    }
    if (c.contains('toner') || c.contains('lotion')) {
      return (
        icon: Icons.water_drop_rounded,
        colors: const [Color(0xFFC4ECDD), Color(0xFF68C5A5)],
      );
    }
    if (c.contains('mask')) {
      return (
        icon: Icons.face_retouching_natural_rounded,
        colors: const [Color(0xFFD8DDFC), Color(0xFF93A5ED)],
      );
    }
    if (c.contains('moist') || c.contains('cream') || c.contains('balm')) {
      return (
        icon: Icons.spa_rounded,
        colors: const [Color(0xFFFAD8DF), Color(0xFFEC9EB0)],
      );
    }
    return (
      icon: Icons.local_florist_rounded,
      colors: const [Color(0xFFE3EAF8), Color(0xFFB5C4E8)],
    );
  }

  Widget _fallback() {
    final s = styleFor(category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          colors: s.colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(s.icon, color: Colors.white, size: size * 0.46),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim() ?? '';
    if (url.isEmpty || !url.startsWith('http')) {
      return _fallback();
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppTheme.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _fallback(),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return _fallback();
        },
      ),
    );
  }
}

/// EN / BM toggle pill.
class LanguageToggle extends StatelessWidget {
  final bool light;
  const LanguageToggle({super.key, this.light = false});

  @override
  Widget build(BuildContext context) {
    final controller = LanguageScope.of(context);
    final ms = controller.isMalay;
    final fg = light ? Colors.white : AppTheme.plum;
    final bg = light
        ? Colors.white.withValues(alpha: 0.18)
        : AppTheme.plum.withValues(alpha: 0.08);

    Widget seg(String label, bool active) => AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: active ? (light ? Colors.white : AppTheme.plum) : null,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: active ? (light ? AppTheme.plum : Colors.white) : fg,
            ),
          ),
        );

    return GestureDetector(
      onTap: controller.toggle,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: light ? bg : Colors.white.withValues(alpha: 0.68),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: light
                ? Colors.white.withValues(alpha: 0.30)
                : Colors.white.withValues(alpha: 0.92),
            width: 1.2,
          ),
          boxShadow: light ? null : AppTheme.softShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [seg('EN', !ms), seg('BM', ms)],
        ),
      ),
    );
  }
}
