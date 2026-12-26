import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:vaya/core/utils/geo_math.dart';
import 'package:vaya/domain/models/drive.dart';

// Gene - Dec, 26, 2026: Track Day timing gate, lap/sector splitter, and live delta engine
@immutable
class TimingGate {
  const TimingGate({
    required this.lat,
    required this.lng,
    required this.bearingDeg,
    this.halfWidthMeters = 25.0,
  });

  final double lat;
  final double lng;
  final double bearingDeg;
  final double halfWidthMeters;
}

@immutable
class LapSummary {
  const LapSummary({
    required this.lapNumber,
    required this.durationSec,
    required this.distanceMeters,
    required this.maxSpeedMps,
    required this.avgSpeedMps,
    required this.sectorTimesSec,
    required this.startPointIndex,
    required this.endPointIndex,
    required this.startMs,
    required this.endMs,
  });

  final int lapNumber;
  final double durationSec;
  final double distanceMeters;
  final double maxSpeedMps;
  final double avgSpeedMps;
  final List<double> sectorTimesSec;
  final int startPointIndex;
  final int endPointIndex;
  final int startMs;
  final int endMs;
}

@immutable
class LapTimerUpdate {
  const LapTimerUpdate({
    required this.currentLapNumber,
    required this.currentLapElapsedSec,
    this.liveDeltaSec,
    this.completedLap,
    required this.hasGate,
    this.gate,
  });

  final int currentLapNumber;
  final double currentLapElapsedSec;
  final double? liveDeltaSec;
  final LapSummary? completedLap;
  final bool hasGate;
  final TimingGate? gate;
}

@immutable
class SavedLapAnalysis {
  const SavedLapAnalysis({
    this.laps = const [],
    this.bestLap,
    this.theoreticalBestSec,
  });

  final List<LapSummary> laps;
  final LapSummary? bestLap;
  final double? theoreticalBestSec;
}

class _LapProfilePoint {
  const _LapProfilePoint({
    required this.distanceM,
    required this.elapsedSec,
    required this.speedMps,
  });

  final double distanceM;
  final double elapsedSec;
  final double speedMps;
}

class LapTimerEngine {
  LapTimerEngine({
    this.autoDetectLoop = false,
    this.minLapDurationSec = 15.0,
    this.armDistanceMeters = 150.0,
    this.maxHeadingDeltaDeg = 60.0,
  });

  final bool autoDetectLoop;
  final double minLapDurationSec;
  final double armDistanceMeters;
  final double maxHeadingDeltaDeg;

  TimingGate? _gate;
  bool _armed = false;
  int _pointCounter = 0;
  int _currentLapNumber = 1;
  int _currentLapStartIndex = 0;
  double? _lapStartMs;
  double _currentLapDistanceM = 0.0;
  double _currentLapMaxSpeed = 0.0;
  RoutePointData? _prevPoint;

  final List<_LapProfilePoint> _currentProfile = [];
  final List<LapSummary> _completedLaps = [];
  List<_LapProfilePoint> _bestLapProfile = const [];
  LapSummary? _bestLap;

  TimingGate? get gate => _gate;
  int get currentLapNumber => _currentLapNumber;
  List<LapSummary> get completedLaps => List.unmodifiable(_completedLaps);
  LapSummary? get bestLap => _bestLap;

  double? get theoreticalBestLapSec {
    if (_completedLaps.isEmpty) return null;
    var s1 = double.infinity;
    var s2 = double.infinity;
    var s3 = double.infinity;
    for (final lap in _completedLaps) {
      if (lap.sectorTimesSec.length < 3) continue;
      if (lap.sectorTimesSec[0] < s1) s1 = lap.sectorTimesSec[0];
      if (lap.sectorTimesSec[1] < s2) s2 = lap.sectorTimesSec[1];
      if (lap.sectorTimesSec[2] < s3) s3 = lap.sectorTimesSec[2];
    }
    if (!s1.isFinite || !s2.isFinite || !s3.isFinite) return null;
    return s1 + s2 + s3;
  }

