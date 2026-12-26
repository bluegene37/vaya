import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';
import 'package:vaya/core/providers/database_provider.dart';
import 'package:vaya/core/utils/demo_route_generator.dart';
import 'package:vaya/core/utils/geo_math.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/repositories/auth_repository.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';

class DriveRepository {
  // Gene - Dec, 6, 2026: use Dart 3.14 private named initializing formals
  /*
  DriveRepository({
    required AppDatabase db,
    required String userId,
  })  : this._db = db,
        this._userId = userId;
  */
  DriveRepository({
    required this._db,
    required this._userId,
  });

  final AppDatabase _db;
  final String _userId;
  static const _uuid = Uuid();

  bool get _isGuest => _userId == DriverProfile.guestId;

  Stream<List<DriveRecord>> watchDrives({String? vehicleId}) {
    return _db.drivesDao.watchFinishedDrives(_userId, vehicleId: vehicleId);
  }

  Stream<DriveRecord?> watchDrive(String id) {
    return _db.drivesDao.watchDriveById(id);
  }

  Stream<PersonalRecords> watchPersonalRecords() {
    return _db.drivesDao.watchPersonalRecords(_userId);
  }

  Future<List<RoutePointData>> getRawPoints(String driveId) {
    return _db.routePointsDao.getForDrive(driveId);
  }

  Future<DriveRecord?> findRecoverableRecording() {
    return _db.drivesDao.findActiveRecording(_userId);
  }

  Future<DriveRecord> createActiveRecording({
    required String? vehicleId,
    required DriveMode mode,
  }) async {
    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    final drive = DriveRecord(
      id: id,
      userId: _userId,
      vehicleId: vehicleId,
      title: 'Recording in progress',
      mode: mode,
      visibility: DriveVisibility.private,
      isRecording: true,
      startedAt: now,
      distanceMeters: 0,
      durationSec: 0,
      movingDurationSec: 0,
      maxSpeedMps: 0,
      avgSpeedMps: 0,
      elevationGainM: 0,
      maxAltitudeM: 0,
      syncState: _isGuest ? SyncState.localOnly : SyncState.pending,
      createdAt: now,
      updatedAt: now,
    );
    await _db.drivesDao.upsertDrive(drive, queueSync: false);
    return drive;
  }

  Future<void> flushRoutePoints(
    String driveId,
    List<RoutePointData> points,
  ) async {
    await _db.routePointsDao.insertBatch(driveId, points);
  }

  Future<void> checkpointRecording({
    required String driveId,
    required double distanceM,
    required int durationSec,
    required int movingDurationSec,
    required double maxSpeedMps,
    required double avgSpeedMps,
    required double elevationGainM,
    required double maxAltitudeM,
  }) {
    return _db.drivesDao.updateRecordingCheckpoint(
      driveId: driveId,
      distanceM: distanceM,
      durationSec: durationSec,
      movingDurationSec: movingDurationSec,
      maxSpeedMps: maxSpeedMps,
      avgSpeedMps: avgSpeedMps,
      elevationGainM: elevationGainM,
      maxAltitudeM: maxAltitudeM,
    );
  }

