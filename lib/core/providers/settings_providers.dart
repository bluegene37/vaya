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
    // Gene - Dec, 20, 2026: add tracelet smoothing, events, wakelock, and speed alert settings
    this.kalmanSmoothing = true,
    this.drivingEventsEnabled = true,
    this.keepScreenAwake = true,
    this.speedAlertKmh,
    // Gene - Dec, 26, 2026: add audio and haptic co-pilot settings
    this.hapticCoPilotEnabled = true,
    this.voiceCoPilotEnabled = true,
  });

  final UnitSystem unitSystem;
  final ThemeMode themeMode;
  final MapTileStyle mapTileStyle;
  final bool autoPause;
  final GpsSamplingProfile gpsProfile;
  final bool hasAcceptedSafetyPrompt;
  final bool kalmanSmoothing;
  final bool drivingEventsEnabled;
  final bool keepScreenAwake;
  final double? speedAlertKmh;
  final bool hapticCoPilotEnabled;
  final bool voiceCoPilotEnabled;

  AppSettings copyWith({
    UnitSystem? unitSystem,
    ThemeMode? themeMode,
    MapTileStyle? mapTileStyle,
    bool? autoPause,
    GpsSamplingProfile? gpsProfile,
    bool? hasAcceptedSafetyPrompt,
    bool? kalmanSmoothing,
    bool? drivingEventsEnabled,
    bool? keepScreenAwake,
    double? speedAlertKmh,
    bool clearSpeedAlert = false,
    bool? hapticCoPilotEnabled,
    bool? voiceCoPilotEnabled,
  }) {
    return AppSettings(
      unitSystem: unitSystem ?? this.unitSystem,
      themeMode: themeMode ?? this.themeMode,
      mapTileStyle: mapTileStyle ?? this.mapTileStyle,
      autoPause: autoPause ?? this.autoPause,
      gpsProfile: gpsProfile ?? this.gpsProfile,
      hasAcceptedSafetyPrompt:
          hasAcceptedSafetyPrompt ?? this.hasAcceptedSafetyPrompt,
      kalmanSmoothing: kalmanSmoothing ?? this.kalmanSmoothing,
      drivingEventsEnabled: drivingEventsEnabled ?? this.drivingEventsEnabled,
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
      speedAlertKmh:
          clearSpeedAlert ? null : (speedAlertKmh ?? this.speedAlertKmh),
      hapticCoPilotEnabled: hapticCoPilotEnabled ?? this.hapticCoPilotEnabled,
      voiceCoPilotEnabled: voiceCoPilotEnabled ?? this.voiceCoPilotEnabled,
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
  // Gene - Dec, 20, 2026: prefs keys for new GPS and cockpit settings
  static const _kKalmanSmoothing = 'vaya_kalman_smoothing';
  static const _kDrivingEvents = 'vaya_driving_events';
  static const _kKeepScreenAwake = 'vaya_keep_screen_awake';
  static const _kSpeedAlertKmh = 'vaya_speed_alert_kmh';
  // Gene - Dec, 26, 2026: prefs keys for co-pilot haptics and voice callouts
  static const _kHapticCoPilot = 'vaya_haptic_copilot';
  static const _kVoiceCoPilot = 'vaya_voice_copilot';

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
      kalmanSmoothing: prefs.getBool(_kKalmanSmoothing) ?? true,
      drivingEventsEnabled: prefs.getBool(_kDrivingEvents) ?? true,
      keepScreenAwake: prefs.getBool(_kKeepScreenAwake) ?? true,
      speedAlertKmh: prefs.getDouble(_kSpeedAlertKmh),
      hapticCoPilotEnabled: prefs.getBool(_kHapticCoPilot) ?? true,
      voiceCoPilotEnabled: prefs.getBool(_kVoiceCoPilot) ?? true,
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

  // Gene - Dec, 20, 2026: setters for tracelet GPS smoothing, events, wakelock, and speed alert
  Future<void> setKalmanSmoothing(bool value) async {
    state = state.copyWith(kalmanSmoothing: value);
    await ref.read(sharedPreferencesProvider).setBool(_kKalmanSmoothing, value);
  }

  Future<void> setDrivingEventsEnabled(bool value) async {
    state = state.copyWith(drivingEventsEnabled: value);
    await ref.read(sharedPreferencesProvider).setBool(_kDrivingEvents, value);
  }

  Future<void> setKeepScreenAwake(bool value) async {
    state = state.copyWith(keepScreenAwake: value);
    await ref.read(sharedPreferencesProvider).setBool(_kKeepScreenAwake, value);
  }

  Future<void> setSpeedAlertKmh(double? kmh) async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (kmh == null) {
      state = state.copyWith(clearSpeedAlert: true);
      await prefs.remove(_kSpeedAlertKmh);
    } else {
      state = state.copyWith(speedAlertKmh: kmh);
      await prefs.setDouble(_kSpeedAlertKmh, kmh);
    }
  }

  // Gene - Dec, 26, 2026: setters for audio and haptic co-pilot toggles
  Future<void> setHapticCoPilotEnabled(bool value) async {
    state = state.copyWith(hapticCoPilotEnabled: value);
    await ref.read(sharedPreferencesProvider).setBool(_kHapticCoPilot, value);
  }

  Future<void> setVoiceCoPilotEnabled(bool value) async {
    state = state.copyWith(voiceCoPilotEnabled: value);
    await ref.read(sharedPreferencesProvider).setBool(_kVoiceCoPilot, value);
  }
}

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettings>(AppSettingsNotifier.new);
