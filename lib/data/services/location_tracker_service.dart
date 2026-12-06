import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:vaya/core/utils/demo_route_generator.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';

abstract class LocationTrackerService {
  Stream<RoutePointData> track({required GpsSamplingProfile profile});
}

class GeolocatorTrackerService implements LocationTrackerService {
  @override
  Stream<RoutePointData> track({required GpsSamplingProfile profile}) async* {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw StateError('Location services are disabled on this device.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError(
        'Location permission denied. Enable location access in system settings.',
      );
    }

    final LocationSettings settings;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: profile.distanceFilterMeters,
        intervalDuration: Duration(milliseconds: profile.intervalMs),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Vaya Drive Recording Active',
          notificationText: 'Tracking speed, distance, and route telemetry.',
          enableWakeLock: true,
        ),
      );
    } else if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.automotiveNavigation,
        distanceFilter: profile.distanceFilterMeters,
        allowBackgroundLocationUpdates: true,
        pauseLocationUpdatesAutomatically: false,
      );
    } else {
      settings = LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: profile.distanceFilterMeters,
      );
    }

    var seq = 0;
    await for (final pos in Geolocator.getPositionStream(
      locationSettings: settings,
    )) {
      yield RoutePointData(
        seq: seq++,
        lat: pos.latitude,
        lng: pos.longitude,
        speedMps: pos.speed,
        altitudeM: pos.altitude,
        headingDeg: pos.heading,
        accuracyM: pos.accuracy,
        recordedAtMs: pos.timestamp.millisecondsSinceEpoch,
      );
    }
  }
}

/// Streams a realistic canyon run at a configurable interval so users and
/// tests can verify live telemetry, maps, charts, and brag cards indoors.
class SimulatedDriveTrackerService implements LocationTrackerService {
  SimulatedDriveTrackerService({
    this.tickInterval = const Duration(milliseconds: 500),
    this.pointCount = 180,
  });

  final Duration tickInterval;
  final int pointCount;

  @override
  Stream<RoutePointData> track({required GpsSamplingProfile profile}) async* {
    final route = DemoRouteGenerator.generateCanyonDrive(
      startedAt: DateTime.now(),
      pointCount: pointCount,
    );
    final baseNow = DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < route.length; i++) {
      final p = route[i];
      yield RoutePointData(
        seq: i,
        lat: p.lat,
        lng: p.lng,
        speedMps: p.speedMps,
        altitudeM: p.altitudeM,
        headingDeg: p.headingDeg,
        accuracyM: p.accuracyM,
        // Keep simulated timestamps monotonic in real 3s steps matching route geometry.
        recordedAtMs: baseNow + (i * 3000),
      );
      await Future<void>.delayed(tickInterval);
    }
  }
}
