import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:vaya/domain/models/enums.dart';

// Gene - Dec, 26, 2026: add optional IMU G-force, lean angle, and lap fields to TelemetrySample
/*
@immutable
class TelemetrySample {
  const TelemetrySample({
    required this.lat,
    required this.lng,
    required this.speedMps,
    required this.altitudeM,
    required this.distanceFromStartM,
    required this.elapsedSec,
  });

  final double lat;
  final double lng;
  final double speedMps;
  final double altitudeM;
  final double distanceFromStartM;
  final int elapsedSec;

  Map<String, dynamic> toJson() => {
        'lat': double.parse(lat.toStringAsFixed(6)),
        'lng': double.parse(lng.toStringAsFixed(6)),
        'spd': double.parse(speedMps.toStringAsFixed(2)),
        'alt': double.parse(altitudeM.toStringAsFixed(1)),
        'dst': double.parse(distanceFromStartM.toStringAsFixed(1)),
        't': elapsedSec,
      };

  factory TelemetrySample.fromJson(Map<String, dynamic> json) {
    return TelemetrySample(
      lat: (json['lat'] as num?)?.toDouble() ?? 0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0,
      speedMps: (json['spd'] as num?)?.toDouble() ?? 0,
      altitudeM: (json['alt'] as num?)?.toDouble() ?? 0,
      distanceFromStartM: (json['dst'] as num?)?.toDouble() ?? 0,
      elapsedSec: (json['t'] as num?)?.toInt() ?? 0,
    );
  }

  static String encodeList(List<TelemetrySample> samples) {
    return jsonEncode(samples.map((e) => e.toJson()).toList());
  }

  // Gene - Dec, 23, 2026: value equality on TelemetrySample for stable Riverpod selects
  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TelemetrySample &&
            other.lat == lat &&
            other.lng == lng &&
            other.speedMps == speedMps &&
            other.altitudeM == altitudeM &&
            other.distanceFromStartM == distanceFromStartM &&
            other.elapsedSec == elapsedSec;
  }

  @override
  int get hashCode => Object.hash(
        lat,
        lng,
        speedMps,
        altitudeM,
        distanceFromStartM,
        elapsedSec,
      );
*/
@immutable
class TelemetrySample {
  const TelemetrySample({
    required this.lat,
    required this.lng,
    required this.speedMps,
    required this.altitudeM,
    required this.distanceFromStartM,
    required this.elapsedSec,
    this.latG,
    this.lonG,
    this.leanDeg,
    this.lapIndex,
  });

  final double lat;
  final double lng;
  final double speedMps;
  final double altitudeM;
  final double distanceFromStartM;
  final int elapsedSec;
  final double? latG;
  final double? lonG;
  final double? leanDeg;
  final int? lapIndex;

  Map<String, dynamic> toJson() => {
        'lat': double.parse(lat.toStringAsFixed(6)),
        'lng': double.parse(lng.toStringAsFixed(6)),
        'spd': double.parse(speedMps.toStringAsFixed(2)),
        'alt': double.parse(altitudeM.toStringAsFixed(1)),
        'dst': double.parse(distanceFromStartM.toStringAsFixed(1)),
        't': elapsedSec,
        if (latG != null && latG!.isFinite)
          'gx': double.parse(latG!.toStringAsFixed(2)),
        if (lonG != null && lonG!.isFinite)
          'gy': double.parse(lonG!.toStringAsFixed(2)),
        if (leanDeg != null && leanDeg!.isFinite)
          'lean': double.parse(leanDeg!.toStringAsFixed(1)),
        if (lapIndex != null) 'lap': lapIndex,
      };

  factory TelemetrySample.fromJson(Map<String, dynamic> json) {
    return TelemetrySample(
      lat: (json['lat'] as num?)?.toDouble() ?? 0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0,
      speedMps: (json['spd'] as num?)?.toDouble() ?? 0,
      altitudeM: (json['alt'] as num?)?.toDouble() ?? 0,
      distanceFromStartM: (json['dst'] as num?)?.toDouble() ?? 0,
      elapsedSec: (json['t'] as num?)?.toInt() ?? 0,
      latG: (json['gx'] as num?)?.toDouble(),
      lonG: (json['gy'] as num?)?.toDouble(),
      leanDeg: (json['lean'] as num?)?.toDouble(),
      lapIndex: (json['lap'] as num?)?.toInt(),
    );
  }

