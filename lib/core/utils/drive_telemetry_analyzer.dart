import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:vaya/core/utils/geo_math.dart';
// Gene - Dec, 26, 2026: attach lap analysis and units formatting to DriveAnalytics
import 'package:vaya/core/utils/lap_timer_engine.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';

// Gene - Dec, 26, 2026: braking benchmark and clickable replay event pin models
@immutable
class BrakingMetric {
  const BrakingMetric({
    required this.label,
    required this.distanceMeters,
    required this.durationSec,
    required this.startElapsedSec,
    required this.endElapsedSec,
  });

  final String label;
  final double distanceMeters;
  final double durationSec;
  final double startElapsedSec;
  final double endElapsedSec;
}

enum TelemetryEventKind {
  peakSpeed,
  hardestBrake,
  hardestLaunch,
  sharpestApex,
  bestSprintStart,
}

@immutable
class TelemetryEventPin {
  const TelemetryEventPin({
    required this.kind,
    required this.label,
    required this.valueLabel,
    required this.sampleIndex,
    required this.lat,
    required this.lng,
    required this.elapsedSec,
  });

  final TelemetryEventKind kind;
  final String label;
  final String valueLabel;
  final int sampleIndex;
  final double lat;
  final double lng;
  final double elapsedSec;
}

@immutable
class SprintMetric {
  const SprintMetric({
    required this.label,
    required this.durationSec,
    required this.startElapsedSec,
    required this.endElapsedSec,
  });

  final String label;
  final double durationSec;
  final double startElapsedSec;
  final double endElapsedSec;
}

@immutable
class DistanceSplit {
  const DistanceSplit({
    required this.splitNumber,
    required this.distanceM,
    required this.durationSec,
    required this.avgSpeedMps,
    required this.maxSpeedMps,
    required this.elevationDeltaM,
  });

  final int splitNumber;
  final double distanceM;
  final double durationSec;
  final double avgSpeedMps;
  final double maxSpeedMps;
  final double elevationDeltaM;
}

// Gene - Dec, 26, 2026: extend DriveAnalytics with rolling sprints, braking, lean/G peaks, laps, and event pins
/*
@immutable
class DriveAnalytics {
  const DriveAnalytics({
    this.zeroToHundredKmh,
    this.zeroToSixtyMph,
    this.quarterMile,
    this.maxAccelG = 0,
    this.maxBrakingG = 0,
    this.harshAccelCount = 0,
    this.harshBrakeCount = 0,
    this.sharpCornerCount = 0,
    this.smoothnessScore = 100,
    this.splits = const [],
  });

  final SprintMetric? zeroToHundredKmh;
  final SprintMetric? zeroToSixtyMph;
  final SprintMetric? quarterMile;
  final double maxAccelG;
  final double maxBrakingG;
  final int harshAccelCount;
  final int harshBrakeCount;
  final int sharpCornerCount;
  final int smoothnessScore;
  final List<DistanceSplit> splits;

  int get totalHarshEvents =>
      harshAccelCount + harshBrakeCount + sharpCornerCount;
}

class _PointNode {
  const _PointNode({
    required this.lat,
    required this.lng,
    required this.speedMps,
    required this.altitudeM,
    required this.headingDeg,
    required this.tSec,
    required this.cumDistM,
    required this.hasHeading,
  });

  final double lat;
  final double lng;
  final double speedMps;
  final double altitudeM;
  final double headingDeg;
  final double tSec;
  final double cumDistM;
  final bool hasHeading;
}
*/
@immutable
class DriveAnalytics {
  const DriveAnalytics({
    this.zeroToHundredKmh,
    this.zeroToSixtyMph,
    this.hundredToTwoHundredKmh,
    this.sixtyToOneThirtyMph,
    this.eighthMile,
    this.quarterMile,
    this.brakingHundredToZero,
    this.brakingSixtyToZero,
    this.maxAccelG = 0,
    this.maxBrakingG = 0,
    this.maxLateralG = 0,
    this.maxCombinedG = 0,
    this.maxLeftLeanDeg = 0,
    this.maxRightLeanDeg = 0,
    this.harshAccelCount = 0,
    this.harshBrakeCount = 0,
    this.sharpCornerCount = 0,
    this.smoothnessScore = 100,
    this.splits = const [],
    this.laps = const [],
    this.bestLap,
    this.theoreticalBestLapSec,
    this.events = const [],
  });

