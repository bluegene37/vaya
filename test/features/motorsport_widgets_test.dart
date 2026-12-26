import 'package:drift/native.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/core/providers/database_provider.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/demo_route_generator.dart';
import 'package:vaya/core/utils/lap_timer_engine.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/services/imu_telemetry_service.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/drives/views/drive_compare_screen.dart';
import 'package:vaya/features/drives/views/drive_detail_screen.dart';
import 'package:vaya/features/drives/widgets/telemetry_chart.dart';
import 'package:vaya/features/recorder/providers/recorder_notifier.dart';
import 'package:vaya/features/recorder/widgets/g_force_ball_gauge.dart';
import 'package:vaya/features/recorder/widgets/landscape_mount_hud.dart';
import 'package:vaya/features/recorder/widgets/lap_timer_hud_strip.dart';
import 'package:vaya/features/recorder/widgets/lean_angle_gauge.dart';

class _TestTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(TileProvider.transparentImage);
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('GForceBallGauge, LeanAngleGauge, and LapTimerHudStrip render in dark and light themes', (
    tester,
  ) async {
    for (final theme in [VayaTheme.dark, VayaTheme.light]) {
      var gateDropped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      GForceBallGauge(
                        latG: 0.82,
                        lonG: -0.45,
                        peakG: 1.12,
                        trail: [
                          ImuTrailPoint(latG: 0.2, lonG: -0.1),
                          ImuTrailPoint(latG: 0.5, lonG: -0.3),
                          ImuTrailPoint(latG: 0.82, lonG: -0.45),
                        ],
                      ),
                      LeanAngleGauge(
                        leanDeg: -38.4,
                        peakLeftDeg: 44.0,
                        peakRightDeg: 41.0,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LapTimerHudStrip(
                    lapNumber: 2,
                    currentLapElapsedSec: 74.32,
                    liveDeltaSec: -0.64,
                    bestLap: const LapSummary(
                      lapNumber: 1,
                      durationSec: 94.10,
                      distanceMeters: 2400,
                      maxSpeedMps: 48,
                      avgSpeedMps: 25,
                      sectorTimesSec: [31.0, 32.0, 31.1],
                      startPointIndex: 0,
                      endPointIndex: 90,
                      startMs: 0,
                      endMs: 94100,
                    ),
                    hasGate: true,
                    onDropGate: () => gateDropped = true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('LAP 2'), findsOneWidget);
      expect(find.text('-0.64s'), findsOneWidget);
      expect(find.text('PK 1.12G'), findsOneWidget);
      await tester.tap(find.byTooltip('Reset start/finish gate'));
      expect(gateDropped, isTrue);
    }
  });

  testWidgets('LandscapeMountHud renders cleanly in landscape and portrait with action wiring', (
    tester,
  ) async {
    final vehicle = Vehicle(
      id: 'v_moto',
      userId: DriverProfile.guestId,
      type: VehicleType.motorcycle,
      nickname: 'Panigale',
      make: 'Ducati',
      model: 'V4S',
      colorHex: '#10D9A3',
      createdAt: DateTime.utc(2026, 12, 26),
      updatedAt: DateTime.utc(2026, 12, 26),
    );
    const state = RecorderState(
      status: RecorderStatus.recording,
      driveMode: DriveMode.trackDay,
      currentSpeedMps: 42.0,
      maxSpeedMps: 51.0,
      avgSpeedMps: 31.0,
      distanceM: 4800.0,
      elapsedSec: 165,
      currentLatG: 0.78,
      currentLonG: -0.35,
      currentLeanDeg: 39.0,
      peakCombinedG: 1.05,
      peakLeftLeanDeg: 43.0,
      peakRightLeanDeg: 45.0,
      hasTimingGate: true,
      currentLapNumber: 2,
      currentLapElapsedSec: 44.2,
      liveLapDeltaSec: -0.42,
    );

    for (final size in const [Size(844, 390), Size(390, 844)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var calibrated = false;
      var exited = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: VayaTheme.dark,
          home: LandscapeMountHud(
            state: state,
            unit: UnitSystem.metric,
            showLeanGauge: true,
            vehicle: vehicle,
            onToggleGauge: () {},
            onCalibrateMount: () => calibrated = true,
            onDropGate: () {},
            onToggleMute: () {},
            onTogglePause: () {},
            onFinish: () {},
            onExitCockpit: () => exited = true,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Panigale'), findsOneWidget);
      expect(find.text('LAP 2'), findsOneWidget);
      await tester.tap(find.text('Zero'));
      expect(calibrated, isTrue);
      await tester.tap(find.byTooltip('Exit cockpit mount mode'));
      expect(exited, isTrue);
    }
  });

  testWidgets('TelemetryChart switches across Speed, Elev, G, and Lean modes', (
    tester,
  ) async {
    final samples = [
      for (var i = 0; i < 12; i++)
        TelemetrySample(
          lat: 34.0 + i * 0.001,
          lng: -118.0,
          speedMps: 15.0 + i * 2.0,
          altitudeM: 200.0 + i * 5.0,
          distanceFromStartM: i * 100.0,
          elapsedSec: i * 4,
          latG: (i - 6) * 0.12,
          lonG: 0.25,
          leanDeg: (i - 6) * 5.5,
        ),
    ];
    final scrub = ValueNotifier<int?>(3);
    addTearDown(scrub.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: VayaTheme.dark,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: TelemetryChart(
              samples: samples,
              unit: UnitSystem.metric,
              scrubIndexListenable: scrub,
              onScrubIndex: (idx) => scrub.value = idx,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Speed Trace'), findsOneWidget);

    await tester.tap(find.text('G'));
    await tester.pumpAndSettle();
    expect(find.text('G-Force Load'), findsOneWidget);

    await tester.tap(find.text('Lean'));
    await tester.pumpAndSettle();
    expect(find.text('Lean Angle Trace'), findsOneWidget);
  });

  testWidgets('DriveDetailScreen Replay 2.0 and DriveCompareScreen render Track Day laps cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());

    final now = DateTime.utc(2026, 12, 26, 9, 0);
    final raw = DemoRouteGenerator.generateTrackCircuitDrive(
      startedAt: now,
      lapCount: 3,
    );
    final summary = DemoRouteGenerator.summarize(raw);

    await db.routePointsDao.insertBatch('d_track', raw);
    await db.drivesDao.upsertDrive(
      DriveRecord(
        id: 'd_track',
        userId: DriverProfile.guestId,
        title: 'Willow Track Session',
        mode: DriveMode.trackDay,
        visibility: DriveVisibility.private,
        startedAt: now,
        endedAt: DateTime.fromMillisecondsSinceEpoch(
          raw.last.recordedAtMs,
          isUtc: true,
        ),
        distanceMeters: summary.distanceM,
        durationSec: summary.durationSec,
        movingDurationSec: summary.durationSec,
        maxSpeedMps: summary.maxSpeedMps,
        avgSpeedMps: summary.avgSpeedMps,
        elevationGainM: summary.elevationGainM,
        maxAltitudeM: summary.maxAltitudeM,
        telemetrySamples: summary.samples,
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );

    // 1. Verify DriveDetailScreen renders Replay 2.0 speed toggle and Lap Breakdown.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
          mapTileProviderProvider.overrideWithValue(_TestTileProvider()),
        ],
        child: MaterialApp(
          theme: VayaTheme.dark,
          home: const DriveDetailScreen(driveId: 'd_track'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Speed 1x'), findsOneWidget);
    await tester.tap(find.text('Speed 1x'));
    await tester.pump();
    expect(find.text('Speed 2x'), findsOneWidget);
    expect(find.text('Follow Camera'), findsOneWidget);

    await tester.dragUntilVisible(
      find.text('Lap & Sector Breakdown'),
      find.byType(ListView),
      const Offset(0, -300),
    );
    expect(find.text('Lap & Sector Breakdown'), findsOneWidget);

    // 2. Verify DriveCompareScreen renders Lap-vs-Lap ghost comparison cleanly.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
          mapTileProviderProvider.overrideWithValue(_TestTileProvider()),
        ],
        child: MaterialApp(
          theme: VayaTheme.dark,
          home: const DriveCompareScreen(
            primaryDriveId: 'd_track',
            initialLapA: 3,
            initialLapB: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ghost Comparison'), findsOneWidget);
    expect(find.textContaining('AHEAD'), findsOneWidget);
    // Scroll from the bottom area below FlutterMap so map pan gestures do not intercept.
    for (var i = 0; i < 4 && find.text('Head-to-Head').evaluate().isEmpty; i++) {
      await tester.dragFrom(const Offset(200, 760), const Offset(0, -360));
      await tester.pumpAndSettle();
    }
    expect(find.text('Head-to-Head'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
    await db.close();
    await tester.pump(const Duration(milliseconds: 10));
  });
}
