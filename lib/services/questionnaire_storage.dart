import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class QuestionnaireStorage {
  static const String _storageKey = 'skin_questionnaire_history';

  // Save a new questionnaire record.
  static Future<void> saveAnswers(Map<String, dynamic> answers) async {
    final prefs = await SharedPreferences.getInstance();

    final records = await loadAllAnswers();

    final now = DateTime.now();

    final newRecord = {
      ...answers,
      'recordId': now.microsecondsSinceEpoch.toString(),
      'savedAt': now.toIso8601String(),
    };

    records.insert(0, newRecord);

    await prefs.setString(_storageKey, jsonEncode(records));
  }

  // Load all questionnaire records, newest first.
  static Future<List<Map<String, dynamic>>> loadAllAnswers() async {
    final prefs = await SharedPreferences.getInstance();

    final savedData = prefs.getString(_storageKey);

    if (savedData == null) {
      return [];
    }

    try {
      final decodedData = jsonDecode(savedData);

      if (decodedData is! List) {
        return [];
      }

      final records = decodedData
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      records.sort((a, b) {
        final dateA = DateTime.tryParse(a['savedAt']?.toString() ?? '');

        final dateB = DateTime.tryParse(b['savedAt']?.toString() ?? '');

        return (dateB ?? DateTime(2000)).compareTo(dateA ?? DateTime(2000));
      });

      return records;
    } catch (_) {
      return [];
    }
  }

  // Load the latest questionnaire.
  static Future<Map<String, dynamic>?> loadAnswers() async {
    final records = await loadAllAnswers();

    if (records.isEmpty) {
      return null;
    }

    return records.first;
  }

  // Delete one questionnaire record.
  static Future<void> deleteRecord(String recordId) async {
    final prefs = await SharedPreferences.getInstance();

    final records = await loadAllAnswers();

    records.removeWhere((record) => record['recordId']?.toString() == recordId);

    await prefs.setString(_storageKey, jsonEncode(records));
  }

  // Delete all questionnaire records.
  static Future<void> deleteAllAnswers() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_storageKey);
  }
}
