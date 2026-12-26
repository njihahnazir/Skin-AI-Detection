import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// SkinAI design system — CourseFlow-inspired monochrome minimalist UI
/// (pure white #FFFFFF · soft neutral #F2F2F2 · jet-black #111111 · warm gold star).
class AppTheme {
  // ---- Core palette (legacy names retained for seamless compatibility) ----
  static const Color plum = Color(0xFF111111); // primary jet-black focal accent
  static const Color plumLight = Color(0xFF2B2B2B);
  static const Color rose = Color(0xFFE2E2E2); // soft neutral accent
  static const Color roseDeep = Color(0xFF111111); // high-contrast black accent
  static const Color peach = Color(0xFFF5C518); // CourseFlow warm gold accent
  static const Color cream = Color(0xFFFFFFFF); // pure white app canvas
  static const Color sand = Color(0xFFF2F2F2); // CourseFlow soft gray card/input surface
  static const Color ink = Color(0xFF111111); // crisp primary text
  static const Color obsidian = Color(0xFF111111); // jet-black CTA / hero surface
  static const Color muted = Color(0xFF767676); // clean neutral secondary text
  static const Color line = Color(0xFFE8E8E8); // subtle hairline divider
  static const Color divider = line;
  static const Color badgeGray = Color(0xFFBFBCBC); // CourseFlow Details info tile tint
  static const Color success = Color(0xFF16A34A); // clean semantic green
  static const Color warning = Color(0xFFE59A24); // warm amber
  static const Color danger = Color(0xFFDC2626); // crisp red alert

  // ---- Legacy aliases ----
  static const Color primaryPurple = plum;
  static const Color softPurple = rose;
  static const Color lavenderBackground = cream;
  static const Color white = Color(0xFFFFFFFF);
  static const Color darkText = ink;

  // ---- Gradients ----
  /// CourseFlow signature obsidian hero surface (`Jump Back In` card).
  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF141414), Color(0xFF232323)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient obsidianGradient = LinearGradient(
    colors: [Color(0xFF111111), Color(0xFF1E1E1E)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient softGradient = LinearGradient(
    colors: [Color(0xFFF4F4F4), Color(0xFFEDEDED)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient roseGradient = LinearGradient(
    colors: [Color(0xFF1A1A1A), Color(0xFF333333)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ---- Radii & shadows (CourseFlow crisp 10–16px geometry, minimal elevation) ----
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 18;

  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.03),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];

  static List<BoxShadow> get glowShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.14),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ];

  // ---- Typography (CourseFlow bold modern geometric sans-serif) ----
  static TextStyle display(double size, {Color color = ink}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        height: 1.18,
        letterSpacing: -0.4,
      );

  static ThemeData get light {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.light);
    final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme)
        .apply(bodyColor: ink, displayColor: ink);

    return base.copyWith(
      scaffoldBackgroundColor: cream,
      textTheme: textTheme,
      colorScheme: const ColorScheme.light(
        primary: obsidian,
        onPrimary: white,
        secondary: Color(0xFF2B2B2B),
        onSecondary: white,
        surface: white,
        onSurface: ink,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: cream,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: sand,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
      dividerTheme: const DividerThemeData(color: line, thickness: 1),
      chipTheme: ChipThemeData(
        backgroundColor: sand,
        selectedColor: obsidian,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
        ),
        labelStyle: GoogleFonts.plusJakartaSans(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: obsidian,
          foregroundColor: white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          backgroundColor: white,
          minimumSize: const Size(0, 48),
          side: const BorderSide(color: line, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ink,
          textStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: sand,
        hintStyle: GoogleFonts.plusJakartaSans(
          color: muted,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: obsidian, width: 1.2),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: obsidian,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentTextStyle: GoogleFonts.plusJakartaSans(color: white),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: obsidian),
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
          color: Color(0xFFD97706),
          tint: Color(0xFFFEF3C7),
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
          color: Color(0xFF0284C7),
          tint: Color(0xFFE0F2FE),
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
          color: Color(0xFF16A34A),
          tint: Color(0xFFDCFCE7),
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
          color: Color(0xFF111111),
          tint: Color(0xFFF2F2F2),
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
