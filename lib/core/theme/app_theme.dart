import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// SkinAI design system — Botanical Sage & Forest-Olive Skincare AI palette
/// inspired by modern organic skincare design:
/// (#EEF5EC alabaster-mint · #E0ECE0 soft sage · #496645 deep forest olive · #74A662 botanical leaf).
class AppTheme {
  // ---- Core palette (legacy names retained for full compatibility) ----
  static const Color plum = Color(0xFF476343); // primary botanical forest-olive
  static const Color plumLight = Color(0xFF668760);
  static const Color rose = Color(0xFF8FB886); // fresh sage-mint highlight
  static const Color roseDeep = Color(0xFF3E5A3A); // deep moss green accent
  static const Color peach = Color(0xFFE9B949); // warm botanical honey-gold star
  static const Color cream = Color(0xFFEEF5EC); // airy mint-alabaster canvas
  static const Color sand = Color(0xFFE0ECE0); // soft sage-mint card/input surface
  static const Color ink = Color(0xFF1A251A); // deep forest-charcoal primary text
  static const Color obsidian = Color(0xFF3D593A); // rich deep botanical green focal CTA
  static const Color deepForest = Color(0xFF283E26); // deepest pine accent
  static const Color muted = Color(0xFF657564); // soft olive-slate secondary text
  static const Color line = Color(0xFFD2E1D1); // subtle sage hairline border
  static const Color divider = line;
  static const Color badgeGray = Color(0xFFCDE0CC);
  static const Color success = Color(0xFF2F855A); // botanical emerald
  static const Color warning = Color(0xFFD98A2B); // warm amber
  static const Color danger = Color(0xFFD14D4D); // soft coral-red alert

  // ---- Legacy aliases ----
  static const Color primaryPurple = plum;
  static const Color softPurple = rose;
  static const Color lavenderBackground = cream;
  static const Color white = Color(0xFFFFFFFF);
  static const Color darkText = ink;

  // ---- Gradients ----
  /// Signature deep botanical forest-olive hero gradient (Shot 2 "Skin Hydration 90%" tone).
  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF3C5739), Color(0xFF53724E), Color(0xFF6B8E64)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Primary deep botanical button & focus capsule gradient.
  static const LinearGradient obsidianGradient = LinearGradient(
    colors: [Color(0xFF354F32), Color(0xFF4D6D49)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Airy sage-alabaster surface gradient.
  static const LinearGradient softGradient = LinearGradient(
    colors: [Color(0xFFEAF3E8), Color(0xFFDDEBD9)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient roseGradient = LinearGradient(
    colors: [Color(0xFF5C7E56), Color(0xFF8AB581)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ---- Radii & 3D Liquid Glass shadows ----
  static const double radiusSm = 14;
  static const double radiusMd = 20;
  static const double radiusLg = 26;

  static const LinearGradient glassSurfaceGradient = LinearGradient(
    colors: [Color(0xE8FFFFFF), Color(0xBDEDF5EB)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient glassTintedGradient = LinearGradient(
    colors: [Color(0xDDF4FAF3), Color(0xB8DDEBD9)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Dual-layer 3D Liquid Glass elevation (contact shadow + ambient floating lift).
  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: const Color(0xFF1F351E).withValues(alpha: 0.08),
          blurRadius: 18,
          spreadRadius: -2,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: const Color(0xFF476343).withValues(alpha: 0.05),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ];

  static List<BoxShadow> get glowShadow => [
        BoxShadow(
          color: const Color(0xFF283E26).withValues(alpha: 0.28),
          blurRadius: 22,
          spreadRadius: -2,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: const Color(0xFF6B8E64).withValues(alpha: 0.16),
          blurRadius: 8,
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
        letterSpacing: -0.4,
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
        color: white,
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
          borderRadius: BorderRadius.circular(10),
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
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: plum,
          backgroundColor: white,
          minimumSize: const Size(0, 48),
          side: const BorderSide(color: line, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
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
        fillColor: Colors.white.withValues(alpha: 0.78),
        hintStyle: GoogleFonts.plusJakartaSans(
          color: muted,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.9), width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.9), width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: plum, width: 1.4),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: deepForest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentTextStyle: GoogleFonts.plusJakartaSans(color: white),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: plum),
    );
  }
}

/// Visual identity for each skin type (harmonized with botanical sage green).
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
          color: Color(0xFFC27B2B),
          tint: Color(0xFFFAF0DC),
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
          color: Color(0xFF2E7D87),
          tint: Color(0xFFDDF1F3),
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
          color: Color(0xFF3E7B4E),
          tint: Color(0xFFDCEEE0),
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
          color: Color(0xFF476343),
          tint: Color(0xFFE0ECE0),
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
