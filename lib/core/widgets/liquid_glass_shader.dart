import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Runtime engine for Skin Atelier v4.0's Apple iOS 26 Liquid Glass shader.
///
/// - On **Android / iOS (Impeller GPU)**: compiles and runs `shaders/liquid_glass.frag`
///   inside `BackdropFilter` via `ui.ImageFilter.shader(...)` for genuine curved-edge
///   optical refraction & chromatic dispersion.
/// - On **Web (CanvasKit / Skwasm)** or headless widget tests: `isShaderFilterSupported`
///   evaluates to `false`, so it seamlessly falls back to multi-layer optical Gaussian
///   blur (`ui.ImageFilter.blur`) with zero runtime errors!
class LiquidGlassShaderEngine {
  static ui.FragmentProgram? _program;
  static bool _attempted = false;

  static Future<void> preload() async {
    if (_attempted) return;
    _attempted = true;
    if (kIsWeb || !ui.ImageFilter.isShaderFilterSupported) return;
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag');
    } catch (_) {
      _program = null;
    }
  }

  /// Builds the optimal `ImageFilter` for the current rendering backend.
  static ui.ImageFilter buildBackdropFilter({
    required double blurSigma,
    ui.Size? size,
    double radius = 22.0,
  }) {
    final program = _program;
    if (!kIsWeb &&
        ui.ImageFilter.isShaderFilterSupported &&
        program != null &&
        size != null &&
        size.width > 4 &&
        size.height > 4) {
      try {
        final shader = program.fragmentShader();
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, radius);
        return ui.ImageFilter.compose(
          outer: ui.ImageFilter.shader(shader),
          inner: ui.ImageFilter.blur(
            sigmaX: blurSigma * 0.55,
            sigmaY: blurSigma * 0.55,
          ),
        );
      } catch (_) {
        // Safe fallback below
      }
    }
    return ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma);
  }
}
