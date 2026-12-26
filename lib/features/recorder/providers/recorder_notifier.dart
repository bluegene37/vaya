import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaya/core/providers/settings_providers.dart';
// Gene - Dec, 23, 2026: log checkpoint flush errors and track account switches
import 'package:vaya/core/utils/app_logger.dart';
import 'package:vaya/core/utils/geo_math.dart';
// Gene - Dec, 26, 2026: wire Track Day lap timer, IMU sensor fusion, and cockpit co-pilot
import 'package:vaya/core/utils/lap_timer_engine.dart';
import 'package:vaya/data/repositories/auth_repository.dart';
import 'package:vaya/data/repositories/drive_repository.dart';
import 'package:vaya/data/repositories/sync_repository.dart';
import 'package:vaya/data/services/cockpit_copilot_service.dart';
import 'package:vaya/data/services/imu_telemetry_service.dart';
import 'package:vaya/data/services/location_tracker_service.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

enum RecorderStatus { idle, recording, paused }

@immutable
class RecorderState {
  const RecorderState({
    this.status = RecorderStatus.idle,
    this.activeDriveId,
    this.startedAt,
    this.selectedVehicleId,
    this.driveMode = DriveMode.roadCruise,
    this.isSimulated = false,
    this.currentSpeedMps = 0,
    this.maxSpeedMps = 0,
    this.avgSpeedMps = 0,
    this.distanceM = 0,
    this.elapsedSec = 0,
    this.movingSec = 0,
    this.elevationGainM = 0,
    this.maxAltitudeM = 0,
    this.currentAltitudeM = 0,
    this.gpsAccuracyM,
    this.livePoints = const [],
    this.liveSamples = const [],
    this.recoverableDrive,
    this.errorMessage,
    // Gene - Dec, 20, 2026: add initial fix, heading, alerts, error kind, and driving events
    this.initialLat,
    this.initialLng,
    this.currentHeadingDeg = 0,
    this.isAutoPaused = false,
    this.isSpeedAlertActive = false,
    this.errorKind,
    this.drivingEvents = const [],
    this.latestDrivingEvent,
    // Gene - Dec, 26, 2026: live IMU G/lean telemetry, Track Day lap state, co-pilot mute, and mount HUD flag
    this.isSimulatedCircuit = false,
    this.currentLatG = 0,
    this.currentLonG = 0,
    this.currentLeanDeg = 0,
    this.peakCombinedG = 0,
    this.peakLeftLeanDeg = 0,
    this.peakRightLeanDeg = 0,
    this.gTrail = const [],
    this.mountCalibratedAtMs,
    this.hasTimingGate = false,
    this.timingGate,
    this.currentLapNumber = 1,
    this.currentLapElapsedSec = 0,
    this.liveLapDeltaSec,
    this.completedLaps = const [],
    this.bestLap,
    this.theoreticalBestLapSec,
    this.isCoPilotMuted = false,
    this.cockpitFullscreen = false,
  });

  final RecorderStatus status;
  final String? activeDriveId;
  final DateTime? startedAt;
  final String? selectedVehicleId;
  final DriveMode driveMode;
  final bool isSimulated;
  final bool isSimulatedCircuit;
  final double currentSpeedMps;
  final double maxSpeedMps;
  final double avgSpeedMps;
  final double distanceM;
  final int elapsedSec;
  final int movingSec;
  final double elevationGainM;
  final double maxAltitudeM;
  final double currentAltitudeM;
  final double? gpsAccuracyM;
  final List<RoutePointData> livePoints;
  final List<TelemetrySample> liveSamples;
  final DriveRecord? recoverableDrive;
  final String? errorMessage;
  final double? initialLat;
  final double? initialLng;
  final double currentHeadingDeg;
  final bool isAutoPaused;
  final bool isSpeedAlertActive;
  final LocationErrorKind? errorKind;
  final List<DrivingTelemetryEvent> drivingEvents;
  final DrivingTelemetryEvent? latestDrivingEvent;
  final double currentLatG;
  final double currentLonG;
  final double currentLeanDeg;
  final double peakCombinedG;
  final double peakLeftLeanDeg;
  final double peakRightLeanDeg;
  final List<ImuTrailPoint> gTrail;
  final int? mountCalibratedAtMs;
  final bool hasTimingGate;
  final TimingGate? timingGate;
  final int currentLapNumber;
  final double currentLapElapsedSec;
  final double? liveLapDeltaSec;
  final List<LapSummary> completedLaps;
  final LapSummary? bestLap;
  final double? theoreticalBestLapSec;
  final bool isCoPilotMuted;
  final bool cockpitFullscreen;

  bool get isActive => status != RecorderStatus.idle;
  double get currentCombinedG =>
      math.sqrt(currentLatG * currentLatG + currentLonG * currentLonG);
  double get peakLeanDeg => math.max(peakLeftLeanDeg, peakRightLeanDeg);

