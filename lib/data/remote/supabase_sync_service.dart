import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';

class SupabaseSyncService {
  SupabaseSyncService(this._client);

  final SupabaseClient _client;

  Future<void> upsertProfile(DriverProfile profile) async {
    await _client.from('profiles').upsert({
      'id': profile.id,
      'username': profile.username,
      'display_name': profile.displayName,
      'avatar_url': profile.avatarUrl,
      'bio': profile.bio,
      'preferred_unit': profile.preferredUnit.key,
      'updated_at': profile.updatedAt.toUtc().toIso8601String(),
    }, onConflict: 'id');
  }

  // Gene - Dec, 23, 2026: pull profile row from Supabase for cross-device sync
  Future<DriverProfile?> pullProfile(String userId) async {
    final json = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (json == null) return null;
    return DriverProfile(
      id: json['id'] as String,
      username: json['username'] as String? ?? 'driver',
      displayName: json['display_name'] as String? ?? 'Driver',
      avatarUrl: json['avatar_url'] as String?,
      bio: json['bio'] as String?,
      preferredUnit: UnitSystem.fromKey(json['preferred_unit'] as String?),
      isGuest: false,
      createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
      updatedAt: DateTime.parse(json['updated_at'] as String).toUtc(),
    );
  }

  // Gene - Dec, 23, 2026: include basename in path so replaced photos get a fresh URL
  /*
  Future<String?> uploadVehiclePhoto(Vehicle vehicle) async {
    final localPath = vehicle.photoPath;
    if (localPath == null || localPath.isEmpty) return vehicle.photoUrl;
    if (vehicle.photoUrl != null && vehicle.photoUrl!.isNotEmpty) {
      return vehicle.photoUrl;
    }

    final file = File(localPath);
    if (!await file.exists()) return vehicle.photoUrl;

    final ext = p.extension(localPath).isNotEmpty
        ? p.extension(localPath)
        : '.jpg';
    final storagePath = '${vehicle.userId}/${vehicle.id}$ext';
    await _client.storage.from('vehicle-photos').upload(
          storagePath,
          file,
          fileOptions: const FileOptions(upsert: true),
        );
    return _client.storage.from('vehicle-photos').getPublicUrl(storagePath);
  }
  */
  Future<String?> uploadVehiclePhoto(Vehicle vehicle) async {
    final localPath = vehicle.photoPath;
    if (localPath == null || localPath.isEmpty) return vehicle.photoUrl;
    if (vehicle.photoUrl != null && vehicle.photoUrl!.isNotEmpty) {
      return vehicle.photoUrl;
    }

    final file = File(localPath);
    if (!await file.exists()) return vehicle.photoUrl;

    final baseName = p.basename(localPath);
    final storagePath = '${vehicle.userId}/${vehicle.id}_$baseName';
    await _client.storage.from('vehicle-photos').upload(
          storagePath,
          file,
          fileOptions: const FileOptions(upsert: true),
        );
    // Gene - Dec, 24, 2026: store private bucket path instead of public URL
    // return _client.storage.from('vehicle-photos').getPublicUrl(storagePath);
    return storagePath;
  }

  Future<void> upsertVehicle(Vehicle vehicle, {String? photoUrl}) async {
    await _client.from('vehicles').upsert({
      'id': vehicle.id,
      'user_id': vehicle.userId,
      'type': vehicle.type.key,
      'nickname': vehicle.nickname,
      'make': vehicle.make,
      'model': vehicle.model,
      'year': vehicle.year,
      'trim': vehicle.trim,
      'color_hex': vehicle.colorHex,
      'engine_spec': vehicle.engineSpec,
      'horsepower': vehicle.horsepower,
      'mods': vehicle.mods,
      'photo_url': photoUrl ?? vehicle.photoUrl,
      'is_primary': vehicle.isPrimary,
      'created_at': vehicle.createdAt.toUtc().toIso8601String(),
      'updated_at': vehicle.updatedAt.toUtc().toIso8601String(),
      'deleted_at': vehicle.deletedAt?.toUtc().toIso8601String(),
    }, onConflict: 'id');
  }

