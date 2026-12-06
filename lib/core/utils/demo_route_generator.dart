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