  void setManualGate(TimingGate gate, {int? startedAtMs}) {
    _gate = gate;
    _armed = false;
    _lapStartMs = startedAtMs?.toDouble();
    _currentLapStartIndex = _pointCounter;
    _currentLapDistanceM = 0.0;
    _currentLapMaxSpeed = 0.0;
    _currentProfile.clear();
  }

  void reset() {
    _gate = null;
    _armed = false;
    _pointCounter = 0;
    _currentLapNumber = 1;
    _currentLapStartIndex = 0;
    _lapStartMs = null;
    _currentLapDistanceM = 0.0;
    _currentLapMaxSpeed = 0.0;
    _prevPoint = null;
    _currentProfile.clear();
    _completedLaps.clear();
    _bestLapProfile = const [];
    _bestLap = null;
  }

  LapTimerUpdate ingest(RoutePointData point) {
    final idx = _pointCounter++;
    final prev = _prevPoint;
    _prevPoint = point;

    // Auto-anchor gate on first moving point in Track Day mode.
    if (_gate == null && autoDetectLoop && point.speedMps >= 3.0) {
      final heading = point.headingDeg >= 0
          ? point.headingDeg
          : (prev != null
              ? _bearingDeg(prev.lat, prev.lng, point.lat, point.lng)
              : 0.0);
      _gate = TimingGate(
        lat: point.lat,
        lng: point.lng,
        bearingDeg: heading,
      );
      _lapStartMs = point.recordedAtMs.toDouble();
      _currentLapStartIndex = idx;
      _currentLapDistanceM = 0.0;
      _currentLapMaxSpeed = point.speedMps;
      _currentProfile
        ..clear()
        ..add(
          _LapProfilePoint(
            distanceM: 0.0,
            elapsedSec: 0.0,
            speedMps: point.speedMps,
          ),
        );
      return LapTimerUpdate(
        currentLapNumber: _currentLapNumber,
        currentLapElapsedSec: 0.0,
        hasGate: true,
        gate: _gate,
      );
    }

    final gate = _gate;
    if (gate == null) {
      return const LapTimerUpdate(
        currentLapNumber: 1,
        currentLapElapsedSec: 0.0,
        hasGate: false,
      );
    }

    _lapStartMs ??= point.recordedAtMs.toDouble();

    final segDist = prev == null
        ? 0.0
        : GeoMath.haversineMeters(prev.lat, prev.lng, point.lat, point.lng);
    final prevLapDist = _currentLapDistanceM;
    _currentLapDistanceM += segDist;
    if (point.speedMps > _currentLapMaxSpeed) {
      _currentLapMaxSpeed = point.speedMps;
    }

    final distFromGate = GeoMath.haversineMeters(
      point.lat,
      point.lng,
      gate.lat,
      gate.lng,
    );
    if (!_armed && distFromGate >= armDistanceMeters) {
      _armed = true;
    }

    LapSummary? completed;
    if (_armed && prev != null) {
      final crossFrac = _detectGateCrossing(prev, point, gate);
      if (crossFrac != null) {
        final crossMs = prev.recordedAtMs +
            (point.recordedAtMs - prev.recordedAtMs) * crossFrac;
        final lapDurationSec = (crossMs - _lapStartMs!) / 1000.0;
        if (lapDurationSec >= minLapDurationSec) {
          final crossDist = prevLapDist + segDist * crossFrac;
          _currentProfile.add(
            _LapProfilePoint(
              distanceM: crossDist,
              elapsedSec: lapDurationSec,
              speedMps: prev.speedMps + (point.speedMps - prev.speedMps) * crossFrac,
            ),
          );

          final sectors = _computeThreeSectors(
            _currentProfile,
            totalDistM: crossDist,
            totalDurSec: lapDurationSec,
          );
          final avgSpeed =
              lapDurationSec > 0 ? crossDist / lapDurationSec : 0.0;

          completed = LapSummary(
            lapNumber: _currentLapNumber,
            durationSec: lapDurationSec,
            distanceMeters: crossDist,
            maxSpeedMps: _currentLapMaxSpeed,
            avgSpeedMps: avgSpeed,
            sectorTimesSec: sectors,
            startPointIndex: _currentLapStartIndex,
            endPointIndex: idx,
            startMs: _lapStartMs!.round(),
            endMs: crossMs.round(),
          );
          _completedLaps.add(completed);

          if (_bestLap == null ||
              completed.durationSec < _bestLap!.durationSec) {
            _bestLap = completed;
            _bestLapProfile = List<_LapProfilePoint>.from(_currentProfile);
          }

          // Start next lap from the interpolated gate crossing moment.
          _currentLapNumber++;
          _lapStartMs = crossMs;
          _currentLapStartIndex = idx;
          final remDist = segDist * (1.0 - crossFrac);
          final remSec = (point.recordedAtMs - crossMs) / 1000.0;
          _currentLapDistanceM = remDist;
          _currentLapMaxSpeed = point.speedMps;
          _armed = false;
          _currentProfile
            ..clear()
            ..add(
              _LapProfilePoint(
                distanceM: 0.0,
                elapsedSec: 0.0,
                speedMps: point.speedMps,
              ),
            );
          if (remDist > 0.1) {
            _currentProfile.add(
              _LapProfilePoint(
                distanceM: remDist,
                elapsedSec: math.max(0.0, remSec),
                speedMps: point.speedMps,
              ),
            );
          }
        }
      }
    }

    final currentElapsedSec =
        math.max(0.0, (point.recordedAtMs - _lapStartMs!) / 1000.0);
    if (completed == null) {
      _currentProfile.add(
        _LapProfilePoint(
          distanceM: _currentLapDistanceM,
          elapsedSec: currentElapsedSec,
          speedMps: point.speedMps,
        ),
      );
    }

    final delta = _computeLiveDelta(
      currentDistanceM: _currentLapDistanceM,
      currentElapsedSec: currentElapsedSec,
    );

    return LapTimerUpdate(
      currentLapNumber: _currentLapNumber,
      currentLapElapsedSec: currentElapsedSec,
      liveDeltaSec: delta,
      completedLap: completed,
      hasGate: true,
      gate: gate,
    );
  }

