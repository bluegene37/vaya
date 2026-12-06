import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/core/providers/database_provider.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/services/location_tracker_service.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/features/recorder/providers/recorder_notifier.dart';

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
            pointCount: 25,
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

    // Wait for simulated points to stream in.
    await Future<void>.delayed(const Duration(milliseconds: 220));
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
}
