import 'dart:math' as math;
import 'package:vaya/core/utils/geo_math.dart';
import 'package:vaya/domain/models/drive.dart';

abstract final class DemoRouteGenerator {
  /// Builds a canyon twisty loop starting near Angeles Crest with realistic
  /// speed zones, braking hairpins, fast sweepers, and elevation changes.
  static List<RoutePointData> generateCanyonDrive({
    DateTime? startedAt,
    int pointCount = 240,
    double startLat = 34.2368,
    double startLng = -118.1765,
  }) {
    final baseTime =
        (startedAt ?? DateTime.now().subtract(const Duration(minutes: 18)))
            .millisecondsSinceEpoch;
    final points = <RoutePointData>[];
    var lat = startLat;
    var lng = startLng;
    var headingDeg = 42.0;
    var altitude = 580.0;

    for (var i = 0; i < pointCount; i++) {
      final progress = i / pointCount;
      // Alternating hairpins and straightaways.
      final turnWave = math.sin(progress * math.pi * 10);
      final fastStraight = math.cos(progress * math.pi * 6);
      headingDeg = (headingDeg + turnWave * 9.5) % 360;

      // Speed ranges from ~42 km/h in hairpins up to ~154 km/h on fast sections.
      final baseKmh = 78.0 + fastStraight * 44.0 + (1 - turnWave.abs()) * 24.0;
      final clampedKmh = baseKmh.clamp(38.0, 158.0);
      final speedMps = clampedKmh / 3.6;

      // 3-second simulated step so a 240-point run spans ~12 km.
      const stepSec = 3;
      final stepMeters = speedMps * stepSec;
      final headingRad = headingDeg * (math.pi / 180.0);

      final dLat = (stepMeters * math.cos(headingRad)) / 111132.92;
      final dLng = (stepMeters * math.sin(headingRad)) /
          (111319.49 * math.cos(lat * math.pi / 180.0));
      lat += dLat;
      lng += dLng;

      altitude = 580.0 +
          math.sin(progress * math.pi) * 290.0 +
          math.sin(progress * math.pi * 5) * 24.0;

      // Gene - Dec, 26, 2026: attach synthetic IMU G-force and motorcycle lean angle to demo fixes
      /*
      points.add(
        RoutePointData(
          seq: i,
          lat: lat,
          lng: lng,
          speedMps: speedMps,
          altitudeM: altitude,
          headingDeg: headingDeg,
          accuracyM: 4.5,
          recordedAtMs: baseTime + (i * stepSec * 1000),
        ),
      );
      */
      final yawRadPerSec = (turnWave * 9.5 * math.pi / 180.0) / stepSec;
      final latG = ((speedMps * yawRadPerSec) / 9.80665).clamp(-1.35, 1.35);
      final prevSpeed = points.isNotEmpty ? points.last.speedMps : speedMps;
      final lonG = (((speedMps - prevSpeed) / stepSec) / 9.80665)
          .clamp(-1.1, 0.95);
      final leanDeg = (math.atan(latG) * 180.0 / math.pi).clamp(-55.0, 55.0);

      points.add(
        RoutePointData(
          seq: i,
          lat: lat,
          lng: lng,
          speedMps: speedMps,
          altitudeM: altitude,
          headingDeg: headingDeg,
          accuracyM: 4.5,
          recordedAtMs: baseTime + (i * stepSec * 1000),
          latG: latG,
          lonG: lonG,
          leanDeg: leanDeg,
        ),
      );
    }

    return points;
  }

