import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/core/providers/database_provider.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/drives/providers/drives_providers.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';

void main() {
  test('filteredDrivesFeedProvider filters by search, mode, vehicle type, and sorts', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());

    final now = DateTime.utc(2026, 12, 20, 10, 0);
    await db.vehiclesDao.upsertVehicle(
      Vehicle(
        id: 'v_car',
        userId: DriverProfile.guestId,
        type: VehicleType.car,
        nickname: 'Track M2',
        make: 'BMW',
        model: 'M2',
        colorHex: '#10D9A3',
        isPrimary: true,
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );
    await db.vehiclesDao.upsertVehicle(
      Vehicle(
        id: 'v_bike',
        userId: DriverProfile.guestId,
        type: VehicleType.motorcycle,
        nickname: 'Panigale',
        make: 'Ducati',
        model: 'V4S',
        colorHex: '#FF3B7F',
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );

    await db.drivesDao.upsertDrive(
      DriveRecord(
        id: 'd1',
        userId: DriverProfile.guestId,
        vehicleId: 'v_car',
        title: 'Sunday Canyon Loop',
        notes: 'Clear asphalt',
        mode: DriveMode.twisties,
        visibility: DriveVisibility.private,
        startedAt: now.subtract(const Duration(hours: 3)),
        distanceMeters: 15000,
        durationSec: 900,
        movingDurationSec: 880,
        maxSpeedMps: 38,
        avgSpeedMps: 17,
        elevationGainM: 420,
        maxAltitudeM: 900,
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );
    await db.drivesDao.upsertDrive(
      DriveRecord(
        id: 'd2',
        userId: DriverProfile.guestId,
        vehicleId: 'v_bike',
        title: 'Highway Dawn Sprint',
        notes: 'Fast sweepers',
        mode: DriveMode.trackDay,
        visibility: DriveVisibility.public,
        startedAt: now.subtract(const Duration(hours: 1)),
        distanceMeters: 8000,
        durationSec: 400,
        movingDurationSec: 390,
        maxSpeedMps: 56,
        avgSpeedMps: 20,
        elevationGainM: 120,
        maxAltitudeM: 300,
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );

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

    // Keep stream providers subscribed while asserting on filtered results.
    final drivesSub = container.listen(drivesFeedProvider, (_, _) {});
    final garageSub = container.listen(garageVehiclesProvider, (_, _) {});
    addTearDown(() {
      drivesSub.close();
      garageSub.close();
    });
    await container.read(drivesFeedProvider.future);
    await container.read(garageVehiclesProvider.future);

    final filter = container.read(drivesFilterProvider.notifier);

    // Search matches drive title or vehicle nickname.
    filter.setSearchQuery('panigale');
    expect(
      container.read(filteredDrivesFeedProvider).value!.map((d) => d.id),
      ['d2'],
    );

    filter.clear();
    filter.setMode(DriveMode.twisties);
    expect(
      container.read(filteredDrivesFeedProvider).value!.map((d) => d.id),
      ['d1'],
    );

    filter.clear();
    filter.setVehicleType(VehicleType.motorcycle);
    expect(
      container.read(filteredDrivesFeedProvider).value!.map((d) => d.id),
      ['d2'],
    );

    filter.clear();
    filter.setSortOrder(DriveSortOrder.topSpeed);
    expect(
      container.read(filteredDrivesFeedProvider).value!.map((d) => d.id),
      ['d2', 'd1'],
    );

    filter.setSortOrder(DriveSortOrder.longestDistance);
    expect(
      container.read(filteredDrivesFeedProvider).value!.map((d) => d.id),
      ['d1', 'd2'],
    );

    filter.setSortOrder(DriveSortOrder.highestClimb);
    expect(
      container.read(filteredDrivesFeedProvider).value!.map((d) => d.id),
      ['d1', 'd2'],
    );
  });
}