  double? _detectGateCrossing(
    RoutePointData prev,
    RoutePointData curr,
    TimingGate gate,
  ) {
    final segBearing = _bearingDeg(prev.lat, prev.lng, curr.lat, curr.lng);
    if (_angleDiffDeg(segBearing, gate.bearingDeg) > maxHeadingDeltaDeg) {
      return null;
    }

    final refLatRad = gate.lat * math.pi / 180.0;
    const mPerLat = 111132.92;
    final mPerLng = 111319.49 * math.cos(refLatRad);

    // Local coordinates (east = x, north = y) centered on the timing gate.
    final ax = (prev.lng - gate.lng) * mPerLng;
    final ay = (prev.lat - gate.lat) * mPerLat;
    final bx = (curr.lng - gate.lng) * mPerLng;
    final by = (curr.lat - gate.lat) * mPerLat;

    // Unit forward vector along gate bearing (0 = north, 90 = east).
    final bRad = gate.bearingDeg * math.pi / 180.0;
    final fx = math.sin(bRad);
    final fy = math.cos(bRad);
    // Unit lateral vector perpendicular to forward travel.
    final rx = fy;
    final ry = -fx;

    final aForward = ax * fx + ay * fy;
    final bForward = bx * fx + by * fy;

    // Segment must cross from behind (<= 0) to ahead (>= 0) of the gate line.
    if (!(aForward <= 0.0 && bForward >= 0.0) ||
        (bForward - aForward).abs() < 1e-6) {
      return null;
    }

    final t = (-aForward) / (bForward - aForward);
    if (t < 0.0 || t > 1.0) return null;

    final crossX = ax + (bx - ax) * t;
    final crossY = ay + (by - ay) * t;
    final lateralOffset = (crossX * rx + crossY * ry).abs();
    if (lateralOffset > gate.halfWidthMeters) return null;

    return t;
  }

