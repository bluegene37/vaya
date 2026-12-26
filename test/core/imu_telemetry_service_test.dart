import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:vaya/data/services/imu_telemetry_service.dart';

void main() {
  group('ImuProcessor mount calibration and filtering', () {
    test('zeroes an angled 30-degree dash mount to ~0G at rest', () {
      final processor = ImuProcessor();
      // Phone pitched 30 degrees back in a dash mount: gravity vector is
      // (0, g*cos(30), g*sin(30)).
      const g = 9.80665;
      final gy = g * math.cos(30 * math.pi / 180);
      final gz = g * math.sin(30 * math.pi / 180);

      // Calibrate mount at rest.
      processor.ingestAccelerometer(0.0, gy, gz, timestampMs: 1000);
      processor.calibrateMount();

      // Subsequent stationary samples should read ~0G and ~0 deg lean.
      late ImuReading reading;
      for (var i = 1; i <= 10; i++) {
        reading = processor.ingestAccelerometer(
          0.0,
          gy,
          gz,
          timestampMs: 1000 + i * 40,
        );
      }
      expect(reading.latG.abs(), lessThan(0.05));
      expect(reading.lonG.abs(), lessThan(0.05));
      expect(reading.leanDeg.abs(), lessThan(2.0));
    });

    test('detects sustained lateral G and builds a bounded G-trail', () {
      final processor = ImuProcessor();
      const g = 9.80665;

      // Upright mount: gravity along +Y.
      processor.ingestAccelerometer(0.0, g, 0.0, timestampMs: 0);
      processor.calibrateMount();

      // Apply ~0.8G lateral acceleration along +X for 20 frames.
      late ImuReading reading;
      for (var i = 1; i <= 20; i++) {
        reading = processor.ingestAccelerometer(
          0.8 * g,
          g,
          0.0,
          timestampMs: i * 50,
        );
      }
      expect(reading.latG, closeTo(0.8, 0.15));
      expect(reading.combinedG, greaterThan(0.65));
      expect(processor.trail.length, lessThanOrEqualTo(ImuProcessor.maxTrailPoints));
      expect(processor.trail, isNotEmpty);
    });

    test('complementary filter tracks motorcycle bank angle smoothly', () {
      final processor = ImuProcessor();
      const g = 9.80665;
      processor.ingestAccelerometer(0.0, g, 0.0, timestampMs: 0);
      processor.calibrateMount();

      // Roll right at 25 deg/sec for 1 second (~25 deg lean) while gravity tilts.
      const rateRad = 25.0 * math.pi / 180.0;
      late ImuReading reading;
      for (var i = 1; i <= 25; i++) {
        final tMs = i * 40;
        final angleRad = (i / 25.0) * (25.0 * math.pi / 180.0);
        processor.ingestGyroscope(0.0, 0.0, rateRad, timestampMs: tMs);
        reading = processor.ingestAccelerometer(
          g * math.sin(angleRad),
          g * math.cos(angleRad),
          0.0,
          timestampMs: tMs,
        );
      }
      expect(reading.leanDeg.abs(), inInclusiveRange(15.0, 35.0));
    });
  });
}