  RecorderState copyWith({
    RecorderStatus? status,
    String? activeDriveId,
    bool clearActiveDriveId = false,
    DateTime? startedAt,
    bool clearStartedAt = false,
    String? selectedVehicleId,
    bool clearSelectedVehicleId = false,
    DriveMode? driveMode,
    bool? isSimulated,
    bool? isSimulatedCircuit,
    double? currentSpeedMps,
    double? maxSpeedMps,
    double? avgSpeedMps,
    double? distanceM,
    int? elapsedSec,
    int? movingSec,
    double? elevationGainM,
    double? maxAltitudeM,
    double? currentAltitudeM,
    double? gpsAccuracyM,
    bool clearGpsAccuracy = false,
    List<RoutePointData>? livePoints,
    List<TelemetrySample>? liveSamples,
    DriveRecord? recoverableDrive,
    bool clearRecoverableDrive = false,
    String? errorMessage,
    bool clearError = false,
    double? initialLat,
    double? initialLng,
    double? currentHeadingDeg,
    bool? isAutoPaused,
    bool? isSpeedAlertActive,
    LocationErrorKind? errorKind,
    List<DrivingTelemetryEvent>? drivingEvents,
    DrivingTelemetryEvent? latestDrivingEvent,
    bool clearLatestEvent = false,
    double? currentLatG,
    double? currentLonG,
    double? currentLeanDeg,
    double? peakCombinedG,
    double? peakLeftLeanDeg,
    double? peakRightLeanDeg,
    List<ImuTrailPoint>? gTrail,
    int? mountCalibratedAtMs,
    bool? hasTimingGate,
    TimingGate? timingGate,
    int? currentLapNumber,
    double? currentLapElapsedSec,
    double? liveLapDeltaSec,
    bool clearLiveLapDelta = false,
    List<LapSummary>? completedLaps,
    LapSummary? bestLap,
    double? theoreticalBestLapSec,
    bool? isCoPilotMuted,
    bool? cockpitFullscreen,
  }) {
    return RecorderState(
      status: status ?? this.status,
      activeDriveId:
          clearActiveDriveId ? null : (activeDriveId ?? this.activeDriveId),
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      selectedVehicleId: clearSelectedVehicleId
          ? null
          : (selectedVehicleId ?? this.selectedVehicleId),
      driveMode: driveMode ?? this.driveMode,
      isSimulated: isSimulated ?? this.isSimulated,
      isSimulatedCircuit: isSimulatedCircuit ?? this.isSimulatedCircuit,
      currentSpeedMps: currentSpeedMps ?? this.currentSpeedMps,
      maxSpeedMps: maxSpeedMps ?? this.maxSpeedMps,
      avgSpeedMps: avgSpeedMps ?? this.avgSpeedMps,
      distanceM: distanceM ?? this.distanceM,
      elapsedSec: elapsedSec ?? this.elapsedSec,
      movingSec: movingSec ?? this.movingSec,
      elevationGainM: elevationGainM ?? this.elevationGainM,
      maxAltitudeM: maxAltitudeM ?? this.maxAltitudeM,
      currentAltitudeM: currentAltitudeM ?? this.currentAltitudeM,
      gpsAccuracyM:
          clearGpsAccuracy ? null : (gpsAccuracyM ?? this.gpsAccuracyM),
      livePoints: livePoints ?? this.livePoints,
      liveSamples: liveSamples ?? this.liveSamples,
      recoverableDrive: clearRecoverableDrive
          ? null
          : (recoverableDrive ?? this.recoverableDrive),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      initialLat: initialLat ?? this.initialLat,
      initialLng: initialLng ?? this.initialLng,
      currentHeadingDeg: currentHeadingDeg ?? this.currentHeadingDeg,
      isAutoPaused: isAutoPaused ?? this.isAutoPaused,
      isSpeedAlertActive: isSpeedAlertActive ?? this.isSpeedAlertActive,
      errorKind: clearError ? null : (errorKind ?? this.errorKind),
      drivingEvents: drivingEvents ?? this.drivingEvents,
      latestDrivingEvent: clearLatestEvent
          ? null
          : (latestDrivingEvent ?? this.latestDrivingEvent),
      currentLatG: currentLatG ?? this.currentLatG,
      currentLonG: currentLonG ?? this.currentLonG,
      currentLeanDeg: currentLeanDeg ?? this.currentLeanDeg,
      peakCombinedG: peakCombinedG ?? this.peakCombinedG,
      peakLeftLeanDeg: peakLeftLeanDeg ?? this.peakLeftLeanDeg,
      peakRightLeanDeg: peakRightLeanDeg ?? this.peakRightLeanDeg,
      gTrail: gTrail ?? this.gTrail,
      mountCalibratedAtMs: mountCalibratedAtMs ?? this.mountCalibratedAtMs,
      hasTimingGate: hasTimingGate ?? this.hasTimingGate,
      timingGate: timingGate ?? this.timingGate,
      currentLapNumber: currentLapNumber ?? this.currentLapNumber,
      currentLapElapsedSec: currentLapElapsedSec ?? this.currentLapElapsedSec,
      liveLapDeltaSec: clearLiveLapDelta
          ? null
          : (liveLapDeltaSec ?? this.liveLapDeltaSec),
      completedLaps: completedLaps ?? this.completedLaps,
      bestLap: bestLap ?? this.bestLap,
      theoreticalBestLapSec:
          theoreticalBestLapSec ?? this.theoreticalBestLapSec,
      isCoPilotMuted: isCoPilotMuted ?? this.isCoPilotMuted,
      cockpitFullscreen: cockpitFullscreen ?? this.cockpitFullscreen,
    );
  }
}

