import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:vaya/core/utils/drive_telemetry_analyzer.dart';
import 'package:vaya/core/utils/geo_math.dart';
import 'package:vaya/core/utils/lap_timer_engine.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';

// Gene - Dec, 26, 2026: distance-aligned ghost telemetry comparator for drives and track laps
@immutable
class ComparisonPoint {
  const ComparisonPoint({
    required this.distanceM,
    required this.primaryElapsedSec,
    required this.ghostElapsedSec,
    required this.timeDeltaSec,
    required this.primarySpeedMps,
    required this.ghostSpeedMps,
    required this.speedDeltaMps,
    required this.primaryLat,
    required this.primaryLng,
    required this.ghostLat,
    required this.ghostLng,
    required this.primaryAltM,
    required this.ghostAltM,
    this.primaryLatG,
    this.ghostLatG,
    this.primaryLeanDeg,
    this.ghostLeanDeg,
  });

  final double distanceM;
  final double primaryElapsedSec;
  final double ghostElapsedSec;
  /// Negative when primary is faster/ahead of ghost; positive when behind.
  final double timeDeltaSec;
  final double primarySpeedMps;
  final double ghostSpeedMps;
  /// Positive when primary is moving faster at this distance.
  final double speedDeltaMps;
  final double primaryLat;
  final double primaryLng;
  final double ghostLat;
  final double ghostLng;
  final double primaryAltM;
  final double ghostAltM;
  final double? primaryLatG;
  final double? ghostLatG;
  final double? primaryLeanDeg;
  final double? ghostLeanDeg;
}

@immutable
class DriveComparisonResult {
  const DriveComparisonResult({
    this.points = const [],
    this.comparedDistanceMeters = 0,
    this.finalTimeDeltaSec = 0,
    this.bestLeadSec = 0,
    this.worstDeficitSec = 0,
    this.primaryMaxSpeedMps = 0,
    this.ghostMaxSpeedMps = 0,
    this.primaryAvgSpeedMps = 0,
    this.ghostAvgSpeedMps = 0,
    this.primaryDurationSec = 0,
    this.ghostDurationSec = 0,
    this.primaryAnalytics = const DriveAnalytics(),
    this.ghostAnalytics = const DriveAnalytics(),
  });

  final List<ComparisonPoint> points;
  final double comparedDistanceMeters;
  final double finalTimeDeltaSec;
  final double bestLeadSec;
  final double worstDeficitSec;
  final double primaryMaxSpeedMps;
  final double ghostMaxSpeedMps;
  final double primaryAvgSpeedMps;
  final double ghostAvgSpeedMps;
  final double primaryDurationSec;
  final double ghostDurationSec;
  final DriveAnalytics primaryAnalytics;
  final DriveAnalytics ghostAnalytics;
}

class _AlignedTraceNode {
  const _AlignedTraceNode({
    required this.distanceM,
    required this.elapsedSec,
    required this.speedMps,
    required this.lat,
    required this.lng,
    required this.altM,
    this.latG,
    this.leanDeg,
  });

  final double distanceM;
  final double elapsedSec;
  final double speedMps;
  final double lat;
  final double lng;
  final double altM;
  final double? latG;
  final double? leanDeg;
}

abstract final class DriveComparisonAnalyzer {
  static DriveComparisonResult compareSamples({
    required List<TelemetrySample> primarySamples,
    required List<TelemetrySample> ghostSamples,
    required UnitSystem unit,
    int sampleCount = 160,
  }) {
    final pNodes = _fromSamples(primarySamples);
    final gNodes = _fromSamples(ghostSamples);
    return _compareNodes(
      primaryNodes: pNodes,
      ghostNodes: gNodes,
      primaryAnalytics: DriveTelemetryAnalyzer.analyze(
        rawPoints: const [],
        fallbackSamples: primarySamples,
        unit: unit,
      ),
      ghostAnalytics: DriveTelemetryAnalyzer.analyze(
        rawPoints: const [],
        fallbackSamples: ghostSamples,
        unit: unit,
      ),
      sampleCount: sampleCount,
    );
  }

  static DriveComparisonResult compareRawPoints({
    required List<RoutePointData> primaryPoints,
    required List<RoutePointData> ghostPoints,
    required UnitSystem unit,
    int sampleCount = 160,
  }) {
    final pNodes = _fromRawPoints(primaryPoints);
    final gNodes = _fromRawPoints(ghostPoints);
    return _compareNodes(
      primaryNodes: pNodes,
      ghostNodes: gNodes,
      primaryAnalytics: DriveTelemetryAnalyzer.analyze(
        rawPoints: primaryPoints,
        fallbackSamples: const [],
        unit: unit,
      ),
      ghostAnalytics: DriveTelemetryAnalyzer.analyze(
        rawPoints: ghostPoints,
        fallbackSamples: const [],
        unit: unit,
      ),
      sampleCount: sampleCount,
    );
  }

