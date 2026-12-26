import 'package:vaya/domain/models/enums.dart';

// Gene - Dec, 25, 2026: guard formatters against NaN and Infinity GPS inputs
abstract final class UnitsFormatter {
  static double speedValue(double speedMps, UnitSystem unit) {
    final safe = !speedMps.isFinite || speedMps < 0 ? 0.0 : speedMps;
    return unit == UnitSystem.metric ? safe * 3.6 : safe * 2.23693629;
  }

  static String speedUnit(UnitSystem unit) =>
      unit == UnitSystem.metric ? 'km/h' : 'mph';

  static String formatSpeed(
    double speedMps,
    UnitSystem unit, {
    int decimals = 0,
    bool includeUnit = true,
  }) {
    final val = speedValue(speedMps, unit).toStringAsFixed(decimals);
    return includeUnit ? '$val ${speedUnit(unit)}' : val;
  }

  static double distanceValue(double meters, UnitSystem unit) {
    final safe = !meters.isFinite || meters < 0 ? 0.0 : meters;
    return unit == UnitSystem.metric ? safe / 1000.0 : safe / 1609.344;
  }

  static String distanceUnit(UnitSystem unit) =>
      unit == UnitSystem.metric ? 'km' : 'mi';

  static String formatDistance(
    double meters,
    UnitSystem unit, {
    bool includeUnit = true,
  }) {
    final value = distanceValue(meters, unit);
    final decimals = value >= 100 ? 0 : 1;
    final formatted = value.toStringAsFixed(decimals);
    return includeUnit ? '$formatted ${distanceUnit(unit)}' : formatted;
  }

  static String altitudeUnit(UnitSystem unit) =>
      unit == UnitSystem.metric ? 'm' : 'ft';

  static String formatAltitude(
    double meters,
    UnitSystem unit, {
    bool includeUnit = true,
  }) {
    final safe = meters.isFinite ? meters : 0.0;
    final val = unit == UnitSystem.metric ? safe : safe * 3.28084;
    final formatted = val.round().toString();
    return includeUnit ? '$formatted ${altitudeUnit(unit)}' : formatted;
  }

  static String formatDuration(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  // Gene - Dec, 20, 2026: add compass heading and G-force formatters for HUD and analytics
  static String formatCompassHeading(double headingDeg) {
    if (!headingDeg.isFinite || headingDeg < 0) return '--';
    const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    final normalized = ((headingDeg % 360) + 360) % 360;
    final idx = ((normalized + 22.5) ~/ 45) % 8;
    return dirs[idx];
  }

  static String formatGForce(double g) {
    final safe = g.isFinite ? g.abs() : 0.0;
    return '${safe.toStringAsFixed(2)}G';
  }

  // Gene - Dec, 26, 2026: add lap time, delta, lean angle, and braking distance formatters
  static String formatLapTime(double totalSeconds) {
    final safe = (!totalSeconds.isFinite || totalSeconds < 0) ? 0.0 : totalSeconds;
    final mins = safe ~/ 60;
    final rem = safe - mins * 60;
    final wholeSec = rem.floor();
    final hundredths = ((rem - wholeSec) * 100).round().clamp(0, 99);
    if (mins > 0) {
      return '$mins:${wholeSec.toString().padLeft(2, '0')}.'
          '${hundredths.toString().padLeft(2, '0')}';
    }
    return '$wholeSec.${hundredths.toString().padLeft(2, '0')}s';
  }

  static String formatDeltaSec(double deltaSec) {
    final safe = deltaSec.isFinite ? deltaSec : 0.0;
    final sign = safe > 0.005 ? '+' : (safe < -0.005 ? '-' : '');
    return '$sign${safe.abs().toStringAsFixed(2)}s';
  }

  static String formatLeanAngle(double deg) {
    final safe = deg.isFinite ? deg.abs() : 0.0;
    return '${safe.round()}°';
  }

  static String formatShortDistance(double meters, UnitSystem unit) {
    final safe = (!meters.isFinite || meters < 0) ? 0.0 : meters;
    if (unit == UnitSystem.metric) {
      return '${safe.round()} m';
    }
    return '${(safe * 3.28084).round()} ft';
  }
}
