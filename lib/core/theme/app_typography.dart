import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Typography: Plus Jakarta Sans for UI, JetBrains Mono for code and prompts.
///
/// Only some weights are bundled in assets/google_fonts/, and runtime fetching
/// is off, so every request is snapped to a bundled weight first.
abstract final class AppTypography {
  static const _uiWeights = [400, 500, 600, 700, 800];
  static const _monoWeights = [400, 500, 700];

  static FontWeight _snap(FontWeight? w, List<int> available) {
    final v = w?.value ?? 400;
    var best = available.first;
    for (final a in available) {
      if ((a - v).abs() < (best - v).abs()) best = a;
    }
    return FontWeight.values.firstWhere((fw) => fw.value == best);
  }

  static TextStyle ui({
    double? size,
    FontWeight? weight,
    Color? color,
    double? height,
    double? letterSpacing,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: _snap(weight, _uiWeights),
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  static TextStyle mono({
    double? size,
    FontWeight? weight,
    Color? color,
    double? height,
  }) =>
      GoogleFonts.jetBrainsMono(
        fontSize: size,
        fontWeight: _snap(weight, _monoWeights),
        color: color,
        height: height,
      );

  static TextTheme textTheme(Color text, Color muted) {
    TextStyle s(double size, FontWeight w, {Color? c, double? h, double ls = 0}) =>
        ui(size: size, weight: w, color: c ?? text, height: h, letterSpacing: ls);
    return TextTheme(
      displayLarge: s(44, FontWeight.w800, h: 1.1, ls: -1),
      displayMedium: s(36, FontWeight.w800, h: 1.1, ls: -0.8),
      displaySmall: s(30, FontWeight.w700, h: 1.15, ls: -0.5),
      headlineLarge: s(28, FontWeight.w700, h: 1.2, ls: -0.4),
      headlineMedium: s(24, FontWeight.w700, h: 1.25, ls: -0.3),
      headlineSmall: s(20, FontWeight.w700, h: 1.3),
      titleLarge: s(18, FontWeight.w700, h: 1.3),
      titleMedium: s(16, FontWeight.w600, h: 1.35),
      titleSmall: s(14, FontWeight.w600, h: 1.35),
      bodyLarge: s(16, FontWeight.w400, h: 1.6),
      bodyMedium: s(14, FontWeight.w400, h: 1.55),
      bodySmall: s(12, FontWeight.w400, c: muted, h: 1.45),
      labelLarge: s(14, FontWeight.w600, ls: 0.1),
      labelMedium: s(12, FontWeight.w600, c: muted, ls: 0.2),
      labelSmall: s(11, FontWeight.w600, c: muted, ls: 0.4),
    );
  }
}
