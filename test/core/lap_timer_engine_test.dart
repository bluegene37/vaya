import 'package:flutter_test/flutter_test.dart';
import 'package:vaya/core/utils/demo_route_generator.dart';
import 'package:vaya/core/utils/lap_timer_engine.dart';
import 'package:vaya/domain/models/drive.dart';

void main() {
  group('LapTimerEngine live gate timing', () {
    test('detects closed-circuit laps, splits 3 sectors, and computes live delta', () {
      final circuit = DemoRouteGenerator.generateTrackCircuitDrive(
        lapCount: 3,
      );
      expect(circuit.length, greaterThan(150));

      final engine = LapTimerEngine(autoDetectLoop: true);
      final completed = <LapSummary>[];
      double? seenLiveDelta;

      for (final pt in circuit) {
        final update = engine.ingest(pt);
        if (update.completedLap != null) {
          completed.add(update.completedLap!);
        }
        if (update.liveDeltaSec != null) {
          seenLiveDelta = update.liveDeltaSec;
        }
      }

      // 3-lap circuit should produce at least 2 full completed laps (typically 3).
      expect(completed.length, greaterThanOrEqualTo(2));
      for (final lap in completed) {
        expect(lap.durationSec, greaterThan(15.0));
        expect(lap.sectorTimesSec.length, 3);
        final sectorSum = lap.sectorTimesSec.reduce((a, b) => a + b);
        expect(sectorSum, closeTo(lap.durationSec, 0.5));
        expect(lap.maxSpeedMps, greaterThan(25.0));
      }
      // Subsequent laps improve in pace so we must observe a real live delta.
      expect(seenLiveDelta, isNotNull);
      expect(engine.bestLap, isNotNull);
      expect(engine.theoreticalBestLapSec, isNotNull);
      expect(
        engine.theoreticalBestLapSec!,
        lessThanOrEqualTo(engine.bestLap!.durationSec + 0.05),
      );
    });

    test('rejects gate crossings traveling in the opposite direction', () {
      final engine = LapTimerEngine();
      // Gate at (34.0, -118.0) facing north (0 deg).
      engine.setManualGate(
        const TimingGate(lat: 34.0, lng: -118.0, bearingDeg: 0.0),
        startedAtMs: 0,
      );

      // Travel north past gate, loop away > 200m, then cross SOUTH (180 deg).
      engine.ingest(
        const RoutePointData(
          seq: 0,
          lat: 34.0005,
          lng: -118.0,
          speedMps: 20,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 5000,
        ),
      );
      engine.ingest(
        const RoutePointData(
          seq: 1,
          lat: 34.0030,
          lng: -118.0,
          speedMps: 20,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 15000,
        ),
      );
      // Now cross southbound through gate latitude after 25s.
      engine.ingest(
        const RoutePointData(
          seq: 2,
          lat: 34.0002,
          lng: -118.0,
          speedMps: 20,
          altitudeM: 100,
          headingDeg: 180,
          accuracyM: 4,
          recordedAtMs: 25000,
        ),
      );
      final wrongWay = engine.ingest(
        const RoutePointData(
          seq: 3,
          lat: 33.9998,
          lng: -118.0,
          speedMps: 20,
          altitudeM: 100,
          headingDeg: 180,
          accuracyM: 4,
          recordedAtMs: 26000,
        ),
      );
      expect(wrongWay.completedLap, isNull);
    });

    test('analyzeSavedDrive recovers laps and theoretical best from circuit points', () {
      final circuit = DemoRouteGenerator.generateTrackCircuitDrive(lapCount: 3);
      final analysis = LapTimerEngine.analyzeSavedDrive(rawPoints: circuit);

      expect(analysis.laps.length, greaterThanOrEqualTo(2));
      expect(analysis.bestLap, isNotNull);
      expect(analysis.theoreticalBestSec, isNotNull);
      // Lap 3 is engineered to be faster than Lap 1 in the demo circuit.
      expect(
        analysis.laps.last.durationSec,
        lessThan(analysis.laps.first.durationSec),
      );
    });
  });
}
