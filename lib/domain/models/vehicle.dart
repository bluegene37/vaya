import 'package:flutter/foundation.dart';
import 'package:vaya/domain/models/enums.dart';

@immutable
class Vehicle {
  const Vehicle({
    required this.id,
    required this.userId,
    required this.type,
    required this.nickname,
    required this.make,
    required this.model,
    this.year,
    this.trim,
    required this.colorHex,
    this.engineSpec,
    this.horsepower,
    this.mods = const [],
    this.photoPath,
    this.photoUrl,
    this.isPrimary = false,
    this.syncState = SyncState.localOnly,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String userId;
  final VehicleType type;
  final String nickname;
  final String make;
  final String model;
  final int? year;
  final String? trim;
  final String colorHex;
  final String? engineSpec;
  final int? horsepower;
  final List<String> mods;
  final String? photoPath;
  final String? photoUrl;
  final bool isPrimary;
  final SyncState syncState;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  String get displayName {
    if (nickname.trim().isNotEmpty) return nickname.trim();
    return fullModelName;
  }

  String get fullModelName {
    final parts = <String>[
      if (year != null) year.toString(),
      make,
      model,
      if (trim != null && trim!.trim().isNotEmpty) trim!.trim(),
    ];
    return parts.join(' ').trim();
  }

  // Gene - Dec, 23, 2026: add clear flags and value equality with listEquals for mods
  Vehicle copyWith({
    String? id,
    String? userId,
    VehicleType? type,
    String? nickname,
    String? make,
    String? model,
    int? year,
    bool clearYear = false,
    String? trim,
    bool clearTrim = false,
    String? colorHex,
    String? engineSpec,
    bool clearEngineSpec = false,
    int? horsepower,
    bool clearHorsepower = false,
    List<String>? mods,
    String? photoPath,
    bool clearPhotoPath = false,
    String? photoUrl,
    bool clearPhotoUrl = false,
    bool? isPrimary,
    SyncState? syncState,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return Vehicle(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      nickname: nickname ?? this.nickname,
      make: make ?? this.make,
      model: model ?? this.model,
      year: clearYear ? null : (year ?? this.year),
      trim: clearTrim ? null : (trim ?? this.trim),
      colorHex: colorHex ?? this.colorHex,
      engineSpec: clearEngineSpec ? null : (engineSpec ?? this.engineSpec),
      horsepower: clearHorsepower ? null : (horsepower ?? this.horsepower),
      mods: mods ?? this.mods,
      photoPath: clearPhotoPath ? null : (photoPath ?? this.photoPath),
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      isPrimary: isPrimary ?? this.isPrimary,
      syncState: syncState ?? this.syncState,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Vehicle &&
            other.id == id &&
            other.userId == userId &&
            other.type == type &&
            other.nickname == nickname &&
            other.make == make &&
            other.model == model &&
            other.year == year &&
            other.trim == trim &&
            other.colorHex == colorHex &&
            other.engineSpec == engineSpec &&
            other.horsepower == horsepower &&
            listEquals(other.mods, mods) &&
            other.photoPath == photoPath &&
            other.photoUrl == photoUrl &&
            other.isPrimary == isPrimary &&
            other.syncState == syncState &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt &&
            other.deletedAt == deletedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        userId,
        type,
        nickname,
        make,
        model,
        year,
        trim,
        colorHex,
        engineSpec,
        horsepower,
        Object.hashAll(mods),
        photoPath,
        photoUrl,
        isPrimary,
        syncState,
        createdAt,
        updatedAt,
        deletedAt,
      );

  /*
  Vehicle copyWith({
    String? id,
    String? userId,
    VehicleType? type,
    String? nickname,
    String? make,
    String? model,
    int? year,
    String? trim,
    String? colorHex,
    String? engineSpec,
    int? horsepower,
    List<String>? mods,
    String? photoPath,
    String? photoUrl,
    bool? isPrimary,
    SyncState? syncState,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return Vehicle(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      nickname: nickname ?? this.nickname,
      make: make ?? this.make,
      model: model ?? this.model,
      year: year ?? this.year,
      trim: trim ?? this.trim,
      colorHex: colorHex ?? this.colorHex,
      engineSpec: engineSpec ?? this.engineSpec,
      horsepower: horsepower ?? this.horsepower,
      mods: mods ?? this.mods,
      photoPath: photoPath ?? this.photoPath,
      photoUrl: photoUrl ?? this.photoUrl,
      isPrimary: isPrimary ?? this.isPrimary,
      syncState: syncState ?? this.syncState,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }
  */
}

@immutable
class VehicleWithStats {
  const VehicleWithStats({
    required this.vehicle,
    required this.totalDrives,
    required this.totalDistanceMeters,
    required this.topSpeedMps,
  });

  final Vehicle vehicle;
  final int totalDrives;
  final double totalDistanceMeters;
  final double topSpeedMps;
}