typedef LocationTrackerFactory = LocationTrackerService Function(bool simulated);

final locationTrackerFactoryProvider = Provider<LocationTrackerFactory>((ref) {
  // Gene - Dec, 20, 2026: use TraceletTrackerService instead of GeolocatorTrackerService
  /*
  return (simulated) => simulated
      ? SimulatedDriveTrackerService()
      : GeolocatorTrackerService();
  */
  return (simulated) => simulated
      ? SimulatedDriveTrackerService()
      : TraceletTrackerService();
});

class RecorderNotifier extends Notifier<RecorderState> {
  // Gene - Dec, 25, 2026: cap live UI polyline buffer to avoid O(N^2) list copies on multi-hour drives
  static const int _maxLiveDisplayPoints = 600;

  final GpsNoiseFilter _filter = GpsNoiseFilter();
  final List<RoutePointData> _pendingFlush = [];
  final List<RoutePointData> _allPoints = [];
  final List<TelemetrySample> _allSamples = [];

  StreamSubscription<RoutePointData>? _locationSub;
  StreamSubscription<DrivingTelemetryEvent>? _drivingSub;
  StreamSubscription<ImuReading>? _imuSub;
  LocationTrackerService? _activeTracker;
  LapTimerEngine _lapEngine = LapTimerEngine();
  double _lastAnnouncedPeakMps = 0;
  bool _wasAutoPaused = false;
  Timer? _tickTimer;
  double? _elevationAnchor;
  int _seqCounter = 0;
  // Gene - Dec, 23, 2026: guard against double-tap starting two recordings at once
  bool _starting = false;

  @override
  RecorderState build() {
    // Gene - Dec, 23, 2026: listen instead of watching primaryVehicle so garage updates do not reset live recordings
    /*
    final primary = ref.watch(primaryVehicleProvider);
    ref.onDispose(_cleanupStreams);
    unawaited(_checkRecoverable());
    return RecorderState(selectedVehicleId: primary?.vehicle.id);
    */
    final initialVehicleId = ref.read(primaryVehicleProvider)?.vehicle.id;
    ref.listen<VehicleWithStats?>(primaryVehicleProvider, (_, next) {
      if (!state.isActive && state.selectedVehicleId == null && next != null) {
        state = state.copyWith(selectedVehicleId: next.vehicle.id);
      }
    });
    ref.listen<String>(activeUserIdProvider, (prev, next) {
      if (prev != null && prev != next && !state.isActive) {
        state = state.copyWith(clearSelectedVehicleId: true);
        unawaited(_checkRecoverable());
      }
    });
    ref.onDispose(_cleanupStreams);
    unawaited(_checkRecoverable());
    return RecorderState(selectedVehicleId: initialVehicleId);
  }

  Future<void> _checkRecoverable() async {
    final found =
        await ref.read(driveRepositoryProvider).findRecoverableRecording();
    if (found != null && state.status == RecorderStatus.idle) {
      state = state.copyWith(recoverableDrive: found);
    }
  }

  void selectVehicle(String? vehicleId) {
    state = state.copyWith(
      selectedVehicleId: vehicleId,
      clearSelectedVehicleId: vehicleId == null,
    );
  }

