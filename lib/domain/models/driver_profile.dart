import 'package:flutter/foundation.dart';
import 'package:vaya/domain/models/enums.dart';

@immutable
class DriverProfile {
  const DriverProfile({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    this.bio,
    this.preferredUnit = UnitSystem.metric,
    this.isGuest = true,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String guestId = 'local_guest';

  final String id;
  final String username;
  final String displayName;
  final String? avatarUrl;
  final String? bio;
  final UnitSystem preferredUnit;
  final bool isGuest;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Gene - Dec, 23, 2026: add clear flags and value equality for stable provider checks
  DriverProfile copyWith({
    String? id,
    String? username,
    String? displayName,
    String? avatarUrl,
    bool clearAvatarUrl = false,
    String? bio,
    bool clearBio = false,
    UnitSystem? preferredUnit,
    bool? isGuest,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DriverProfile(
      id: id ?? this.id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
      bio: clearBio ? null : (bio ?? this.bio),
      preferredUnit: preferredUnit ?? this.preferredUnit,
      isGuest: isGuest ?? this.isGuest,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DriverProfile &&
            other.id == id &&
            other.username == username &&
            other.displayName == displayName &&
            other.avatarUrl == avatarUrl &&
            other.bio == bio &&
            other.preferredUnit == preferredUnit &&
            other.isGuest == isGuest &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        username,
        displayName,
        avatarUrl,
        bio,
        preferredUnit,
        isGuest,
        createdAt,
        updatedAt,
      );

  /*
  DriverProfile copyWith({
    String? id,
    String? username,
    String? displayName,
    String? avatarUrl,
    String? bio,
    UnitSystem? preferredUnit,
    bool? isGuest,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DriverProfile(
      id: id ?? this.id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      bio: bio ?? this.bio,
      preferredUnit: preferredUnit ?? this.preferredUnit,
      isGuest: isGuest ?? this.isGuest,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
  */
}

@immutable
class PersonalRecords {
  const PersonalRecords({
    this.totalDrives = 0,
    this.totalDistanceMeters = 0,
    this.totalMovingSeconds = 0,
    this.topSpeedMps = 0,
    this.topSpeedDriveId,
    this.longestDistanceMeters = 0,
    this.longestDriveId,
    this.highestElevationGainM = 0,
    this.highestElevationDriveId,
  });

  final int totalDrives;
  final double totalDistanceMeters;
  final int totalMovingSeconds;
  final double topSpeedMps;
  final String? topSpeedDriveId;
  final double longestDistanceMeters;
  final String? longestDriveId;
  final double highestElevationGainM;
  final String? highestElevationDriveId;
}
