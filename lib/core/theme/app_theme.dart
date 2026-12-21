import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// SkinAI design system — "clean beauty" palette (cream · plum · rose).
class AppTheme {
  // ---- Core palette ----
  static const Color plum = Color(0xFF4A2545); // primary deep plum
  static const Color plumLight = Color(0xFF7B4B74);
  static const Color rose = Color(0xFFE8A0A8); // accent rose
  static const Color roseDeep = Color(0xFFD46A7E);
  static const Color peach = Color(0xFFF6CDB8);
  static const Color cream = Color(0xFFFBF6F1); // background
  static const Color sand = Color(0xFFF2E8DF); // subtle surface
  static const Color ink = Color(0xFF231A22); // main text
  static const Color muted = Color(0xFF8A7D86); // secondary text
  static const Color line = Color(0xFFEADFD8); // borders
  static const Color divider = line;
  static const Color success = Color(0xFF3F9C7F);
  static const Color warning = Color(0xFFE09245);
  static const Color danger = Color(0xFFD0505E);

  // ---- Legacy names (kept so older widgets still compile) ----
  static const Color primaryPurple = plum;
  static const Color softPurple = rose;
  static const Color lavenderBackground = cream;
  static const Color white = Color(0xFFFFFFFF);
  static const Color darkText = ink;

  // ---- Gradients ----
  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF4A2545), Color(0xFF8E4A78), Color(0xFFE8A0A8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient softGradient = LinearGradient(
    colors: [Color(0xFFFDEDEA), Color(0xFFF7E3EE)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient roseGradient = LinearGradient(
    colors: [Color(0xFFD46A7E), Color(0xFFE8A0A8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ---- Radii & shadows ----
  static const double radiusSm = 14;
  static const double radiusMd = 20;
  static const double radiusLg = 28;

  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: plum.withValues(alpha: 0.07),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ];

  static List<BoxShadow> get glowShadow => [
        BoxShadow(
          color: roseDeep.withValues(alpha: 0.35),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ];

  // ---- Typography ----
  static TextStyle display(double size, {Color color = ink}) =>
      GoogleFonts.fraunces(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
        height: 1.15,
        letterSpacing: -0.3,
      );

  static ThemeData get light {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.light);
    final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme)
        .apply(bodyColor: ink, displayColor: ink);

    return base.copyWith(
      scaffoldBackgroundColor: cream,
      textTheme: textTheme,
      colorScheme: ColorScheme.fromSeed(
        seedColor: plum,
        brightness: Brightness.light,
        primary: plum,
        secondary: roseDeep,
        surface: white,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: cream,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
      dividerTheme: const DividerThemeData(color: line, thickness: 1),
      chipTheme: ChipThemeData(
        backgroundColor: white,
        selectedColor: plum,
        side: const BorderSide(color: line),
        shape: const StadiumBorder(),
        labelStyle: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: plum,
          foregroundColor: white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 54),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: plum,
          minimumSize: const Size(0, 50),
          side: const BorderSide(color: line, width: 1.4),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: plum,
          textStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          borderSide: const BorderSide(color: plum, width: 1.4),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentTextStyle: GoogleFonts.plusJakartaSans(color: white),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: plum),
    );
  }
}

/// Visual identity for each skin type.
class SkinTypeStyle {
  final Color color;
  final Color tint;
  final IconData icon;
  final String en;
  final String ms;
  final String descEn;
  final String descMs;

  const SkinTypeStyle({
    required this.color,
    required this.tint,
    required this.icon,
    required this.en,
    required this.ms,
    required this.descEn,
    required this.descMs,
  });

  static SkinTypeStyle of(String? skinType) {
    switch ((skinType ?? '').toLowerCase()) {
      case 'dry':
        return const SkinTypeStyle(
          color: Color(0xFFD9893F),
          tint: Color(0xFFFCEEDD),
          icon: Icons.water_drop_outlined,
          en: 'Dry',
          ms: 'Kering',
          descEn:
              'Your skin produces less oil, so it can feel tight or flaky. Focus on hydration and barrier repair.',
          descMs:
              'Kulit anda menghasilkan kurang minyak, jadi mudah rasa tegang atau mengelupas. Fokus pada hidrasi dan baik pulih lapisan kulit.',
        );
      case 'oily':
        return const SkinTypeStyle(
          color: Color(0xFF3C8DAD),
          tint: Color(0xFFE2F1F6),
          icon: Icons.opacity,
          en: 'Oily',
          ms: 'Berminyak',
          descEn:
              'Your skin produces extra sebum, which can lead to shine and clogged pores. Go for lightweight, non-comedogenic care.',
          descMs:
              'Kulit anda menghasilkan sebum berlebihan yang boleh menyebabkan kilat dan pori tersumbat. Pilih produk ringan dan tidak komedogenik.',
        );
      case 'normal':
        return const SkinTypeStyle(
          color: Color(0xFF3F9C7F),
          tint: Color(0xFFE0F2EB),
          icon: Icons.spa_outlined,
          en: 'Normal',
          ms: 'Normal',
          descEn:
              'Your skin is well balanced — not too dry, not too oily. Maintain it with gentle cleansing and daily SPF.',
          descMs:
              'Kulit anda seimbang — tidak terlalu kering atau berminyak. Kekalkan dengan pencuci lembut dan SPF setiap hari.',
        );
      case 'combination':
        return const SkinTypeStyle(
          color: Color(0xFF8E4A78),
          tint: Color(0xFFF5E4EF),
          icon: Icons.contrast,
          en: 'Combination',
          ms: 'Kombinasi',
          descEn:
              'Oilier T-zone with normal-to-dry cheeks. Balance is key — hydrate without adding heaviness.',
          descMs:
              'Zon-T lebih berminyak dengan pipi normal hingga kering. Kuncinya keseimbangan — lembapkan tanpa rasa berat.',
        );
      default:
        return const SkinTypeStyle(
          color: AppTheme.muted,
          tint: AppTheme.sand,
          icon: Icons.help_outline,
          en: 'Unknown',
          ms: 'Belum diketahui',
          descEn: 'Take the skin quiz or a face scan to discover your skin type.',
          descMs:
              'Jawab kuiz kulit atau buat imbasan muka untuk mengetahui jenis kulit anda.',
        );
    }
  }
}
