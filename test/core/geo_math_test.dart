import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:vaya/core/utils/geo_math.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';

void main() {
  group('GeoMath.haversineMeters', () {
    test('returns 0 for identical coordinates', () {
      expect(GeoMath.haversineMeters(34.2368, -118.1765, 34.2368, -118.1765), 0);
    });

    test('computes ~111.19 km per degree latitude', () {
      final meters = GeoMath.haversineMeters(34.0, -118.0, 35.0, -118.0);
      expect(meters, closeTo(111194, 250));
    });
  });

  group('GpsNoiseFilter', () {
    test('rejects low-accuracy fixes above 35m', () {
      final filter = GpsNoiseFilter();
      final res = filter.ingest(
        const RoutePointData(
          seq: 0,
          lat: 34.0,
          lng: -118.0,
          speedMps: 20,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 45,
          recordedAtMs: 1000,
        ),
      );
      expect(res.accepted, isFalse);
    });

    test('rejects teleport distance jump', () {
      final filter = GpsNoiseFilter();
      filter.ingest(
        const RoutePointData(
          seq: 0,
          lat: 34.0,
          lng: -118.0,
          speedMps: 25,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 5,
          recordedAtMs: 1000,
        ),
      );

      // ~11 km in 1 second -> >11,000 m/s teleport
      final jump = filter.ingest(
        const RoutePointData(
          seq: 1,
          lat: 34.1,
          lng: -118.0,
          speedMps: 25,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 5,
          recordedAtMs: 2000,
        ),
      );
      expect(jump.accepted, isFalse);
    });

    test('ignores single-frame speed spike for PR but accepts 2 consecutive points', () {
      final filter = GpsNoiseFilter();
      const baseLat = 34.0;
      const baseLng = -118.0;
      // 1st valid point at 25 m/s
      filter.ingest(
        const RoutePointData(
          seq: 0,
          lat: baseLat,
          lng: baseLng,
          speedMps: 25,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 1000,
        ),
      );

      // Single spike to 60 m/s over 2s (accel = 17.5 m/s^2 <= 28) followed by 26 m/s
      final spike = filter.ingest(
        const RoutePointData(
          seq: 1,
          lat: baseLat + 0.0005,
          lng: baseLng,
          speedMps: 60,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 3000,
        ),
      );
      expect(spike.accepted, isTrue);
      expect(spike.sustainedPeakMps, 25);

      final backDown = filter.ingest(
        const RoutePointData(
          seq: 2,
          lat: baseLat + 0.0010,
          lng: baseLng,
          speedMps: 26,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 5000,
        ),
      );
      expect(backDown.accepted, isTrue);
      // 60 m/s was only a single reading so sustained PR only rises to 26 m/s.
      expect(backDown.sustainedPeakMps, 26);

      // Two consecutive points at 42 m/s and 44 m/s raise sustained PR to 42 m/s.
      filter.ingest(
        const RoutePointData(
          seq: 3,
          lat: baseLat + 0.0016,
          lng: baseLng,
          speedMps: 42,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 7000,
        ),
      );
      final confirmed = filter.ingest(
        const RoutePointData(
          seq: 4,
          lat: baseLat + 0.0024,
          lng: baseLng,
          speedMps: 44,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 9000,
        ),
      );
      expect(confirmed.sustainedPeakMps, 42);
    });

    test('breakSegment resets continuity across pauses without adding jump distance', () {
      final filter = GpsNoiseFilter();
      filter.ingest(
        const RoutePointData(
          seq: 0,
          lat: 34.0,
          lng: -118.0,
          speedMps: 20,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 5,
          recordedAtMs: 1000,
        ),
      );
      filter.breakSegment();
      final afterPause = filter.ingest(
        const RoutePointData(
          seq: 1,
          lat: 34.02,
          lng: -118.0,
          speedMps: 22,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 5,
          recordedAtMs: 60000,
        ),
      );
      expect(afterPause.accepted, isTrue);
      expect(afterPause.distanceDeltaM, 0);
    });
  });

  group('GeoMath route compression and GPX', () {
    test('elevation gain filters jitter within deadband', () {
      final pts = [
        const RoutePointData(
          seq: 0,
          lat: 34.0,
          lng: -118.0,
          speedMps: 10,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 5,
          recordedAtMs: 1000,
        ),
        const RoutePointData(
          seq: 1,
          lat: 34.001,
          lng: -118.0,
          speedMps: 10,
          altitudeM: 101.5, // within 3m deadband
          headingDeg: 0,
          accuracyM: 5,
          recordedAtMs: 2000,
        ),
        const RoutePointData(
          seq: 2,
          lat: 34.002,
          lng: -118.0,
          speedMps: 10,
          altitudeM: 108.0, // +8m from anchor
          headingDeg: 0,
          accuracyM: 5,
          recordedAtMs: 3000,
        ),
      ];
      expect(GeoMath.computeElevationGain(pts), closeTo(8.0, 0.01));
    });

    test('polyline encode and decode round-trips within 1e-5 degrees', () {
      const input = [
        LatLng(34.23681, -118.17652),
        LatLng(34.24112, -118.17104),
        LatLng(34.24995, -118.16533),
      ];
      final encoded = GeoMath.encodePolyline(input);
      final decoded = GeoMath.decodePolyline(encoded);
      expect(decoded.length, input.length);
      for (var i = 0; i < input.length; i++) {
        expect(decoded[i].latitude, closeTo(input[i].latitude, 1e-5));
        expect(decoded[i].longitude, closeTo(input[i].longitude, 1e-5));
      }
    });

    test('douglasPeuckerSimplify keeps endpoints and removes collinear points', () {
      const pts = [
        LatLng(34.0, -118.0),
        LatLng(34.005, -118.0),
        LatLng(34.01, -118.0),
      ];
      final simplified = GeoMath.douglasPeuckerSimplify(pts, 5.0);
      expect(simplified.length, 2);
      expect(simplified.first.latitude, 34.0);
      expect(simplified.last.latitude, 34.01);
    });

    test('exportDriveToGpx outputs valid GPX 1.1 XML with trackpoints', () {
      final now = DateTime.utc(2026, 12, 6, 8, 0, 0);
      final drive = DriveRecord(
        id: 'd1',
        userId: 'u1',
        title: 'Canyon & Coast <Run>',
        mode: DriveMode.twisties,
        visibility: DriveVisibility.private,
        startedAt: now,
        distanceMeters: 1200,
        durationSec: 120,
        movingDurationSec: 120,
        maxSpeedMps: 30,
        avgSpeedMps: 10,
        elevationGainM: 50,
        maxAltitudeM: 300,
        createdAt: now,
        updatedAt: now,
      );
      final points = [
        RoutePointData(
          seq: 0,
          lat: 34.23,
          lng: -118.17,
          speedMps: 20,
          altitudeM: 500,
          headingDeg: 45,
          accuracyM: 4,
          recordedAtMs: now.millisecondsSinceEpoch,
        ),
      ];
      final gpx = GeoMath.exportDriveToGpx(drive, points);
      expect(gpx, contains('<gpx version="1.1"'));
      expect(gpx, contains('xmlns:vaya="https://vaya.app/xmlschemas/Telemetry/v1"'));
      expect(gpx, contains('Canyon &amp; Coast &lt;Run'));
      expect(gpx, contains('<trkpt lat="34.230000" lon="-118.170000">'));
      expect(gpx, contains('<vaya:speed>20.00</vaya:speed>'));
    });

    // Gene - Dec, 23, 2026: verify invalid coordinates, zero-speed fallback, large simplify, and XML sanitization
    test('GpsNoiseFilter rejects NaN, Infinity, out-of-range, and null-island fixes', () {
      final filter = GpsNoiseFilter();
      const badPoints = [
        RoutePointData(
          seq: 0,
          lat: double.nan,
          lng: -118.0,
          speedMps: 10,
          altitudeM: 0,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 1000,
        ),
        RoutePointData(
          seq: 1,
          lat: 91.0,
          lng: -118.0,
          speedMps: 10,
          altitudeM: 0,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 2000,
        ),
        RoutePointData(
          seq: 2,
          lat: 0.0,
          lng: 0.0,
          speedMps: 10,
          altitudeM: 0,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 3000,
        ),
        RoutePointData(
          seq: 3,
          lat: 34.0,
          lng: -118.0,
          speedMps: 10,
          altitudeM: 0,
          headingDeg: 0,
          accuracyM: double.infinity,
          recordedAtMs: 4000,
        ),
      ];
      for (final p in badPoints) {
        expect(filter.ingest(p).accepted, isFalse);
      }
    });

    test('GpsNoiseFilter falls back to implied speed when sensor reports 0 while moving', () {
      final filter = GpsNoiseFilter();
      filter.ingest(
        const RoutePointData(
          seq: 0,
          lat: 34.0,
          lng: -118.0,
          speedMps: 0,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 1000,
        ),
      );
      // ~22.2 m in 2s -> ~11.1 m/s implied speed
      final next = filter.ingest(
        const RoutePointData(
          seq: 1,
          lat: 34.0002,
          lng: -118.0,
          speedMps: 0,
          altitudeM: 100,
          headingDeg: 0,
          accuracyM: 4,
          recordedAtMs: 3000,
        ),
      );
      expect(next.accepted, isTrue);
      expect(next.smoothedSpeedMps, greaterThan(4.0));
    });

    test('iterative douglasPeuckerSimplify handles 5000 points cleanly', () {
      final pts = List<LatLng>.generate(
        5000,
        (i) => LatLng(34.0 + i * 0.0001, -118.0 + (i.isEven ? 0.0 : 0.00001)),
      );
      final simplified = GeoMath.douglasPeuckerSimplify(pts, 5.0);
      expect(simplified.first, pts.first);
      expect(simplified.last, pts.last);
      expect(simplified.length, lessThan(pts.length));
    });

    test('exportDriveToGpx strips illegal XML control characters and includes desc', () {
      final now = DateTime.utc(2026, 12, 23, 8, 0, 0);
      final drive = DriveRecord(
        id: 'd_ctrl',
        userId: 'u1',
        title: 'Clean\x00Title\x08Here',
        notes: 'Notes\x0Bwith control chars',
        mode: DriveMode.roadCruise,
        visibility: DriveVisibility.private,
        startedAt: now,
        distanceMeters: 100,
        durationSec: 10,
        movingDurationSec: 10,
        maxSpeedMps: 10,
        avgSpeedMps: 10,
        elevationGainM: 0,
        maxAltitudeM: 10,
        createdAt: now,
        updatedAt: now,
      );
      final gpx = GeoMath.exportDriveToGpx(drive, const []);
      expect(gpx, contains('<name>CleanTitleHere</name>'));
      expect(gpx, contains('<desc>Noteswith control chars</desc>'));
      expect(gpx.contains('\x00'), isFalse);
      expect(gpx.contains('\x08'), isFalse);
      expect(gpx.contains('\x0B'), isFalse);
    });

    // Gene - Dec, 26, 2026: verify GPX 1.1 import round-trip, implied speed fallback, and XML error handling
    test('importGpxToDrive round-trips exported GPX with speed extensions', () {
      final now = DateTime.utc(2026, 12, 26, 8, 0, 0);
      final drive = DriveRecord(
        id: 'd_orig',
        userId: 'u1',
        title: 'Angeles Loop',
        notes: 'Clean pavement',
        mode: DriveMode.twisties,
        visibility: DriveVisibility.private,
        startedAt: now,
        distanceMeters: 400,
        durationSec: 20,
        movingDurationSec: 20,
        maxSpeedMps: 25,
        avgSpeedMps: 20,
        elevationGainM: 15,
        maxAltitudeM: 520,
        createdAt: now,
        updatedAt: now,
      );
      final rawPoints = [
        RoutePointData(
          seq: 0,
          lat: 34.2368,
          lng: -118.1765,
          speedMps: 18.0,
          altitudeM: 500,
          headingDeg: 45,
          accuracyM: 4,
          recordedAtMs: now.millisecondsSinceEpoch,
        ),
        RoutePointData(
          seq: 1,
          lat: 34.2386,
          lng: -118.1765,
          speedMps: 22.0,
          altitudeM: 510,
          headingDeg: 45,
          accuracyM: 4,
          recordedAtMs: now.millisecondsSinceEpoch + 10000,
        ),
        RoutePointData(
          seq: 2,
          lat: 34.2404,
          lng: -118.1765,
          speedMps: 25.0,
          altitudeM: 520,
          headingDeg: 45,
          accuracyM: 4,
          recordedAtMs: now.millisecondsSinceEpoch + 20000,
        ),
      ];

      final gpx = GeoMath.exportDriveToGpx(drive, rawPoints);
      final imported = GeoMath.importGpxToDrive(
        gpx,
        userId: 'guest_local',
        driveId: 'd_imported',
      );

      expect(imported.drive.id, 'd_imported');
      expect(imported.drive.title, 'Angeles Loop');
      expect(imported.drive.notes, 'Clean pavement');
      expect(imported.rawPoints.length, 3);
      expect(imported.drive.maxSpeedMps, closeTo(25.0, 0.1));
      expect(imported.drive.distanceMeters, greaterThan(350));
      expect(imported.drive.elevationGainM, closeTo(20.0, 0.5));
      expect(imported.drive.encodedPolyline, isNotEmpty);
    });

    test('importGpxToDrive computes implied speed when extension is absent and rejects invalid XML', () {
      const bareGpx = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" xmlns="http://www.topografix.com/GPX/1/1">
  <trk>
    <name>Bare Track</name>
    <trkseg>
      <trkpt lat="34.0000" lon="-118.0000">
        <ele>100</ele>
        <time>2026-12-26T08:00:00Z</time>
      </trkpt>
      <trkpt lat="34.0010" lon="-118.0000">
        <ele>105</ele>
        <time>2026-12-26T08:00:05Z</time>
      </trkpt>
      <trkpt lat="34.0020" lon="-118.0000">
        <ele>112</ele>
        <time>2026-12-26T08:00:10Z</time>
      </trkpt>
    </trkseg>
  </trk>
</gpx>
''';
      final imported = GeoMath.importGpxToDrive(
        bareGpx,
        userId: 'guest_local',
      );
      expect(imported.drive.title, 'Bare Track');
      expect(imported.rawPoints.length, 3);
      // ~111 m per 5 s -> ~22.2 m/s implied speed
      expect(imported.drive.maxSpeedMps, closeTo(22.2, 2.0));

      expect(
        () => GeoMath.importGpxToDrive('<not valid', userId: 'guest_local'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => GeoMath.importGpxToDrive(
          '<gpx><trk><trkseg><trkpt lat="34.0" lon="-118.0"/></trkseg></trk></gpx>',
          userId: 'guest_local',
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
