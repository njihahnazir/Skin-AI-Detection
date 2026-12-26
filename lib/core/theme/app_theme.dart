import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// SkinAI design system — Verdikt-inspired modern AI editorial palette
/// (porcelain ice-white · periwinkle-lavender · soft peach aura · obsidian CTAs).
class AppTheme {
  // ---- Core palette (legacy constant names preserved for zero-breakage compatibility) ----
  static const Color plum = Color(0xFF5A72D6); // primary periwinkle-cobalt
  static const Color plumLight = Color(0xFF7D93E8);
  static const Color rose = Color(0xFFB6C6F8); // soft sky-lavender accent
  static const Color roseDeep = Color(0xFF4C63C9); // deep indigo accent
  static const Color peach = Color(0xFFF6D6BA); // warm ambient aura peach
  static const Color cream = Color(0xFFF4F7FC); // cool porcelain background
  static const Color sand = Color(0xFFE9EFFA); // cool mist surface
  static const Color ink = Color(0xFF111318); // deep charcoal ink
  static const Color obsidian = Color(0xFF0E1015); // primary pill CTA black
  static const Color muted = Color(0xFF758096); // cool slate grey
  static const Color line = Color(0xFFE3EAF6); // hairline cool border
  static const Color divider = line;
  static const Color success = Color(0xFF10B981); // emerald positive trend
  static const Color warning = Color(0xFFE59A3B); // warm amber
  static const Color danger = Color(0xFFEF5350); // soft coral alert

  // ---- Verdikt pastel clause/tag highlight tints ----
  static const Color blushTint = Color(0xFFFCE4E8);
  static const Color peachTint = Color(0xFFFCEBD5);
  static const Color butterTint = Color(0xFFFCF4C8);
  static const Color mintTint = Color(0xFFDDF6EC);
  static const Color iceTint = Color(0xFFE8F0FD);

  // ---- Legacy aliases ----
  static const Color primaryPurple = plum;
  static const Color softPurple = rose;
  static const Color lavenderBackground = cream;
  static const Color white = Color(0xFFFFFFFF);
  static const Color darkText = ink;

  // ---- Gradients ----
  /// Verdikt signature periwinkle-indigo to luminous sky-lavender gradient.
  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF5D74D8), Color(0xFF7E93EA), Color(0xFFB7C7F9)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Verdikt obsidian pill CTA gradient.
  static const LinearGradient obsidianGradient = LinearGradient(
    colors: [Color(0xFF0E1015), Color(0xFF1D2230)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Airy frosted porcelain-blue surface gradient.
  static const LinearGradient softGradient = LinearGradient(
    colors: [Color(0xFFF1F5FE), Color(0xFFE7EEFC)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient roseGradient = LinearGradient(
    colors: [Color(0xFF6B81E0), Color(0xFFA7B8F6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ---- Radii & shadows ----
  static const double radiusSm = 16;
  static const double radiusMd = 24;
  static const double radiusLg = 30;

  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: const Color(0xFF4C63C9).withValues(alpha: 0.06),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ];

  static List<BoxShadow> get glowShadow => [
        BoxShadow(
          color: const Color(0xFF0E1015).withValues(alpha: 0.16),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ];

  // ---- Typography (Verdikt clean neo-grotesque sans-serif) ----
  static TextStyle display(double size, {Color color = ink}) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: FontWeight.w500,
        color: color,
        height: 1.14,
        letterSpacing: -0.6,
      );

  static ThemeData get light {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.light);
    final textTheme = GoogleFonts.interTextTheme(base.textTheme)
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
        titleTextStyle: GoogleFonts.inter(
          fontSize: 19,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: const BorderSide(color: line, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(color: line, thickness: 1),
      chipTheme: ChipThemeData(
        backgroundColor: white,
        selectedColor: obsidian,
        side: const BorderSide(color: line),
        shape: const StadiumBorder(),
        labelStyle: GoogleFonts.inter(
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
          minimumSize: const Size(double.infinity, 54),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          backgroundColor: white,
          minimumSize: const Size(0, 50),
          side: const BorderSide(color: line, width: 1.2),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: plum,
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: plum, width: 1.4),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: obsidian,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        contentTextStyle: GoogleFonts.inter(color: white),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: plum),
    );
  }
}

/// Visual identity for each skin type (aligned to Verdikt pastel accents).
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
          color: Color(0xFFD98A3C),
          tint: Color(0xFFFCEBD5),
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
          color: Color(0xFF3A86C8),
          tint: Color(0xFFE3F0FC),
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
          color: Color(0xFF10B981),
          tint: Color(0xFFDDF6EC),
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
          color: Color(0xFF5A72D6),
          tint: Color(0xFFE8EEFC),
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
