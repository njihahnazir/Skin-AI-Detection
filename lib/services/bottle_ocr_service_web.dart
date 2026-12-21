class BottleOcrService {
  bool get isNativeOcrSupported => false;

  /// On Web browsers, native ML Kit OCR is unavailable; return empty so the UI
  /// guides the user to type/paste the ingredient list or test a sample bottle.
  Future<String> extractTextFromPath(String imagePath) async {
    return '';
  }

  Future<void> dispose() async {}
}