  Future<DriveRecord> finalizeDrive({
    required String driveId,
    required String? vehicleId,
    required String title,
    String? notes,
    required DriveMode mode,
    required DriveVisibility visibility,
    required DateTime startedAt,
    required DateTime endedAt,
    required double distanceM,
    required int durationSec,
    required int movingDurationSec,
    required double maxSpeedMps,
    required double avgSpeedMps,
    required double elevationGainM,
    required double maxAltitudeM,
    required List<RoutePointData> points,
    List<String> photoPaths = const [],
  }) async {
    final latLngs = [for (final p in points) LatLng(p.lat, p.lng)];
    final simplified = GeoMath.douglasPeuckerSimplify(latLngs, 5.0);
    final polyline = GeoMath.encodePolyline(simplified);
    final samples = GeoMath.downsampleTelemetry(points, maxSamples: 350);
    final now = DateTime.now().toUtc();

    final record = DriveRecord(
      id: driveId,
      userId: _userId,
      vehicleId: vehicleId,
      title: title.trim(),
      notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
      mode: mode,
      visibility: visibility,
      isRecording: false,
      startedAt: startedAt,
      endedAt: endedAt,
      distanceMeters: distanceM,
      durationSec: durationSec,
      movingDurationSec: movingDurationSec,
      maxSpeedMps: maxSpeedMps,
      avgSpeedMps: avgSpeedMps,
      elevationGainM: elevationGainM,
      maxAltitudeM: maxAltitudeM,
      startLat: points.isNotEmpty ? points.first.lat : null,
      startLng: points.isNotEmpty ? points.first.lng : null,
      endLat: points.isNotEmpty ? points.last.lat : null,
      endLng: points.isNotEmpty ? points.last.lng : null,
      encodedPolyline: polyline,
      telemetrySamples: samples,
      photoPaths: photoPaths,
      syncState: _isGuest ? SyncState.localOnly : SyncState.pending,
      createdAt: startedAt,
      updatedAt: now,
    );

    await _db.drivesDao.upsertDrive(record, queueSync: !_isGuest);
    return record;
  }

  Future<void> discardActiveRecording(String driveId) {
    return _db.drivesDao.hardDeleteDrive(driveId);
  }

  // Gene - Dec, 20, 2026: support updating mode, vehicle, and photos alongside title/notes
  /*
  Future<void> updateMetadata(
    DriveRecord current, {
    required String title,
    String? notes,
    required DriveVisibility visibility,
  }) async {
    final updated = current.copyWith(
      title: title.trim(),
      notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
      visibility: visibility,
      syncState: _isGuest ? SyncState.localOnly : SyncState.pending,
      updatedAt: DateTime.now().toUtc(),
    );
    await _db.drivesDao.upsertDrive(updated, queueSync: !_isGuest);
  }
  */
  // Gene - Dec, 25, 2026: allow updating photoUrls so removed drive photos stay deleted on sync
  Future<void> updateMetadata(
    DriveRecord current, {
    required String title,
    String? notes,
    required DriveVisibility visibility,
    DriveMode? mode,
    String? vehicleId,
    bool updateVehicleId = false,
    List<String>? photoPaths,
    List<String>? photoUrls,
  }) async {
    final nextNotes = notes?.trim().isEmpty == true ? null : notes?.trim();
    final updated = DriveRecord(
      id: current.id,
      userId: current.userId,
      vehicleId: updateVehicleId ? vehicleId : current.vehicleId,
      title: title.trim(),
      notes: nextNotes,
      mode: mode ?? current.mode,
      visibility: visibility,
      isRecording: current.isRecording,
      startedAt: current.startedAt,
      endedAt: current.endedAt,
      distanceMeters: current.distanceMeters,
      durationSec: current.durationSec,
      movingDurationSec: current.movingDurationSec,
      maxSpeedMps: current.maxSpeedMps,
      avgSpeedMps: current.avgSpeedMps,
      elevationGainM: current.elevationGainM,
      maxAltitudeM: current.maxAltitudeM,
      startLat: current.startLat,
      startLng: current.startLng,
      endLat: current.endLat,
      endLng: current.endLng,
      encodedPolyline: current.encodedPolyline,
      telemetrySamples: current.telemetrySamples,
      photoPaths: photoPaths ?? current.photoPaths,
      photoUrls: photoUrls ?? current.photoUrls,
      syncState: _isGuest ? SyncState.localOnly : SyncState.pending,
      createdAt: current.createdAt,
      updatedAt: DateTime.now().toUtc(),
      deletedAt: current.deletedAt,
    );
    await _db.drivesDao.upsertDrive(updated, queueSync: !_isGuest);
  }