  final SprintMetric? zeroToHundredKmh;
  final SprintMetric? zeroToSixtyMph;
  final SprintMetric? hundredToTwoHundredKmh;
  final SprintMetric? sixtyToOneThirtyMph;
  final SprintMetric? eighthMile;
  final SprintMetric? quarterMile;
  final BrakingMetric? brakingHundredToZero;
  final BrakingMetric? brakingSixtyToZero;
  final double maxAccelG;
  final double maxBrakingG;
  final double maxLateralG;
  final double maxCombinedG;
  final double maxLeftLeanDeg;
  final double maxRightLeanDeg;
  final int harshAccelCount;
  final int harshBrakeCount;
  final int sharpCornerCount;
  final int smoothnessScore;
  final List<DistanceSplit> splits;
  final List<LapSummary> laps;
  final LapSummary? bestLap;
  final double? theoreticalBestLapSec;
  final List<TelemetryEventPin> events;

  int get totalHarshEvents =>
      harshAccelCount + harshBrakeCount + sharpCornerCount;

  double get maxLeanDeg => math.max(maxLeftLeanDeg, maxRightLeanDeg);
}

class _PointNode {
  const _PointNode({
    required this.lat,
    required this.lng,
    required this.speedMps,
    required this.altitudeM,
    required this.headingDeg,
    required this.tSec,
    required this.cumDistM,
    required this.hasHeading,
    this.latG,
    this.lonG,
    this.leanDeg,
  });

  final double lat;
  final double lng;
  final double speedMps;
  final double altitudeM;
  final double headingDeg;
  final double tSec;
  final double cumDistM;
  final bool hasHeading;
  final double? latG;
  final double? lonG;
  final double? leanDeg;
}

// Gene - Dec, 20, 2026: compute launches, G-forces, smoothness, and splits from drive points
// Gene - Dec, 26, 2026: add rolling sprints, 1/8 mile, braking distance, lateral/combined G, lean peaks, laps, and event pins
abstract final class DriveTelemetryAnalyzer {
  static const double _gravity = 9.80665;
  static const double _launchThresholdMps = 1.5;
  static const double _hundredKmhMps = 100.0 / 3.6;
  static const double _twoHundredKmhMps = 200.0 / 3.6;
  static const double _sixtyMphMps = 60.0 * 0.44704;
  static const double _oneThirtyMphMps = 130.0 * 0.44704;
  static const double _eighthMileM = 201.168;
  static const double _quarterMileM = 402.336;

