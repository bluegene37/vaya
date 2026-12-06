// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';

enum VehicleType {
  car('car', 'Car'),
  motorcycle('motorcycle', 'Motorcycle');

  const VehicleType(this.key, this.label);
  final String key;
  final String label;

  IconData get icon =>
      this == VehicleType.car ? Icons.directions_car_rounded : Icons.two_wheeler_rounded;

  static VehicleType fromKey(String? value) {
    return VehicleType.values.firstWhere(
      (e) => e.key == value,
      orElse: () => VehicleType.car,
    );
  }
}

enum DriveMode {
  roadCruise('road_cruise', 'Road Cruise', Icons.route_rounded),
  scenicTour('scenic_tour', 'Scenic Tour', Icons.landscape_rounded),
  twisties('twisties', 'Twisties', Icons.alt_route_rounded),
  trackDay('track_day', 'Track Day', Icons.flag_rounded);

  const DriveMode(this.key, this.label, this.icon);
  final String key;
  final String label;
  final IconData icon;

  static DriveMode fromKey(String? value) {
    return DriveMode.values.firstWhere(
      (e) => e.key == value,
      orElse: () => DriveMode.roadCruise,
    );
  }
}

enum DriveVisibility {
  private('private', 'Private'),
  unlisted('unlisted', 'Unlisted'),
  public('public', 'Public');

  const DriveVisibility(this.key, this.label);
  final String key;
  final String label;

  static DriveVisibility fromKey(String? value) {
    return DriveVisibility.values.firstWhere(
      (e) => e.key == value,
      orElse: () => DriveVisibility.private,
    );
  }
}

enum SyncState {
  localOnly('local_only', 'Local Only'),
  pending('pending', 'Pending Sync'),
  synced('synced', 'Synced'),
  failed('failed', 'Sync Error');

  const SyncState(this.key, this.label);
  final String key;
  final String label;

  static SyncState fromKey(String? value) {
    return SyncState.values.firstWhere(
      (e) => e.key == value,
      orElse: () => SyncState.localOnly,
    );
  }
}

enum UnitSystem {
  metric('metric', 'Metric (km/h, km)'),
  imperial('imperial', 'Imperial (mph, mi)');

  const UnitSystem(this.key, this.label);
  final String key;
  final String label;

  static UnitSystem fromKey(String? value) {
    return UnitSystem.values.firstWhere(
      (e) => e.key == value,
      orElse: () => UnitSystem.metric,
    );
  }
}

// Gene - Dec, 6, 2026: use free OpenStreetMap and OpenTopoMap tiles only (removed CARTO)
/*
enum MapTileStyle {
  darkMatter(
    'dark_matter',
    'CARTO Dark Matter',
    'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png',
    ['a', 'b', 'c', 'd'],
  ),
  voyager(
    'voyager',
    'CARTO Voyager',
    'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
    ['a', 'b', 'c', 'd'],
  ),
  osmStandard(
    'osm_standard',
    'OpenStreetMap',
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    [],
  );

  const MapTileStyle(this.key, this.label, this.urlTemplate, this.subdomains);
  final String key;
  final String label;
  final String urlTemplate;
  final List<String> subdomains;

  static MapTileStyle fromKey(String? value) {
    return MapTileStyle.values.firstWhere(
      (e) => e.key == value,
      orElse: () => MapTileStyle.darkMatter,
    );
  }
}
*/
enum MapTileStyle {
  osmDark(
    'osm_dark',
    'OpenStreetMap Dark',
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    [],
    19,
    true,
    '© OpenStreetMap contributors',
  ),
  osmStandard(
    'osm_standard',
    'OpenStreetMap Standard',
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    [],
    19,
    false,
    '© OpenStreetMap contributors',
  ),
  openTopo(
    'open_topo',
    'OpenTopoMap (Terrain)',
    'https://{s}.tile.opentopomap.org/{z}/{x}/{y}.png',
    ['a', 'b', 'c'],
    17,
    false,
    '© OpenStreetMap, SRTM | OpenTopoMap',
  );

  const MapTileStyle(
    this.key,
    this.label,
    this.urlTemplate,
    this.subdomains,
    this.maxNativeZoom,
    this.applyDarkSlateFilter,
    this.attribution,
  );
  final String key;
  final String label;
  final String urlTemplate;
  final List<String> subdomains;
  final int maxNativeZoom;
  final bool applyDarkSlateFilter;
  final String attribution;

  static MapTileStyle fromKey(String? value) {
    return MapTileStyle.values.firstWhere(
      (e) => e.key == value,
      orElse: () => MapTileStyle.osmDark,
    );
  }
}

enum GpsSamplingProfile {
  highAccuracy('high', 'High Precision (1s)', 0, 1000),
  balanced('balanced', 'Balanced (5m)', 5, 1000),
  batterySaver('saver', 'Battery Saver (15m)', 15, 3000);

  const GpsSamplingProfile(
    this.key,
    this.label,
    this.distanceFilterMeters,
    this.intervalMs,
  );
  final String key;
  final String label;
  final int distanceFilterMeters;
  final int intervalMs;

  static GpsSamplingProfile fromKey(String? value) {
    return GpsSamplingProfile.values.firstWhere(
      (e) => e.key == value,
      orElse: () => GpsSamplingProfile.balanced,
    );
  }
}
