// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/domain/models/enums.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

/// Overridable in widget tests to avoid live tile HTTP calls.
final mapTileProviderProvider = Provider<TileProvider>((ref) {
  return NetworkTileProvider();
});

class AppSettings {
  const AppSettings({
    this.unitSystem = UnitSystem.metric,
    this.themeMode = ThemeMode.dark,
    // Gene - Dec, 6, 2026: default to OpenStreetMap Dark tiles
    // this.mapTileStyle = MapTileStyle.darkMatter,
    this.mapTileStyle = MapTileStyle.osmDark,
    this.autoPause = true,
    this.gpsProfile = GpsSamplingProfile.balanced,
    this.hasAcceptedSafetyPrompt = false,
  });

  final UnitSystem unitSystem;
  final ThemeMode themeMode;
  final MapTileStyle mapTileStyle;
  final bool autoPause;
  final GpsSamplingProfile gpsProfile;
  final bool hasAcceptedSafetyPrompt;

  AppSettings copyWith({
    UnitSystem? unitSystem,
    ThemeMode? themeMode,
    MapTileStyle? mapTileStyle,
    bool? autoPause,
    GpsSamplingProfile? gpsProfile,
    bool? hasAcceptedSafetyPrompt,
  }) {
    return AppSettings(
      unitSystem: unitSystem ?? this.unitSystem,
      themeMode: themeMode ?? this.themeMode,
      mapTileStyle: mapTileStyle ?? this.mapTileStyle,
      autoPause: autoPause ?? this.autoPause,
      gpsProfile: gpsProfile ?? this.gpsProfile,
      hasAcceptedSafetyPrompt:
          hasAcceptedSafetyPrompt ?? this.hasAcceptedSafetyPrompt,
    );
  }
}

class AppSettingsNotifier extends Notifier<AppSettings> {
  static const _kUnit = 'vaya_unit_system';
  static const _kTheme = 'vaya_theme_mode';
  static const _kTileStyle = 'vaya_tile_style';
  static const _kAutoPause = 'vaya_auto_pause';
  static const _kGpsProfile = 'vaya_gps_profile';
  static const _kSafetyPrompt = 'vaya_safety_accepted';

  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return AppSettings(
      unitSystem: UnitSystem.fromKey(prefs.getString(_kUnit)),
      themeMode: _parseThemeMode(prefs.getString(_kTheme)),
      mapTileStyle: MapTileStyle.fromKey(prefs.getString(_kTileStyle)),
      autoPause: prefs.getBool(_kAutoPause) ?? true,
      gpsProfile: GpsSamplingProfile.fromKey(prefs.getString(_kGpsProfile)),
      hasAcceptedSafetyPrompt: prefs.getBool(_kSafetyPrompt) ?? false,
    );
  }

  ThemeMode _parseThemeMode(String? raw) {
    return switch (raw) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
  }

  Future<void> setUnitSystem(UnitSystem unit) async {
    state = state.copyWith(unitSystem: unit);
    await ref.read(sharedPreferencesProvider).setString(_kUnit, unit.key);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    await ref.read(sharedPreferencesProvider).setString(_kTheme, raw);
  }

  Future<void> setMapTileStyle(MapTileStyle style) async {
    state = state.copyWith(mapTileStyle: style);
    await ref.read(sharedPreferencesProvider).setString(_kTileStyle, style.key);
  }

  Future<void> setAutoPause(bool value) async {
    state = state.copyWith(autoPause: value);
    await ref.read(sharedPreferencesProvider).setBool(_kAutoPause, value);
  }

  Future<void> setGpsProfile(GpsSamplingProfile profile) async {
    state = state.copyWith(gpsProfile: profile);
    await ref
        .read(sharedPreferencesProvider)
        .setString(_kGpsProfile, profile.key);
  }

  Future<void> setSafetyAccepted(bool value) async {
    state = state.copyWith(hasAcceptedSafetyPrompt: value);
    await ref.read(sharedPreferencesProvider).setBool(_kSafetyPrompt, value);
  }
}

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettings>(AppSettingsNotifier.new);
