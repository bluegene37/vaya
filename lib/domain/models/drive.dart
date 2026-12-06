import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:vaya/domain/models/enums.dart';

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
}
