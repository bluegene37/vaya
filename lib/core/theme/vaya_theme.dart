// Gene - Dec, 6, 2026: switch to Soft Neumorphic Machined Slate & Electric Emerald theme
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class VayaColors {
  // Primary brand & accent palette (original Vaya identity, zero Strava orange)
  // Gene - Dec, 23, 2026: darken light-mode brand colors to pass 4.5:1 text contrast
  static const Color electricEmerald = Color(0xFF10D9A3);
  /*
  static const Color deepEmerald = Color(0xFF0A9B76);
  static const Color electricCobalt = Color(0xFF5B8CFF);
  static const Color deepCobalt = Color(0xFF3562DC);
  */
  static const Color deepEmerald = Color(0xFF066E53);
  static const Color electricCobalt = Color(0xFF5B8CFF);
  static const Color deepCobalt = Color(0xFF2851C4);
  static const Color solarGold = Color(0xFFF6C445);
  static const Color redlineRose = Color(0xFFFF3B7F);

  // Dark neumorphic surfaces ("Machined Slate")
  static const Color darkCanvas = Color(0xFF1D222B);
  static const Color darkSurfaceLow = Color(0xFF1D222B);
  static const Color darkSurface = Color(0xFF222833);
  static const Color darkSurfaceHigh = Color(0xFF272E3B);
  static const Color darkSurfaceHighest = Color(0xFF2E3646);
  static const Color darkInset = Color(0xFF161A22);
  static const Color darkLightShadow = Color(0xFF2A3241);
  static const Color darkDarkShadow = Color(0xFF101319);
  static const Color darkOutline = Color(0xFF323B4B);

  // Light neumorphic surfaces ("Brushed Titanium")
  static const Color lightCanvas = Color(0xFFE6ECF2);
  static const Color lightSurfaceLow = Color(0xFFE6ECF2);
  static const Color lightSurface = Color(0xFFEDF2F7);
  static const Color lightSurfaceHigh = Color(0xFFF4F7FA);
  static const Color lightSurfaceHighest = Color(0xFFFFFFFF);
  static const Color lightInset = Color(0xFFDCE4EC);
  static const Color lightLightShadow = Color(0xFFFFFFFF);
  static const Color lightDarkShadow = Color(0xFFC0CCD9);
  static const Color lightOutline = Color(0xFFC9D4E0);

  // Speed telemetry bands
  static const Color speedCruise = electricCobalt;
  static const Color speedBrisk = electricEmerald;
  static const Color speedSpirited = solarGold;
  static const Color speedPeak = redlineRose;

  static const Color success = electricEmerald;
  static const Color warning = solarGold;
  static const Color error = redlineRose;
}

@immutable
class VayaNeuTheme extends ThemeExtension<VayaNeuTheme> {
  const VayaNeuTheme({
    required this.base,
    required this.lightShadow,
    required this.darkShadow,
    required this.inset,
    required this.convexStart,
    required this.convexEnd,
    required this.rimColor,
  });

  final Color base;
  final Color lightShadow;
  final Color darkShadow;
  final Color inset;
  final Color convexStart;
  final Color convexEnd;
  final Color rimColor;

  static const dark = VayaNeuTheme(
    base: VayaColors.darkCanvas,
    lightShadow: VayaColors.darkLightShadow,
    darkShadow: VayaColors.darkDarkShadow,
    inset: VayaColors.darkInset,
    convexStart: Color(0xFF222833),
    convexEnd: Color(0xFF191E26),
    rimColor: Color(0x38FFFFFF),
  );

  static const light = VayaNeuTheme(
    base: VayaColors.lightCanvas,
    lightShadow: VayaColors.lightLightShadow,
    darkShadow: VayaColors.lightDarkShadow,
    inset: VayaColors.lightInset,
    convexStart: Color(0xFFEEF3F8),
    convexEnd: Color(0xFFDEE6EE),
    rimColor: Color(0xB3FFFFFF),
  );

