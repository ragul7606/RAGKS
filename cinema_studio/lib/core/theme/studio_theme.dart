import 'package:flutter/material.dart';

/// Ultra-dark matte cinema studio design tokens and theme data.
class StudioTheme {
  StudioTheme._();

  static const Color scaffoldBg = Color(0xFF0D0D0F);
  static const Color panelSurface = Color(0xFF16161A);
  static const Color panelElevated = Color(0xFF1E1E24);
  static const Color panelBorder = Color(0xFF2A2A32);
  static const Color trackBg = Color(0xFF121216);

  // Signature accents
  static const Color crimsonRed = Color(0xFFE50914);
  static const Color amberGold = Color(0xFFFFB703);
  static const Color tealWaveform = Color(0xFF00BFA5);

  // Text colors
  static const Color textPrimary = Color(0xFFF4F4F6);
  static const Color textSecondary = Color(0xFF9E9EA9);
  static const Color textMuted = Color(0xFF646470);

  // Track clip colors
  static const Color videoClipFill = Color(0xFF202530);
  static const Color overlayClipFill = Color(0xFF2B2238);
  static const Color audioClipFill = Color(0xFF102826);

  static const TextStyle tabularMono = TextStyle(
    fontFamily: 'monospace',
    fontFeatures: [FontFeature.tabularFigures()],
    letterSpacing: 0.4,
  );

  static ThemeData buildTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: scaffoldBg,
      canvasColor: scaffoldBg,
      colorScheme: const ColorScheme.dark(
        primary: crimsonRed,
        secondary: amberGold,
        tertiary: tealWaveform,
        surface: panelSurface,
        onSurface: textPrimary,
        error: Color(0xFFFF4D4F),
      ),
      dividerColor: panelBorder,
      sliderTheme: SliderThemeData(
        activeTrackColor: crimsonRed,
        inactiveTrackColor: panelBorder,
        thumbColor: textPrimary,
        overlayColor: crimsonRed.withValues(alpha: 0.2),
        trackHeight: 2.5,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
      ),
      textTheme: const TextTheme(
        titleMedium: TextStyle(
          color: textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        bodyMedium: TextStyle(
          color: textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        bodySmall: TextStyle(
          color: textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