  // Gene - Dec, 23, 2026: match drive photo uploads by filename instead of index
  /*
  Future<List<String>> uploadDrivePhotos(DriveRecord drive) async {
    final urls = List<String>.from(drive.photoUrls);
    for (var i = 0; i < drive.photoPaths.length; i++) {
      if (i < urls.length && urls[i].isNotEmpty) continue;
      final file = File(drive.photoPaths[i]);
      if (!await file.exists()) continue;

      final ext = p.extension(file.path).isNotEmpty
          ? p.extension(file.path)
          : '.jpg';
      final storagePath = '${drive.userId}/${drive.id}/photo_$i$ext';
      await _client.storage.from('drive-photos').upload(
            storagePath,
            file,
            fileOptions: const FileOptions(upsert: true),
          );
      urls.add(_client.storage.from('drive-photos').getPublicUrl(storagePath));
    }
    return urls;
  }
  */
  Future<List<String>> uploadDrivePhotos(DriveRecord drive) async {
    final existingByName = <String, String>{};
    final result = <String>[];
    final seenUrls = <String>{};

    for (final url in drive.photoUrls) {
      if (url.isEmpty) continue;
      final name = p.basename(Uri.tryParse(url)?.path ?? url);
      existingByName[name] = url;
    }

    final localNames = <String>{};
    for (final path in drive.photoPaths) {
      final name = p.basename(path);
      localNames.add(name);
      final existingUrl = existingByName[name];
      if (existingUrl != null) {
        if (seenUrls.add(existingUrl)) result.add(existingUrl);
        continue;
      }

      final file = File(path);
      if (!await file.exists()) continue;

      final storagePath = '${drive.userId}/${drive.id}/$name';
      await _client.storage.from('drive-photos').upload(
            storagePath,
            file,
            fileOptions: const FileOptions(upsert: true),
          );
      // Gene - Dec, 24, 2026: store private bucket path instead of public URL
      // final uploadedUrl =
      //     _client.storage.from('drive-photos').getPublicUrl(storagePath);
      final uploadedUrl = storagePath;
      if (seenUrls.add(uploadedUrl)) result.add(uploadedUrl);
    }

    // Keep remote-only URLs that originated from another device.
    for (final url in drive.photoUrls) {
      if (url.isEmpty) continue;
      final name = p.basename(Uri.tryParse(url)?.path ?? url);
      if (!localNames.contains(name) && seenUrls.add(url)) {
        result.add(url);
      }
    }
    return result;
  }

  Future<void> upsertDrive(DriveRecord drive, {List<String>? photoUrls}) async {
    await _client.from('drives').upsert({
      'id': drive.id,
      'user_id': drive.userId,
      'vehicle_id': drive.vehicleId,
      'title': drive.title,
      'notes': drive.notes,
      'mode': drive.mode.key,
      'visibility': drive.visibility.key,
      'started_at': drive.startedAt.toUtc().toIso8601String(),
      'ended_at': drive.endedAt?.toUtc().toIso8601String(),
      'distance_m': drive.distanceMeters,
      'duration_sec': drive.durationSec,
      'moving_duration_sec': drive.movingDurationSec,
      'max_speed_mps': drive.maxSpeedMps,
      'avg_speed_mps': drive.avgSpeedMps,
      'elevation_gain_m': drive.elevationGainM,
      'max_altitude_m': drive.maxAltitudeM,
      'start_lat': drive.startLat,
      'start_lng': drive.startLng,
      'end_lat': drive.endLat,
      'end_lng': drive.endLng,
      'encoded_polyline': drive.encodedPolyline,
      'telemetry_samples':
          drive.telemetrySamples.map((e) => e.toJson()).toList(),
      'photo_urls': photoUrls ?? drive.photoUrls,
      'created_at': drive.createdAt.toUtc().toIso8601String(),
      'updated_at': drive.updatedAt.toUtc().toIso8601String(),
      'deleted_at': drive.deletedAt?.toUtc().toIso8601String(),
    }, onConflict: 'id');
  }

