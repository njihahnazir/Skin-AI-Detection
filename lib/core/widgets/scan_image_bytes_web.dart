import 'dart:convert';
import 'dart:typed_data';

Future<Uint8List?> loadScanImageBytes(String imagePath) async {
  final trimmed = imagePath.trim();
  if (trimmed.isEmpty) return null;
  if (trimmed.startsWith('data:image')) {
    final comma = trimmed.indexOf(',');
    if (comma > 0) {
      try {
        return base64Decode(trimmed.substring(comma + 1));
      } catch (_) {
        return null;
      }
    }
  }
  return null;
}
