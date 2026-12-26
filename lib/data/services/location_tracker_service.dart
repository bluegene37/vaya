import 'dart:async';
// Gene - Dec, 20, 2026: swap geolocator for tracelet and add driving event and settings hooks
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
// import 'package:geolocator/geolocator.dart';
import 'package:tracelet/tracelet.dart' as tl;
import 'package:vaya/core/utils/demo_route_generator.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';

enum LocationErrorKind {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  unknown,
}

class LocationTrackerException implements Exception {
  const LocationTrackerException(this.kind, this.message);

  final LocationErrorKind kind;
  final String message;

  @override
  String toString() => message;
}

@immutable
class DrivingTelemetryEvent {
  const DrivingTelemetryEvent({
    required this.kind,
    required this.severity,
    required this.value,
    required this.speedMps,
    required this.lat,
    required this.lng,
    required this.timestampMs,
  });

  final String kind;
  final double severity;
  final double value;
  final double speedMps;
  final double lat;
  final double lng;
  final int timestampMs;

  String get label => switch (kind) {
        'harsh_braking' => 'Hard Brake',
        'harsh_acceleration' => 'Hard Pull',
        'harsh_cornering' => 'Sharp Corner',
        'speeding' => 'Speed Alert',
        _ => kind,
      };
}

@immutable
class TrackerOptions {
  const TrackerOptions({
    this.useKalmanFilter = true,
    this.enableDrivingEvents = true,
    this.rejectMockLocations = true,
    this.speedLimitKmh,
    // Gene - Dec, 26, 2026: switch demo simulator between canyon twisties and 3-lap circuit
    this.simulatedCircuit = false,
  });

  final bool useKalmanFilter;
  final bool enableDrivingEvents;
  final bool rejectMockLocations;
  final double? speedLimitKmh;
  final bool simulatedCircuit;
}

abstract class LocationTrackerService {
  // Stream<RoutePointData> track({required GpsSamplingProfile profile});
  Stream<RoutePointData> track({
    required GpsSamplingProfile profile,
    TrackerOptions options = const TrackerOptions(),
  });

  Stream<DrivingTelemetryEvent> get drivingEvents => const Stream.empty();

  Future<RoutePointData?> getCurrentPosition({
    bool requestPermission = false,
  }) async =>
      null;

  Future<void> setPaused(bool paused) async {}

  Future<void> stop() async {}

  Future<void> openLocationSettings() async {}

  Future<void> openAppSettings() async {}

  // Gene - Dec, 23, 2026: close broadcast stream controllers cleanly on teardown
  Future<void> dispose() async {
    await stop();
  }
}

// Gene - Dec, 20, 2026: replace GeolocatorTrackerService with TraceletTrackerService
/*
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
*/

class TraceletTrackerService implements LocationTrackerService {
  static bool _isReady = false;

  final StreamController<DrivingTelemetryEvent> _drivingController =
      StreamController<DrivingTelemetryEvent>.broadcast();
  StreamSubscription<tl.Location>? _locSub;
  StreamSubscription<tl.DrivingEvent>? _drivingSub;

  @override
  Stream<DrivingTelemetryEvent> get drivingEvents => _drivingController.stream;