  // Gene - Dec, 20, 2026: fetch current location and open OS settings through tracelet
  // Gene - Dec, 25, 2026: dispose temporary tracker instances so broadcast controllers never leak
  Future<bool> fetchCurrentLocation({bool requestPermission = false}) async {
    final tracker = ref.read(locationTrackerFactoryProvider)(false);
    try {
      final pos = await tracker.getCurrentPosition(
        requestPermission: requestPermission,
      );
      if (pos == null) return false;
      state = state.copyWith(
        initialLat: pos.lat,
        initialLng: pos.lng,
        gpsAccuracyM: pos.accuracyM,
        currentAltitudeM: pos.altitudeM,
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      unawaited(tracker.dispose());
    }
  }

  Future<void> openLocationSettings() async {
    final tracker = ref.read(locationTrackerFactoryProvider)(false);
    try {
      await tracker.openLocationSettings();
    } finally {
      unawaited(tracker.dispose());
    }
  }

  Future<void> openAppSettings() async {
    final tracker = ref.read(locationTrackerFactoryProvider)(false);
    try {
      await tracker.openAppSettings();
    } finally {
      unawaited(tracker.dispose());
    }
  }

  void setDriveMode(DriveMode mode) {
    state = state.copyWith(driveMode: mode);
  }

  // Gene - Dec, 26, 2026: cockpit controls for mount zeroing, manual timing gate, mute, and mount HUD
  void calibrateMount() {
    ref.read(imuTelemetryServiceProvider).calibrateMount();
    state = state.copyWith(
      currentLatG: 0,
      currentLonG: 0,
      currentLeanDeg: 0,
      gTrail: const [],
      mountCalibratedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  void dropManualTimingGate() {
    final lastPt = _allPoints.isNotEmpty ? _allPoints.last : null;
    final lat = lastPt?.lat ?? state.initialLat;
    final lng = lastPt?.lng ?? state.initialLng;
    if (lat == null || lng == null) return;

    final gate = TimingGate(
      lat: lat,
      lng: lng,
      bearingDeg: state.currentHeadingDeg,
    );
    _lapEngine.setManualGate(
      gate,
      startedAtMs: lastPt?.recordedAtMs ?? DateTime.now().millisecondsSinceEpoch,
    );
    state = state.copyWith(
      hasTimingGate: true,
      timingGate: gate,
      currentLapNumber: _lapEngine.currentLapNumber,
      currentLapElapsedSec: 0,
      clearLiveLapDelta: true,
    );
  }

  void toggleCoPilotMute() {
    final nextMuted = !state.isCoPilotMuted;
    if (nextMuted) {
      unawaited(ref.read(cockpitCoPilotProvider).stop());
    }
    state = state.copyWith(isCoPilotMuted: nextMuted);
  }

  void setCockpitFullscreen(bool enabled) {
    state = state.copyWith(cockpitFullscreen: enabled);
  }

  Future<void> startRecording({
    bool simulated = false,
    bool simulatedCircuit = false,
  }) async {
    if (state.isActive || _starting) return;
    _starting = true;
    try {
      _filter.reset();
      _pendingFlush.clear();
      _allPoints.clear();
      _allSamples.clear();
      _elevationAnchor = null;
      _seqCounter = 0;
      _lastAnnouncedPeakMps = 0;
      _wasAutoPaused = false;

      final effectiveMode = simulatedCircuit ? DriveMode.trackDay : state.driveMode;
      _lapEngine = LapTimerEngine(
        autoDetectLoop: effectiveMode == DriveMode.trackDay || simulatedCircuit,
      );

      final repo = ref.read(driveRepositoryProvider);
      final activeRecord = await repo.createActiveRecording(
        vehicleId: state.selectedVehicleId,
        mode: effectiveMode,
      );

      // Gene - Dec, 20, 2026: respect keepScreenAwake preference
      // await _setWakelock(true);
      if (ref.read(appSettingsProvider).keepScreenAwake) {
        await _setWakelock(true);
      }

      state = RecorderState(
        status: RecorderStatus.recording,
        activeDriveId: activeRecord.id,
        startedAt: activeRecord.startedAt,
        selectedVehicleId: state.selectedVehicleId,
        driveMode: effectiveMode,
        isSimulated: simulated,
        isSimulatedCircuit: simulatedCircuit,
        initialLat: state.initialLat,
        initialLng: state.initialLng,
        isCoPilotMuted: state.isCoPilotMuted,
      );

      _startStreams(simulated: simulated, simulatedCircuit: simulatedCircuit);
    } finally {
      _starting = false;
    }
  }

  /// Flushes buffered GPS points immediately (used when app moves to background).
  Future<void> flushCheckpointNow() => _flushCheckpoint();

  void _startStreams({
    required bool simulated,
    bool simulatedCircuit = false,
  }) {
    _cleanupStreams();
    final settings = ref.read(appSettingsProvider);
    final tracker = ref.read(locationTrackerFactoryProvider)(simulated);
    _activeTracker = tracker;

    final imu = ref.read(imuTelemetryServiceProvider);
    if (!simulated) {
      imu.start();
    } else {
      // Clear IMU trail buffer for synthetic pushes from simulator fixes.
      imu.stop();
    }
    _imuSub = imu.readings.listen(_onImuReading);

    final options = TrackerOptions(
      useKalmanFilter: settings.kalmanSmoothing,
      enableDrivingEvents: settings.drivingEventsEnabled,
      speedLimitKmh: settings.speedAlertKmh,
      simulatedCircuit: simulatedCircuit,
    );

    _drivingSub = tracker.drivingEvents.listen((event) {
      if (state.status != RecorderStatus.recording) return;
      state = state.copyWith(
        drivingEvents: [...state.drivingEvents, event],
        latestDrivingEvent: event,
      );
    });

    _locationSub = tracker
        .track(profile: settings.gpsProfile, options: options)
        .listen(
      _onLocationFix,
      onError: (Object err) {
        final kind = err is LocationTrackerException
            ? err.kind
            : LocationErrorKind.unknown;
        // Drop failed subscription so resume restarts cleanly.
        _locationSub?.cancel();
        _locationSub = null;
        _drivingSub?.cancel();
        _drivingSub = null;
        state = state.copyWith(
          status: RecorderStatus.paused,
          errorMessage: err.toString(),
          errorKind: kind,
          isAutoPaused: false,
          isSpeedAlertActive: false,
        );
      },
      onDone: () {
        // Simulated stream finished naturally; leave in paused state so user can save.
        if (state.status == RecorderStatus.recording && state.isSimulated) {
          state = state.copyWith(
            status: RecorderStatus.paused,
            isAutoPaused: false,
            isSpeedAlertActive: false,
          );
        }
      },
    );

    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.status != RecorderStatus.recording) return;
      final nextElapsed = state.elapsedSec + 1;
      final currentSettings = ref.read(appSettingsProvider);
      final autoPause = currentSettings.autoPause;
      final isMoving = !autoPause || state.currentSpeedMps >= 0.85;
      final nextMoving = isMoving ? state.movingSec + 1 : state.movingSec;
      final nextAvg = nextMoving > 0 ? state.distanceM / nextMoving : 0.0;
      final showAutoPaused =
          autoPause && state.livePoints.isNotEmpty && !isMoving;

      if (showAutoPaused != _wasAutoPaused && state.livePoints.isNotEmpty) {
        _wasAutoPaused = showAutoPaused;
        if (!state.isCoPilotMuted) {
          unawaited(
            ref.read(cockpitCoPilotProvider).announceAutoPause(
                  paused: showAutoPaused,
                  voiceEnabled: currentSettings.voiceCoPilotEnabled,
                  hapticEnabled: currentSettings.hapticCoPilotEnabled,
                ),
          );
        }
      }

      state = state.copyWith(
        elapsedSec: nextElapsed,
        movingSec: nextMoving,
        avgSpeedMps: nextAvg,
        isAutoPaused: showAutoPaused,
        currentLapElapsedSec: state.hasTimingGate
            ? state.currentLapElapsedSec + 1.0
            : state.currentLapElapsedSec,
      );

      if (nextElapsed % 5 == 0) {
        unawaited(_flushCheckpoint());
      }
    });
  }

