import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/utils/geo_math.dart';
import 'package:vaya/data/repositories/drive_repository.dart';
import 'package:vaya/data/repositories/sync_repository.dart';
import 'package:vaya/data/services/location_tracker_service.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';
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
  });

  final RecorderStatus status;
  final String? activeDriveId;
  final DateTime? startedAt;
  final String? selectedVehicleId;
  final DriveMode driveMode;
  final bool isSimulated;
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

  bool get isActive => status != RecorderStatus.idle;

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
    );
  }
}

typedef LocationTrackerFactory = LocationTrackerService Function(bool simulated);

final locationTrackerFactoryProvider = Provider<LocationTrackerFactory>((ref) {
  return (simulated) => simulated
      ? SimulatedDriveTrackerService()
      : GeolocatorTrackerService();
});

class RecorderNotifier extends Notifier<RecorderState> {
  final GpsNoiseFilter _filter = GpsNoiseFilter();
  final List<RoutePointData> _pendingFlush = [];

  StreamSubscription<RoutePointData>? _locationSub;
  Timer? _tickTimer;
  double? _elevationAnchor;
  int _seqCounter = 0;

  @override
  RecorderState build() {
    final primary = ref.watch(primaryVehicleProvider);
    ref.onDispose(_cleanupStreams);
    unawaited(_checkRecoverable());
    return RecorderState(selectedVehicleId: primary?.vehicle.id);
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

  void setDriveMode(DriveMode mode) {
    state = state.copyWith(driveMode: mode);
  }

  Future<void> startRecording({bool simulated = false}) async {
    if (state.isActive) return;

    _filter.reset();
    _pendingFlush.clear();
    _elevationAnchor = null;
    _seqCounter = 0;

    final repo = ref.read(driveRepositoryProvider);
    final activeRecord = await repo.createActiveRecording(
      vehicleId: state.selectedVehicleId,
      mode: state.driveMode,
    );

    await _setWakelock(true);

    state = RecorderState(
      status: RecorderStatus.recording,
      activeDriveId: activeRecord.id,
      startedAt: activeRecord.startedAt,
      selectedVehicleId: state.selectedVehicleId,
      driveMode: state.driveMode,
      isSimulated: simulated,
    );

    _startStreams(simulated: simulated);
  }

  void _startStreams({required bool simulated}) {
    _cleanupStreams();
    final settings = ref.read(appSettingsProvider);
    final tracker = ref.read(locationTrackerFactoryProvider)(simulated);

    _locationSub = tracker.track(profile: settings.gpsProfile).listen(
      _onLocationFix,
      onError: (Object err) {
        state = state.copyWith(
          status: RecorderStatus.paused,
          errorMessage: err.toString(),
        );
      },
      onDone: () {
        // Simulated stream finished naturally; leave in paused state so user can save.
        if (state.status == RecorderStatus.recording && state.isSimulated) {
          state = state.copyWith(status: RecorderStatus.paused);
        }
      },
    );

    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.status != RecorderStatus.recording) return;
      final nextElapsed = state.elapsedSec + 1;
      final autoPause = ref.read(appSettingsProvider).autoPause;
      final isMoving = !autoPause || state.currentSpeedMps >= 0.85;
      final nextMoving = isMoving ? state.movingSec + 1 : state.movingSec;
      final nextAvg = nextMoving > 0 ? state.distanceM / nextMoving : 0.0;

      state = state.copyWith(
        elapsedSec: nextElapsed,
        movingSec: nextMoving,
        avgSpeedMps: nextAvg,
      );

      if (nextElapsed % 5 == 0) {
        unawaited(_flushCheckpoint());
      }
    });
  }

  void _onLocationFix(RoutePointData raw) {
    if (state.status != RecorderStatus.recording) return;

    final point = RoutePointData(
      seq: _seqCounter++,
      lat: raw.lat,
      lng: raw.lng,
      speedMps: raw.speedMps,
      altitudeM: raw.altitudeM,
      headingDeg: raw.headingDeg,
      accuracyM: raw.accuracyM,
      recordedAtMs: raw.recordedAtMs,
    );

    final result = _filter.ingest(point);
    if (!result.accepted) {
      state = state.copyWith(gpsAccuracyM: point.accuracyM);
      return;
    }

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

    final nextMaxAlt = state.livePoints.isEmpty
        ? point.altitudeM
        : math.max(state.maxAltitudeM, point.altitudeM);
    final nextAvg =
        state.movingSec > 0 ? nextDistance / state.movingSec : state.avgSpeedMps;

    final nextPoints = [...state.livePoints, point];
    final nextSample = TelemetrySample(
      lat: point.lat,
      lng: point.lng,
      speedMps: result.smoothedSpeedMps,
      altitudeM: point.altitudeM,
      distanceFromStartM: nextDistance,
      elapsedSec: state.elapsedSec,
    );
    final nextSamples = [...state.liveSamples, nextSample];
    _pendingFlush.add(point);

    state = state.copyWith(
      currentSpeedMps: result.smoothedSpeedMps,
      maxSpeedMps: result.sustainedPeakMps,
      avgSpeedMps: nextAvg,
      distanceM: nextDistance,
      elevationGainM: nextElevGain,
      maxAltitudeM: nextMaxAlt,
      currentAltitudeM: point.altitudeM,
      gpsAccuracyM: point.accuracyM,
      livePoints: nextPoints,
      liveSamples: nextSamples,
      clearError: true,
    );

    if (_pendingFlush.length >= 10) {
      unawaited(_flushCheckpoint());
    }
  }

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

  void pauseRecording() {
    if (state.status != RecorderStatus.recording) return;
    _filter.breakSegment();
    state = state.copyWith(
      status: RecorderStatus.paused,
      currentSpeedMps: 0,
    );
    unawaited(_flushCheckpoint());
  }

  void resumeRecording() {
    if (state.status != RecorderStatus.paused) return;
    _filter.breakSegment();
    state = state.copyWith(status: RecorderStatus.recording, clearError: true);
    if (_locationSub == null) {
      _startStreams(simulated: state.isSimulated);
    }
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

    _cleanupStreams();
    await _setWakelock(false);

    final repo = ref.read(driveRepositoryProvider);
    if (_pendingFlush.isNotEmpty) {
      final batch = List<RoutePointData>.from(_pendingFlush);
      _pendingFlush.clear();
      await repo.flushRoutePoints(driveId, batch);
    }

    final endedAt = DateTime.now().toUtc();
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
      points: state.livePoints,
      photoPaths: photoPaths,
    );

    unawaited(ref.read(syncStatusProvider.notifier).syncNow());

    state = RecorderState(
      selectedVehicleId: state.selectedVehicleId,
      driveMode: state.driveMode,
    );
    return saved;
  }

  Future<void> discardActive() async {
    final driveId = state.activeDriveId;
    _cleanupStreams();
    _pendingFlush.clear();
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
    final saved = await repo.finalizeDrive(
      driveId: pending.id,
      vehicleId: pending.vehicleId,
      title: 'Recovered Drive',
      notes: 'Recovered after app interruption.',
      mode: pending.mode,
      visibility: pending.visibility,
      startedAt: pending.startedAt,
      endedAt: endedAt,
      distanceM: pending.distanceMeters,
      durationSec: durationSec,
      movingDurationSec:
          pending.movingDurationSec > 0 ? pending.movingDurationSec : durationSec,
      maxSpeedMps: pending.maxSpeedMps,
      avgSpeedMps: pending.avgSpeedMps,
      elevationGainM: pending.elevationGainM,
      maxAltitudeM: pending.maxAltitudeM,
      points: points,
    );

    state = state.copyWith(clearRecoverableDrive: true);
    return saved;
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
    _tickTimer?.cancel();
    _tickTimer = null;
  }
}

final recorderProvider =
    NotifierProvider<RecorderNotifier, RecorderState>(RecorderNotifier.new);
