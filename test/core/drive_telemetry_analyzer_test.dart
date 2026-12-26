import 'package:flutter_test/flutter_test.dart';
import 'package:vaya/core/utils/drive_telemetry_analyzer.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';

void main() {
  test('computes 0-100 km/h, 0-60 mph, peak accel/brake G, and splits', () {
    final baseMs = DateTime.utc(2026, 12, 20, 8, 0).millisecondsSinceEpoch;
    final points = <RoutePointData>[];
    var lat = 34.0;
    var altitude = 100.0;

    // 10s standing launch accelerating linearly to 32 m/s (~115 km/h).
    for (var i = 0; i <= 10; i++) {
      final speed = (i == 0) ? 0.0 : (i * 3.2);
      lat += (speed * 1.0) / 111132.92;
      altitude += 2.0;
      points.add(
        RoutePointData(
          seq: i,
          lat: lat,
          lng: -118.0,
          speedMps: speed,
          altitudeM: altitude,
          headingDeg: 0.0,
          accuracyM: 4.0,
          recordedAtMs: baseMs + i * 1000,
        ),
      );
    }

    // Hold 32 m/s for 40 seconds (~1280 m) to produce multiple km splits.
    for (var i = 11; i <= 50; i++) {
      final speed = 32.0;
      lat += (speed * 1.0) / 111132.92;
      altitude += 1.0;
      points.add(
        RoutePointData(
          seq: i,
          lat: lat,
          lng: -118.0,
          speedMps: speed,
          altitudeM: altitude,
          headingDeg: 0.0,
          accuracyM: 4.0,
          recordedAtMs: baseMs + i * 1000,
        ),
      );
    }

    // Hard brake down to 0 over 5 seconds (~ -0.65G).
    for (var i = 51; i <= 55; i++) {
      final speed = 32.0 - (i - 50) * 6.4;
      lat += (speed.clamp(0.0, 40.0) * 1.0) / 111132.92;
      points.add(
        RoutePointData(
          seq: i,
          lat: lat,
          lng: -118.0,
          speedMps: speed.clamp(0.0, 40.0),
          altitudeM: altitude,
          headingDeg: 0.0,
          accuracyM: 4.0,
          recordedAtMs: baseMs + i * 1000,
        ),
      );
    }

    final metric = DriveTelemetryAnalyzer.analyze(
      rawPoints: points,
      fallbackSamples: const [],
      unit: UnitSystem.metric,
    );
    expect(metric.zeroToHundredKmh, isNotNull);
    expect(metric.zeroToHundredKmh!.durationSec, inInclusiveRange(7.5, 9.0));
    expect(metric.zeroToSixtyMph, isNotNull);
    expect(metric.zeroToSixtyMph!.durationSec, lessThan(metric.zeroToHundredKmh!.durationSec));
    expect(metric.maxAccelG, greaterThan(0.3));
    expect(metric.maxBrakingG, greaterThan(0.5));
    expect(metric.harshBrakeCount, greaterThanOrEqualTo(1));
    expect(metric.smoothnessScore, lessThan(100));
    expect(metric.splits.length, greaterThanOrEqualTo(1));

    final imperial = DriveTelemetryAnalyzer.analyze(
      rawPoints: points,
      fallbackSamples: const [],
      unit: UnitSystem.imperial,
    );
    expect(imperial.splits, isNotEmpty);
  });

  test('detects sharp cornering events from heading change rate', () {
    final baseMs = DateTime.utc(2026, 12, 20, 9, 0).millisecondsSinceEpoch;
    final points = <RoutePointData>[];
    var lat = 34.0;
    var lng = -118.0;
    var heading = 0.0;

    for (var i = 0; i < 12; i++) {
      // Turn sharply by 35 deg/sec at 20 m/s (~1.24G lateral).
      if (i == 4 || i == 9) {
        heading = (heading + 35.0) % 360.0;
      }
      lat += 0.00018;
      lng += 0.00005;
      points.add(
        RoutePointData(
          seq: i,
          lat: lat,
          lng: lng,
          speedMps: 20.0,
          altitudeM: 200.0,
          headingDeg: heading,
          accuracyM: 4.0,
          recordedAtMs: baseMs + i * 1000,
        ),
      );
    }

    final analytics = DriveTelemetryAnalyzer.analyze(
      rawPoints: points,
      fallbackSamples: const [],
      unit: UnitSystem.metric,
    );
    expect(analytics.sharpCornerCount, greaterThanOrEqualTo(1));
  });

  // Gene - Dec, 26, 2026: verify extended motorsport benchmarks, braking distance, lean/G peaks, and event pins
  test('computes 100-200 km/h, 60-130 mph, 1/8 mile, braking distance, lean/G peaks, and event pins', () {
    final baseMs = DateTime.utc(2026, 12, 26, 9, 0).millisecondsSinceEpoch;
    final points = <RoutePointData>[];
    var lat = 34.0;

    // 0 -> 60 m/s (~216 km/h, ~134 mph) over 20s (3 m/s^2), then hard brake 60 -> 0 over 6s.
    for (var i = 0; i <= 20; i++) {
      final speed = i * 3.0;
      lat += (speed * 1.0) / 111132.92;
      points.add(
        RoutePointData(
          seq: i,
          lat: lat,
          lng: -118.0,
          speedMps: speed,
          altitudeM: 200.0,
          headingDeg: 0.0,
          accuracyM: 3.5,
          recordedAtMs: baseMs + i * 1000,
          latG: i == 10 ? -0.92 : (i == 15 ? 1.15 : 0.05),
          lonG: i > 0 ? 0.31 : 0.0,
          leanDeg: i == 10 ? -41.5 : (i == 15 ? 46.2 : 0.0),
        ),
      );
    }
    for (var i = 21; i <= 26; i++) {
      final speed = (60.0 - (i - 20) * 10.0).clamp(0.0, 60.0);
      lat += (speed * 1.0) / 111132.92;
      points.add(
        RoutePointData(
          seq: i,
          lat: lat,
          lng: -118.0,
          speedMps: speed,
          altitudeM: 200.0,
          headingDeg: 0.0,
          accuracyM: 3.5,
          recordedAtMs: baseMs + i * 1000,
          latG: 0.0,
          lonG: -1.02,
          leanDeg: 0.0,
        ),
      );
    }

    final analytics = DriveTelemetryAnalyzer.analyze(
      rawPoints: points,
      fallbackSamples: const [],
      unit: UnitSystem.metric,
    );

    expect(analytics.eighthMile, isNotNull);
    expect(analytics.hundredToTwoHundredKmh, isNotNull);
    expect(analytics.hundredToTwoHundredKmh!.durationSec, inInclusiveRange(8.0, 10.5));
    expect(analytics.sixtyToOneThirtyMph, isNotNull);
    expect(analytics.brakingHundredToZero, isNotNull);
    expect(analytics.brakingHundredToZero!.distanceMeters, greaterThan(15.0));
    expect(analytics.brakingSixtyToZero, isNotNull);
    expect(analytics.maxLateralG, closeTo(1.15, 0.05));
    expect(analytics.maxCombinedG, greaterThanOrEqualTo(1.15));
    expect(analytics.maxLeftLeanDeg, closeTo(41.5, 0.1));
    expect(analytics.maxRightLeanDeg, closeTo(46.2, 0.1));
    expect(analytics.events, isNotEmpty);
    expect(
      analytics.events.any((e) => e.kind == TelemetryEventKind.peakSpeed),
      isTrue,
    );
    expect(
      analytics.events.any((e) => e.kind == TelemetryEventKind.hardestBrake),
      isTrue,
    );
  });
}