  void _onImuReading(ImuReading reading) {
    if (state.status != RecorderStatus.recording) return;
    final nextPeakG = math.max(state.peakCombinedG, reading.combinedG);
    final nextLeftLean = reading.leanDeg < 0
        ? math.max(state.peakLeftLeanDeg, reading.leanDeg.abs())
        : state.peakLeftLeanDeg;
    final nextRightLean = reading.leanDeg > 0
        ? math.max(state.peakRightLeanDeg, reading.leanDeg)
        : state.peakRightLeanDeg;

    state = state.copyWith(
      currentLatG: reading.latG,
      currentLonG: reading.lonG,
      currentLeanDeg: reading.leanDeg,
      peakCombinedG: nextPeakG,
      peakLeftLeanDeg: nextLeftLean,
      peakRightLeanDeg: nextRightLean,
      gTrail: reading.trail,
    );
  }

  void _onLocationFix(RoutePointData raw) {
    if (state.status != RecorderStatus.recording) return;

    final imu = ref.read(imuTelemetryServiceProvider);
    // Feed synthetic IMU values during Demo / Track Circuit runs.
    if (state.isSimulated && (raw.latG != null || raw.lonG != null || raw.leanDeg != null)) {
      imu.pushSynthetic(
        latG: raw.latG ?? 0.0,
        lonG: raw.lonG ?? 0.0,
        leanDeg: raw.leanDeg ?? 0.0,
        timestampMs: raw.recordedAtMs,
      );
    }
    final imuSnap = imu.latest;
    final effectiveLatG = raw.latG ?? (state.isSimulated ? null : imuSnap.latG);
    final effectiveLonG = raw.lonG ?? (state.isSimulated ? null : imuSnap.lonG);
    final effectiveLean =
        raw.leanDeg ?? (state.isSimulated ? null : imuSnap.leanDeg);

    final prePoint = RoutePointData(
      seq: _seqCounter++,
      lat: raw.lat,
      lng: raw.lng,
      speedMps: raw.speedMps,
      altitudeM: raw.altitudeM,
      headingDeg: raw.headingDeg,
      accuracyM: raw.accuracyM,
      recordedAtMs: raw.recordedAtMs,
      latG: effectiveLatG,
      lonG: effectiveLonG,
      leanDeg: effectiveLean,
      lapIndex: raw.lapIndex,
    );

    final result = _filter.ingest(prePoint);
    if (!result.accepted) {
      state = state.copyWith(gpsAccuracyM: prePoint.accuracyM);
      return;
    }

    final lapUpdate = _lapEngine.ingest(prePoint);
    final stampedLap = lapUpdate.hasGate
        ? lapUpdate.currentLapNumber
        : prePoint.lapIndex;
    final point = prePoint.copyWith(lapIndex: stampedLap);

    final nextDistance = state.distanceM + result.distanceDeltaM;
    var nextElevGain = state.elevationGainM;
    if (_elevationAnchor == null) {
      _elevationAnchor = point.altitudeM;
    } else {
      final diff = point.altitudeM - _elevationAnchor!;
      if (diff >= 3.0) {
        nextElevGain += diff;
        _elevationAnchor = point.altitudeM;
      } else if (diff <= -3.0) {
        _elevationAnchor = point.altitudeM;
      }
    }

    final nextMaxAlt = _allPoints.isEmpty
        ? point.altitudeM
        : math.max(state.maxAltitudeM, point.altitudeM);
    final nextAvg =
        state.movingSec > 0 ? nextDistance / state.movingSec : state.avgSpeedMps;

    final nextSample = TelemetrySample(
      lat: point.lat,
      lng: point.lng,
      speedMps: result.smoothedSpeedMps,
      altitudeM: point.altitudeM,
      distanceFromStartM: nextDistance,
      elapsedSec: state.elapsedSec,
      latG: point.latG,
      lonG: point.lonG,
      leanDeg: point.leanDeg,
      lapIndex: point.lapIndex,
    );
    _allPoints.add(point);
    _allSamples.add(nextSample);
    final nextPoints = _sampleForLiveDisplay(_allPoints);
    final nextSamples = _sampleForLiveDisplay(_allSamples);
    _pendingFlush.add(point);

    final settings = ref.read(appSettingsProvider);
    final coPilot = ref.read(cockpitCoPilotProvider);
    final speedLimitKmh = settings.speedAlertKmh;
    final speedAlertActive = speedLimitKmh != null &&
        (result.smoothedSpeedMps * 3.6) > speedLimitKmh;
    final nextHeading =
        point.headingDeg >= 0 ? point.headingDeg : state.currentHeadingDeg;

    if (!state.isCoPilotMuted) {
      if (speedAlertActive) {
        unawaited(
          coPilot.announceSpeedAlert(
            speedMps: result.smoothedSpeedMps,
            unit: settings.unitSystem,
            voiceEnabled: settings.voiceCoPilotEnabled,
            hapticEnabled: settings.hapticCoPilotEnabled,
          ),
        );
      }

      if (state.elapsedSec >= 10 &&
          result.sustainedPeakMps > _lastAnnouncedPeakMps + (5.0 / 3.6) &&
          result.sustainedPeakMps >= (40.0 / 3.6)) {
        _lastAnnouncedPeakMps = result.sustainedPeakMps;
        unawaited(
          coPilot.announceNewTopSpeed(
            speedMps: result.sustainedPeakMps,
            unit: settings.unitSystem,
            voiceEnabled: settings.voiceCoPilotEnabled,
            hapticEnabled: settings.hapticCoPilotEnabled,
          ),
        );
      }

      final completedLap = lapUpdate.completedLap;
      if (completedLap != null) {
        final prevBest = state.bestLap;
        final isNewBest = prevBest == null ||
            completedLap.durationSec < prevBest.durationSec;
        final lapDelta =
            prevBest != null ? completedLap.durationSec - prevBest.durationSec : null;
        unawaited(
          coPilot.announceLapCompleted(
            lapNumber: completedLap.lapNumber,
            lapDurationSec: completedLap.durationSec,
            deltaSec: lapDelta,
            isBestLap: isNewBest,
            voiceEnabled: settings.voiceCoPilotEnabled,
            hapticEnabled: settings.hapticCoPilotEnabled,
          ),
        );
      }
    }

    final combinedG = (effectiveLatG != null || effectiveLonG != null)
        ? math.sqrt(
            (effectiveLatG ?? 0.0) * (effectiveLatG ?? 0.0) +
                (effectiveLonG ?? 0.0) * (effectiveLonG ?? 0.0),
          )
        : state.currentCombinedG;
    final nextPeakG = math.max(state.peakCombinedG, combinedG);
    final nextLeftLean = (effectiveLean != null && effectiveLean < 0)
        ? math.max(state.peakLeftLeanDeg, effectiveLean.abs())
        : state.peakLeftLeanDeg;
    final nextRightLean = (effectiveLean != null && effectiveLean > 0)
        ? math.max(state.peakRightLeanDeg, effectiveLean)
        : state.peakRightLeanDeg;

    state = state.copyWith(
      currentSpeedMps: result.smoothedSpeedMps,
      maxSpeedMps: result.sustainedPeakMps,
      avgSpeedMps: nextAvg,
      distanceM: nextDistance,
      elevationGainM: nextElevGain,
      maxAltitudeM: nextMaxAlt,
      currentAltitudeM: point.altitudeM,
      currentHeadingDeg: nextHeading,
      gpsAccuracyM: point.accuracyM,
      isAutoPaused: result.smoothedSpeedMps >= 0.85
          ? false
          : state.isAutoPaused,
      isSpeedAlertActive: speedAlertActive,
      livePoints: nextPoints,
      liveSamples: nextSamples,
      currentLatG: effectiveLatG ?? state.currentLatG,
      currentLonG: effectiveLonG ?? state.currentLonG,
      currentLeanDeg: effectiveLean ?? state.currentLeanDeg,
      peakCombinedG: nextPeakG,
      peakLeftLeanDeg: nextLeftLean,
      peakRightLeanDeg: nextRightLean,
      hasTimingGate: lapUpdate.hasGate,
      timingGate: lapUpdate.gate,
      currentLapNumber: lapUpdate.currentLapNumber,
      currentLapElapsedSec: lapUpdate.currentLapElapsedSec,
      liveLapDeltaSec: lapUpdate.liveDeltaSec,
      clearLiveLapDelta: lapUpdate.liveDeltaSec == null,
      completedLaps: _lapEngine.completedLaps,
      bestLap: _lapEngine.bestLap,
      theoreticalBestLapSec: _lapEngine.theoreticalBestLapSec,
      clearError: true,
    );

    if (_pendingFlush.length >= 10) {
      unawaited(_flushCheckpoint());
    }
  }

