import 'dart:convert';

import 'package:flutter/material.dart';

/// Cross-platform scan thumbnail viewer (Web / PWA implementation).
class PlatformScanImage extends StatelessWidget {
  final String imagePath;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? fallback;

  const PlatformScanImage({
    super.key,
    required this.imagePath,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.fallback,
  });

  static bool existsSync(String path) {
    return path.startsWith('data:image/') ||
        path.startsWith('blob:') ||
        path.startsWith('http');
  }

  static Future<void> deleteLocalFile(String path) async {}

  @override
  Widget build(BuildContext context) {
    if (imagePath.startsWith('data:image/')) {
      final commaIdx = imagePath.indexOf(',');
      if (commaIdx > 0) {
        try {
          final bytes = base64Decode(imagePath.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            fit: fit,
            width: width,
            height: height,
            errorBuilder: (_, _, _) => fallback ?? const SizedBox.shrink(),
          );
        } catch (_) {}
      }
    }
    if (imagePath.startsWith('blob:') || imagePath.startsWith('http')) {
      return Image.network(
        imagePath,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, _, _) => fallback ?? const SizedBox.shrink(),
      );
    }
    return fallback ?? const SizedBox.shrink();
  }
}
