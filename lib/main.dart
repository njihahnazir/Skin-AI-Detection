import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/skinai_app.dart';
import 'core/l10n/app_language.dart';
import 'core/widgets/liquid_glass_shader.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  await LiquidGlassShaderEngine.preload();
  final language = LanguageController();
  await language.load();

  runApp(SkinAiApp(language: language));
}
