import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/remote/supabase_sync_service.dart';
import 'package:vaya/data/repositories/sync_repository.dart';
import 'package:vaya/data/repositories/vehicle_repository.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';

class _FakeSyncService implements SupabaseSyncService {
  final List<String> pushedProfiles = [];
  final List<String> pushedVehicles = [];
  final List<String> pushedDrives = [];
  final Set<String> failDriveIds = {};
  final Map<String, bool> remotePrimaryByVehicle = {};
  bool enforceSinglePrimary = false;

  DriverProfile? remoteProfile;
  List<Vehicle> remoteVehicles = const [];
  List<DriveRecord> remoteDrives = const [];

  @override
  Future<void> upsertProfile(DriverProfile profile) async {
    pushedProfiles.add(profile.id);
  }

  @override
  Future<String?> uploadVehiclePhoto(Vehicle vehicle) async => vehicle.photoUrl;

  @override
  Future<void> upsertVehicle(Vehicle vehicle, {String? photoUrl}) async {
    if (enforceSinglePrimary && vehicle.isPrimary && vehicle.deletedAt == null) {
      final hasOtherPrimary = remotePrimaryByVehicle.entries.any(
        (e) => e.key != vehicle.id && e.value,
      );
      if (hasOtherPrimary) {
        throw StateError(
          '23505 duplicate key violates vehicles_one_primary_per_user_idx',
        );
      }
    }
    remotePrimaryByVehicle[vehicle.id] =
        vehicle.isPrimary && vehicle.deletedAt == null;
    pushedVehicles.add(vehicle.id);
  }

  @override
  Future<void> deleteUserStorageFolder(String userId) async {}

  @override
  Future<List<String>> uploadDrivePhotos(DriveRecord drive) async =>
      drive.photoUrls;

  @override
  Future<void> upsertDrive(DriveRecord drive, {List<String>? photoUrls}) async {
    if (failDriveIds.contains(drive.id)) {
      throw StateError('Drive upload rejected');
    }
    pushedDrives.add(drive.id);
  }

  @override
  Future<DriverProfile?> pullProfile(String userId) async => remoteProfile;

  @override
  Future<List<Vehicle>> pullVehicles(String userId, {DateTime? since}) async =>
      remoteVehicles;

  @override
  Future<List<DriveRecord>> pullDrives(String userId, {DateTime? since}) async =>
      remoteDrives;
}

