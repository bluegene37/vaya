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
}