  static VayaNeuTheme of(BuildContext context) {
    final ext = Theme.of(context).extension<VayaNeuTheme>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  @override
  VayaNeuTheme copyWith({
    Color? base,
    Color? lightShadow,
    Color? darkShadow,
    Color? inset,
    Color? convexStart,
    Color? convexEnd,
    Color? rimColor,
  }) {
    return VayaNeuTheme(
      base: base ?? this.base,
      lightShadow: lightShadow ?? this.lightShadow,
      darkShadow: darkShadow ?? this.darkShadow,
      inset: inset ?? this.inset,
      convexStart: convexStart ?? this.convexStart,
      convexEnd: convexEnd ?? this.convexEnd,
      rimColor: rimColor ?? this.rimColor,
    );
  }

  @override
  VayaNeuTheme lerp(ThemeExtension<VayaNeuTheme>? other, double t) {
    if (other is! VayaNeuTheme) return this;
    return VayaNeuTheme(
      base: Color.lerp(base, other.base, t)!,
      lightShadow: Color.lerp(lightShadow, other.lightShadow, t)!,
      darkShadow: Color.lerp(darkShadow, other.darkShadow, t)!,
      inset: Color.lerp(inset, other.inset, t)!,
      convexStart: Color.lerp(convexStart, other.convexStart, t)!,
      convexEnd: Color.lerp(convexEnd, other.convexEnd, t)!,
      rimColor: Color.lerp(rimColor, other.rimColor, t)!,
    );
  }
}

// Gene - Dec, 23, 2026: brightness-aware semantic text colors with >= 4.5:1 contrast
@immutable
class VayaSemanticColors extends ThemeExtension<VayaSemanticColors> {
  const VayaSemanticColors({
    required this.emerald,
    required this.cobalt,
    required this.warning,
    required this.peak,
    required this.success,
    required this.error,
  });

  final Color emerald;
  final Color cobalt;
  final Color warning;
  final Color peak;
  final Color success;
  final Color error;

  static const dark = VayaSemanticColors(
    emerald: Color(0xFF10D9A3),
    cobalt: Color(0xFF7BA4FF),
    warning: Color(0xFFF6C445),
    peak: Color(0xFFFF669B),
    success: Color(0xFF10D9A3),
    error: Color(0xFFFF669B),
  );

  static const light = VayaSemanticColors(
    emerald: Color(0xFF066E53),
    cobalt: Color(0xFF244EC2),
    warning: Color(0xFF8A5700),
    peak: Color(0xFFB5124C),
    success: Color(0xFF066E53),
    error: Color(0xFFB5124C),
  );

  static VayaSemanticColors of(BuildContext context) {
    final ext = Theme.of(context).extension<VayaSemanticColors>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  @override
  VayaSemanticColors copyWith({
    Color? emerald,
    Color? cobalt,
    Color? warning,
    Color? peak,
    Color? success,
    Color? error,
  }) {
    return VayaSemanticColors(
      emerald: emerald ?? this.emerald,
      cobalt: cobalt ?? this.cobalt,
      warning: warning ?? this.warning,
      peak: peak ?? this.peak,
      success: success ?? this.success,
      error: error ?? this.error,
    );
  }

  @override
  VayaSemanticColors lerp(ThemeExtension<VayaSemanticColors>? other, double t) {
    if (other is! VayaSemanticColors) return this;
    return VayaSemanticColors(
      emerald: Color.lerp(emerald, other.emerald, t)!,
      cobalt: Color.lerp(cobalt, other.cobalt, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      peak: Color.lerp(peak, other.peak, t)!,
      success: Color.lerp(success, other.success, t)!,
      error: Color.lerp(error, other.error, t)!,
    );
  }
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
    // Gene - Dec, 23, 2026: tighten onSecondary, onError, and outline contrast
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: VayaColors.electricEmerald,
      onPrimary: Color(0xFF04241B),
      primaryContainer: Color(0xFF0B3C2F),
      onPrimaryContainer: Color(0xFFB7FCE7),
      secondary: VayaColors.electricCobalt,
      // onSecondary: Colors.white,
      onSecondary: Color(0xFF061638),
      secondaryContainer: Color(0xFF1B2B4B),
      onSecondaryContainer: Color(0xFFD6E2FF),
      tertiary: VayaColors.solarGold,
      onTertiary: Color(0xFF281E00),
      error: VayaColors.redlineRose,
      // onError: Colors.white,
      onError: Color(0xFF1F020D),
      errorContainer: Color(0xFF4B1228),
      onErrorContainer: Color(0xFFFFD6E3),
      surface: VayaColors.darkCanvas,
      onSurface: Color(0xFFF1F5FA),
      onSurfaceVariant: Color(0xFF9BA7B8),
      surfaceContainerLowest: VayaColors.darkInset,
      surfaceContainerLow: VayaColors.darkSurfaceLow,
      surfaceContainer: VayaColors.darkSurface,
      surfaceContainerHigh: VayaColors.darkSurfaceHigh,
      surfaceContainerHighest: VayaColors.darkSurfaceHighest,
      // outline: Color(0xFF475468),
      // outlineVariant: VayaColors.darkOutline,
      outline: Color(0xFF6B7B93),
      outlineVariant: Color(0xFF5E6D85),
    );

    return _buildTheme(scheme, VayaNeuTheme.dark, VayaSemanticColors.dark);
  }

