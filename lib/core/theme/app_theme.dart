import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Extra semantic colours that Material's ColorScheme has no slot for.
@immutable
class ForgeColors extends ThemeExtension<ForgeColors> {
  const ForgeColors({
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.surfaceHigh,
    required this.textMuted,
    required this.codeBackground,
  });

  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color surfaceHigh;
  final Color textMuted;
  final Color codeBackground;

  @override
  ForgeColors copyWith({
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? surfaceHigh,
    Color? textMuted,
    Color? codeBackground,
  }) =>
      ForgeColors(
        success: success ?? this.success,
        warning: warning ?? this.warning,
        danger: danger ?? this.danger,
        info: info ?? this.info,
        surfaceHigh: surfaceHigh ?? this.surfaceHigh,
        textMuted: textMuted ?? this.textMuted,
        codeBackground: codeBackground ?? this.codeBackground,
      );

  @override
  ForgeColors lerp(ForgeColors? other, double t) {
    if (other == null) return this;
    return ForgeColors(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      codeBackground: Color.lerp(codeBackground, other.codeBackground, t)!,
    );
  }
}

/// Transparent system bars with icon colours that match the theme.
/// Android 15 (targetSdk 35) draws apps edge-to-edge; SafeArea and the
/// NavigationBar handle the insets.
SystemUiOverlayStyle overlayFor(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light, // iOS
    systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
  );
}

extension ForgeTheme on BuildContext {
  ForgeColors get forge => Theme.of(this).extension<ForgeColors>()!;
}

abstract final class AppTheme {
  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        background: AppColors.darkBackground,
        surface: AppColors.darkSurface,
        surfaceHigh: AppColors.darkSurfaceHigh,
        outline: AppColors.darkOutline,
        text: AppColors.darkText,
        muted: AppColors.darkTextMuted,
        codeBackground: const Color(0xFF0E1322),
      );

  static ThemeData light() => _build(
        brightness: Brightness.light,
        background: AppColors.lightBackground,
        surface: AppColors.lightSurface,
        surfaceHigh: AppColors.lightSurfaceHigh,
        outline: AppColors.lightOutline,
        text: AppColors.lightText,
        muted: AppColors.lightTextMuted,
        codeBackground: const Color(0xFF0E1322), // code stays dark in both modes
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color surfaceHigh,
    required Color outline,
    required Color text,
    required Color muted,
    required Color codeBackground,
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.indigo,
      onPrimary: Colors.white,
      primaryContainer: isDark ? const Color(0xFF272A6B) : const Color(0xFFE0E1FF),
      onPrimaryContainer: isDark ? AppColors.indigoLight : const Color(0xFF1E1B6B),
      secondary: AppColors.emerald,
      onSecondary: Colors.white,
      secondaryContainer: isDark ? const Color(0xFF0B3B2E) : const Color(0xFFD1FAE5),
      onSecondaryContainer: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF064E3B),
      tertiary: AppColors.amber,
      onTertiary: const Color(0xFF1F1300),
      tertiaryContainer: isDark ? const Color(0xFF3D2A05) : const Color(0xFFFEF3C7),
      onTertiaryContainer: isDark ? const Color(0xFFFCD34D) : const Color(0xFF78350F),
      error: AppColors.rose,
      onError: Colors.white,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: muted,
      surfaceContainerLowest: background,
      surfaceContainerLow: surface,
      surfaceContainer: surface,
      surfaceContainerHigh: surfaceHigh,
      surfaceContainerHighest: surfaceHigh,
      outline: outline,
      outlineVariant: outline.withValues(alpha: 0.6),
    );

    final textTheme = AppTypography.textTheme(text, muted);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: outline.withValues(alpha: isDark ? 0.7 : 1)),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      textTheme: textTheme,
      extensions: [
        ForgeColors(
          success: AppColors.emerald,
          warning: AppColors.amber,
          danger: AppColors.rose,
          info: AppColors.sky,
          surfaceHigh: surfaceHigh,
          textMuted: muted,
          codeBackground: codeBackground,
        ),
      ],
      appBarTheme: AppBarTheme(
        systemOverlayStyle: overlayFor(brightness),
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(color: text),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: shape,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.indigo.withValues(alpha: isDark ? 0.22 : 0.14),
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => AppTypography.ui(
            size: 11.5,
            weight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? text : muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 24,
            color: s.contains(WidgetState.selected)
                ? (isDark ? AppColors.indigoLight : AppColors.indigo)
                : muted,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.indigo,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          minimumSize: const Size(48, 48),
          side: BorderSide(color: outline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? AppColors.indigoLight : AppColors.indigo,
          textStyle: textTheme.labelLarge,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceHigh,
        side: BorderSide(color: outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: textTheme.labelMedium?.copyWith(color: text),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.indigo, width: 1.5),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: muted),
      ),
      dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.indigo,
        linearTrackColor: surfaceHigh,
        circularTrackColor: surfaceHigh,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaceHigh,
        contentTextStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
