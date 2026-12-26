import 'package:flutter_test/flutter_test.dart';
import 'package:vaya/core/utils/demo_route_generator.dart';
import 'package:vaya/core/utils/drive_comparison_analyzer.dart';
import 'package:vaya/core/utils/lap_timer_engine.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';

void main() {
  group('DriveComparisonAnalyzer', () {
    test('computes negative time delta when primary drive is faster than ghost', () {
      List<TelemetrySample> buildStraight(double speedMps, int seconds) {
        final out = <TelemetrySample>[];
        for (var t = 0; t <= seconds; t++) {
          final dist = speedMps * t;
          out.add(
            TelemetrySample(
              lat: 34.0 + dist / 111132.92,
              lng: -118.0,
              speedMps: speedMps,
              altitudeM: 100.0 + t * 0.5,
              distanceFromStartM: dist,
              elapsedSec: t,
              latG: 0.2,
              lonG: 0.1,
              leanDeg: 10.0,
            ),
          );
        }
        return out;
      }

      // Primary covers 1000m at 25 m/s (40s); Ghost covers 1000m at 20 m/s (50s).
      final primary = buildStraight(25.0, 40);
      final ghost = buildStraight(20.0, 50);

      final result = DriveComparisonAnalyzer.compareSamples(
        primarySamples: primary,
        ghostSamples: ghost,
        unit: UnitSystem.metric,
        sampleCount: 100,
      );

      expect(result.points.length, 100);
      expect(result.comparedDistanceMeters, closeTo(1000.0, 5.0));
      // Primary reaches 1000m 10s ahead of Ghost -> finalTimeDeltaSec ≈ -10.0s.
      expect(result.finalTimeDeltaSec, closeTo(-10.0, 0.5));
      expect(result.points.last.speedDeltaMps, closeTo(5.0, 0.1));
      expect(result.bestLeadSec, closeTo(-10.0, 0.5));
    });

    test('slices and compares two laps from the same Track Day circuit', () {
      final circuit = DemoRouteGenerator.generateTrackCircuitDrive(lapCount: 3);
      final lapAnalysis = LapTimerEngine.analyzeSavedDrive(rawPoints: circuit);
      expect(lapAnalysis.laps.length, greaterThanOrEqualTo(2));

      final lap1 = lapAnalysis.laps.first;
      final lapLast = lapAnalysis.laps.last;

      final result = DriveComparisonAnalyzer.compareLaps(
        rawPoints: circuit,
        primaryLap: lapLast,
        ghostLap: lap1,
        unit: UnitSystem.metric,
      );

      expect(result.points.length, greaterThan(40));
      // Last lap is faster than Lap 1, so final time delta should be negative.
      expect(result.finalTimeDeltaSec, lessThan(0.0));
    });
  });
}