  static String encodeList(List<TelemetrySample> samples) {
    return jsonEncode(samples.map((e) => e.toJson()).toList());
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TelemetrySample &&
            other.lat == lat &&
            other.lng == lng &&
            other.speedMps == speedMps &&
            other.altitudeM == altitudeM &&
            other.distanceFromStartM == distanceFromStartM &&
            other.elapsedSec == elapsedSec &&
            other.latG == latG &&
            other.lonG == lonG &&
            other.leanDeg == leanDeg &&
            other.lapIndex == lapIndex;
  }

  @override
  int get hashCode => Object.hash(
        lat,
        lng,
        speedMps,
        altitudeM,
        distanceFromStartM,
        elapsedSec,
        latG,
        lonG,
        leanDeg,
        lapIndex,
      );

  static List<TelemetrySample> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(TelemetrySample.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}

// Gene - Dec, 26, 2026: add optional IMU G-force, lean angle, and lap fields to RoutePointData
/*
@immutable
class RoutePointData {
  const RoutePointData({
    required this.seq,
    required this.lat,
    required this.lng,
    required this.speedMps,
    required this.altitudeM,
    required this.headingDeg,
    required this.accuracyM,
    required this.recordedAtMs,
  });

  final int seq;
  final double lat;
  final double lng;
  final double speedMps;
  final double altitudeM;
  final double headingDeg;
  final double accuracyM;
  final int recordedAtMs;

  DateTime get timestamp => DateTime.fromMillisecondsSinceEpoch(recordedAtMs);

  // Gene - Dec, 23, 2026: value equality on RoutePointData
  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is RoutePointData &&
            other.seq == seq &&
            other.lat == lat &&
            other.lng == lng &&
            other.speedMps == speedMps &&
            other.altitudeM == altitudeM &&
            other.headingDeg == headingDeg &&
            other.accuracyM == accuracyM &&
            other.recordedAtMs == recordedAtMs;
  }

  @override
  int get hashCode => Object.hash(
        seq,
        lat,
        lng,
        speedMps,
        altitudeM,
        headingDeg,
        accuracyM,
        recordedAtMs,
      );
}
*/
@immutable
class RoutePointData {
  const RoutePointData({
    required this.seq,
    required this.lat,
    required this.lng,
    required this.speedMps,
    required this.altitudeM,
    required this.headingDeg,
    required this.accuracyM,
    required this.recordedAtMs,
    this.latG,
    this.lonG,
    this.leanDeg,
    this.lapIndex,
  });

  final int seq;
  final double lat;
  final double lng;
  final double speedMps;
  final double altitudeM;
  final double headingDeg;
  final double accuracyM;
  final int recordedAtMs;
  final double? latG;
  final double? lonG;
  final double? leanDeg;
  final int? lapIndex;

  DateTime get timestamp => DateTime.fromMillisecondsSinceEpoch(recordedAtMs);

