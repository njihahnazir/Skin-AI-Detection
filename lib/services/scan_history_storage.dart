import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'visual_skin_cue_analyzer.dart';

class ScanRecord {
  final String imagePath;
  final String skinType;
  final double confidence;
  final DateTime scannedAt;
  final Map<String, double> probabilities;
  final VisualSkinCues? visualCues;

  const ScanRecord({
    required this.imagePath,
    required this.skinType,
    required this.confidence,
    required this.scannedAt,
    this.probabilities = const {},
    this.visualCues,
  });

  Map<String, dynamic> toJson() {
    return {
      'imagePath': imagePath,
      'skinType': skinType,
      'confidence': confidence,
      'scannedAt': scannedAt.toIso8601String(),
      'probabilities': probabilities,
      if (visualCues != null) 'visualCues': visualCues!.toJson(),
    };
  }

  factory ScanRecord.fromJson(Map<String, dynamic> json) {
    final rawProbabilities = json['probabilities'];
    final probabilities = <String, double>{};
    if (rawProbabilities is Map) {
      rawProbabilities.forEach((key, value) {
        if (value is num) probabilities[key.toString()] = value.toDouble();
      });
    }

    VisualSkinCues? cues;
    final rawCues = json['visualCues'];
    if (rawCues is Map) {
      cues = VisualSkinCues.fromJson(Map<String, dynamic>.from(rawCues));
    }

    return ScanRecord(
      imagePath: json['imagePath'] as String,
      skinType: json['skinType'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      scannedAt: DateTime.parse(json['scannedAt'] as String),
      probabilities: probabilities,
      visualCues: cues,
    );
  }
}

class ScanHistoryStorage {
  static const String _storageKey = 'skinai_scan_history';
  static const String _selectedScanKey = 'skinai_selected_scan';

  /// Creates a stable identifier for a saved scan.
  String scanKey(ScanRecord scan) =>
      '${scan.imagePath}|${scan.scannedAt.toIso8601String()}';

  /// Returns the identifier of the scan selected for recommendations.
  Future<String?> getSelectedScanKey() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_selectedScanKey);
  }

  /// Saves the selected scan for use by the Discover recommendation screen.
  Future<void> setSelectedScan(ScanRecord scan) async {
    final preferences = await SharedPreferences.getInstance();
    final success = await preferences.setString(
      _selectedScanKey,
      scanKey(scan),
    );
    if (!success) {
      throw Exception('Unable to save the selected scan.');
    }
  }

  /// Clears the selected scan. Recommendations can then use questionnaire data only.
  Future<void> clearSelectedScan() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_selectedScanKey);
  }

  Future<List<ScanRecord>> getScans() async {
    final preferences = await SharedPreferences.getInstance();

    final savedData = preferences.getString(_storageKey);

    if (savedData == null) {
      return [];
    }

    try {
      final List<dynamic> decoded = jsonDecode(savedData);

      final records = decoded
          .map((item) => ScanRecord.fromJson(Map<String, dynamic>.from(item)))
          .toList();

      records.sort((a, b) => b.scannedAt.compareTo(a.scannedAt));

      return records;
    } catch (error) {
      throw Exception('Unable to read scan history: $error');
    }
  }

  Future<void> addScan(ScanRecord record) async {
    final preferences = await SharedPreferences.getInstance();

    final scans = await getScans();

    scans.insert(0, record);

    final encoded = jsonEncode(scans.map((scan) => scan.toJson()).toList());

    final success = await preferences.setString(_storageKey, encoded);

    if (!success) {
      throw Exception('Unable to save scan history.');
    }
  }

  Future<void> deleteScan(ScanRecord record) async {
    final preferences = await SharedPreferences.getInstance();

    final scans = await getScans();

    scans.removeWhere(
      (scan) =>
          scan.imagePath == record.imagePath &&
          scan.scannedAt == record.scannedAt,
    );

    // A deleted scan must no longer remain selected for recommendations.
    final selectedKey = preferences.getString(_selectedScanKey);
    if (selectedKey == scanKey(record)) {
      await preferences.remove(_selectedScanKey);
    }

    await preferences.setString(
      _storageKey,
      jsonEncode(scans.map((scan) => scan.toJson()).toList()),
    );
  }

  Future<void> clearHistory() async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.remove(_storageKey);
    await preferences.remove(_selectedScanKey);
  }
}