  static ThemeData get light {
    // Gene - Dec, 23, 2026: tighten light tertiary, error, and outline contrast
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: VayaColors.deepEmerald,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFCFFAEA),
      onPrimaryContainer: Color(0xFF042D21),
      secondary: VayaColors.deepCobalt,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFDCE6FF),
      onSecondaryContainer: Color(0xFF0F2157),
      // tertiary: Color(0xFFB47800),
      tertiary: Color(0xFF8A5700),
      onTertiary: Colors.white,
      // error: Color(0xFFD41E5D),
      error: Color(0xFFB8144E),
      onError: Colors.white,
      errorContainer: Color(0xFFFFD8E4),
      onErrorContainer: Color(0xFF4E0821),
      surface: VayaColors.lightCanvas,
      onSurface: Color(0xFF161D28),
      onSurfaceVariant: Color(0xFF4F5D72),
      surfaceContainerLowest: VayaColors.lightSurfaceHighest,
      surfaceContainerLow: VayaColors.lightSurfaceLow,
      surfaceContainer: VayaColors.lightSurface,
      surfaceContainerHigh: VayaColors.lightSurfaceHigh,
      surfaceContainerHighest: VayaColors.lightInset,
      // outline: Color(0xFF7B8A9E),
      // outlineVariant: VayaColors.lightOutline,
      outline: Color(0xFF66758A),
      outlineVariant: Color(0xFF707F94),
    );

    return _buildTheme(scheme, VayaNeuTheme.light, VayaSemanticColors.light);
  }

  static ThemeData _buildTheme(
    ColorScheme scheme,
    VayaNeuTheme neu,
    VayaSemanticColors semantic,
  ) {
    // Gene - Dec, 25, 2026: enforce padded 48dp targets on web/desktop and >= 3:1 focus/border/nav contrast
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      focusColor: scheme.primary.withValues(alpha: 0.24),
      extensions: [neu, semantic],
    );

    final textTheme =
        VayaTypography.buildTextTheme(base.textTheme, scheme.onSurface);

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
        color: scheme.surfaceContainer,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: neu.rimColor.withValues(alpha: 0.45)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: neu.inset,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.8),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainer,
        selectedColor: scheme.primary.withValues(alpha: 0.18),
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        ),
      ),
    );
  }
}

/*
// Previous orange motorsport theme archived per Code Modification Policy:
abstract final class VayaColors {
  static const Color racingOrange = Color(0xFFFF4D1A);
  static const Color telemetryCyan = Color(0xFF00D4FF);
  static const Color darkCanvas = Color(0xFF0B0D10);
  ...
}
*/
