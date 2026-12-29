import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Skin Atelier v3.9 Design System — Calm Luxury Botanical Green · Porcelain White · Warm Cream
/// paired with Apple iOS 26 "Matt Glass / Liquid Glass" frosted depth & specular rims.
class AppTheme {
  // ---- Core calm luxury palette (legacy names retained for full compatibility) ----
  static const Color plum = Color(0xFF3E5E3B); // luxury botanical forest-sage
  static const Color plumLight = Color(0xFF5F845A);
  static const Color rose = Color(0xFF8CB683); // serene matcha-sage glow
  static const Color roseDeep = Color(0xFF334F31); // deep botanical moss
  static const Color peach = Color(0xFFE6C173); // soft champagne-gold highlight
  static const Color cream = Color(0xFFF6F7F2); // serene porcelain-ivory cream canvas
  static const Color warmCream = Color(0xFFF5F1E6); // soft silk cream tint
  static const Color sand = Color(0xFFE5EEE3); // pale frosted sage-mint surface
  static const Color ink = Color(0xFF182419); // crisp deep pine-charcoal text
  static const Color obsidian = Color(0xFF2F4B2E); // rich luxury forest CTA
  static const Color deepForest = Color(0xFF213720); // deepest pine accent
  static const Color muted = Color(0xFF5F7060); // calm olive-slate secondary text
  static const Color line = Color(0xFFD5E2D4); // whisper-soft sage hairline
  static const Color divider = line;
  static const Color badgeGray = Color(0xFFD3E3D2);
  static const Color success = Color(0xFF2B7F55); // botanical emerald
  static const Color warning = Color(0xFFD58729); // warm amber
  static const Color danger = Color(0xFFCF4B4B); // soft coral-red alert

  // ---- Legacy aliases ----
  static const Color primaryPurple = plum;
  static const Color softPurple = rose;
  static const Color lavenderBackground = cream;
  static const Color white = Color(0xFFFFFFFF);
  static const Color darkText = ink;

  // ---- Calm Luxury Gradients ----
  /// Serene luxury emerald-sage hero gradient (subtle sheen, calm contrast).
  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF324F31), Color(0xFF476A45), Color(0xFF648B5F)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Primary iOS 26 deep botanical focal capsule / CTA gradient.
  static const LinearGradient obsidianGradient = LinearGradient(
    colors: [Color(0xFF2B462A), Color(0xFF436541)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Calm luxury porcelain-white + warm cream + mist-sage surface gradient.
  static const LinearGradient softGradient = LinearGradient(
    colors: [Color(0xFFF8F9F4), Color(0xFFECF3E9), Color(0xFFE3EEE0)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient roseGradient = LinearGradient(
    colors: [Color(0xFF547850), Color(0xFF83AF7B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ---- Radii & iOS 26 "Matt Glass" Frosted Surfaces ----
  static const double radiusSm = 16;
  static const double radiusMd = 22;
  static const double radiusLg = 28;

  /// True iOS 26 translucent "Liquid Glass" card fill — lets the sunlit botanical
  /// eucalyptus bokeh & warm cream waves softly blur & glow underneath while
  /// keeping dark forest typography razor-sharp.
  static const LinearGradient glassSurfaceGradient = LinearGradient(
    colors: [Color(0x9CFFFFFF), Color(0x66FBFBF7), Color(0x4EE2EFE0)],
    stops: [0.0, 0.52, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient glassTintedGradient = LinearGradient(
    colors: [Color(0x94FAFCF8), Color(0x52DCEAD9)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Deep translucent botanical emerald Liquid Glass hero gradient.
  static const LinearGradient emeraldGlassGradient = LinearGradient(
    colors: [Color(0xC21D3F24), Color(0xAD315E3A), Color(0x994F8156)],
    stops: [0.0, 0.54, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Calm layered 3D floating elevation (ambient botanical mist + soft contact lift).
  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: const Color(0xFF1F381E).withValues(alpha: 0.065),
          blurRadius: 24,
          spreadRadius: -3,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: const Color(0xFF476A45).withValues(alpha: 0.04),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ];

  static List<BoxShadow> get glowShadow => [
        BoxShadow(
          color: const Color(0xFF213720).withValues(alpha: 0.24),
          blurRadius: 26,
          spreadRadius: -3,
          offset: const Offset(0, 12),
        ),
        BoxShadow(
          color: const Color(0xFF648B5F).withValues(alpha: 0.14),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ];

  // ---- Typography ----
  static TextStyle display(double size, {Color color = ink}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        height: 1.18,
        letterSpacing: -0.42,
      );

  /// Calm luxury editorial serif for hero headings (Aesop × Apple Editorial).
  static TextStyle editorial(
    double size, {
    Color color = ink,
    FontStyle fontStyle = FontStyle.normal,
  }) =>
      GoogleFonts.playfairDisplay(
        fontSize: size,
        fontWeight: FontWeight.w600,
        fontStyle: fontStyle,
        color: color,
        height: 1.15,
        letterSpacing: -0.35,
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
        onPrimary: white,
        secondary: rose,
        onSecondary: ink,
        surface: white,
        onSurface: ink,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.25,
          color: ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white.withValues(alpha: 0.72),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
      dividerTheme: const DividerThemeData(color: line, thickness: 1),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.62),
        selectedColor: obsidian,
        side: BorderSide(color: Colors.white.withValues(alpha: 0.85)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        labelStyle: GoogleFonts.plusJakartaSans(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1C3A23),
          foregroundColor: white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF1C3A23),
          backgroundColor: Colors.white.withValues(alpha: 0.56),
          minimumSize: const Size(0, 46),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.88), width: 1.25),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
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
        fillColor: Colors.white.withValues(alpha: 0.66),
        hintStyle: GoogleFonts.plusJakartaSans(
          color: muted,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.92), width: 1.25),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.92), width: 1.25),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: plum, width: 1.4),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: deepForest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentTextStyle: GoogleFonts.plusJakartaSans(color: white),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: plum),
    );
  }
}

/// Visual identity for each skin type (harmonized with calm botanical luxury sage).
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
          color: Color(0xFFB97628),
          tint: Color(0xFFFAF1DF),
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
          color: Color(0xFF2B7A82),
          tint: Color(0xFFDFF1F2),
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
          color: Color(0xFF39764A),
          tint: Color(0xFFDFEFE2),
          icon: Icons.spa_outlined,
          en: 'Normal',
          ms: 'Normal',
          descEn:
              'Your skin is well balanced, neither too dry nor too oily. Keep it steady with gentle cleansing and daily SPF.',
          descMs:
              'Kulit anda seimbang, tidak terlalu kering atau berminyak. Kekalkan dengan pencuci lembut dan SPF setiap hari.',
        );
      case 'combination':
        return const SkinTypeStyle(
          color: Color(0xFF3E5E3B),
          tint: Color(0xFFE3EFE2),
          icon: Icons.contrast,
          en: 'Combination',
          ms: 'Kombinasi',
          descEn:
              'Oilier T-zone with normal-to-dry cheeks. Hydrate lightly without adding heaviness.',
          descMs:
              'Zon-T lebih berminyak dengan pipi normal hingga kering. Lembapkan secara ringan tanpa rasa melekit.',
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