  // Gene - Dec, 23, 2026: restore unsaved points if checkpoint write fails
  Future<void> _flushCheckpoint() async {
    final driveId = state.activeDriveId;
    if (driveId == null) return;
    final repo = ref.read(driveRepositoryProvider);

    List<RoutePointData> batch = const [];
    if (_pendingFlush.isNotEmpty) {
      batch = List<RoutePointData>.from(_pendingFlush);
      _pendingFlush.clear();
    }

    try {
      if (batch.isNotEmpty) {
        await repo.flushRoutePoints(driveId, batch);
      }

      await repo.checkpointRecording(
        driveId: driveId,
        distanceM: state.distanceM,
        durationSec: state.elapsedSec,
        movingDurationSec: state.movingSec,
        maxSpeedMps: state.maxSpeedMps,
        avgSpeedMps: state.avgSpeedMps,
        elevationGainM: state.elevationGainM,
        maxAltitudeM: state.maxAltitudeM,
      );
    } catch (e, st) {
      if (batch.isNotEmpty) {
        _pendingFlush.insertAll(0, batch);
      }
      AppLogger.warn('Recorder', 'Failed to flush checkpoint', e, st);
    }
  }

  /*
  Future<void> _flushCheckpoint() async {
    final driveId = state.activeDriveId;
    if (driveId == null) return;
    final repo = ref.read(driveRepositoryProvider);

    if (_pendingFlush.isNotEmpty) {
      final batch = List<RoutePointData>.from(_pendingFlush);
      _pendingFlush.clear();
      await repo.flushRoutePoints(driveId, batch);
    }

    await repo.checkpointRecording(
      driveId: driveId,
      distanceM: state.distanceM,
      durationSec: state.elapsedSec,
      movingDurationSec: state.movingSec,
      maxSpeedMps: state.maxSpeedMps,
      avgSpeedMps: state.avgSpeedMps,
      elevationGainM: state.elevationGainM,
      maxAltitudeM: state.maxAltitudeM,
    );
  }
  */

