import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Snapeto design system — white + vibrant green, Inter typeface,
/// generous whitespace, soft 24px rounded cards.
class AppTheme {
  AppTheme._();

  // Brand palette
  static const Color green = Color(0xFF00B888);
  static const Color greenAccent = Color(0xFF06D49C);
  static const Color greenSoft = Color(0xFFDEF6EC);
  static const Color greenDeep = Color(0xFF02573F);

  // Neutrals — light
  static const Color bg = Color(0xFFFFFFFF);
  static const Color canvas = Color(0xFFF5F8F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surface2 = Color(0xFFF3F7F2);
  static const Color ink = Color(0xFF0A100C);
  static const Color ink2 = Color(0xFF1B2520);
  static const Color muted = Color(0xFF6B7368);
  static const Color line = Color(0xFFE6EBE7);

  // Neutrals — dark
  static const Color bgDark = Color(0xFF0B0F0D);
  static const Color surfaceDark = Color(0xFF101512);
  static const Color surface2Dark = Color(0xFF161D18);
  static const Color inkDark = Color(0xFFF2F5F2);
  static const Color ink2Dark = Color(0xFFD6DCD8);
  static const Color mutedDark = Color(0xFF8B948D);
  static const Color lineDark = Color(0xFF1F2622);

  // Status
  static const Color warn = Color(0xFFE29B19);
  static const Color danger = Color(0xFFE54B4B);

  // Radii
  static const double rCard = 24;
  static const double rField = 16;
  static const double rPill = 999;

  static ThemeData light() {
    final scheme = const ColorScheme(
      brightness: Brightness.light,
      // surface = the "raised card" colour (white). Scaffold uses canvas
      // separately below so the page is tonally lower than the cards.
      primary: green,
      onPrimary: Colors.white,
      secondary: greenAccent,
      onSecondary: Colors.white,
      surface: bg,
      onSurface: ink,
      surfaceContainerHighest: surface2,
      error: danger,
      onError: Colors.white,
      outline: line,
    );
    return _build(
      scheme: scheme,
      brightness: Brightness.light,
      cardBg: surface2,
      muted: muted,
      line: line,
      scaffoldBg: bg,
    );
  }

  static ThemeData dark() {
    final scheme = const ColorScheme(
      brightness: Brightness.dark,
      primary: green,
      onPrimary: Colors.white,
      secondary: greenAccent,
      onSecondary: Colors.white,
      surface: bgDark,
      onSurface: inkDark,
      surfaceContainerHighest: surface2Dark,
      error: danger,
      onError: Colors.white,
      outline: lineDark,
    );
    return _build(
      scheme: scheme,
      brightness: Brightness.dark,
      cardBg: surface2Dark,
      muted: mutedDark,
      line: lineDark,
      scaffoldBg: bgDark,
    );
  }

  static ThemeData _build({
    required ColorScheme scheme,
    required Brightness brightness,
    required Color cardBg,
    required Color muted,
    required Color line,
    required Color scaffoldBg,
  }) {
    final isDark = brightness == Brightness.dark;
    final text = _textTheme(scheme.onSurface, muted);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      scaffoldBackgroundColor: scaffoldBg,
      fontFamily: 'Inter',
      textTheme: text,
      primaryTextTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: scheme.onSurface),
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: green,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
            fontFamily: 'Inter',
          ),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          side: BorderSide(color: line),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.onSurface,
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardBg,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(rCard)),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(
        color: line,
        thickness: 1,
        space: 1,
      ),
      iconTheme: IconThemeData(color: scheme.onSurface, size: 22),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardBg,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(rField),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(rField),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(rField),
          borderSide: const BorderSide(color: green, width: 1.5),
        ),
        labelStyle: TextStyle(color: muted, fontFamily: 'Inter'),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: muted, width: 1.4),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Colors.white : Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? green
              : muted.withValues(alpha: 0.35),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: green),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.onSurface,
        contentTextStyle: TextStyle(
          fontFamily: 'Inter',
          color: scheme.surface,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static TextTheme _textTheme(Color ink, Color muted) {
    const f = 'Inter';
    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: f,
        fontSize: 42,
        height: 1.05,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.4,
        color: ink,
      ),
      displayMedium: TextStyle(
        fontFamily: f,
        fontSize: 32,
        height: 1.05,
        fontWeight: FontWeight.w800,
        letterSpacing: -1,
        color: ink,
      ),
      displaySmall: TextStyle(
        fontFamily: f,
        fontSize: 24,
        height: 1.1,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: ink,
      ),
      headlineMedium: TextStyle(
        fontFamily: f,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: ink,
      ),
      titleLarge: TextStyle(
        fontFamily: f,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: ink,
      ),
      titleMedium: TextStyle(
        fontFamily: f,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: f,
        fontSize: 15,
        height: 1.4,
        fontWeight: FontWeight.w500,
        color: ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: f,
        fontSize: 13,
        height: 1.5,
        color: muted,
      ),
      bodySmall: TextStyle(
        fontFamily: f,
        fontSize: 11,
        height: 1.5,
        color: muted,
        letterSpacing: 0.2,
      ),
      labelLarge: TextStyle(
        fontFamily: f,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: ink,
      ),
      labelMedium: TextStyle(
        fontFamily: f,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
        color: muted,
      ),
    );
  }
}

/// Eyebrow label — uppercase, letter-spaced. Used above section headers.
class Eyebrow extends StatelessWidget {
  final String text;
  final Color? color;
  const Eyebrow(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).textTheme.bodyMedium?.color;
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
        color: c,
      ),
    );
  }
}
