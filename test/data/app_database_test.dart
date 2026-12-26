import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('ensureGuestProfile is idempotent', () async {
    final first = await db.profileDao.ensureGuestProfile();
    final second = await db.profileDao.ensureGuestProfile();
    expect(first.id, DriverProfile.guestId);
    expect(second.id, DriverProfile.guestId);
  });

  test('vehicle primary toggle enforces single primary and computes stats rollup', () async {
    final now = DateTime.utc(2026, 12, 6, 10, 0);
    final car = Vehicle(
      id: 'v1',
      userId: DriverProfile.guestId,
      type: VehicleType.car,
      nickname: 'Track M3',
      make: 'BMW',
      model: 'M3',
      colorHex: '#FF4D1A',
      isPrimary: true,
      createdAt: now,
      updatedAt: now,
    );
    final moto = Vehicle(
      id: 'v2',
      userId: DriverProfile.guestId,
      type: VehicleType.motorcycle,
      nickname: 'Panigale',
      make: 'Ducati',
      model: 'V4S',
      colorHex: '#EF4444',
      isPrimary: true,
      createdAt: now,
      updatedAt: now,
    );

    await db.vehiclesDao.upsertVehicle(car, queueSync: false);
    await db.vehiclesDao.upsertVehicle(moto, queueSync: false);

    // Setting moto as primary must clear car's primary flag.
    final updatedCar = await db.vehiclesDao.getById('v1');
    final updatedMoto = await db.vehiclesDao.getById('v2');
    expect(updatedCar?.isPrimary, isFalse);
    expect(updatedMoto?.isPrimary, isTrue);

    await db.drivesDao.upsertDrive(
      DriveRecord(
        id: 'd1',
        userId: DriverProfile.guestId,
        vehicleId: 'v2',
        title: 'Sunday Ride',
        mode: DriveMode.twisties,
        visibility: DriveVisibility.private,
        startedAt: now,
        distanceMeters: 15000,
        durationSec: 600,
        movingDurationSec: 580,
        maxSpeedMps: 45,
        avgSpeedMps: 25,
        elevationGainM: 320,
        maxAltitudeM: 820,
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );

    final garage = await db.vehiclesDao
        .watchVehiclesWithStats(DriverProfile.guestId)
        .first;
    final motoStats = garage.firstWhere((e) => e.vehicle.id == 'v2');
    expect(motoStats.totalDrives, 1);
    expect(motoStats.totalDistanceMeters, 15000);
    expect(motoStats.topSpeedMps, 45);
  });

  test('route points batch, crash recovery query, and personal records work', () async {
    final now = DateTime.utc(2026, 12, 6, 11, 0);
    final crashed = DriveRecord(
      id: 'd_crash',
      userId: DriverProfile.guestId,
      title: 'Recording in progress',
      mode: DriveMode.roadCruise,
      visibility: DriveVisibility.private,
      isRecording: true,
      startedAt: now,
      distanceMeters: 2400,
      durationSec: 90,
      movingDurationSec: 90,
      maxSpeedMps: 31,
      avgSpeedMps: 26,
      elevationGainM: 40,
      maxAltitudeM: 200,
      createdAt: now,
      updatedAt: now,
    );
    await db.drivesDao.upsertDrive(crashed, queueSync: false);
    await db.routePointsDao.insertBatch('d_crash', [
      RoutePointData(
        seq: 0,
        lat: 34.0,
        lng: -118.0,
        speedMps: 20,
        altitudeM: 100,
        headingDeg: 0,
        accuracyM: 5,
        recordedAtMs: now.millisecondsSinceEpoch,
      ),
      RoutePointData(
        seq: 1,
        lat: 34.01,
        lng: -118.0,
        speedMps: 31,
        altitudeM: 140,
        headingDeg: 0,
        accuracyM: 5,
        recordedAtMs: now.millisecondsSinceEpoch + 30000,
      ),
    ]);

    final recoverable =
        await db.drivesDao.findActiveRecording(DriverProfile.guestId);
    expect(recoverable?.id, 'd_crash');
    final pts = await db.routePointsDao.getForDrive('d_crash');
    expect(pts.length, 2);

    // Finished drives feed excludes active recordings.
    final finishedBefore =
        await db.drivesDao.watchFinishedDrives(DriverProfile.guestId).first;
    expect(finishedBefore, isEmpty);

    await db.drivesDao.upsertDrive(
      crashed.copyWith(isRecording: false, title: 'Recovered'),
      queueSync: false,
    );
    final records =
        await db.drivesDao.watchPersonalRecords(DriverProfile.guestId).first;
    expect(records.totalDrives, 1);
    expect(records.topSpeedMps, 31);
    expect(records.longestDistanceMeters, 2400);
  });

  test('sync outbox deduplicates and sorts profile -> vehicle -> drive', () async {
    await db.syncOutboxDao.enqueue(
      entityType: 'drive',
      entityId: 'd1',
      operation: 'upsert',
    );
    await db.syncOutboxDao.enqueue(
      entityType: 'vehicle',
      entityId: 'v1',
      operation: 'upsert',
    );
    await db.syncOutboxDao.enqueue(
      entityType: 'profile',
      entityId: 'u1',
      operation: 'upsert',
    );
    // Duplicate vehicle enqueue updates instead of inserting a second row.
    await db.syncOutboxDao.enqueue(
      entityType: 'vehicle',
      entityId: 'v1',
      operation: 'delete',
    );

    final ordered = await db.syncOutboxDao.getPendingOrdered();
    expect(ordered.length, 3);
    expect(ordered[0].entityType, 'profile');
    expect(ordered[1].entityType, 'vehicle');
    expect(ordered[1].operation, 'delete');
    expect(ordered[2].entityType, 'drive');
  });

  test('claimGuestData reassigns vehicles and drives and enqueues sync', () async {
    final now = DateTime.utc(2026, 12, 6, 12, 0);
    await db.vehiclesDao.upsertVehicle(
      Vehicle(
        id: 'v_guest',
        userId: DriverProfile.guestId,
        type: VehicleType.car,
        nickname: 'BRZ',
        make: 'Subaru',
        model: 'BRZ',
        colorHex: '#00D4FF',
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );
    await db.drivesDao.upsertDrive(
      DriveRecord(
        id: 'd_guest',
        userId: DriverProfile.guestId,
        vehicleId: 'v_guest',
        title: 'Guest Run',
        mode: DriveMode.roadCruise,
        visibility: DriveVisibility.private,
        startedAt: now,
        distanceMeters: 5000,
        durationSec: 300,
        movingDurationSec: 280,
        maxSpeedMps: 28,
        avgSpeedMps: 18,
        elevationGainM: 45,
        maxAltitudeM: 220,
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );

    final moved = await db.profileDao.claimGuestData('cloud_user_123');
    expect(moved, 2);

    final cloudVehicles =
        await db.vehiclesDao.getPendingForUser('cloud_user_123');
    final cloudDrives =
        await db.drivesDao.watchFinishedDrives('cloud_user_123').first;
    final outbox = await db.syncOutboxDao.getPendingOrdered();

    expect(cloudVehicles.length, 1);
    expect(cloudDrives.length, 1);
    expect(outbox.length, 2);
  });

  // Gene - Dec, 26, 2026: verify IMU/lap columns persist in Drift v3 and TelemetrySample stays backward compatible
  test('route points persist optional IMU and lap fields and TelemetrySample JSON omits nulls', () async {
    final now = DateTime.utc(2026, 12, 26, 10, 0);
    expect(db.schemaVersion, 3);

    await db.routePointsDao.insertBatch('d_imu', [
      RoutePointData(
        seq: 0,
        lat: 34.2368,
        lng: -118.1765,
        speedMps: 32.5,
        altitudeM: 610.0,
        headingDeg: 45.0,
        accuracyM: 4.0,
        recordedAtMs: now.millisecondsSinceEpoch,
        latG: 0.72,
        lonG: -0.48,
        leanDeg: 34.5,
        lapIndex: 2,
      ),
      RoutePointData(
        seq: 1,
        lat: 34.2370,
        lng: -118.1760,
        speedMps: 34.0,
        altitudeM: 612.0,
        headingDeg: 46.0,
        accuracyM: 4.0,
        recordedAtMs: now.millisecondsSinceEpoch + 1000,
      ),
    ]);

    final loaded = await db.routePointsDao.getForDrive('d_imu');
    expect(loaded.length, 2);
    expect(loaded[0].latG, closeTo(0.72, 1e-6));
    expect(loaded[0].lonG, closeTo(-0.48, 1e-6));
    expect(loaded[0].leanDeg, closeTo(34.5, 1e-6));
    expect(loaded[0].lapIndex, 2);
    expect(loaded[1].latG, isNull);
    expect(loaded[1].lonG, isNull);
    expect(loaded[1].leanDeg, isNull);
    expect(loaded[1].lapIndex, isNull);

    final withImu = const TelemetrySample(
      lat: 34.2368,
      lng: -118.1765,
      speedMps: 32.5,
      altitudeM: 610.0,
      distanceFromStartM: 120.0,
      elapsedSec: 12,
      latG: 0.72,
      lonG: -0.48,
      leanDeg: 34.5,
      lapIndex: 2,
    );
    final jsonWith = withImu.toJson();
    expect(jsonWith['gx'], 0.72);
    expect(jsonWith['gy'], -0.48);
    expect(jsonWith['lean'], 34.5);
    expect(jsonWith['lap'], 2);
    expect(TelemetrySample.fromJson(jsonWith), withImu);

    // Legacy JSON without IMU/lap keys must still decode cleanly.
    final legacy = const TelemetrySample(
      lat: 34.0,
      lng: -118.0,
      speedMps: 20.0,
      altitudeM: 100.0,
      distanceFromStartM: 50.0,
      elapsedSec: 5,
    );
    final jsonLegacy = legacy.toJson();
    expect(jsonLegacy.containsKey('gx'), isFalse);
    expect(jsonLegacy.containsKey('gy'), isFalse);
    expect(jsonLegacy.containsKey('lean'), isFalse);
    expect(jsonLegacy.containsKey('lap'), isFalse);
    expect(TelemetrySample.fromJson(jsonLegacy), legacy);
  });
}