  static DriveAnalytics analyze({
    required List<RoutePointData> rawPoints,
    required List<TelemetrySample> fallbackSamples,
    required UnitSystem unit,
  }) {
    final nodes = _buildNodes(rawPoints, fallbackSamples);
    if (nodes.length < 2) return const DriveAnalytics();

    final zeroToHundred = _findBestSpeedSprint(
      nodes,
      label: '0-100 km/h',
      targetSpeedMps: _hundredKmhMps,
    );
    final zeroToSixty = _findBestSpeedSprint(
      nodes,
      label: '0-60 mph',
      targetSpeedMps: _sixtyMphMps,
    );
    final hundredToTwoHundred = _findBestRollingSprint(
      nodes,
      label: '100-200 km/h',
      startSpeedMps: _hundredKmhMps,
      targetSpeedMps: _twoHundredKmhMps,
    );
    final sixtyToOneThirty = _findBestRollingSprint(
      nodes,
      label: '60-130 mph',
      startSpeedMps: _sixtyMphMps,
      targetSpeedMps: _oneThirtyMphMps,
    );
    final eighthMile = _findBestDistanceSprint(
      nodes,
      label: '1/8 Mile',
      targetDistanceM: _eighthMileM,
    );
    final quarterMile = _findBestDistanceSprint(
      nodes,
      label: '1/4 Mile',
      targetDistanceM: _quarterMileM,
    );
    final brakingHundred = _findBestBrakingRun(
      nodes,
      label: '100-0 km/h',
      startSpeedMps: _hundredKmhMps,
    );
    final brakingSixty = _findBestBrakingRun(
      nodes,
      label: '60-0 mph',
      startSpeedMps: _sixtyMphMps,
    );

    var maxAccelG = 0.0;
    var maxBrakingG = 0.0;
    var maxLateralG = 0.0;
    var maxCombinedG = 0.0;
    var maxLeftLeanDeg = 0.0;
    var maxRightLeanDeg = 0.0;
    var harshAccelCount = 0;
    var harshBrakeCount = 0;
    var sharpCornerCount = 0;
    var lastAccelEventT = -999.0;
    var lastBrakeEventT = -999.0;
    var lastCornerEventT = -999.0;

    var peakSpeedIdx = 0;
    var peakSpeedVal = nodes.first.speedMps;
    int? hardestBrakeIdx;
    int? hardestLaunchIdx;
    int? sharpestApexIdx;

    for (var i = 0; i < nodes.length; i++) {
      final curr = nodes[i];
      if (curr.speedMps > peakSpeedVal) {
        peakSpeedVal = curr.speedMps;
        peakSpeedIdx = i;
      }

      // Track recorded IMU lean angle when present.
      final recLean = curr.leanDeg;
      if (recLean != null && recLean.isFinite) {
        if (recLean < 0 && recLean.abs() > maxLeftLeanDeg) {
          maxLeftLeanDeg = recLean.abs();
        } else if (recLean > 0 && recLean > maxRightLeanDeg) {
          maxRightLeanDeg = recLean;
        }
      }

      if (i == 0) continue;
      final prev = nodes[i - 1];
      final dt = curr.tSec - prev.tSec;

      double? lonG = curr.lonG;
      if ((lonG == null || !lonG.isFinite) && dt >= 0.5 && dt <= 5.0) {
        lonG = ((curr.speedMps - prev.speedMps) / dt) / _gravity;
      }

      if (lonG != null && lonG.isFinite && lonG.abs() <= 2.5) {
        if (lonG > maxAccelG) {
          maxAccelG = lonG;
          hardestLaunchIdx = i;
        }
        if (lonG < 0 && lonG.abs() > maxBrakingG) {
          maxBrakingG = lonG.abs();
          hardestBrakeIdx = i;
        }
        if (lonG >= 0.35 && (curr.tSec - lastAccelEventT) >= 4.0) {
          harshAccelCount++;
          lastAccelEventT = curr.tSec;
        } else if (lonG <= -0.40 && (curr.tSec - lastBrakeEventT) >= 4.0) {
          harshBrakeCount++;
          lastBrakeEventT = curr.tSec;
        }
      }

      double? signedLatG = curr.latG;
      if ((signedLatG == null || !signedLatG.isFinite) &&
          curr.hasHeading &&
          prev.hasHeading &&
          dt >= 0.5 &&
          dt <= 5.0 &&
          curr.speedMps >= (25.0 / 3.6)) {
        var dHeading = curr.headingDeg - prev.headingDeg;
        if (dHeading > 180.0) dHeading -= 360.0;
        if (dHeading < -180.0) dHeading += 360.0;
        final yawRadPerSec = (dHeading * math.pi / 180.0) / dt;
        signedLatG = (curr.speedMps * yawRadPerSec) / _gravity;
      }

      if (signedLatG != null && signedLatG.isFinite && signedLatG.abs() <= 2.5) {
        final absLat = signedLatG.abs();
        if (absLat > maxLateralG) {
          maxLateralG = absLat;
          sharpestApexIdx = i;
        }
        if (absLat >= 0.38 && (curr.tSec - lastCornerEventT) >= 4.0) {
          sharpCornerCount++;
          lastCornerEventT = curr.tSec;
        }
        if (recLean == null) {
          final estLean = math.atan(absLat) * 180.0 / math.pi;
          if (signedLatG < 0 && estLean > maxLeftLeanDeg) {
            maxLeftLeanDeg = estLean;
          } else if (signedLatG > 0 && estLean > maxRightLeanDeg) {
            maxRightLeanDeg = estLean;
          }
        }
      }

      final combined = math.sqrt(
        (lonG != null && lonG.isFinite ? lonG * lonG : 0.0) +
            (signedLatG != null && signedLatG.isFinite
                ? signedLatG * signedLatG
                : 0.0),
      );
      if (combined <= 3.0 && combined > maxCombinedG) {
        maxCombinedG = combined;
      }
    }

    final totalDistanceKm = math.max(1.0, nodes.last.cumDistM / 1000.0);
    final totalHarsh = harshAccelCount + harshBrakeCount + sharpCornerCount;
    final penalty = (totalHarsh / totalDistanceKm) * 12.0;
    final smoothnessScore = (100.0 - penalty).round().clamp(0, 100);

    final splitLengthM = unit == UnitSystem.metric ? 1000.0 : 1609.344;
    final splits = _computeSplits(nodes, splitLengthM);
    final lapAnalysis = LapTimerEngine.analyzeSavedDrive(
      rawPoints: rawPoints,
      fallbackSamples: fallbackSamples,
    );

    final events = _buildEventPins(
      nodes: nodes,
      fallbackSamples: fallbackSamples,
      unit: unit,
      peakSpeedIdx: peakSpeedIdx,
      hardestBrakeIdx: maxBrakingG >= 0.30 ? hardestBrakeIdx : null,
      maxBrakingG: maxBrakingG,
      hardestLaunchIdx: maxAccelG >= 0.28 ? hardestLaunchIdx : null,
      maxAccelG: maxAccelG,
      sharpestApexIdx: maxLateralG >= 0.35 ? sharpestApexIdx : null,
      maxLateralG: maxLateralG,
      bestSprint: unit == UnitSystem.metric ? zeroToHundred : zeroToSixty,
    );

    return DriveAnalytics(
      zeroToHundredKmh: zeroToHundred,
      zeroToSixtyMph: zeroToSixty,
      hundredToTwoHundredKmh: hundredToTwoHundred,
      sixtyToOneThirtyMph: sixtyToOneThirty,
      eighthMile: eighthMile,
      quarterMile: quarterMile,
      brakingHundredToZero: brakingHundred,
      brakingSixtyToZero: brakingSixty,
      maxAccelG: maxAccelG,
      maxBrakingG: maxBrakingG,
      maxLateralG: maxLateralG,
      maxCombinedG: maxCombinedG,
      maxLeftLeanDeg: maxLeftLeanDeg,
      maxRightLeanDeg: maxRightLeanDeg,
      harshAccelCount: harshAccelCount,
      harshBrakeCount: harshBrakeCount,
      sharpCornerCount: sharpCornerCount,
      smoothnessScore: smoothnessScore,
      splits: splits,
      laps: lapAnalysis.laps,
      bestLap: lapAnalysis.bestLap,
      theoreticalBestLapSec: lapAnalysis.theoreticalBestSec,
      events: events,
    );
  }