  // Gene - Dec, 26, 2026: closed multi-lap Track Day circuit generator for indoor lap/delta testing
  /// Builds a closed multi-lap circuit (~2.4 km per lap) with straights,
  /// heavy braking corners, sweeping apexes, synthetic IMU G/lean data,
  /// and improving lap pace across laps.
  static List<RoutePointData> generateTrackCircuitDrive({
    DateTime? startedAt,
    int lapCount = 3,
    int samplesPerLap = 90,
    double centerLat = 34.8725,
    double centerLng = -118.2636,
  }) {
    final baseTime =
        (startedAt ?? DateTime.now().subtract(const Duration(minutes: 8)))
            .millisecondsSinceEpoch;
    final refLatRad = centerLat * math.pi / 180.0;
    const mPerLat = 111132.92;
    final mPerLng = 111319.49 * math.cos(refLatRad);

    // Parametric closed track loop (~2.4 km perimeter, kidney-shaped circuit).
    (double, double) trackPointMeters(double theta) {
      final rx = 440.0 + 95.0 * math.cos(2.0 * theta);
      final ry = 260.0 + 75.0 * math.sin(3.0 * theta);
      return (rx * math.cos(theta), ry * math.sin(theta));
    }

    final points = <RoutePointData>[];
    var currentMs = baseTime;
    var seq = 0;

    // Include one extra sample past the final crossing so lap N closes cleanly.
    final totalSamples = lapCount * samplesPerLap + 2;
    double? prevSpeed;

    for (var i = 0; i < totalSamples; i++) {
      final lapIdx = (i ~/ samplesPerLap) + 1;
      final frac = (i % samplesPerLap) / samplesPerLap;
      final theta = frac * 2.0 * math.pi;
      final nextTheta = ((i + 1) % samplesPerLap) / samplesPerLap * 2.0 * math.pi;

      final (x, y) = trackPointMeters(theta);
      final (nx, ny) = trackPointMeters(nextTheta);
      final dx = nx - x;
      final dy = ny - y;
      final segDist = math.sqrt(dx * dx + dy * dy);
      final headingDeg = (math.atan2(dx, dy) * 180.0 / math.pi + 360.0) % 360.0;

      // Lap pace improves each lap (+0% lap 1, +4% lap 2, +8% lap 3).
      final paceBoost = 1.0 + math.min(lapIdx - 1, 3) * 0.04;
      // Fast front/back straights (~175 km/h) and technical corners (~70 km/h).
      final straightFactor = (math.cos(2.0 * theta) + 1.0) * 0.5;
      final speedKmh = (72.0 + straightFactor * 98.0) * paceBoost;
      final speedMps = (speedKmh / 3.6).clamp(16.0, 62.0);

      final stepSec = (segDist / math.max(1.0, speedMps)).clamp(0.4, 2.5);
      if (i > 0) {
        currentMs += (stepSec * 1000).round();
      }

      // Compute curvature-based lateral G and bank angle.
      final prevHeading = points.isNotEmpty ? points.last.headingDeg : headingDeg;
      var dHeading = headingDeg - prevHeading;
      if (dHeading > 180.0) dHeading -= 360.0;
      if (dHeading < -180.0) dHeading += 360.0;
      final yawRadPerSec = (dHeading * math.pi / 180.0) / stepSec;
      final latG = ((speedMps * yawRadPerSec) / 9.80665).clamp(-1.55, 1.55);
      final lonG = prevSpeed == null
          ? 0.0
          : (((speedMps - prevSpeed) / stepSec) / 9.80665).clamp(-1.25, 0.95);
      final leanDeg = (math.atan(latG) * 180.0 / math.pi).clamp(-56.0, 56.0);
      prevSpeed = speedMps;

      final lat = centerLat + (y / mPerLat);
      final lng = centerLng + (x / mPerLng);
      final altitude = 760.0 + math.sin(theta) * 28.0 + math.cos(2 * theta) * 10.0;

      points.add(
        RoutePointData(
          seq: seq++,
          lat: lat,
          lng: lng,
          speedMps: speedMps,
          altitudeM: altitude,
          headingDeg: headingDeg,
          accuracyM: 3.2,
          recordedAtMs: currentMs,
          latG: latG,
          lonG: lonG,
          leanDeg: leanDeg,
          lapIndex: lapIdx <= lapCount ? lapIdx : lapCount,
        ),
      );
    }

    return points;
  }

  /// Computes summary stats from generated points for seeding a sample drive.
  static ({
    double distanceM,
    int durationSec,
    double maxSpeedMps,
    double avgSpeedMps,
    double elevationGainM,
    double maxAltitudeM,
    List<TelemetrySample> samples,
  }) summarize(List<RoutePointData> points) {
    var distanceM = 0.0;
    var maxSpeed = 0.0;
    var maxAlt = points.first.altitudeM;

    for (var i = 0; i < points.length; i++) {
      if (i > 0) {
        distanceM += GeoMath.haversineMeters(
          points[i - 1].lat,
          points[i - 1].lng,
          points[i].lat,
          points[i].lng,
        );
      }
      if (points[i].speedMps > maxSpeed) {
        maxSpeed = points[i].speedMps;
      }
      if (points[i].altitudeM > maxAlt) {
        maxAlt = points[i].altitudeM;
      }
    }

    final durationSec =
        ((points.last.recordedAtMs - points.first.recordedAtMs) / 1000).round();
    final avgSpeed = durationSec > 0 ? distanceM / durationSec : 0.0;
    final elevGain = GeoMath.computeElevationGain(points);
    final samples = GeoMath.downsampleTelemetry(points, maxSamples: 240);

    return (
      distanceM: distanceM,
      durationSec: durationSec,
      maxSpeedMps: maxSpeed,
      avgSpeedMps: avgSpeed,
      elevationGainM: elevGain,
      maxAltitudeM: maxAlt,
      samples: samples,
    );
  }
}