  void pauseRecording() {
    if (state.status != RecorderStatus.recording) return;
    _filter.breakSegment();
    unawaited(_activeTracker?.setPaused(true));
    state = state.copyWith(
      status: RecorderStatus.paused,
      currentSpeedMps: 0,
      isAutoPaused: false,
      isSpeedAlertActive: false,
    );
    unawaited(_flushCheckpoint());
  }

  void resumeRecording() {
    if (state.status != RecorderStatus.paused) return;
    _filter.breakSegment();
    state = state.copyWith(
      status: RecorderStatus.recording,
      clearError: true,
      isAutoPaused: false,
    );
    if (_locationSub == null) {
      _startStreams(
        simulated: state.isSimulated,
        simulatedCircuit: state.isSimulatedCircuit,
      );
    } else {
      unawaited(_activeTracker?.setPaused(false));
    }
  }

  List<T> _sampleForLiveDisplay<T>(List<T> source) {
    if (source.length <= _maxLiveDisplayPoints) {
      return List<T>.unmodifiable(source);
    }
    final step = (source.length - 1) / (_maxLiveDisplayPoints - 1);
    final thinned = <T>[];
    var lastIdx = -1;
    for (var i = 0; i < _maxLiveDisplayPoints; i++) {
      final idx = i == _maxLiveDisplayPoints - 1
          ? source.length - 1
          : (i * step).round();
      if (idx == lastIdx) continue;
      lastIdx = idx;
      thinned.add(source[idx]);
    }
    return List<T>.unmodifiable(thinned);
  }

  Future<DriveRecord> finishAndSave({
    required String title,
    String? notes,
    required DriveVisibility visibility,
    String? vehicleId,
    List<String> photoPaths = const [],
  }) async {
    final driveId = state.activeDriveId;
    final startedAt = state.startedAt;
    if (driveId == null || startedAt == null) {
      throw StateError('No active drive to save.');
    }

    // Gene - Dec, 25, 2026: keep paused state and buffered points intact if finalizeDrive fails
    final repo = ref.read(driveRepositoryProvider);
    List<RoutePointData> batch = const [];
    if (_pendingFlush.isNotEmpty) {
      batch = List<RoutePointData>.from(_pendingFlush);
      _pendingFlush.clear();
    }

    try {
      if (batch.isNotEmpty) {
        await repo.flushRoutePoints(driveId, batch);
      }

      final endedAt = DateTime.now().toUtc();
      final pointsForSave =
          _allPoints.isNotEmpty ? List<RoutePointData>.from(_allPoints) : state.livePoints;
      final saved = await repo.finalizeDrive(
        driveId: driveId,
        vehicleId: vehicleId ?? state.selectedVehicleId,
        title: title,
        notes: notes,
        mode: state.driveMode,
        visibility: visibility,
        startedAt: startedAt,
        endedAt: endedAt,
        distanceM: state.distanceM,
        durationSec: state.elapsedSec,
        movingDurationSec: state.movingSec,
        maxSpeedMps: state.maxSpeedMps,
        avgSpeedMps: state.avgSpeedMps,
        elevationGainM: state.elevationGainM,
        maxAltitudeM: state.maxAltitudeM,
        points: pointsForSave,
        photoPaths: photoPaths,
      );

      _cleanupStreams();
      _allPoints.clear();
      _allSamples.clear();
      await _setWakelock(false);
      unawaited(ref.read(syncStatusProvider.notifier).syncNow());

      state = RecorderState(
        selectedVehicleId: state.selectedVehicleId,
        driveMode: state.driveMode,
      );
      return saved;
    } catch (_) {
      if (batch.isNotEmpty) {
        _pendingFlush.insertAll(0, batch);
      }
      if (state.status == RecorderStatus.recording) {
        state = state.copyWith(status: RecorderStatus.paused);
      }
      rethrow;
    }
  }