  static int _mapNodeToSampleIndex(
    _PointNode node,
    int nodeIndex,
    List<TelemetrySample> fallbackSamples,
  ) {
    if (fallbackSamples.isEmpty) return nodeIndex;
    var bestIdx = 0;
    var bestDiff = double.infinity;
    for (var i = 0; i < fallbackSamples.length; i++) {
      final diff = (fallbackSamples[i].elapsedSec - node.tSec).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  static List<TelemetryEventPin> _buildEventPins({
    required List<_PointNode> nodes,
    required List<TelemetrySample> fallbackSamples,
    required UnitSystem unit,
    required int peakSpeedIdx,
    required int? hardestBrakeIdx,
    required double maxBrakingG,
    required int? hardestLaunchIdx,
    required double maxAccelG,
    required int? sharpestApexIdx,
    required double maxLateralG,
    required SprintMetric? bestSprint,
  }) {
    final pins = <TelemetryEventPin>[];

    final peakNode = nodes[peakSpeedIdx];
    pins.add(
      TelemetryEventPin(
        kind: TelemetryEventKind.peakSpeed,
        label: 'Peak Speed',
        valueLabel: UnitsFormatter.formatSpeed(peakNode.speedMps, unit),
        sampleIndex:
            _mapNodeToSampleIndex(peakNode, peakSpeedIdx, fallbackSamples),
        lat: peakNode.lat,
        lng: peakNode.lng,
        elapsedSec: peakNode.tSec,
      ),
    );

    if (hardestBrakeIdx != null) {
      final node = nodes[hardestBrakeIdx];
      pins.add(
        TelemetryEventPin(
          kind: TelemetryEventKind.hardestBrake,
          label: 'Hardest Brake',
          valueLabel: '-${UnitsFormatter.formatGForce(maxBrakingG)}',
          sampleIndex:
              _mapNodeToSampleIndex(node, hardestBrakeIdx, fallbackSamples),
          lat: node.lat,
          lng: node.lng,
          elapsedSec: node.tSec,
        ),
      );
    }

    if (hardestLaunchIdx != null) {
      final node = nodes[hardestLaunchIdx];
      pins.add(
        TelemetryEventPin(
          kind: TelemetryEventKind.hardestLaunch,
          label: 'Hardest Pull',
          valueLabel: '+${UnitsFormatter.formatGForce(maxAccelG)}',
          sampleIndex:
              _mapNodeToSampleIndex(node, hardestLaunchIdx, fallbackSamples),
          lat: node.lat,
          lng: node.lng,
          elapsedSec: node.tSec,
        ),
      );
    }

    if (sharpestApexIdx != null) {
      final node = nodes[sharpestApexIdx];
      pins.add(
        TelemetryEventPin(
          kind: TelemetryEventKind.sharpestApex,
          label: 'Peak Apex',
          valueLabel: UnitsFormatter.formatGForce(maxLateralG),
          sampleIndex:
              _mapNodeToSampleIndex(node, sharpestApexIdx, fallbackSamples),
          lat: node.lat,
          lng: node.lng,
          elapsedSec: node.tSec,
        ),
      );
    }

    if (bestSprint != null) {
      var closestIdx = 0;
      var bestDiff = double.infinity;
      for (var i = 0; i < nodes.length; i++) {
        final diff = (nodes[i].tSec - bestSprint.startElapsedSec).abs();
        if (diff < bestDiff) {
          bestDiff = diff;
          closestIdx = i;
        }
      }
      final node = nodes[closestIdx];
      pins.add(
        TelemetryEventPin(
          kind: TelemetryEventKind.bestSprintStart,
          label: bestSprint.label,
          valueLabel: '${bestSprint.durationSec.toStringAsFixed(1)}s',
          sampleIndex:
              _mapNodeToSampleIndex(node, closestIdx, fallbackSamples),
          lat: node.lat,
          lng: node.lng,
          elapsedSec: node.tSec,
        ),
      );
    }

    return pins;
  }

  static SprintMetric? _findBestRollingSprint(
    List<_PointNode> nodes, {
    required String label,
    required double startSpeedMps,
    required double targetSpeedMps,
  }) {
    SprintMetric? best;
    double? startT;

    for (var i = 1; i < nodes.length; i++) {
      final prev = nodes[i - 1];
      final curr = nodes[i];

      if (prev.speedMps <= startSpeedMps && curr.speedMps > startSpeedMps) {
        startT = _interpolateTime(
          prev.tSec,
          prev.speedMps,
          curr.tSec,
          curr.speedMps,
          startSpeedMps,
        );
      } else if (curr.speedMps < startSpeedMps * 0.92) {
        startT = null;
      }

      if (startT != null &&
          prev.speedMps < targetSpeedMps &&
          curr.speedMps >= targetSpeedMps) {
        final endT = _interpolateTime(
          prev.tSec,
          prev.speedMps,
          curr.tSec,
          curr.speedMps,
          targetSpeedMps,
        );
        final duration = endT - startT;
        if (duration > 1.5 && duration < 90.0) {
          if (best == null || duration < best.durationSec) {
            best = SprintMetric(
              label: label,
              durationSec: duration,
              startElapsedSec: startT,
              endElapsedSec: endT,
            );
          }
        }
        startT = null;
      }
    }
    return best;
  }

  static BrakingMetric? _findBestBrakingRun(
    List<_PointNode> nodes, {
    required String label,
    required double startSpeedMps,
  }) {
    BrakingMetric? best;
    double? brakeStartT;
    double? brakeStartDist;

    for (var i = 1; i < nodes.length; i++) {
      final prev = nodes[i - 1];
      final curr = nodes[i];

      // Trigger when descending across startSpeedMps.
      if (prev.speedMps >= startSpeedMps && curr.speedMps < startSpeedMps) {
        brakeStartT = _interpolateTime(
          prev.tSec,
          prev.speedMps,
          curr.tSec,
          curr.speedMps,
          startSpeedMps,
        );
        final dt = curr.tSec - prev.tSec;
        final frac = dt > 0
            ? ((brakeStartT - prev.tSec) / dt).clamp(0.0, 1.0)
            : 0.0;
        brakeStartDist = prev.cumDistM + (curr.cumDistM - prev.cumDistM) * frac;
      } else if (curr.speedMps > prev.speedMps + 2.0) {
        // Re-accelerated significantly, cancel braking window.
        brakeStartT = null;
        brakeStartDist = null;
      }

      if (brakeStartT != null &&
          brakeStartDist != null &&
          curr.speedMps <= _launchThresholdMps) {
        final endT = _interpolateTime(
          prev.tSec,
          prev.speedMps,
          curr.tSec,
          curr.speedMps,
          _launchThresholdMps,
        );
        final dt = curr.tSec - prev.tSec;
        final frac = dt > 0 ? ((endT - prev.tSec) / dt).clamp(0.0, 1.0) : 1.0;
        final endDist = prev.cumDistM + (curr.cumDistM - prev.cumDistM) * frac;
        final distance = endDist - brakeStartDist;
        final duration = endT - brakeStartT;
        if (duration >= 1.2 &&
            duration <= 18.0 &&
            distance >= 12.0 &&
            distance <= 450.0) {
          if (best == null || distance < best.distanceMeters) {
            best = BrakingMetric(
              label: label,
              distanceMeters: distance,
              durationSec: duration,
              startElapsedSec: brakeStartT,
              endElapsedSec: endT,
            );
          }
        }
        brakeStartT = null;
        brakeStartDist = null;
      }
    }
    return best;
  }

  /*
  static DriveAnalytics analyze({
    required List<RoutePointData> rawPoints,
    required List<TelemetrySample> fallbackSamples,
    required UnitSystem unit,
  }) {
    final nodes = _buildNodes(rawPoints, fallbackSamples);
    if (nodes.length < 2) return const DriveAnalytics();

    final zeroToHundred = _findBestSpeedSprint(
      nodes,
      label: '0-100 km/h',
      targetSpeedMps: _hundredKmhMps,
    );
    final zeroToSixty = _findBestSpeedSprint(
      nodes,
      label: '0-60 mph',
      targetSpeedMps: _sixtyMphMps,
    );
    final quarterMile = _findBestDistanceSprint(
      nodes,
      label: '1/4 Mile',
      targetDistanceM: _quarterMileM,
    );

    var maxAccelG = 0.0;
    var maxBrakingG = 0.0;
    var harshAccelCount = 0;
    var harshBrakeCount = 0;
    var sharpCornerCount = 0;
    var lastAccelEventT = -999.0;
    var lastBrakeEventT = -999.0;
    var lastCornerEventT = -999.0;

    for (var i = 1; i < nodes.length; i++) {
      final prev = nodes[i - 1];
      final curr = nodes[i];
      final dt = curr.tSec - prev.tSec;
      if (dt < 0.5 || dt > 5.0) continue;

      final accelG = ((curr.speedMps - prev.speedMps) / dt) / _gravity;
      if (accelG.abs() <= 2.5) {
        if (accelG > maxAccelG) maxAccelG = accelG;
        if (accelG < 0 && accelG.abs() > maxBrakingG) {
          maxBrakingG = accelG.abs();
        }
        if (accelG >= 0.35 && (curr.tSec - lastAccelEventT) >= 4.0) {
          harshAccelCount++;
          lastAccelEventT = curr.tSec;
        } else if (accelG <= -0.40 && (curr.tSec - lastBrakeEventT) >= 4.0) {
          harshBrakeCount++;
          lastBrakeEventT = curr.tSec;
        }
      }

      if (curr.hasHeading && prev.hasHeading && curr.speedMps >= (25.0 / 3.6)) {
        var dHeading = (curr.headingDeg - prev.headingDeg).abs();
        if (dHeading > 180.0) dHeading = 360.0 - dHeading;
        final yawRadPerSec = (dHeading * math.pi / 180.0) / dt;
        final lateralG = (curr.speedMps * yawRadPerSec) / _gravity;
        if (lateralG <= 2.5 &&
            lateralG >= 0.38 &&
            (curr.tSec - lastCornerEventT) >= 4.0) {
          sharpCornerCount++;
          lastCornerEventT = curr.tSec;
        }
      }
    }

    final totalDistanceKm = math.max(1.0, nodes.last.cumDistM / 1000.0);
    final totalHarsh = harshAccelCount + harshBrakeCount + sharpCornerCount;
    final penalty = (totalHarsh / totalDistanceKm) * 12.0;
    final smoothnessScore = (100.0 - penalty).round().clamp(0, 100);

    final splitLengthM = unit == UnitSystem.metric ? 1000.0 : 1609.344;
    final splits = _computeSplits(nodes, splitLengthM);

    return DriveAnalytics(
      zeroToHundredKmh: zeroToHundred,
      zeroToSixtyMph: zeroToSixty,
      quarterMile: quarterMile,
      maxAccelG: maxAccelG,
      maxBrakingG: maxBrakingG,
      harshAccelCount: harshAccelCount,
      harshBrakeCount: harshBrakeCount,
      sharpCornerCount: sharpCornerCount,
      smoothnessScore: smoothnessScore,
      splits: splits,
    );
  }
  */

  static List<_PointNode> _buildNodes(
    List<RoutePointData> rawPoints,
    List<TelemetrySample> fallbackSamples,
  ) {
    final nodes = <_PointNode>[];
    if (rawPoints.length >= 2) {
      final t0 = rawPoints.first.recordedAtMs;
      var cumDist = 0.0;
      for (var i = 0; i < rawPoints.length; i++) {
        final p = rawPoints[i];
        if (i > 0) {
          cumDist += GeoMath.haversineMeters(
            rawPoints[i - 1].lat,
            rawPoints[i - 1].lng,
            p.lat,
            p.lng,
          );
        }
        nodes.add(
          _PointNode(
            lat: p.lat,
            lng: p.lng,
            speedMps: math.max(0.0, p.speedMps),
            altitudeM: p.altitudeM,
            headingDeg: p.headingDeg,
            tSec: math.max(0.0, (p.recordedAtMs - t0) / 1000.0),
            cumDistM: cumDist,
            hasHeading: p.headingDeg >= 0,
            latG: p.latG,
            lonG: p.lonG,
            leanDeg: p.leanDeg,
          ),
        );
      }
      return nodes;
    }

    for (var i = 0; i < fallbackSamples.length; i++) {
      final s = fallbackSamples[i];
      var heading = 0.0;
      var hasHeading = false;
      if (i > 0) {
        final prev = fallbackSamples[i - 1];
        if (prev.lat != s.lat || prev.lng != s.lng) {
          heading = _bearingDeg(prev.lat, prev.lng, s.lat, s.lng);
          hasHeading = true;
        }
      }
      nodes.add(
        _PointNode(
          lat: s.lat,
          lng: s.lng,
          speedMps: math.max(0.0, s.speedMps),
          altitudeM: s.altitudeM,
          headingDeg: heading,
          tSec: s.elapsedSec.toDouble(),
          cumDistM: s.distanceFromStartM,
          hasHeading: hasHeading,
          latG: s.latG,
          lonG: s.lonG,
          leanDeg: s.leanDeg,
        ),
      );
    }
    return nodes;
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

  static double _interpolateTime(
    double t1,
    double v1,
    double t2,
    double v2,
    double target,
  ) {
    final dv = v2 - v1;
    if (dv.abs() < 1e-6) return t2;
    final frac = ((target - v1) / dv).clamp(0.0, 1.0);
    return t1 + (t2 - t1) * frac;
  }

  static SprintMetric? _findBestSpeedSprint(
    List<_PointNode> nodes, {
    required String label,
    required double targetSpeedMps,
  }) {
    SprintMetric? best;
    double? launchT;

    for (var i = 1; i < nodes.length; i++) {
      final prev = nodes[i - 1];
      final curr = nodes[i];

      if (prev.speedMps <= _launchThresholdMps &&
          curr.speedMps > _launchThresholdMps) {
        launchT = _interpolateTime(
          prev.tSec,
          prev.speedMps,
          curr.tSec,
          curr.speedMps,
          _launchThresholdMps,
        );
      } else if (curr.speedMps <= _launchThresholdMps) {
        launchT = null;
      }

      if (launchT != null &&
          prev.speedMps < targetSpeedMps &&
          curr.speedMps >= targetSpeedMps) {
        final endT = _interpolateTime(
          prev.tSec,
          prev.speedMps,
          curr.tSec,
          curr.speedMps,
          targetSpeedMps,
        );
        final duration = endT - launchT;
        if (duration > 1.5 && duration < 60.0) {
          if (best == null || duration < best.durationSec) {
            best = SprintMetric(
              label: label,
              durationSec: duration,
              startElapsedSec: launchT,
              endElapsedSec: endT,
            );
          }
        }
        launchT = null;
      }
    }

    return best;
  }

  static SprintMetric? _findBestDistanceSprint(
    List<_PointNode> nodes, {
    required String label,
    required double targetDistanceM,
  }) {
    SprintMetric? best;
    double? launchT;
    double? launchDistM;

    for (var i = 1; i < nodes.length; i++) {
      final prev = nodes[i - 1];
      final curr = nodes[i];

      if (prev.speedMps <= _launchThresholdMps &&
          curr.speedMps > _launchThresholdMps) {
        launchT = _interpolateTime(
          prev.tSec,
          prev.speedMps,
          curr.tSec,
          curr.speedMps,
          _launchThresholdMps,
        );
        final frac = (curr.tSec - prev.tSec) > 0
            ? ((launchT - prev.tSec) / (curr.tSec - prev.tSec)).clamp(0.0, 1.0)
            : 0.0;
        launchDistM = prev.cumDistM + (curr.cumDistM - prev.cumDistM) * frac;
      } else if (curr.speedMps <= _launchThresholdMps) {
        launchT = null;
        launchDistM = null;
      }

      if (launchT != null && launchDistM != null) {
        final prevRun = prev.cumDistM - launchDistM;
        final currRun = curr.cumDistM - launchDistM;
        if (currRun >= targetDistanceM) {
          final segDist = currRun - prevRun;
          final frac = segDist > 0
              ? ((targetDistanceM - prevRun) / segDist).clamp(0.0, 1.0)
              : 1.0;
          final endT = prev.tSec + (curr.tSec - prev.tSec) * frac;
          final duration = endT - launchT;
          if (duration > 1.5 && duration < 60.0) {
            if (best == null || duration < best.durationSec) {
              best = SprintMetric(
                label: label,
                durationSec: duration,
                startElapsedSec: launchT,
                endElapsedSec: endT,
              );
            }
          }
          launchT = null;
          launchDistM = null;
        }
      }
    }

    return best;
  }

  static List<DistanceSplit> _computeSplits(
    List<_PointNode> nodes,
    double splitLengthM,
  ) {
    final splits = <DistanceSplit>[];
    if (nodes.length < 2) return splits;

    var splitStartDist = nodes.first.cumDistM;
    var splitStartTime = nodes.first.tSec;
    var splitStartAlt = nodes.first.altitudeM;
    var splitMaxSpeed = nodes.first.speedMps;
    var splitNumber = 1;

    for (var i = 1; i < nodes.length; i++) {
      final node = nodes[i];
      if (node.speedMps > splitMaxSpeed) splitMaxSpeed = node.speedMps;
      final covered = node.cumDistM - splitStartDist;
      if (covered >= splitLengthM) {
        final dt = math.max(0.1, node.tSec - splitStartTime);
        splits.add(
          DistanceSplit(
            splitNumber: splitNumber++,
            distanceM: covered,
            durationSec: dt,
            avgSpeedMps: covered / dt,
            maxSpeedMps: splitMaxSpeed,
            elevationDeltaM: node.altitudeM - splitStartAlt,
          ),
        );
        splitStartDist = node.cumDistM;
        splitStartTime = node.tSec;
        splitStartAlt = node.altitudeM;
        splitMaxSpeed = node.speedMps;
      }
    }

    final remaining = nodes.last.cumDistM - splitStartDist;
    if (remaining >= 200.0) {
      final dt = math.max(0.1, nodes.last.tSec - splitStartTime);
      splits.add(
        DistanceSplit(
          splitNumber: splitNumber,
          distanceM: remaining,
          durationSec: dt,
          avgSpeedMps: remaining / dt,
          maxSpeedMps: splitMaxSpeed,
          elevationDeltaM: nodes.last.altitudeM - splitStartAlt,
        ),
      );
    }

    return splits;
  }
}