  static DriveComparisonResult compareLaps({
    List<RoutePointData> rawPoints = const [],
    List<TelemetrySample> fallbackSamples = const [],
    required LapSummary primaryLap,
    required LapSummary ghostLap,
    required UnitSystem unit,
    int sampleCount = 140,
  }) {
    if (rawPoints.length >= 2) {
      final pSlice = _sliceRawLap(rawPoints, primaryLap);
      final gSlice = _sliceRawLap(rawPoints, ghostLap);
      return compareRawPoints(
        primaryPoints: pSlice,
        ghostPoints: gSlice,
        unit: unit,
        sampleCount: sampleCount,
      );
    }
    final pSlice = _sliceSampleLap(fallbackSamples, primaryLap);
    final gSlice = _sliceSampleLap(fallbackSamples, ghostLap);
    return compareSamples(
      primarySamples: pSlice,
      ghostSamples: gSlice,
      unit: unit,
      sampleCount: sampleCount,
    );
  }

  static List<RoutePointData> _sliceRawLap(
    List<RoutePointData> all,
    LapSummary lap,
  ) {
    final start = lap.startPointIndex.clamp(0, all.length - 1);
    final end = lap.endPointIndex.clamp(start, all.length - 1);
    if (end <= start) return const [];
    return all.sublist(start, end + 1);
  }

  static List<TelemetrySample> _sliceSampleLap(
    List<TelemetrySample> all,
    LapSummary lap,
  ) {
    final start = lap.startPointIndex.clamp(0, all.length - 1);
    final end = lap.endPointIndex.clamp(start, all.length - 1);
    if (end <= start) return const [];
    final slice = all.sublist(start, end + 1);
    final baseDist = slice.first.distanceFromStartM;
    final baseSec = slice.first.elapsedSec;
    return [
      for (final s in slice)
        TelemetrySample(
          lat: s.lat,
          lng: s.lng,
          speedMps: s.speedMps,
          altitudeM: s.altitudeM,
          distanceFromStartM: math.max(0.0, s.distanceFromStartM - baseDist),
          elapsedSec: math.max(0, s.elapsedSec - baseSec),
          latG: s.latG,
          lonG: s.lonG,
          leanDeg: s.leanDeg,
          lapIndex: s.lapIndex,
        ),
    ];
  }

  static List<_AlignedTraceNode> _fromSamples(List<TelemetrySample> samples) {
    if (samples.length < 2) return const [];
    final baseDist = samples.first.distanceFromStartM;
    final baseSec = samples.first.elapsedSec;
    return [
      for (final s in samples)
        _AlignedTraceNode(
          distanceM: math.max(0.0, s.distanceFromStartM - baseDist),
          elapsedSec: math.max(0.0, (s.elapsedSec - baseSec).toDouble()),
          speedMps: math.max(0.0, s.speedMps),
          lat: s.lat,
          lng: s.lng,
          altM: s.altitudeM,
          latG: s.latG,
          leanDeg: s.leanDeg,
        ),
    ];
  }