  double? _computeLiveDelta({
    required double currentDistanceM,
    required double currentElapsedSec,
  }) {
    if (_bestLapProfile.length < 2 || currentDistanceM < 20.0) return null;
    final refTotalDist = _bestLapProfile.last.distanceM;
    if (refTotalDist <= 0 || currentDistanceM > refTotalDist * 1.15) return null;

    final clampedDist = currentDistanceM.clamp(0.0, refTotalDist);
    final refElapsed = _interpolateTimeAtDistance(_bestLapProfile, clampedDist);
    if (refElapsed == null) return null;
    return currentElapsedSec - refElapsed;
  }

  static double? _interpolateTimeAtDistance(
    List<_LapProfilePoint> profile,
    double targetDistM,
  ) {
    if (profile.length < 2) return null;
    if (targetDistM <= profile.first.distanceM) return profile.first.elapsedSec;
    if (targetDistM >= profile.last.distanceM) return profile.last.elapsedSec;

    for (var i = 1; i < profile.length; i++) {
      final prev = profile[i - 1];
      final curr = profile[i];
      if (curr.distanceM >= targetDistM) {
        final span = curr.distanceM - prev.distanceM;
        if (span <= 1e-6) return curr.elapsedSec;
        final frac = ((targetDistM - prev.distanceM) / span).clamp(0.0, 1.0);
        return prev.elapsedSec + (curr.elapsedSec - prev.elapsedSec) * frac;
      }
    }
    return profile.last.elapsedSec;
  }

  static List<double> _computeThreeSectors(
    List<_LapProfilePoint> profile, {
    required double totalDistM,
    required double totalDurSec,
  }) {
    if (profile.length < 2 || totalDistM <= 1.0) {
      final third = totalDurSec / 3.0;
      return [third, third, third];
    }
    final t1 = _interpolateTimeAtDistance(profile, totalDistM / 3.0) ??
        (totalDurSec / 3.0);
    final t2 = _interpolateTimeAtDistance(profile, (totalDistM * 2.0) / 3.0) ??
        ((totalDurSec * 2.0) / 3.0);
    return [
      math.max(0.0, t1),
      math.max(0.0, t2 - t1),
      math.max(0.0, totalDurSec - t2),
    ];
  }

