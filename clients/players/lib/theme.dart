import 'package:flutter/material.dart';

/// Colours of the NopQueue mark: navy → blue → teal → lime.
abstract final class NopQueueColors {
  static const navy = Color(0xFF0B2A6E);
  static const blue = Color(0xFF126EA5);
  static const teal = Color(0xFF24C399);
  static const lime = Color(0xFF8EE642);
  static const night = Color(0xFF1C2230);

  static const gradient = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: [navy, blue, teal, lime],
  );
}

ThemeData nopqueueTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: NopQueueColors.blue,
    brightness: brightness,
    primary: dark ? NopQueueColors.teal : NopQueueColors.blue,
    secondary: dark ? NopQueueColors.lime : NopQueueColors.teal,
    surface: dark ? NopQueueColors.night : const Color(0xFFFAF9F9),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 1,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: dark ? 0.35 : 0.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
  );
}