  tl.Config _buildConfig({
    required GpsSamplingProfile profile,
    required TrackerOptions options,
    bool foregroundServiceEnabled = true,
  }) {
    return tl.Config(
      geo: tl.GeoConfig(
        desiredAccuracy: profile == GpsSamplingProfile.batterySaver
            ? tl.DesiredAccuracy.medium
            : tl.DesiredAccuracy.high,
        distanceFilter: profile.distanceFilterMeters.toDouble(),
        disableElasticity: profile == GpsSamplingProfile.highAccuracy,
        filter: tl.LocationFilter(
          trackingAccuracyThreshold: 35,
          maxImpliedSpeed: 115,
          useKalmanFilter: options.useKalmanFilter,
          rejectMockLocations: options.rejectMockLocations,
          // mockDetectionLevel expects an int index in tracelet 3.8.10.
          mockDetectionLevel: options.rejectMockLocations
              ? tl.MockDetectionLevel.basic.index
              : tl.MockDetectionLevel.disabled.index,
        ),
      ),
      app: const tl.AppConfig(
        stopOnTerminate: true,
        startOnBoot: false,
      ),
      android: tl.AndroidConfig(
        locationUpdateInterval: profile.intervalMs,
        fastestLocationUpdateInterval: math.max(500, profile.intervalMs ~/ 2),
        releaseWakelockWhenStationary: false,
        foregroundService: tl.ForegroundServiceConfig(
          enabled: foregroundServiceEnabled,
          channelId: 'vaya_drive_tracking',
          channelName: 'Vaya Drive Recording',
          notificationTitle: 'Vaya Drive Recording Active',
          notificationText: 'Tracking speed, distance, and route telemetry.',
          notificationShowTimer: true,
          notificationOngoing: true,
          notificationPriority: tl.NotificationPriority.high,
        ),
      ),
      ios: const tl.IosConfig(
        activityType: tl.LocationActivityType.automotiveNavigation,
        showsBackgroundLocationIndicator: true,
        pausesLocationUpdatesAutomatically: false,
        preventSuspend: true,
        locationAuthorizationRequest: tl.LocationAuthorizationRequest.always,
      ),
      motion: const tl.MotionConfig(
        isMoving: true,
        disableStopDetection: true,
        disableMotionActivityUpdates: true,
      ),
      persistence: const tl.PersistenceConfig(
        persistMode: tl.PersistMode.none,
      ),
      telematics: tl.TelematicsConfig(
        enableDrivingEvents: options.enableDrivingEvents,
        speedLimitKmh: options.speedLimitKmh,
      ),
      logger: tl.LoggerConfig(
        debug: false,
        logLevel: kDebugMode ? tl.LogLevel.warning : tl.LogLevel.off,
      ),
    );
  }

  Future<void> _applyConfig(tl.Config config) async {
    if (!_isReady) {
      await tl.Tracelet.ready(config);
      _isReady = true;
    } else {
      await tl.Tracelet.setConfig(config);
    }
  }