  Future<void> deleteDrive(String driveId) {
    return _db.drivesDao.softDeleteDrive(driveId, queueSync: !_isGuest);
  }

  // Gene - Dec, 26, 2026: persist an imported GPX drive and its raw trackpoints
  Future<DriveRecord> saveImportedDrive({
    required String gpxXml,
    String? vehicleId,
    String? fallbackTitle,
    DriveMode mode = DriveMode.roadCruise,
  }) async {
    final driveId = _uuid.v4();
    final imported = GeoMath.importGpxToDrive(
      gpxXml,
      userId: _userId,
      driveId: driveId,
      vehicleId: vehicleId,
      fallbackTitle: fallbackTitle,
      mode: mode,
    );
    final record = imported.drive.copyWith(
      syncState: _isGuest ? SyncState.localOnly : SyncState.pending,
    );
    await _db.routePointsDao.insertBatch(driveId, imported.rawPoints);
    await _db.drivesDao.upsertDrive(record, queueSync: !_isGuest);
    return record;
  }

  /// Creates a sample garage car (if none exists) and a realistic canyon drive
  /// so users can preview maps, telemetry charts, and brag cards immediately.
  Future<DriveRecord> seedSampleDrive() async {
    final existingVehicles = await _db.vehiclesDao.getPendingForUser(_userId);
    String vehicleId;
    if (existingVehicles.isEmpty) {
      final now = DateTime.now().toUtc();
      vehicleId = _uuid.v4();
      final sampleCar = Vehicle(
        id: vehicleId,
        userId: _userId,
        type: VehicleType.car,
        nickname: 'Apex GT',
        make: 'Porsche',
        model: '911 Carrera',
        year: 2024,
        trim: 'GTS',
        // Gene - Dec, 6, 2026: use Electric Emerald default color for sample car
        // colorHex: '#FF4D1A',
        colorHex: '#10D9A3',
        engineSpec: '3.0L Twin-Turbo Flat-6',
        horsepower: 473,
        mods: const ['Sport Exhaust', 'Pilot Sport 4S'],
        isPrimary: true,
        syncState: _isGuest ? SyncState.localOnly : SyncState.pending,
        createdAt: now,
        updatedAt: now,
      );
      await _db.vehiclesDao.upsertVehicle(sampleCar, queueSync: !_isGuest);
    } else {
      final primary = existingVehicles.firstWhere(
        (v) => v.isPrimary,
        orElse: () => existingVehicles.first,
      );
      vehicleId = primary.id;
    }

    final startedAt = DateTime.now().toUtc().subtract(const Duration(hours: 2));
    final points = DemoRouteGenerator.generateCanyonDrive(startedAt: startedAt);
    final summary = DemoRouteGenerator.summarize(points);
    final driveId = _uuid.v4();

    await _db.routePointsDao.insertBatch(driveId, points);
    return finalizeDrive(
      driveId: driveId,
      vehicleId: vehicleId,
      title: 'Angeles Crest Dawn Run',
      notes: 'Crisp morning air, zero traffic through the upper sweepers.',
      mode: DriveMode.twisties,
      visibility: DriveVisibility.private,
      startedAt: startedAt,
      endedAt: DateTime.fromMillisecondsSinceEpoch(
        points.last.recordedAtMs,
        isUtc: true,
      ),
      distanceM: summary.distanceM,
      durationSec: summary.durationSec,
      movingDurationSec: summary.durationSec,
      maxSpeedMps: summary.maxSpeedMps,
      avgSpeedMps: summary.avgSpeedMps,
      elevationGainM: summary.elevationGainM,
      maxAltitudeM: summary.maxAltitudeM,
      points: points,
    );
  }
}

final driveRepositoryProvider = Provider<DriveRepository>((ref) {
  return DriveRepository(
    db: ref.watch(appDatabaseProvider),
    userId: ref.watch(activeUserIdProvider),
  );
});
