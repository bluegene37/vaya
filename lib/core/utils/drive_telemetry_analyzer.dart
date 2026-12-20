import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:vaya/core/utils/geo_math.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';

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

// Gene - Dec, 20, 2026: compute launches, G-forces, smoothness, and splits from drive points
abstract final class DriveTelemetryAnalyzer {
  static const double _gravity = 9.80665;
  static const double _launchThresholdMps = 1.5;
  static const double _hundredKmhMps = 100.0 / 3.6;
  static const double _sixtyMphMps = 60.0 * 0.44704;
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
