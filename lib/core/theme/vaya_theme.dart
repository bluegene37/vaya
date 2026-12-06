// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class VayaColors {
  static const Color racingOrange = Color(0xFFFF4D1A);
  static const Color telemetryCyan = Color(0xFF00D4FF);

  // Dark cockpit surfaces
  static const Color darkCanvas = Color(0xFF0B0D10);
  static const Color darkSurfaceLow = Color(0xFF12161C);
  static const Color darkSurface = Color(0xFF161B22);
  static const Color darkSurfaceHigh = Color(0xFF1D242E);
  static const Color darkSurfaceHighest = Color(0xFF252E3B);
  static const Color darkOutline = Color(0xFF2B3544);

  // Light daylight surfaces
  static const Color lightCanvas = Color(0xFFF4F6F9);
  static const Color lightSurfaceLow = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFEDF1F5);
  static const Color lightSurfaceHigh = Color(0xFFE3E9F0);
  static const Color lightOutline = Color(0xFFD0D8E2);

  // Speed telemetry bands
  static const Color speedCruise = Color(0xFF00D4FF);
  static const Color speedBrisk = Color(0xFF22C55E);
  static const Color speedSpirited = Color(0xFFF59E0B);
  static const Color speedPeak = Color(0xFFEF4444);

  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
}

abstract final class VayaTypography {
  static TextStyle tabularStyle(TextStyle? base) {
    final style = base ?? const TextStyle();
    return style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextTheme buildTextTheme(TextTheme base, Color textColor) {
    final body = GoogleFonts.interTextTheme(base).apply(
      bodyColor: textColor,
      displayColor: textColor,
    );
    final display = GoogleFonts.spaceGroteskTextTheme(body).apply(
      bodyColor: textColor,
      displayColor: textColor,
    );
    return body.copyWith(
      displayLarge: display.displayLarge?.copyWith(fontWeight: FontWeight.w700),
      displayMedium: display.displayMedium?.copyWith(fontWeight: FontWeight.w700),
      displaySmall: display.displaySmall?.copyWith(fontWeight: FontWeight.w700),
      headlineLarge: display.headlineLarge?.copyWith(fontWeight: FontWeight.w700),
      headlineMedium: display.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
      headlineSmall: display.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: display.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: display.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: display.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    );
  }
}

abstract final class VayaTheme {
  static ThemeData get dark {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: VayaColors.racingOrange,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFF4A1606),
      onPrimaryContainer: Color(0xFFFFDBD1),
      secondary: VayaColors.telemetryCyan,
      onSecondary: Color(0xFF002028),
      secondaryContainer: Color(0xFF003644),
      onSecondaryContainer: Color(0xFFB3F0FF),
      tertiary: VayaColors.speedBrisk,
      onTertiary: Color(0xFF03210D),
      error: VayaColors.error,
      onError: Colors.white,
      surface: VayaColors.darkCanvas,
      onSurface: Color(0xFFF3F6FA),
      onSurfaceVariant: Color(0xFF9BA7B8),
      surfaceContainerLowest: Color(0xFF07090C),
      surfaceContainerLow: VayaColors.darkSurfaceLow,
      surfaceContainer: VayaColors.darkSurface,
      surfaceContainerHigh: VayaColors.darkSurfaceHigh,
      surfaceContainerHighest: VayaColors.darkSurfaceHighest,
      outline: Color(0xFF465366),
      outlineVariant: VayaColors.darkOutline,
    );

    return _buildTheme(scheme);
  }

  static ThemeData get light {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: VayaColors.racingOrange,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFFFE2D9),
      onPrimaryContainer: Color(0xFF4A1403),
      secondary: Color(0xFF007EA0),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFCFF4FF),
      onSecondaryContainer: Color(0xFF002935),
      tertiary: Color(0xFF15803D),
      onTertiary: Colors.white,
      error: Color(0xFFDC2626),
      onError: Colors.white,
      surface: VayaColors.lightCanvas,
      onSurface: Color(0xFF11161E),
      onSurfaceVariant: Color(0xFF526072),
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: VayaColors.lightSurfaceLow,
      surfaceContainer: VayaColors.lightSurface,
      surfaceContainerHigh: VayaColors.lightSurfaceHigh,
      surfaceContainerHighest: Color(0xFFD5DEE8),
      outline: Color(0xFF7B899C),
      outlineVariant: VayaColors.lightOutline,
    );

    return _buildTheme(scheme);
  }

  static ThemeData _buildTheme(ColorScheme scheme) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
    );

    final textTheme = VayaTypography.buildTextTheme(base.textTheme, scheme.onSurface);

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainer,
        selectedColor: scheme.primary.withValues(alpha: 0.18),
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        ),
      ),
    );
  }
}