  Future<void> _ensureAuthorized() async {
    final provider = await tl.Tracelet.getProviderState();
    if (!provider.enabled) {
      throw const LocationTrackerException(
        LocationErrorKind.serviceDisabled,
        'Location services are disabled. Turn on GPS to record drives.',
      );
    }

    var auth = await tl.Tracelet.getLocationAuthorization();
    if (auth == tl.AuthorizationStatus.notDetermined ||
        auth == tl.AuthorizationStatus.denied) {
      auth = await tl.Tracelet.requestLocationAuthorization();
    }
    if (auth == tl.AuthorizationStatus.deniedForever) {
      throw const LocationTrackerException(
        LocationErrorKind.permissionDeniedForever,
        'Location permission is permanently denied. Enable it in system settings.',
      );
    }
    if (auth != tl.AuthorizationStatus.whenInUse &&
        auth != tl.AuthorizationStatus.always) {
      throw const LocationTrackerException(
        LocationErrorKind.permissionDenied,
        'Location permission denied. Allow location access to record drives.',
      );
    }

    // Best-effort notification prompt for Android 13+ foreground service bar.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final notif = await tl.Tracelet.getNotificationAuthorization();
        if (notif == tl.NotificationAuthorizationStatus.notDetermined) {
          await tl.Tracelet.requestNotificationAuthorization();
        }
      } catch (_) {}
    }
  }

  RoutePointData _mapLocation(tl.Location loc, int seq) {
    final recordedAtMs =
        DateTime.tryParse(loc.timestamp)?.millisecondsSinceEpoch ??
            DateTime.now().millisecondsSinceEpoch;
    return RoutePointData(
      seq: seq,
      lat: loc.coords.latitude,
      lng: loc.coords.longitude,
      speedMps: loc.coords.speed,
      altitudeM: loc.coords.altitude,
      headingDeg: loc.coords.heading,
      accuracyM: loc.coords.accuracy,
      recordedAtMs: recordedAtMs,
    );
  }

  @override
  Stream<RoutePointData> track({
    required GpsSamplingProfile profile,
    TrackerOptions options = const TrackerOptions(),
  }) {
    late final StreamController<RoutePointData> controller;
    var seq = 0;

    controller = StreamController<RoutePointData>(
      onListen: () async {
        try {
          final config = _buildConfig(profile: profile, options: options);
          await _applyConfig(config);
          await _ensureAuthorized();

          _locSub?.cancel();
          _locSub = tl.Tracelet.onLocation((loc) {
            if (!controller.isClosed) {
              controller.add(_mapLocation(loc, seq++));
            }
          });

          _drivingSub?.cancel();
          if (options.enableDrivingEvents) {
            _drivingSub = tl.Tracelet.onDrivingEvent((event) {
              if (!_drivingController.isClosed) {
                _drivingController.add(
                  DrivingTelemetryEvent(
                    kind: event.kind,
                    severity: event.severity,
                    value: event.value,
                    speedMps: event.speed,
                    lat: event.latitude,
                    lng: event.longitude,
                    timestampMs: event.timestamp.millisecondsSinceEpoch,
                  ),
                );
              }
            });
          }

          await tl.Tracelet.start();
          await tl.Tracelet.changePace(true);
        } catch (e, st) {
          if (!controller.isClosed) {
            controller.addError(e, st);
            await controller.close();
          }
        }
      },
      onCancel: () async {
        await stop();
      },
    );

    return controller.stream;
  }

  @override
  Future<void> setPaused(bool paused) async {
    try {
      await tl.Tracelet.changePace(!paused);
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    await _locSub?.cancel();
    _locSub = null;
    await _drivingSub?.cancel();
    _drivingSub = null;
    try {
      await tl.Tracelet.stop();
    } catch (_) {}
  }

  @override
  Future<RoutePointData?> getCurrentPosition({
    bool requestPermission = false,
  }) async {
    try {
      var auth = await tl.Tracelet.getLocationAuthorization();
      if (requestPermission &&
          (auth == tl.AuthorizationStatus.notDetermined ||
              auth == tl.AuthorizationStatus.denied)) {
        auth = await tl.Tracelet.requestLocationAuthorization();
      }
      if (auth != tl.AuthorizationStatus.whenInUse &&
          auth != tl.AuthorizationStatus.always) {
        return null;
      }

      if (!_isReady) {
        await _applyConfig(
          _buildConfig(
            profile: GpsSamplingProfile.balanced,
            options: const TrackerOptions(),
            foregroundServiceEnabled: false,
          ),
        );
      }

      tl.Location? loc;
      try {
        loc = await tl.Tracelet.getCurrentPosition(
          desiredAccuracy: tl.DesiredAccuracy.high,
          timeout: 10,
          persist: false,
        );
      } catch (_) {
        loc = await tl.Tracelet.getLastKnownLocation();
      }
      if (loc == null) return null;
      return _mapLocation(loc, 0);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> openLocationSettings() async {
    try {
      await tl.Tracelet.openLocationSettings();
    } catch (_) {}
  }

  @override
  Future<void> openAppSettings() async {
    try {
      await tl.Tracelet.openAppSettings();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await stop();
    if (!_drivingController.isClosed) {
      await _drivingController.close();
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
  // Gene - Dec, 20, 2026: support pause, stop, and sample driving events in simulator
  final StreamController<DrivingTelemetryEvent> _drivingController =
      StreamController<DrivingTelemetryEvent>.broadcast();
  bool _paused = false;
  bool _stopped = false;

  @override
  Stream<DrivingTelemetryEvent> get drivingEvents => _drivingController.stream;

  @override
  Stream<RoutePointData> track({
    required GpsSamplingProfile profile,
    TrackerOptions options = const TrackerOptions(),
  }) async* {
    _paused = false;
    _stopped = false;
    // Gene - Dec, 26, 2026: support Track Day 3-lap circuit demo and preserve synthetic IMU fields
    /*
    final route = DemoRouteGenerator.generateCanyonDrive(
      startedAt: DateTime.now(),
      pointCount: pointCount,
    );
    */
    final route = options.simulatedCircuit
        ? DemoRouteGenerator.generateTrackCircuitDrive(
            startedAt: DateTime.now(),
            lapCount: 3,
          )
        : DemoRouteGenerator.generateCanyonDrive(
            startedAt: DateTime.now(),
            pointCount: pointCount,
          );
    final baseNow = DateTime.now().millisecondsSinceEpoch;
    final routeStartMs = route.isNotEmpty ? route.first.recordedAtMs : baseNow;
    var i = 0;
    while (i < route.length && !_stopped) {
      if (_paused) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        continue;
      }
      final p = route[i];
      final recordedAtMs = baseNow + (p.recordedAtMs - routeStartMs);
      yield RoutePointData(
        seq: i,
        lat: p.lat,
        lng: p.lng,
        speedMps: p.speedMps,
        altitudeM: p.altitudeM,
        headingDeg: p.headingDeg,
        accuracyM: p.accuracyM,
        recordedAtMs: recordedAtMs,
        latG: p.latG,
        lonG: p.lonG,
        leanDeg: p.leanDeg,
        lapIndex: p.lapIndex,
      );

      if (options.enableDrivingEvents && i > 0 && !_drivingController.isClosed) {
        final prev = route[i - 1];
        final dtSec = 3.0;
        final dv = p.speedMps - prev.speedMps;
        final accelG = (dv / dtSec) / 9.80665;
        var dHeading = (p.headingDeg - prev.headingDeg).abs();
        if (dHeading > 180) dHeading = 360 - dHeading;
        final lateralG =
            (p.speedMps * (dHeading * math.pi / 180.0) / dtSec) / 9.80665;

        if (i % 24 == 10 && lateralG > 0.12) {
          _drivingController.add(
            DrivingTelemetryEvent(
              kind: 'harsh_cornering',
              severity: (lateralG / 0.5).clamp(0.3, 1.0),
              value: math.max(0.42, lateralG * 2.2),
              speedMps: p.speedMps,
              lat: p.lat,
              lng: p.lng,
              timestampMs: recordedAtMs,
            ),
          );
        } else if (i % 30 == 18 && accelG < -0.05) {
          _drivingController.add(
            DrivingTelemetryEvent(
              kind: 'harsh_braking',
              severity: (accelG.abs() / 0.4).clamp(0.3, 1.0),
              value: math.max(0.38, accelG.abs() * 2.4),
              speedMps: p.speedMps,
              lat: p.lat,
              lng: p.lng,
              timestampMs: recordedAtMs,
            ),
          );
        } else if (i % 36 == 6 && accelG > 0.05) {
          _drivingController.add(
            DrivingTelemetryEvent(
              kind: 'harsh_acceleration',
              severity: (accelG / 0.4).clamp(0.3, 1.0),
              value: math.max(0.36, accelG * 2.3),
              speedMps: p.speedMps,
              lat: p.lat,
              lng: p.lng,
              timestampMs: recordedAtMs,
            ),
          );
        }
      }

      i++;
      await Future<void>.delayed(tickInterval);
    }
  }

  @override
  Future<RoutePointData?> getCurrentPosition({
    bool requestPermission = false,
  }) async {
    final pts = DemoRouteGenerator.generateCanyonDrive(pointCount: 2);
    return pts.isNotEmpty ? pts.first : null;
  }

  @override
  Future<void> setPaused(bool paused) async {
    _paused = paused;
  }

  @override
  Future<void> stop() async {
    _stopped = true;
    _paused = false;
  }

  @override
  Future<void> openLocationSettings() async {}

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<void> dispose() async {
    await stop();
    if (!_drivingController.isClosed) {
      await _drivingController.close();
    }
  }
}
