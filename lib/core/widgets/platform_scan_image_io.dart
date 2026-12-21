import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

/// Cross-platform scan thumbnail viewer (Mobile/Desktop implementation).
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
    if (path.isEmpty) return false;
    if (path.startsWith('data:image/')) return true;
    return File(path).existsSync();
  }

  static Future<void> deleteLocalFile(String path) async {
    if (path.isEmpty || path.startsWith('data:image/')) return;
    final f = File(path);
    if (await f.exists()) {
      await f.delete();
    }
  }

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

    final file = File(imagePath);
    if (!file.existsSync()) {
      return fallback ?? const SizedBox.shrink();
    }
    return Image.file(
      file,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, _, _) => fallback ?? const SizedBox.shrink(),
    );
  }
}
