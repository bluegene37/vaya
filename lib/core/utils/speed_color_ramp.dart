// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/domain/models/drive.dart';
// Gene - Dec, 25, 2026: support imperial band labels and light-safe semantic band colors
import 'package:vaya/domain/models/enums.dart';

enum SpeedBand {
  cruise('Cruise', '< 50 km/h', '< 31 mph', VayaColors.speedCruise),
  brisk('Brisk', '50-90 km/h', '31-56 mph', VayaColors.speedBrisk),
  spirited('Spirited', '90-130 km/h', '56-81 mph', VayaColors.speedSpirited),
  peak('Peak', '130+ km/h', '81+ mph', VayaColors.speedPeak);

  const SpeedBand(
    this.label,
    this.rangeLabel,
    this.imperialRangeLabel,
    this.color,
  );
  final String label;
  final String rangeLabel;
  final String imperialRangeLabel;
  final Color color;

  String rangeLabelFor(UnitSystem unit) =>
      unit == UnitSystem.metric ? rangeLabel : imperialRangeLabel;

  Color displayColor(Brightness brightness) {
    if (brightness == Brightness.dark) return color;
    return switch (this) {
      SpeedBand.cruise => VayaSemanticColors.light.cobalt,
      SpeedBand.brisk => VayaSemanticColors.light.emerald,
      SpeedBand.spirited => VayaSemanticColors.light.warning,
      SpeedBand.peak => VayaSemanticColors.light.peak,
    };
  }
}

abstract final class SpeedColorRamp {
  static SpeedBand bandForSpeed(double speedMps) {
    final kmh = speedMps * 3.6;
    if (kmh < 50) return SpeedBand.cruise;
    if (kmh < 90) return SpeedBand.brisk;
    if (kmh < 130) return SpeedBand.spirited;
    return SpeedBand.peak;
  }

  static Color colorForSpeed(
    double speedMps, {
    Brightness brightness = Brightness.dark,
  }) =>
      bandForSpeed(speedMps).displayColor(brightness);

  /// Groups consecutive samples with the same speed band into minimal
  /// polylines so flutter_map renders long routes smoothly at 60fps.
  static List<Polyline> buildColoredPolylines(
    List<TelemetrySample> samples, {
    double strokeWidth = 5.0,
  }) {
    if (samples.length < 2) return const [];

    final polylines = <Polyline>[];
    var currentBand = bandForSpeed(samples[1].speedMps);
    var segmentPoints = <LatLng>[
      LatLng(samples[0].lat, samples[0].lng),
      LatLng(samples[1].lat, samples[1].lng),
    ];

    for (var i = 2; i < samples.length; i++) {
      final point = LatLng(samples[i].lat, samples[i].lng);
      final band = bandForSpeed(samples[i].speedMps);
      if (band == currentBand) {
        segmentPoints.add(point);
      } else {
        polylines.add(
          Polyline(
            points: segmentPoints,
            color: currentBand.color,
            strokeWidth: strokeWidth,
            strokeCap: StrokeCap.round,
            strokeJoin: StrokeJoin.round,
          ),
        );
        // Overlap by the junction point so there are no hairline gaps.
        currentBand = band;
        segmentPoints = [segmentPoints.last, point];
      }
    }

    if (segmentPoints.length >= 2) {
      polylines.add(
        Polyline(
          points: segmentPoints,
          color: currentBand.color,
          strokeWidth: strokeWidth,
          strokeCap: StrokeCap.round,
          strokeJoin: StrokeJoin.round,
        ),
      );
    }

    return polylines;
  }

  static Map<SpeedBand, double> computeZonePercentages(
    List<TelemetrySample> samples,
  ) {
    final counts = {for (final b in SpeedBand.values) b: 0};
    if (samples.isEmpty) {
      return {for (final b in SpeedBand.values) b: 0.0};
    }

    for (final s in samples) {
      final band = bandForSpeed(s.speedMps);
      counts[band] = (counts[band] ?? 0) + 1;
    }

    final total = samples.length.toDouble();
    return {
      for (final b in SpeedBand.values) b: (counts[b] ?? 0) / total,
    };
  }
}
