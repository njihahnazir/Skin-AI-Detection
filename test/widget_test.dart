import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:skinai_app/app/skinai_app.dart';
import 'package:skinai_app/core/l10n/app_language.dart';

void main() {
  testWidgets('Skin Atelier launches onboarding on fresh install', (
    WidgetTester tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    final language = LanguageController();
    await language.load();

    await tester.pumpWidget(SkinAiApp(language: language));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Skin Atelier'), findsOneWidget);
    expect(find.text('Meet your skin'), findsOneWidget);
  });
}
