import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/skinai_app.dart';
import 'core/l10n/app_language.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  final language = LanguageController();
  await language.load();

  runApp(SkinAiApp(language: language));
}
