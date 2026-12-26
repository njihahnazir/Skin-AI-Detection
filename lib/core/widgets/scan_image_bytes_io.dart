import 'dart:convert';
import 'dart:io';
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
  final file = File(trimmed);
  if (await file.exists()) {
    return file.readAsBytes();
  }
  return null;
}
