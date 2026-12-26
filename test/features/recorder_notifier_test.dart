import 'dart:async';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/core/providers/database_provider.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/data/local/app_database.dart';
// Gene - Dec, 26, 2026: import co-pilot and IMU services for cockpit recorder tests
import 'package:vaya/data/services/cockpit_copilot_service.dart';
import 'package:vaya/data/services/imu_telemetry_service.dart';
import 'package:vaya/data/services/location_tracker_service.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/recorder/providers/recorder_notifier.dart';

class _ErrorThenOkTracker implements LocationTrackerService {
  bool failNext = true;

  @override
  Stream<DrivingTelemetryEvent> get drivingEvents => const Stream.empty();

  @override
  Stream<RoutePointData> track({
    required GpsSamplingProfile profile,
    TrackerOptions options = const TrackerOptions(),
  }) async* {
    if (failNext) {
      failNext = false;
      throw const LocationTrackerException(
        LocationErrorKind.serviceDisabled,
        'Location services are disabled.',
      );
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    yield RoutePointData(
      seq: 0,
      lat: 34.0,
      lng: -118.0,
      speedMps: 20.0,
      altitudeM: 100.0,
      headingDeg: 90.0,
      accuracyM: 4.0,
      recordedAtMs: now,
    );
    yield RoutePointData(
      seq: 1,
      lat: 34.0002,
      lng: -118.0,
      speedMps: 30.0,
      altitudeM: 105.0,
      headingDeg: 90.0,
      accuracyM: 4.0,
      recordedAtMs: now + 1000,
    );
  }

  @override
  Future<RoutePointData?> getCurrentPosition({
    bool requestPermission = false,
  }) async =>
      null;

  @override
  Future<void> setPaused(bool paused) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> openLocationSettings() async {}

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('RecorderNotifier records simulated drive, pauses/resumes, and saves to Drift', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
        locationTrackerFactoryProvider.overrideWithValue(
          (_) => SimulatedDriveTrackerService(
            tickInterval: const Duration(milliseconds: 5),
            pointCount: 40,
          ),
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    final notifier = container.read(recorderProvider.notifier);
    expect(container.read(recorderProvider).status, RecorderStatus.idle);

    await notifier.startRecording(simulated: true);
    expect(container.read(recorderProvider).status, RecorderStatus.recording);

    // Gene - Dec, 25, 2026: wait deterministically for 10 fixes instead of a fixed wall-clock sleep
    /*
    // Wait for simulated points to stream in.
    await Future<void>.delayed(const Duration(milliseconds: 260));
    final activeState = container.read(recorderProvider);
    expect(activeState.livePoints.length, greaterThanOrEqualTo(10));
    */
    final tenPointsReady = Completer<void>();
    final sub = container.listen<RecorderState>(
      recorderProvider,
      (_, next) {
        if (next.livePoints.length >= 10 && !tenPointsReady.isCompleted) {
          tenPointsReady.complete();
        }
      },
      fireImmediately: true,
    );
    await tenPointsReady.future.timeout(const Duration(seconds: 5));
    sub.close();
    final activeState = container.read(recorderProvider);
    expect(activeState.livePoints.length, greaterThanOrEqualTo(10));
    expect(activeState.distanceM, greaterThan(0));
    expect(activeState.maxSpeedMps, greaterThan(0));

    notifier.pauseRecording();
    expect(container.read(recorderProvider).status, RecorderStatus.paused);

    notifier.resumeRecording();
    expect(container.read(recorderProvider).status, RecorderStatus.recording);

    final saved = await notifier.finishAndSave(
      title: 'Test Simulated Run',
      notes: 'Smooth telemetry',
      visibility: DriveVisibility.private,
    );

    expect(container.read(recorderProvider).status, RecorderStatus.idle);
    expect(saved.title, 'Test Simulated Run');
    expect(saved.distanceMeters, greaterThan(0));
    expect(saved.encodedPolyline, isNotNull);
    expect(saved.telemetrySamples, isNotEmpty);

    final drivesInDb =
        await db.drivesDao.watchFinishedDrives(DriverProfile.guestId).first;
    expect(drivesInDb.length, 1);
    expect(drivesInDb.first.id, saved.id);
  });

  test('RecorderNotifier flags speed alert and recovers cleanly after GPS error', () async {
    SharedPreferences.setMockInitialValues({'vaya_speed_alert_kmh': 80.0});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    final tracker = _ErrorThenOkTracker();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
        locationTrackerFactoryProvider.overrideWithValue((_) => tracker),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    final notifier = container.read(recorderProvider.notifier);
    await notifier.startRecording();
    await Future<void>.delayed(const Duration(milliseconds: 40));

    final errState = container.read(recorderProvider);
    expect(errState.status, RecorderStatus.paused);
    expect(errState.errorKind, LocationErrorKind.serviceDisabled);

    notifier.resumeRecording();
    await Future<void>.delayed(const Duration(milliseconds: 40));

    final recovered = container.read(recorderProvider);
    expect(recovered.status, RecorderStatus.recording);
    expect(recovered.errorMessage, isNull);
    expect(recovered.isSpeedAlertActive, isTrue);

    await notifier.discardActive();
  });

  test('recoverInterruptedDrive recomputes stats when checkpoint is stale', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    final now = DateTime.now().toUtc();

    await db.drivesDao.upsertDrive(
      DriveRecord(
        id: 'stale_drive',
        userId: DriverProfile.guestId,
        title: 'Recording in progress',
        mode: DriveMode.twisties,
        visibility: DriveVisibility.private,
        isRecording: true,
        startedAt: now.subtract(const Duration(minutes: 5)),
        distanceMeters: 0,
        durationSec: 0,
        movingDurationSec: 0,
        maxSpeedMps: 0,
        avgSpeedMps: 0,
        elevationGainM: 0,
        maxAltitudeM: 0,
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );

    final t0 = now.subtract(const Duration(minutes: 5)).millisecondsSinceEpoch;
    await db.routePointsDao.insertBatch('stale_drive', [
      RoutePointData(
        seq: 0,
        lat: 34.0,
        lng: -118.0,
        speedMps: 25.0,
        altitudeM: 500.0,
        headingDeg: 0,
        accuracyM: 4.0,
        recordedAtMs: t0,
      ),
      RoutePointData(
        seq: 1,
        lat: 34.0005,
        lng: -118.0,
        speedMps: 28.0,
        altitudeM: 515.0,
        headingDeg: 0,
        accuracyM: 4.0,
        recordedAtMs: t0 + 3000,
      ),
      RoutePointData(
        seq: 2,
        lat: 34.0010,
        lng: -118.0,
        speedMps: 30.0,
        altitudeM: 530.0,
        headingDeg: 0,
        accuracyM: 4.0,
        recordedAtMs: t0 + 6000,
      ),
    ]);

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    container.read(recorderProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(recorderProvider).recoverableDrive?.id, 'stale_drive');

    final recovered =
        await container.read(recorderProvider.notifier).recoverInterruptedDrive();
    expect(recovered, isNotNull);
    expect(recovered!.distanceMeters, greaterThan(100));
    expect(recovered.maxSpeedMps, closeTo(28.0, 0.1));
    expect(recovered.elevationGainM, closeTo(30.0, 0.1));
    expect(recovered.maxAltitudeM, closeTo(530.0, 0.1));
  });

  // Gene - Dec, 23, 2026: verify garage updates do not reset active recordings and double-start is ignored
  test('updating primary vehicle while recording keeps session alive and flushCheckpointNow saves points', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
        locationTrackerFactoryProvider.overrideWithValue(
          (_) => SimulatedDriveTrackerService(
            tickInterval: const Duration(milliseconds: 20),
            pointCount: 40,
          ),
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    final notifier = container.read(recorderProvider.notifier);
    await Future.wait([
      notifier.startRecording(simulated: true),
      notifier.startRecording(simulated: true),
    ]);
    final activeId = container.read(recorderProvider).activeDriveId;
    expect(activeId, isNotNull);

    await Future<void>.delayed(const Duration(milliseconds: 90));
    final now = DateTime.now().toUtc();
    await db.vehiclesDao.upsertVehicle(
      Vehicle(
        id: 'v_sync_update',
        userId: DriverProfile.guestId,
        type: VehicleType.car,
        nickname: 'Updated Primary',
        make: 'Honda',
        model: 'S2000',
        colorHex: '#10D9A3',
        isPrimary: true,
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));

    final afterGarageChange = container.read(recorderProvider);
    expect(afterGarageChange.status, RecorderStatus.recording);
    expect(afterGarageChange.activeDriveId, activeId);
    expect(afterGarageChange.livePoints, isNotEmpty);

    await notifier.flushCheckpointNow();
    final persisted = await db.routePointsDao.getForDrive(activeId!);
    expect(persisted, isNotEmpty);

    await notifier.discardActive();
  });

  // Gene - Dec, 26, 2026: verify Track Day circuit simulation records IMU, laps, delta, and co-pilot callouts
  test('Track Day circuit simulation updates IMU G/lean, completes laps, and triggers co-pilot', () async {
    SharedPreferences.setMockInitialValues({
      'vaya_speed_alert_kmh': 120.0,
      'vaya_voice_copilot': true,
      'vaya_haptic_copilot': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    final announcements = <String>[];
    final fakeCoPilot = RecordingCockpitCoPilotService(
      onAnnouncement: announcements.add,
    );

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
        cockpitCoPilotProvider.overrideWithValue(fakeCoPilot),
        imuTelemetryServiceProvider.overrideWithValue(
          SimulatedImuTelemetryService(),
        ),
        locationTrackerFactoryProvider.overrideWithValue(
          (_) => SimulatedDriveTrackerService(
            tickInterval: const Duration(milliseconds: 2),
          ),
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    final notifier = container.read(recorderProvider.notifier);
    notifier.setDriveMode(DriveMode.trackDay);
    await notifier.startRecording(simulated: true, simulatedCircuit: true);

    final twoLapsReady = Completer<void>();
    final sub = container.listen<RecorderState>(
      recorderProvider,
      (_, next) {
        if (next.completedLaps.length >= 2 && !twoLapsReady.isCompleted) {
          twoLapsReady.complete();
        }
      },
      fireImmediately: true,
    );
    await twoLapsReady.future.timeout(const Duration(seconds: 6));
    sub.close();

    final state = container.read(recorderProvider);
    expect(state.completedLaps.length, greaterThanOrEqualTo(2));
    expect(state.bestLap, isNotNull);
    expect(state.peakCombinedG, greaterThan(0.2));
    expect(state.peakLeanDeg, greaterThan(5.0));
    expect(announcements.any((a) => a.startsWith('lap:')), isTrue);

    // Muting co-pilot and calibrating mount update state cleanly.
    notifier.toggleCoPilotMute();
    expect(container.read(recorderProvider).isCoPilotMuted, isTrue);
    notifier.calibrateMount();
    expect(container.read(recorderProvider).mountCalibratedAtMs, isNotNull);

    await notifier.discardActive();
  });
}
