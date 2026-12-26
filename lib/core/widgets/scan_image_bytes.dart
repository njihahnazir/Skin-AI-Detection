import 'dart:typed_data';

import 'scan_image_bytes_io.dart'
    if (dart.library.html) 'scan_image_bytes_web.dart' as loader;

/// Cross-platform helper that loads raw image bytes from either a local file
/// path (Android/iOS) or a base64 `data:image/...` URI (Web PWA).
Future<Uint8List?> loadScanImageBytes(String imagePath) =>
    loader.loadScanImageBytes(imagePath);
