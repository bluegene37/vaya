import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';

abstract final class DbMappers {
  static List<String> decodeStringList(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((e) => e.toString()).toList();
    } catch (_) {
      return const [];
    }
  }

  static String encodeStringList(List<String> items) => jsonEncode(items);

  static DriverProfile profileToDomain(DriverProfileRow row) {
    return DriverProfile(
      id: row.id,
      username: row.username,
      displayName: row.displayName,
      avatarUrl: row.avatarUrl,
      bio: row.bio,
      preferredUnit: UnitSystem.fromKey(row.preferredUnit),
      isGuest: row.isGuest,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  static DriverProfilesCompanion profileToCompanion(DriverProfile model) {
    return DriverProfilesCompanion(
      id: Value(model.id),
      username: Value(model.username),
      displayName: Value(model.displayName),
      avatarUrl: Value(model.avatarUrl),
      bio: Value(model.bio),
      preferredUnit: Value(model.preferredUnit.key),
      isGuest: Value(model.isGuest),
      createdAt: Value(model.createdAt),
      updatedAt: Value(model.updatedAt),
    );
  }

  static Vehicle vehicleToDomain(VehicleRow row) {
    return Vehicle(
      id: row.id,
      userId: row.userId,
      type: VehicleType.fromKey(row.type),
      nickname: row.nickname,
      make: row.make,
      model: row.model,
      year: row.year,
      trim: row.trim,
      colorHex: row.colorHex,
      engineSpec: row.engineSpec,
      horsepower: row.horsepower,
      mods: decodeStringList(row.modsJson),
      photoPath: row.photoPath,
      photoUrl: row.photoUrl,
      isPrimary: row.isPrimary,
      syncState: SyncState.fromKey(row.syncState),
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }

  static VehiclesCompanion vehicleToCompanion(Vehicle model) {
    return VehiclesCompanion(
      id: Value(model.id),
      userId: Value(model.userId),
      type: Value(model.type.key),
      nickname: Value(model.nickname),
      make: Value(model.make),
      model: Value(model.model),
      year: Value(model.year),
      trim: Value(model.trim),
      colorHex: Value(model.colorHex),
      engineSpec: Value(model.engineSpec),
      horsepower: Value(model.horsepower),
      modsJson: Value(encodeStringList(model.mods)),
      photoPath: Value(model.photoPath),
      photoUrl: Value(model.photoUrl),
      isPrimary: Value(model.isPrimary),
      syncState: Value(model.syncState.key),
      createdAt: Value(model.createdAt),
      updatedAt: Value(model.updatedAt),
      deletedAt: Value(model.deletedAt),
    );
  }

  static DriveRecord driveToDomain(DriveRow row) {
    return DriveRecord(
      id: row.id,
      userId: row.userId,
      vehicleId: row.vehicleId,
      title: row.title,
      notes: row.notes,
      mode: DriveMode.fromKey(row.mode),
      visibility: DriveVisibility.fromKey(row.visibility),
      isRecording: row.isRecording,
      startedAt: row.startedAt,
      endedAt: row.endedAt,
      distanceMeters: row.distanceM,
      durationSec: row.durationSec,
      movingDurationSec: row.movingDurationSec,
      maxSpeedMps: row.maxSpeedMps,
      avgSpeedMps: row.avgSpeedMps,
      elevationGainM: row.elevationGainM,
      maxAltitudeM: row.maxAltitudeM,
      startLat: row.startLat,
      startLng: row.startLng,
      endLat: row.endLat,
      endLng: row.endLng,
      encodedPolyline: row.encodedPolyline,
      telemetrySamples: TelemetrySample.decodeList(row.telemetrySamplesJson),
      photoPaths: decodeStringList(row.photoPathsJson),
      photoUrls: decodeStringList(row.photoUrlsJson),
      syncState: SyncState.fromKey(row.syncState),
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }

  static DrivesCompanion driveToCompanion(DriveRecord model) {
    return DrivesCompanion(
      id: Value(model.id),
      userId: Value(model.userId),
      vehicleId: Value(model.vehicleId),
      title: Value(model.title),
      notes: Value(model.notes),
      mode: Value(model.mode.key),
      visibility: Value(model.visibility.key),
      isRecording: Value(model.isRecording),
      startedAt: Value(model.startedAt),
      endedAt: Value(model.endedAt),
      distanceM: Value(model.distanceMeters),
      durationSec: Value(model.durationSec),
      movingDurationSec: Value(model.movingDurationSec),
      maxSpeedMps: Value(model.maxSpeedMps),
      avgSpeedMps: Value(model.avgSpeedMps),
      elevationGainM: Value(model.elevationGainM),
      maxAltitudeM: Value(model.maxAltitudeM),
      startLat: Value(model.startLat),
      startLng: Value(model.startLng),
      endLat: Value(model.endLat),
      endLng: Value(model.endLng),
      encodedPolyline: Value(model.encodedPolyline),
      telemetrySamplesJson: Value(
        TelemetrySample.encodeList(model.telemetrySamples),
      ),
      photoPathsJson: Value(encodeStringList(model.photoPaths)),
      photoUrlsJson: Value(encodeStringList(model.photoUrls)),
      syncState: Value(model.syncState.key),
      createdAt: Value(model.createdAt),
      updatedAt: Value(model.updatedAt),
      deletedAt: Value(model.deletedAt),
    );
  }

  // Gene - Dec, 26, 2026: map nullable IMU G-force, lean angle, and lap columns on route points
  /*
  static RoutePointData routePointToDomain(RoutePointRow row) {
    return RoutePointData(
      seq: row.seq,
      lat: row.lat,
      lng: row.lng,
      speedMps: row.speedMps,
      altitudeM: row.altitudeM,
      headingDeg: row.headingDeg,
      accuracyM: row.accuracyM,
      recordedAtMs: row.recordedAtMs,
    );
  }

  static RoutePointsCompanion routePointToCompanion(
    String driveId,
    RoutePointData point,
  ) {
    return RoutePointsCompanion.insert(
      driveId: driveId,
      seq: point.seq,
      lat: point.lat,
      lng: point.lng,
      speedMps: point.speedMps,
      altitudeM: point.altitudeM,
      headingDeg: point.headingDeg,
      accuracyM: point.accuracyM,
      recordedAtMs: point.recordedAtMs,
    );
  }
  */
  static RoutePointData routePointToDomain(RoutePointRow row) {
    return RoutePointData(
      seq: row.seq,
      lat: row.lat,
      lng: row.lng,
      speedMps: row.speedMps,
      altitudeM: row.altitudeM,
      headingDeg: row.headingDeg,
      accuracyM: row.accuracyM,
      recordedAtMs: row.recordedAtMs,
      latG: row.latG,
      lonG: row.lonG,
      leanDeg: row.leanDeg,
      lapIndex: row.lapIndex,
    );
  }

  static RoutePointsCompanion routePointToCompanion(
    String driveId,
    RoutePointData point,
  ) {
    return RoutePointsCompanion.insert(
      driveId: driveId,
      seq: point.seq,
      lat: point.lat,
      lng: point.lng,
      speedMps: point.speedMps,
      altitudeM: point.altitudeM,
      headingDeg: point.headingDeg,
      accuracyM: point.accuracyM,
      recordedAtMs: point.recordedAtMs,
      latG: Value(point.latG),
      lonG: Value(point.lonG),
      leanDeg: Value(point.leanDeg),
      lapIndex: Value(point.lapIndex),
    );
  }
}
