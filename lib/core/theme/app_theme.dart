import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum AppReadingTheme { light, sepia, dark }

extension AppReadingThemeX on AppReadingTheme {
  String get label {
    switch (this) {
      case AppReadingTheme.light:
        return 'Terang';
      case AppReadingTheme.sepia:
        return 'Sepia';
      case AppReadingTheme.dark:
        return 'Gelap';
    }
  }

  IconData get icon {
    switch (this) {
      case AppReadingTheme.light:
        return Icons.wb_sunny_outlined;
      case AppReadingTheme.sepia:
        return Icons.menu_book_outlined;
      case AppReadingTheme.dark:
        return Icons.nightlight_outlined;
    }
  }

  AppReadingTheme get next {
    switch (this) {
      case AppReadingTheme.light:
        return AppReadingTheme.sepia;
      case AppReadingTheme.sepia:
        return AppReadingTheme.dark;
      case AppReadingTheme.dark:
        return AppReadingTheme.light;
    }
  }
}

class AppTheme {
  AppTheme._();

  static const Color terracotta = Color(0xFFBA5634);
  static const Color terracottaDark = Color(0xFFD27350);

  static TextStyle serifDisplay({
    double fontSize = 28,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double height = 1.15,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    );
  }

  static ThemeData fromReadingTheme(AppReadingTheme theme) {
    switch (theme) {
      case AppReadingTheme.light:
        return lightTheme;
      case AppReadingTheme.sepia:
        return sepiaTheme;
      case AppReadingTheme.dark:
        return darkTheme;
    }
  }

  static ThemeData get lightTheme {
    const surface = Color(0xFFF7F4ED);
    const cardColor = Color(0xFFFDFCF9);
    const ink = Color(0xFF1D222B);
    const mutedInk = Color(0xFF6E6A63);
    const chipSurface = Color(0xFFEEE9DF);
    const outline = Color(0xFFE4DEC9);

    const colorScheme = ColorScheme.light(
      primary: terracotta,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFF5DFD6),
      onPrimaryContainer: Color(0xFF5A2310),
      secondary: Color(0xFF3E5668),
      onSecondary: Colors.white,
      secondaryContainer: chipSurface,
      onSecondaryContainer: ink,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: mutedInk,
      surfaceContainerHighest: chipSurface,
      outlineVariant: outline,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surface,
      cardColor: cardColor,
      textTheme: GoogleFonts.interTextTheme(
        ThemeData.light().textTheme.apply(
              bodyColor: ink,
              displayColor: ink,
            ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerColor: outline,
    );
  }

  static ThemeData get sepiaTheme {
    const surface = Color(0xFFEFE6D5);
    const cardColor = Color(0xFFF7EFE1);
    const ink = Color(0xFF38291A);
    const mutedInk = Color(0xFF75624D);
    const chipSurface = Color(0xFFE5D9C4);
    const outline = Color(0xFFD8C9B0);

    const colorScheme = ColorScheme.light(
      primary: terracotta,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFEAD0C0),
      onPrimaryContainer: Color(0xFF5A2310),
      secondary: Color(0xFF6B4E35),
      onSecondary: Colors.white,
      secondaryContainer: chipSurface,
      onSecondaryContainer: ink,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: mutedInk,
      surfaceContainerHighest: chipSurface,
      outlineVariant: outline,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surface,
      cardColor: cardColor,
      textTheme: GoogleFonts.merriweatherTextTheme(
        ThemeData.light().textTheme.apply(
              bodyColor: ink,
              displayColor: ink,
            ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerColor: outline,
    );
  }

  static ThemeData get darkTheme {
    const surface = Color(0xFF121110);
    const cardColor = Color(0xFF1B1917);
    const ink = Color(0xFFF1ECE4);
    const mutedInk = Color(0xFFA69F95);
    const chipSurface = Color(0xFF25221F);
    const outline = Color(0xFF2E2A26);

    const colorScheme = ColorScheme.dark(
      primary: terracottaDark,
      onPrimary: Color(0xFF1F120D),
      primaryContainer: Color(0xFF4F2416),
      onPrimaryContainer: Color(0xFFFADAD0),
      secondary: Color(0xFF8CA5B8),
      onSecondary: Color(0xFF101920),
      secondaryContainer: chipSurface,
      onSecondaryContainer: ink,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: mutedInk,
      surfaceContainerHighest: chipSurface,
      outlineVariant: outline,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surface,
      cardColor: cardColor,
      textTheme: GoogleFonts.interTextTheme(
        ThemeData.dark().textTheme.apply(
              bodyColor: ink,
              displayColor: ink,
            ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerColor: outline,
    );
  }
}
