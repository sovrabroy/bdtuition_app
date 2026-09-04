import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// BDTuition premium design system — "The Academy".
///
/// The palette is derived directly from the brand logo: a deep forest / sage
/// green paired with an achievement gold. Green carries growth, trust and
/// education; gold is the prestige accent and is used sparingly (the signature).
///
/// IMPORTANT: every original public constant name (primaryColor,
/// secondaryColor, accentColor, backgroundColor, cardColor, textPrimary,
/// textSecondary, successColor, errorColor, warningColor, lightTheme) is kept
/// intact and simply re-pointed, so every existing screen recolours
/// automatically. New tokens are added below them.
class AppTheme {
  // ── Brand core ──────────────────────────────────────────────────────────
  /// Deep forest green — primary brand colour (buttons, app bar, headings).
  static const Color primaryColor = Color(0xFF1E4D3A);

  /// Darker pine — gradient depth / pressed states.
  static const Color secondaryColor = Color(0xFF143A2A);

  /// Achievement gold — the signature accent. Use sparingly.
  static const Color accentColor = Color(0xFFD9A521);

  // ── Extended tokens (new, premium system) ────────────────────────────────
  static const Color forest = primaryColor; // alias for readability
  static const Color pine = secondaryColor; // alias
  static const Color sage = Color(0xFF5E9B7E); // brand mid-green
  static const Color sageSoft = Color(0xFFE7F0EA); // green tint (fills/chips)
  static const Color gold = accentColor; // alias
  static const Color goldSoft = Color(0xFFF7EED3); // gold tint (fills/chips)
  static const Color goldDeep = Color(0xFF9A6B12); // gold text on light (a11y)

  static const Color ink = Color(0xFF16241D); // primary text
  static const Color slate = Color(0xFF5C6B62); // secondary text
  static const Color muted = Color(0xFF9AA79F); // tertiary / disabled text
  static const Color line = Color(0xFFE2EAE3); // hairline borders
  static const Color mist = Color(0xFFF2F5F1); // app background

  // ── Semantic (names preserved for backward compatibility) ─────────────────
  static const Color backgroundColor = mist;
  static const Color cardColor = Colors.white;
  static const Color textPrimary = ink;
  static const Color textSecondary = slate;
  static const Color successColor = Color(0xFF2E7D52);
  static const Color errorColor = Color(0xFFC0392B);
  static const Color warningColor = Color(0xFFB07D10);

  // ── Signature gradient (credential card / accents) ────────────────────────
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF27614A), Color(0xFF143A2A)],
  );

  /// Soft shadow used on elevated surfaces (kept subtle for a premium feel).
  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: forest.withOpacity(0.06),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ];

  /// A slightly deeper lift for the single hero surface on a screen.
  static List<BoxShadow> get heroShadow => [
        BoxShadow(
          color: forest.withOpacity(0.16),
          blurRadius: 28,
          offset: const Offset(0, 14),
        ),
      ];

  // ── Spacing & rhythm (premium layout system) ──────────────────────────────
  /// Standard horizontal padding for a page's content.
  static const double pagePadding = 20;
  static const double gapXs = 4;
  static const double gapSm = 8;
  static const double gapMd = 12;
  static const double gapLg = 16;
  static const double gapXl = 24;
  static const double gapXxl = 32;

  // ── Corner radii ──────────────────────────────────────────────────────────
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 18;
  static const double radiusXl = 24;

  // ── Motion (minimal & deliberate — a single restrained fade/slide) ─────────
  static const Duration motionFast = Duration(milliseconds: 180);
  static const Duration motionMed = Duration(milliseconds: 340);
  static const Curve motionCurve = Curves.easeOutCubic;

  // ── Type scale (built-in font, deliberate weights & spacing) ──────────────
  static const TextTheme _textTheme = TextTheme(
    displaySmall: TextStyle(
        fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.5, height: 1.1, color: ink),
    headlineMedium: TextStyle(
        fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.4, height: 1.15, color: ink),
    headlineSmall: TextStyle(
        fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: ink),
    titleLarge: TextStyle(
        fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: ink),
    titleMedium: TextStyle(
        fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.1, color: ink),
    bodyLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, height: 1.45, color: ink),
    bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, height: 1.45, color: slate),
    bodySmall: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400, height: 1.4, color: slate),
    labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2),
  );

  /// Small uppercase "eyebrow" label — a premium structural device used above
  /// section titles across the app.
  static const TextStyle eyebrow = TextStyle(
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.4,
    color: sage,
  );

  static final ThemeData lightTheme = ThemeData(
    fontFamily: 'HindSiliguri',
    useMaterial3: true,
    primaryColor: primaryColor,
    scaffoldBackgroundColor: backgroundColor,
    canvasColor: backgroundColor,
    splashFactory: InkRipple.splashFactory,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      primary: primaryColor,
      secondary: gold,
      error: errorColor,
    ).copyWith(surface: Colors.white),
    textTheme: _textTheme,
    appBarTheme: const AppBarTheme(
      backgroundColor: primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: Colors.white,
      ),
      iconTheme: IconThemeData(color: Colors.white),
      actionsIconTheme: IconThemeData(color: Colors.white),
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    ),
    cardTheme: CardThemeData(
      color: cardColor,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: line),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        disabledBackgroundColor: sage.withOpacity(0.35),
        disabledForegroundColor: Colors.white,
        elevation: 0,
        shadowColor: Colors.transparent,
        minimumSize: const Size(0, 54),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
            fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.2),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: primaryColor,
        side: const BorderSide(color: line),
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primaryColor,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(color: muted),
      labelStyle: const TextStyle(color: slate),
      floatingLabelStyle:
          const TextStyle(color: primaryColor, fontWeight: FontWeight.w600),
      prefixIconColor: slate,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: primaryColor, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: errorColor),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: errorColor, width: 1.6),
      ),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: primaryColor,
      unselectedItemColor: muted,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
      showUnselectedLabels: true,
      selectedLabelStyle:
          TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
      unselectedLabelStyle:
          TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: sageSoft,
      labelStyle: const TextStyle(
          color: forest, fontWeight: FontWeight.w600, fontSize: 12),
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
    progressIndicatorTheme:
        const ProgressIndicatorThemeData(color: primaryColor),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: const TextStyle(
          fontSize: 18, fontWeight: FontWeight.w700, color: ink),
      contentTextStyle:
          const TextStyle(fontSize: 14.5, color: slate, height: 1.4),
    ),
    iconTheme: const IconThemeData(color: forest),
  );
}
