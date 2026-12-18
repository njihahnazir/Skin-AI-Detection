import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight bilingual (English / Bahasa Melayu) support.
///
/// Usage inside any widget:  `Text(context.tr('Hello', 'Helo'))`
class LanguageController extends ValueNotifier<bool> {
  LanguageController() : super(false);

  static const String _key = 'skinai_lang_ms';

  bool get isMalay => value;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    value = prefs.getBool(_key) ?? false;
  }

  Future<void> setMalay(bool malay) async {
    value = malay;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, malay);
  }

  Future<void> toggle() => setMalay(!value);
}

class LanguageScope extends InheritedNotifier<LanguageController> {
  const LanguageScope({
    super.key,
    required LanguageController controller,
    required super.child,
  }) : super(notifier: controller);

  static LanguageController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LanguageScope>();
    assert(scope != null, 'LanguageScope not found in widget tree');
    return scope!.notifier!;
  }

  static LanguageController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<LanguageScope>()
        ?.notifier;
  }
}

extension LanguageContext on BuildContext {
  bool get isMalay => LanguageScope.maybeOf(this)?.isMalay ?? false;

  /// Returns the English or Malay string depending on the current language.
  String tr(String en, String ms) => isMalay ? ms : en;
}