  static double _bearingDeg(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final phi1 = lat1 * math.pi / 180.0;
    final phi2 = lat2 * math.pi / 180.0;
    final dLambda = (lng2 - lng1) * math.pi / 180.0;
    final y = math.sin(dLambda) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);
    return (math.atan2(y, x) * 180.0 / math.pi + 360.0) % 360.0;
  }

  static double _angleDiffDeg(double a, double b) {
    var diff = (a - b).abs() % 360.0;
    if (diff > 180.0) diff = 360.0 - diff;
    return diff;
  }

  /// Deterministically analyzes completed laps on a saved drive, preferring
  /// recorded `lapIndex` tags and falling back to automatic closed-loop
  /// detection when none are tagged.
  static SavedLapAnalysis analyzeSavedDrive({
    List<RoutePointData> rawPoints = const [],
    List<TelemetrySample> fallbackSamples = const [],
  }) {
    final points = rawPoints.length >= 2
        ? rawPoints
        : _samplesToRoutePoints(fallbackSamples);
    if (points.length < 10) return const SavedLapAnalysis();

    // 1. Check for explicit lapIndex annotations from live recording / simulator.
    final distinctLaps = <int>{
      for (final p in points)
        if (p.lapIndex != null && p.lapIndex! > 0) p.lapIndex!,
    };
    if (distinctLaps.length >= 2) {
      final laps = _buildSummariesFromTaggedLaps(points);
      if (laps.isNotEmpty) {
        return _packAnalysis(laps);
      }
    }

    // 2. Fall back to geometric closed-circuit auto-detection.
    final engine = LapTimerEngine(autoDetectLoop: true);
    for (final pt in points) {
      engine.ingest(pt);
    }
    if (engine.completedLaps.isNotEmpty) {
      return SavedLapAnalysis(
        laps: engine.completedLaps,
        bestLap: engine.bestLap,
        theoreticalBestSec: engine.theoreticalBestLapSec,
      );
    }

    return const SavedLapAnalysis();
  }

  static List<RoutePointData> _samplesToRoutePoints(
    List<TelemetrySample> samples,
  ) {
    final result = <RoutePointData>[];
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      var heading = 0.0;
      if (i > 0) {
        final prev = samples[i - 1];
        if (prev.lat != s.lat || prev.lng != s.lng) {
          heading = _bearingDeg(prev.lat, prev.lng, s.lat, s.lng);
        }
      }
      result.add(
        RoutePointData(
          seq: i,
          lat: s.lat,
          lng: s.lng,
          speedMps: s.speedMps,
          altitudeM: s.altitudeM,
          headingDeg: heading,
          accuracyM: 5.0,
          recordedAtMs: s.elapsedSec * 1000,
          latG: s.latG,
          lonG: s.lonG,
          leanDeg: s.leanDeg,
          lapIndex: s.lapIndex,
        ),
      );
    }
    return result;
  }

  static List<LapSummary> _buildSummariesFromTaggedLaps(
    List<RoutePointData> points,
  ) {
    final grouped = <int, List<(int, RoutePointData)>>{};
    for (var i = 0; i < points.length; i++) {
      final lap = points[i].lapIndex;
      if (lap == null || lap <= 0) continue;
      grouped.putIfAbsent(lap, () => []).add((i, points[i]));
    }

    final sortedKeys = grouped.keys.toList()..sort();
    final summaries = <LapSummary>[];
    for (final lapNum in sortedKeys) {
      final entries = grouped[lapNum]!;
      if (entries.length < 4) continue;
      final startMs = entries.first.$2.recordedAtMs;
      final endMs = entries.last.$2.recordedAtMs;
      final durationSec = (endMs - startMs) / 1000.0;
      if (durationSec < 10.0) continue;

      final profile = <_LapProfilePoint>[];
      var cumDist = 0.0;
      var maxSpd = 0.0;
      for (var i = 0; i < entries.length; i++) {
        final p = entries[i].$2;
        if (i > 0) {
          final prev = entries[i - 1].$2;
          cumDist += GeoMath.haversineMeters(prev.lat, prev.lng, p.lat, p.lng);
        }
        if (p.speedMps > maxSpd) maxSpd = p.speedMps;
        profile.add(
          _LapProfilePoint(
            distanceM: cumDist,
            elapsedSec: (p.recordedAtMs - startMs) / 1000.0,
            speedMps: p.speedMps,
          ),
        );
      }

      if (cumDist < 200.0) continue;
      final sectors = _computeThreeSectors(
        profile,
        totalDistM: cumDist,
        totalDurSec: durationSec,
      );
      summaries.add(
        LapSummary(
          lapNumber: lapNum,
          durationSec: durationSec,
          distanceMeters: cumDist,
          maxSpeedMps: maxSpd,
          avgSpeedMps: cumDist / durationSec,
          sectorTimesSec: sectors,
          startPointIndex: entries.first.$1,
          endPointIndex: entries.last.$1,
          startMs: startMs,
          endMs: endMs,
        ),
      );
    }
    return summaries;
  }

  static SavedLapAnalysis _packAnalysis(List<LapSummary> laps) {
    LapSummary? best;
    var s1 = double.infinity;
    var s2 = double.infinity;
    var s3 = double.infinity;
    for (final lap in laps) {
      if (best == null || lap.durationSec < best.durationSec) {
        best = lap;
      }
      if (lap.sectorTimesSec.length >= 3) {
        if (lap.sectorTimesSec[0] < s1) s1 = lap.sectorTimesSec[0];
        if (lap.sectorTimesSec[1] < s2) s2 = lap.sectorTimesSec[1];
        if (lap.sectorTimesSec[2] < s3) s3 = lap.sectorTimesSec[2];
      }
    }
    final theoretical =
        (s1.isFinite && s2.isFinite && s3.isFinite) ? (s1 + s2 + s3) : null;
    return SavedLapAnalysis(
      laps: laps,
      bestLap: best,
      theoreticalBestSec: theoretical,
    );
  }
}