  static List<_AlignedTraceNode> _fromRawPoints(List<RoutePointData> points) {
    if (points.length < 2) return const [];
    final baseMs = points.first.recordedAtMs;
    var cumDist = 0.0;
    final out = <_AlignedTraceNode>[];
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      if (i > 0) {
        cumDist += GeoMath.haversineMeters(
          points[i - 1].lat,
          points[i - 1].lng,
          p.lat,
          p.lng,
        );
      }
      out.add(
        _AlignedTraceNode(
          distanceM: cumDist,
          elapsedSec: math.max(0.0, (p.recordedAtMs - baseMs) / 1000.0),
          speedMps: math.max(0.0, p.speedMps),
          lat: p.lat,
          lng: p.lng,
          altM: p.altitudeM,
          latG: p.latG,
          leanDeg: p.leanDeg,
        ),
      );
    }
    return out;
  }

  static DriveComparisonResult _compareNodes({
    required List<_AlignedTraceNode> primaryNodes,
    required List<_AlignedTraceNode> ghostNodes,
    required DriveAnalytics primaryAnalytics,
    required DriveAnalytics ghostAnalytics,
    required int sampleCount,
  }) {
    if (primaryNodes.length < 2 || ghostNodes.length < 2) {
      return DriveComparisonResult(
        primaryAnalytics: primaryAnalytics,
        ghostAnalytics: ghostAnalytics,
      );
    }

    final pDist = primaryNodes.last.distanceM;
    final gDist = ghostNodes.last.distanceM;
    final maxDist = math.min(pDist, gDist);
    if (maxDist <= 1.0) {
      return DriveComparisonResult(
        primaryAnalytics: primaryAnalytics,
        ghostAnalytics: ghostAnalytics,
      );
    }

    final count = math.max(2, sampleCount);
    final aligned = <ComparisonPoint>[];
    var bestLead = 0.0;
    var worstDeficit = 0.0;

    for (var i = 0; i < count; i++) {
      final d = maxDist * (i / (count - 1));
      final p = _interpolateAtDistance(primaryNodes, d);
      final g = _interpolateAtDistance(ghostNodes, d);
      final timeDelta = p.elapsedSec - g.elapsedSec;
      if (timeDelta < bestLead) bestLead = timeDelta;
      if (timeDelta > worstDeficit) worstDeficit = timeDelta;
      aligned.add(
        ComparisonPoint(
          distanceM: d,
          primaryElapsedSec: p.elapsedSec,
          ghostElapsedSec: g.elapsedSec,
          timeDeltaSec: timeDelta,
          primarySpeedMps: p.speedMps,
          ghostSpeedMps: g.speedMps,
          speedDeltaMps: p.speedMps - g.speedMps,
          primaryLat: p.lat,
          primaryLng: p.lng,
          ghostLat: g.lat,
          ghostLng: g.lng,
          primaryAltM: p.altM,
          ghostAltM: g.altM,
          primaryLatG: p.latG,
          ghostLatG: g.latG,
          primaryLeanDeg: p.leanDeg,
          ghostLeanDeg: g.leanDeg,
        ),
      );
    }

    var pMax = 0.0;
    for (final n in primaryNodes) {
      if (n.speedMps > pMax) pMax = n.speedMps;
    }
    var gMax = 0.0;
    for (final n in ghostNodes) {
      if (n.speedMps > gMax) gMax = n.speedMps;
    }

    final pDur = primaryNodes.last.elapsedSec;
    final gDur = ghostNodes.last.elapsedSec;

    return DriveComparisonResult(
      points: aligned,
      comparedDistanceMeters: maxDist,
      finalTimeDeltaSec: aligned.last.timeDeltaSec,
      bestLeadSec: bestLead,
      worstDeficitSec: worstDeficit,
      primaryMaxSpeedMps: pMax,
      ghostMaxSpeedMps: gMax,
      primaryAvgSpeedMps: pDur > 0 ? pDist / pDur : 0.0,
      ghostAvgSpeedMps: gDur > 0 ? gDist / gDur : 0.0,
      primaryDurationSec: pDur,
      ghostDurationSec: gDur,
      primaryAnalytics: primaryAnalytics,
      ghostAnalytics: ghostAnalytics,
    );
  }

  static _AlignedTraceNode _interpolateAtDistance(
    List<_AlignedTraceNode> nodes,
    double targetDistM,
  ) {
    if (targetDistM <= nodes.first.distanceM) return nodes.first;
    if (targetDistM >= nodes.last.distanceM) return nodes.last;

    var low = 0;
    var high = nodes.length - 1;
    while (low + 1 < high) {
      final mid = (low + high) >> 1;
      if (nodes[mid].distanceM <= targetDistM) {
        low = mid;
      } else {
        high = mid;
      }
    }

    final a = nodes[low];
    final b = nodes[high];
    final span = b.distanceM - a.distanceM;
    final t = span <= 1e-6 ? 0.0 : ((targetDistM - a.distanceM) / span).clamp(0.0, 1.0);

    double? lerpNullable(double? x, double? y) {
      if (x == null && y == null) return null;
      if (x == null) return y;
      if (y == null) return x;
      return x + (y - x) * t;
    }

    return _AlignedTraceNode(
      distanceM: targetDistM,
      elapsedSec: a.elapsedSec + (b.elapsedSec - a.elapsedSec) * t,
      speedMps: a.speedMps + (b.speedMps - a.speedMps) * t,
      lat: a.lat + (b.lat - a.lat) * t,
      lng: a.lng + (b.lng - a.lng) * t,
      altM: a.altM + (b.altM - a.altM) * t,
      latG: lerpNullable(a.latG, b.latG),
      leanDeg: lerpNullable(a.leanDeg, b.leanDeg),
    );
  }
}