  RoutePointData copyWith({
    int? seq,
    double? lat,
    double? lng,
    double? speedMps,
    double? altitudeM,
    double? headingDeg,
    double? accuracyM,
    int? recordedAtMs,
    double? latG,
    double? lonG,
    double? leanDeg,
    int? lapIndex,
  }) {
    return RoutePointData(
      seq: seq ?? this.seq,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      speedMps: speedMps ?? this.speedMps,
      altitudeM: altitudeM ?? this.altitudeM,
      headingDeg: headingDeg ?? this.headingDeg,
      accuracyM: accuracyM ?? this.accuracyM,
      recordedAtMs: recordedAtMs ?? this.recordedAtMs,
      latG: latG ?? this.latG,
      lonG: lonG ?? this.lonG,
      leanDeg: leanDeg ?? this.leanDeg,
      lapIndex: lapIndex ?? this.lapIndex,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is RoutePointData &&
            other.seq == seq &&
            other.lat == lat &&
            other.lng == lng &&
            other.speedMps == speedMps &&
            other.altitudeM == altitudeM &&
            other.headingDeg == headingDeg &&
            other.accuracyM == accuracyM &&
            other.recordedAtMs == recordedAtMs &&
            other.latG == latG &&
            other.lonG == lonG &&
            other.leanDeg == leanDeg &&
            other.lapIndex == lapIndex;
  }

  @override
  int get hashCode => Object.hash(
        seq,
        lat,
        lng,
        speedMps,
        altitudeM,
        headingDeg,
        accuracyM,
        recordedAtMs,
        latG,
        lonG,
        leanDeg,
        lapIndex,
      );
}

@immutable
class DriveRecord {
  const DriveRecord({
    required this.id,
    required this.userId,
    this.vehicleId,
    required this.title,
    this.notes,
    required this.mode,
    required this.visibility,
    this.isRecording = false,
    required this.startedAt,
    this.endedAt,
    required this.distanceMeters,
    required this.durationSec,
    required this.movingDurationSec,
    required this.maxSpeedMps,
    required this.avgSpeedMps,
    required this.elevationGainM,
    required this.maxAltitudeM,
    this.startLat,
    this.startLng,
    this.endLat,
    this.endLng,
    this.encodedPolyline,
    this.telemetrySamples = const [],
    this.photoPaths = const [],
    this.photoUrls = const [],
    this.syncState = SyncState.localOnly,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String userId;
  final String? vehicleId;
  final String title;
  final String? notes;
  final DriveMode mode;
  final DriveVisibility visibility;
  final bool isRecording;
  final DateTime startedAt;
  final DateTime? endedAt;
  final double distanceMeters;
  final int durationSec;
  final int movingDurationSec;
  final double maxSpeedMps;
  final double avgSpeedMps;
  final double elevationGainM;
  final double maxAltitudeM;
  final double? startLat;
  final double? startLng;
  final double? endLat;
  final double? endLng;
  final String? encodedPolyline;
  final List<TelemetrySample> telemetrySamples;
  final List<String> photoPaths;
  final List<String> photoUrls;
  final SyncState syncState;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  // Gene - Dec, 23, 2026: add clear flags and value equality on DriveRecord
  DriveRecord copyWith({
    String? id,
    String? userId,
    String? vehicleId,
    bool clearVehicleId = false,
    String? title,
    String? notes,
    bool clearNotes = false,
    DriveMode? mode,
    DriveVisibility? visibility,
    bool? isRecording,
    DateTime? startedAt,
    DateTime? endedAt,
    double? distanceMeters,
    int? durationSec,
    int? movingDurationSec,
    double? maxSpeedMps,
    double? avgSpeedMps,
    double? elevationGainM,
    double? maxAltitudeM,
    double? startLat,
    double? startLng,
    double? endLat,
    double? endLng,
    String? encodedPolyline,
    List<TelemetrySample>? telemetrySamples,
    List<String>? photoPaths,
    List<String>? photoUrls,
    SyncState? syncState,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return DriveRecord(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      vehicleId: clearVehicleId ? null : (vehicleId ?? this.vehicleId),
      title: title ?? this.title,
      notes: clearNotes ? null : (notes ?? this.notes),
      mode: mode ?? this.mode,
      visibility: visibility ?? this.visibility,
      isRecording: isRecording ?? this.isRecording,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      durationSec: durationSec ?? this.durationSec,
      movingDurationSec: movingDurationSec ?? this.movingDurationSec,
      maxSpeedMps: maxSpeedMps ?? this.maxSpeedMps,
      avgSpeedMps: avgSpeedMps ?? this.avgSpeedMps,
      elevationGainM: elevationGainM ?? this.elevationGainM,
      maxAltitudeM: maxAltitudeM ?? this.maxAltitudeM,
      startLat: startLat ?? this.startLat,
      startLng: startLng ?? this.startLng,
      endLat: endLat ?? this.endLat,
      endLng: endLng ?? this.endLng,
      encodedPolyline: encodedPolyline ?? this.encodedPolyline,
      telemetrySamples: telemetrySamples ?? this.telemetrySamples,
      photoPaths: photoPaths ?? this.photoPaths,
      photoUrls: photoUrls ?? this.photoUrls,
      syncState: syncState ?? this.syncState,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DriveRecord &&
            other.id == id &&
            other.userId == userId &&
            other.vehicleId == vehicleId &&
            other.title == title &&
            other.notes == notes &&
            other.mode == mode &&
            other.visibility == visibility &&
            other.isRecording == isRecording &&
            other.startedAt == startedAt &&
            other.endedAt == endedAt &&
            other.distanceMeters == distanceMeters &&
            other.durationSec == durationSec &&
            other.movingDurationSec == movingDurationSec &&
            other.maxSpeedMps == maxSpeedMps &&
            other.avgSpeedMps == avgSpeedMps &&
            other.elevationGainM == elevationGainM &&
            other.maxAltitudeM == maxAltitudeM &&
            other.startLat == startLat &&
            other.startLng == startLng &&
            other.endLat == endLat &&
            other.endLng == endLng &&
            other.encodedPolyline == encodedPolyline &&
            listEquals(other.telemetrySamples, telemetrySamples) &&
            listEquals(other.photoPaths, photoPaths) &&
            listEquals(other.photoUrls, photoUrls) &&
            other.syncState == syncState &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt &&
            other.deletedAt == deletedAt;
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        userId,
        vehicleId,
        title,
        notes,
        mode,
        visibility,
        isRecording,
        startedAt,
        endedAt,
        distanceMeters,
        durationSec,
        movingDurationSec,
        maxSpeedMps,
        avgSpeedMps,
        elevationGainM,
        maxAltitudeM,
        startLat,
        startLng,
        endLat,
        endLng,
        encodedPolyline,
        Object.hashAll(telemetrySamples),
        Object.hashAll(photoPaths),
        Object.hashAll(photoUrls),
        syncState,
        createdAt,
        updatedAt,
        deletedAt,
      ]);

  /*
  DriveRecord copyWith({
    String? id,
    String? userId,
    String? vehicleId,
    String? title,
    String? notes,
    DriveMode? mode,
    DriveVisibility? visibility,
    bool? isRecording,
    DateTime? startedAt,
    DateTime? endedAt,
    double? distanceMeters,
    int? durationSec,
    int? movingDurationSec,
    double? maxSpeedMps,
    double? avgSpeedMps,
    double? elevationGainM,
    double? maxAltitudeM,
    double? startLat,
    double? startLng,
    double? endLat,
    double? endLng,
    String? encodedPolyline,
    List<TelemetrySample>? telemetrySamples,
    List<String>? photoPaths,
    List<String>? photoUrls,
    SyncState? syncState,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return DriveRecord(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      vehicleId: vehicleId ?? this.vehicleId,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      mode: mode ?? this.mode,
      visibility: visibility ?? this.visibility,
      isRecording: isRecording ?? this.isRecording,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      durationSec: durationSec ?? this.durationSec,
      movingDurationSec: movingDurationSec ?? this.movingDurationSec,
      maxSpeedMps: maxSpeedMps ?? this.maxSpeedMps,
      avgSpeedMps: avgSpeedMps ?? this.avgSpeedMps,
      elevationGainM: elevationGainM ?? this.elevationGainM,
      maxAltitudeM: maxAltitudeM ?? this.maxAltitudeM,
      startLat: startLat ?? this.startLat,
      startLng: startLng ?? this.startLng,
      endLat: endLat ?? this.endLat,
      endLng: endLng ?? this.endLng,
      encodedPolyline: encodedPolyline ?? this.encodedPolyline,
      telemetrySamples: telemetrySamples ?? this.telemetrySamples,
      photoPaths: photoPaths ?? this.photoPaths,
      photoUrls: photoUrls ?? this.photoUrls,
      syncState: syncState ?? this.syncState,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }
  */
}