void main() {
  late AppDatabase db;
  late SharedPreferences prefs;
  late _FakeSyncService fakeRemote;
  late SyncRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
    fakeRemote = _FakeSyncService();
    repo = SyncRepository(db: db, prefs: prefs, remote: fakeRemote);
  });

  tearDown(() async {
    await db.close();
  });

  test('multi-user outbox isolation keeps User A pending when User B syncs', () async {
    final now = DateTime.utc(2026, 12, 23, 8, 0);
    await db.vehiclesDao.upsertVehicle(
      Vehicle(
        id: 'v_user_a',
        userId: 'user_a',
        type: VehicleType.car,
        nickname: 'A Car',
        make: 'BMW',
        model: 'M3',
        colorHex: '#10D9A3',
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: true,
    );
    await db.vehiclesDao.upsertVehicle(
      Vehicle(
        id: 'v_user_b',
        userId: 'user_b',
        type: VehicleType.motorcycle,
        nickname: 'B Bike',
        make: 'Ducati',
        model: 'V4S',
        colorHex: '#5B8CFF',
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: true,
    );

    await repo.syncAll('user_b');

    expect(fakeRemote.pushedVehicles, ['v_user_b']);
    final remaining = await db.syncOutboxDao.getPendingOrdered();
    expect(remaining.map((r) => r.entityId), ['v_user_a']);
  });

  test('partial push failure still pulls remote items and respects retry cap', () async {
    final now = DateTime.utc(2026, 12, 23, 9, 0);
    await db.drivesDao.upsertDrive(
      DriveRecord(
        id: 'd_fail',
        userId: 'u1',
        title: 'Bad Drive',
        mode: DriveMode.roadCruise,
        visibility: DriveVisibility.private,
        startedAt: now,
        distanceMeters: 1000,
        durationSec: 60,
        movingDurationSec: 60,
        maxSpeedMps: 20,
        avgSpeedMps: 16,
        elevationGainM: 0,
        maxAltitudeM: 10,
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: true,
    );
    await db.drivesDao.upsertDrive(
      DriveRecord(
        id: 'd_ok',
        userId: 'u1',
        title: 'Good Drive',
        mode: DriveMode.twisties,
        visibility: DriveVisibility.private,
        startedAt: now,
        distanceMeters: 2000,
        durationSec: 120,
        movingDurationSec: 120,
        maxSpeedMps: 25,
        avgSpeedMps: 17,
        elevationGainM: 30,
        maxAltitudeM: 100,
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: true,
    );

    fakeRemote.failDriveIds.add('d_fail');
    fakeRemote.remoteProfile = DriverProfile(
      id: 'u1',
      username: 'cloud_driver',
      displayName: 'Cloud Driver',
      isGuest: false,
      createdAt: now,
      updatedAt: now.add(const Duration(minutes: 5)),
    );
    fakeRemote.remoteVehicles = [
      Vehicle(
        id: 'v_remote',
        userId: 'u1',
        type: VehicleType.car,
        nickname: 'Remote GT',
        make: 'Porsche',
        model: '911',
        colorHex: '#10D9A3',
        createdAt: now,
        updatedAt: now.add(const Duration(minutes: 6)),
      ),
    ];

    await expectLater(repo.syncAll('u1'), throwsA(isA<StateError>()));
    expect(fakeRemote.pushedDrives, ['d_ok']);
    expect((await db.profileDao.getById('u1'))?.displayName, 'Cloud Driver');
    expect((await db.vehiclesDao.getById('v_remote'))?.nickname, 'Remote GT');

    // Advance retry count past the cap and verify automatic sync skips poison pill.
    final pendingRow = (await db.syncOutboxDao.getPendingOrdered()).single;
    for (var i = 0; i < 4; i++) {
      await db.syncOutboxDao.recordError(pendingRow.id, 'still failing');
    }
    fakeRemote.failDriveIds.clear();

    await repo.syncAll('u1', forceRetry: false);
    expect(fakeRemote.pushedDrives, ['d_ok']);

    await repo.syncAll('u1', forceRetry: true);
    expect(fakeRemote.pushedDrives, ['d_ok', 'd_fail']);
    expect(await db.syncOutboxDao.getPendingOrdered(), isEmpty);
  });

  test('server watermark uses pulled updatedAt minus 2s overlap', () async {
    final serverTime = DateTime.utc(2026, 12, 23, 12, 0, 10);
    fakeRemote.remoteVehicles = [
      Vehicle(
        id: 'v_wm',
        userId: 'u1',
        type: VehicleType.car,
        nickname: 'WM',
        make: 'Mazda',
        model: 'MX-5',
        colorHex: '#10D9A3',
        createdAt: serverTime,
        updatedAt: serverTime,
      ),
    ];

    await repo.syncAll('u1');
    expect(
      repo.getLastSynced('u1'),
      serverTime.subtract(const Duration(seconds: 2)),
    );
  });

  test('DriverProfile.copyWith(clearBio: true) clears bio', () {
    final now = DateTime.utc(2026, 12, 23, 10, 0);
    final p = DriverProfile(
      id: 'u1',
      username: 'driver1',
      displayName: 'Driver One',
      bio: 'Canyon runner',
      createdAt: now,
      updatedAt: now,
    );
    expect(p.copyWith(clearBio: true).bio, isNull);
  });

  test('VehicleRepository clears stale photoUrl when photoPath changes or is removed', () async {
    final vRepo = VehicleRepository(db: db, userId: 'u1');
    final created = await vRepo.saveVehicle(
      type: VehicleType.car,
      nickname: 'Supra',
      make: 'Toyota',
      model: 'GR Supra',
      colorHex: '#10D9A3',
      photoPath: '/tmp/old.jpg',
      photoUrl: 'https://example.com/old.jpg',
    );
    expect(created.photoUrl, 'https://example.com/old.jpg');

    final replaced = await vRepo.saveVehicle(
      id: created.id,
      type: VehicleType.car,
      nickname: 'Supra',
      make: 'Toyota',
      model: 'GR Supra',
      colorHex: '#10D9A3',
      photoPath: '/tmp/new.jpg',
    );
    expect(replaced.photoUrl, isNull);

    final cleared = await vRepo.saveVehicle(
      id: created.id,
      type: VehicleType.car,
      nickname: 'Supra',
      make: 'Toyota',
      model: 'GR Supra',
      colorHex: '#10D9A3',
      photoPath: '/tmp/new.jpg',
      photoUrl: 'https://example.com/new.jpg',
      clearPhoto: true,
    );
    expect(cleared.photoPath, isNull);
    expect(cleared.photoUrl, isNull);
  });

  // Gene - Dec, 25, 2026: verify primary-vehicle sync order, guest primary demotion, outbox retry reset, and sign-out data wipe
  test('switching primary vehicle enqueues demoted vehicle first without unique-index collision', () async {
    final now = DateTime.utc(2026, 12, 25, 8, 0);
    fakeRemote.enforceSinglePrimary = true;
    final vRepo = VehicleRepository(db: db, userId: 'u1');

    final v1 = await vRepo.saveVehicle(
      id: 'v1',
      type: VehicleType.car,
      nickname: 'First',
      make: 'Porsche',
      model: '911',
      colorHex: '#10D9A3',
      isPrimary: true,
    );
    await repo.syncAll('u1');
    expect(fakeRemote.remotePrimaryByVehicle[v1.id], isTrue);

    fakeRemote.pushedVehicles.clear();
    final v2 = await vRepo.saveVehicle(
      id: 'v2',
      type: VehicleType.motorcycle,
      nickname: 'Second',
      make: 'Ducati',
      model: 'V4S',
      colorHex: '#5B8CFF',
      isPrimary: true,
    );

    await repo.syncAll('u1');
    expect(fakeRemote.pushedVehicles, [v1.id, v2.id]);
    expect(fakeRemote.remotePrimaryByVehicle[v1.id], isFalse);
    expect(fakeRemote.remotePrimaryByVehicle[v2.id], isTrue);

    // Switching back via setPrimary also demotes v2 before promoting v1.
    fakeRemote.pushedVehicles.clear();
    await vRepo.setPrimary(v1.id);
    await repo.syncAll('u1');
    expect(fakeRemote.pushedVehicles, [v2.id, v1.id]);
    expect(fakeRemote.remotePrimaryByVehicle[v1.id], isTrue);
    expect(fakeRemote.remotePrimaryByVehicle[v2.id], isFalse);

    // Guest primary vehicle imported onto an account that already has a primary gets demoted.
    await db.vehiclesDao.upsertVehicle(
      Vehicle(
        id: 'v_guest_primary',
        userId: DriverProfile.guestId,
        type: VehicleType.car,
        nickname: 'Guest Car',
        make: 'Mazda',
        model: 'MX-5',
        colorHex: '#10D9A3',
        isPrimary: true,
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );
    await db.profileDao.claimGuestData('u1');
    final claimed = await db.vehiclesDao.getById('v_guest_primary');
    expect(claimed?.isPrimary, isFalse);
    await repo.syncAll('u1');
    expect(fakeRemote.remotePrimaryByVehicle['v_guest_primary'], isFalse);
  });

  test('outbox pending count is user-scoped, retryCount resets on edit, and clearLocalUserData isolates guest', () async {
    final now = DateTime.utc(2026, 12, 25, 9, 0);
    await db.profileDao.ensureGuestProfile();
    await db.vehiclesDao.upsertVehicle(
      Vehicle(
        id: 'v_guest_keep',
        userId: DriverProfile.guestId,
        type: VehicleType.car,
        nickname: 'Guest Keep',
        make: 'Honda',
        model: 'S2000',
        colorHex: '#10D9A3',
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: false,
    );
    await db.vehiclesDao.upsertVehicle(
      Vehicle(
        id: 'v_u1',
        userId: 'u1',
        type: VehicleType.car,
        nickname: 'U1 Car',
        make: 'BMW',
        model: 'M2',
        colorHex: '#10D9A3',
        createdAt: now,
        updatedAt: now,
      ),
      queueSync: true,
    );

    expect(await db.syncOutboxDao.watchPendingCountForUser('u1').first, 1);
    expect(await db.syncOutboxDao.watchPendingCountForUser('u2').first, 0);

    // Simulate hitting max retries, then re-enqueuing via edit.
    final row = (await db.syncOutboxDao.getPendingOrdered()).single;
    for (var i = 0; i < 5; i++) {
      await db.syncOutboxDao.recordError(row.id, 'boom');
    }
    await db.syncOutboxDao.enqueue(
      entityType: 'vehicle',
      entityId: 'v_u1',
      operation: 'upsert',
    );
    final refreshed = (await db.syncOutboxDao.getPendingOrdered()).single;
    expect(refreshed.retryCount, 0);

    await db.profileDao.clearLocalUserData('u1');
    expect(await db.vehiclesDao.getById('v_u1'), isNull);
    expect(await db.syncOutboxDao.watchPendingCountForUser('u1').first, 0);
    expect(await db.vehiclesDao.getById('v_guest_keep'), isNotNull);
  });
}
