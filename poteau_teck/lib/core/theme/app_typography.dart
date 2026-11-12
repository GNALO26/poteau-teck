import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

/// Système typographique — Manrope, pensée pour les chiffres et les écrans
/// de téléphone en plein soleil.
abstract final class AppTypography {
  static const String fontFamily = 'Manrope';

  static TextTheme textTheme(Color color) {
    TextStyle style(
      double size,
      FontWeight weight, {
      double height = 1.3,
      double letterSpacing = 0,
    }) {
      return TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: letterSpacing,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        color: color,
      );
    }

    return TextTheme(
      displayLarge:
          style(44, FontWeight.w800, height: 1.05, letterSpacing: -1.4),
      displayMedium:
          style(38, FontWeight.w800, height: 1.08, letterSpacing: -1.1),
      displaySmall:
          style(32, FontWeight.w800, height: 1.1, letterSpacing: -0.8),
      headlineLarge:
          style(28, FontWeight.w800, height: 1.15, letterSpacing: -0.6),
      headlineMedium:
          style(23, FontWeight.w800, height: 1.2, letterSpacing: -0.4),
      headlineSmall:
          style(20, FontWeight.w800, height: 1.25, letterSpacing: -0.2),
      titleLarge:
          style(17.5, FontWeight.w700, height: 1.3, letterSpacing: -0.1),
      titleMedium: style(15.5, FontWeight.w700, height: 1.35),
      titleSmall: style(14, FontWeight.w700, height: 1.35),
      bodyLarge: style(16, FontWeight.w500, height: 1.45),
      bodyMedium: style(14.5, FontWeight.w500, height: 1.45),
      bodySmall: style(13, FontWeight.w500, height: 1.4),
      labelLarge: style(15, FontWeight.w700, height: 1.2),
      labelMedium: style(13, FontWeight.w700, height: 1.2),
      labelSmall: style(11.5, FontWeight.w700, height: 1.2, letterSpacing: 0.3),
    );
  }
}