  Future<void> discardActive() async {
    final driveId = state.activeDriveId;
    _cleanupStreams();
    _pendingFlush.clear();
    _allPoints.clear();
    _allSamples.clear();
    await _setWakelock(false);

    if (driveId != null) {
      await ref.read(driveRepositoryProvider).discardActiveRecording(driveId);
    }

    state = RecorderState(
      selectedVehicleId: state.selectedVehicleId,
      driveMode: state.driveMode,
    );
  }

  Future<DriveRecord?> recoverInterruptedDrive() async {
    final pending = state.recoverableDrive;
    if (pending == null) return null;

    final repo = ref.read(driveRepositoryProvider);
    final points = await repo.getRawPoints(pending.id);
    if (points.length < 2) {
      await repo.discardActiveRecording(pending.id);
      state = state.copyWith(clearRecoverableDrive: true);
      return null;
    }

    final endedAt = points.last.timestamp.toUtc();
    final durationSec = math.max(
      pending.durationSec,
      endedAt.difference(pending.startedAt).inSeconds,
    );
    final recomputed = _recomputeStats(points);
    final mergedDist = math.max(pending.distanceMeters, recomputed.distanceM);
    final mergedMoving =
        pending.movingDurationSec > 0 ? pending.movingDurationSec : durationSec;
    final mergedAvg = mergedMoving > 0
        ? math.max(pending.avgSpeedMps, mergedDist / mergedMoving)
        : pending.avgSpeedMps;
    final saved = await repo.finalizeDrive(
      driveId: pending.id,
      vehicleId: pending.vehicleId,
      title: 'Recovered Drive',
      notes: 'Recovered after app interruption.',
      mode: pending.mode,
      visibility: pending.visibility,
      startedAt: pending.startedAt,
      endedAt: endedAt,
      // Gene - Dec, 20, 2026: recompute stats from raw points so stale checkpoints stay accurate
      distanceM: mergedDist,
      durationSec: durationSec,
      movingDurationSec: mergedMoving,
      maxSpeedMps: math.max(pending.maxSpeedMps, recomputed.peakMps),
      avgSpeedMps: mergedAvg,
      elevationGainM: math.max(
        pending.elevationGainM,
        GeoMath.computeElevationGain(points),
      ),
      maxAltitudeM: math.max(pending.maxAltitudeM, recomputed.maxAltM),
      points: points,
    );

    // Gene - Dec, 25, 2026: sync recovered drives when signed in
    unawaited(ref.read(syncStatusProvider.notifier).syncNow());
    state = state.copyWith(clearRecoverableDrive: true);
    return saved;
  }

  ({double distanceM, double peakMps, double maxAltM}) _recomputeStats(
    List<RoutePointData> points,
  ) {
    final replay = GpsNoiseFilter();
    var distanceM = 0.0;
    var maxAltM = points.first.altitudeM;
    for (final p in points) {
      final res = replay.ingest(p);
      if (res.accepted) {
        distanceM += res.distanceDeltaM;
        if (p.altitudeM > maxAltM) maxAltM = p.altitudeM;
      }
    }
    return (
      distanceM: distanceM,
      peakMps: replay.sustainedPeakMps,
      maxAltM: maxAltM,
    );
  }

  Future<void> discardRecoverableDrive() async {
    final pending = state.recoverableDrive;
    if (pending != null) {
      await ref.read(driveRepositoryProvider).discardActiveRecording(pending.id);
    }
    state = state.copyWith(clearRecoverableDrive: true);
  }

  Future<void> _setWakelock(bool enable) async {
    try {
      if (enable) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Ignore on unsupported test or desktop hosts.
    }
  }

  void _cleanupStreams() {
    _locationSub?.cancel();
    _locationSub = null;
    _drivingSub?.cancel();
    _drivingSub = null;
    _imuSub?.cancel();
    _imuSub = null;
    try {
      ref.read(imuTelemetryServiceProvider).stop();
    } catch (_) {}
    final tracker = _activeTracker;
    _activeTracker = null;
    if (tracker != null) {
      // Gene - Dec, 23, 2026: dispose tracker so driving event stream closes
      // unawaited(tracker.stop());
      unawaited(tracker.dispose());
    }
    _tickTimer?.cancel();
    _tickTimer = null;
  }
}

final recorderProvider =
    NotifierProvider<RecorderNotifier, RecorderState>(RecorderNotifier.new);