  Future<List<Vehicle>> pullVehicles(
    String userId, {
    DateTime? since,
  }) async {
    var query = _client.from('vehicles').select().eq('user_id', userId);
    if (since != null) {
      query = query.gte('updated_at', since.toUtc().toIso8601String());
    }
    final data = await query as List<dynamic>;
    return data.whereType<Map<String, dynamic>>().map((json) {
      final rawMods = json['mods'] as List<dynamic>? ?? const [];
      return Vehicle(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        type: VehicleType.fromKey(json['type'] as String?),
        nickname: json['nickname'] as String? ?? '',
        make: json['make'] as String? ?? '',
        model: json['model'] as String? ?? '',
        year: (json['year'] as num?)?.toInt(),
        trim: json['trim'] as String?,
        // Gene - Dec, 6, 2026: use Electric Emerald fallback color
        // colorHex: json['color_hex'] as String? ?? '#FF4D1A',
        colorHex: json['color_hex'] as String? ?? '#10D9A3',
        engineSpec: json['engine_spec'] as String?,
        horsepower: (json['horsepower'] as num?)?.toInt(),
        mods: rawMods.map((e) => e.toString()).toList(),
        photoUrl: json['photo_url'] as String?,
        isPrimary: json['is_primary'] as bool? ?? false,
        syncState: SyncState.synced,
        createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
        updatedAt: DateTime.parse(json['updated_at'] as String).toUtc(),
        deletedAt: json['deleted_at'] != null
            ? DateTime.parse(json['deleted_at'] as String).toUtc()
            : null,
      );
    }).toList();
  }

  Future<List<DriveRecord>> pullDrives(
    String userId, {
    DateTime? since,
  }) async {
    var query = _client.from('drives').select().eq('user_id', userId);
    if (since != null) {
      query = query.gte('updated_at', since.toUtc().toIso8601String());
    }
    final data = await query as List<dynamic>;
    return data.whereType<Map<String, dynamic>>().map((json) {
      final rawSamples =
          json['telemetry_samples'] as List<dynamic>? ?? const [];
      final rawPhotoUrls = json['photo_urls'] as List<dynamic>? ?? const [];
      return DriveRecord(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        vehicleId: json['vehicle_id'] as String?,
        title: json['title'] as String? ?? 'Drive',
        notes: json['notes'] as String?,
        mode: DriveMode.fromKey(json['mode'] as String?),
        visibility: DriveVisibility.fromKey(json['visibility'] as String?),
        isRecording: false,
        startedAt: DateTime.parse(json['started_at'] as String).toUtc(),
        endedAt: json['ended_at'] != null
            ? DateTime.parse(json['ended_at'] as String).toUtc()
            : null,
        distanceMeters: (json['distance_m'] as num?)?.toDouble() ?? 0,
        durationSec: (json['duration_sec'] as num?)?.toInt() ?? 0,
        movingDurationSec: (json['moving_duration_sec'] as num?)?.toInt() ?? 0,
        maxSpeedMps: (json['max_speed_mps'] as num?)?.toDouble() ?? 0,
        avgSpeedMps: (json['avg_speed_mps'] as num?)?.toDouble() ?? 0,
        elevationGainM: (json['elevation_gain_m'] as num?)?.toDouble() ?? 0,
        maxAltitudeM: (json['max_altitude_m'] as num?)?.toDouble() ?? 0,
        startLat: (json['start_lat'] as num?)?.toDouble(),
        startLng: (json['start_lng'] as num?)?.toDouble(),
        endLat: (json['end_lat'] as num?)?.toDouble(),
        endLng: (json['end_lng'] as num?)?.toDouble(),
        encodedPolyline: json['encoded_polyline'] as String?,
        telemetrySamples: rawSamples
            .whereType<Map<String, dynamic>>()
            .map(TelemetrySample.fromJson)
            .toList(),
        photoUrls: rawPhotoUrls.map((e) => e.toString()).toList(),
        syncState: SyncState.synced,
        createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
        updatedAt: DateTime.parse(json['updated_at'] as String).toUtc(),
        deletedAt: json['deleted_at'] != null
            ? DateTime.parse(json['deleted_at'] as String).toUtc()
            : null,
      );
    }).toList();
  }

  // Gene - Dec, 25, 2026: remove all user-owned storage files before deleting an account
  Future<void> deleteUserStorageFolder(String userId) async {
    await _purgeBucketPrefix('vehicle-photos', userId);
    await _purgeBucketPrefix('drive-photos', userId);
  }

  Future<void> _purgeBucketPrefix(String bucket, String prefix) async {
    final entries = await _client.storage.from(bucket).list(path: prefix);
    final filePaths = <String>[];
    for (final entry in entries) {
      final fullPath = '$prefix/${entry.name}';
      if (entry.id == null) {
        // Subfolder (e.g. drive-photos/<userId>/<driveId>/...).
        await _purgeBucketPrefix(bucket, fullPath);
      } else {
        filePaths.add(fullPath);
      }
    }
    if (filePaths.isNotEmpty) {
      await _client.storage.from(bucket).remove(filePaths);
    }
  }
}
