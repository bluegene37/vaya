import 'dart:collection';
import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import 'package:vaya/domain/models/drive.dart';
// Gene - Dec, 26, 2026: import enums for GPX drive import defaults
import 'package:vaya/domain/models/enums.dart';
import 'package:xml/xml.dart';

// Gene - Dec, 26, 2026: result wrapper for GPX 1.1 drive import
class ImportedGpxResult {
  const ImportedGpxResult({
    required this.drive,
    required this.rawPoints,
  });

  final DriveRecord drive;
  final List<RoutePointData> rawPoints;
}

class GpsFilterResult {
  const GpsFilterResult({
    required this.accepted,
    required this.smoothedSpeedMps,
    required this.distanceDeltaM,
    required this.sustainedPeakMps,
  });

  final bool accepted;
  final double smoothedSpeedMps;
  final double distanceDeltaM;
  final double sustainedPeakMps;
}

class GpsNoiseFilter {
  GpsNoiseFilter({
    this.maxAccuracyMeters = 35.0,
    this.maxPlausibleSpeedMps = 115.0,
    this.maxAccelerationMps2 = 28.0,
  });

  final double maxAccuracyMeters;
  final double maxPlausibleSpeedMps;
  final double maxAccelerationMps2;

  RoutePointData? _previousAccepted;
  double? _previousValidSpeedMps;
  double _sustainedPeakMps = 0;
  final Queue<double> _recentSpeeds = Queue<double>();

  double get sustainedPeakMps => _sustainedPeakMps;

  void seedPeak(double peakMps) {
    if (peakMps > _sustainedPeakMps) {
      _sustainedPeakMps = peakMps;
    }
  }

  /// Clears continuity across a pause so the straight-line jump on resume
  /// is not added to distance or rejected as a teleport.
  void breakSegment() {
    _previousAccepted = null;
    _previousValidSpeedMps = null;
    _recentSpeeds.clear();
  }

  void reset() {
    breakSegment();
    _sustainedPeakMps = 0;
  }

  // Gene - Dec, 23, 2026: reject NaN/null-island fixes and fall back when reported speed is stuck at 0
  GpsFilterResult ingest(RoutePointData point) {
    final invalidCoords = !point.lat.isFinite ||
        !point.lng.isFinite ||
        point.lat.abs() > 90.0 ||
        point.lng.abs() > 180.0 ||
        (point.lat == 0.0 && point.lng == 0.0);
    if (invalidCoords ||
        !point.accuracyM.isFinite ||
        point.accuracyM > maxAccuracyMeters ||
        point.accuracyM < 0) {
      return GpsFilterResult(
        accepted: false,
        smoothedSpeedMps: _currentSmoothedSpeed(),
        distanceDeltaM: 0,
        sustainedPeakMps: _sustainedPeakMps,
      );
    }

    final reportedSpeedValid = point.speedMps.isFinite && point.speedMps >= 0;

    final prev = _previousAccepted;
    if (prev == null) {
      final rawSpeed = reportedSpeedValid
          ? math.min(point.speedMps, maxPlausibleSpeedMps)
          : 0.0;
      _recordAccepted(point, rawSpeed);
      return GpsFilterResult(
        accepted: true,
        smoothedSpeedMps: _currentSmoothedSpeed(),
        distanceDeltaM: 0,
        sustainedPeakMps: _sustainedPeakMps,
      );
    }

    final dtSec = (point.recordedAtMs - prev.recordedAtMs) / 1000.0;
    if (dtSec <= 0) {
      return GpsFilterResult(
        accepted: false,
        smoothedSpeedMps: _currentSmoothedSpeed(),
        distanceDeltaM: 0,
        sustainedPeakMps: _sustainedPeakMps,
      );
    }

    final distanceM = GeoMath.haversineMeters(
      prev.lat,
      prev.lng,
      point.lat,
      point.lng,
    );
    final impliedSpeedMps = distanceM / dtSec;

    if (!impliedSpeedMps.isFinite || impliedSpeedMps > maxPlausibleSpeedMps) {
      return GpsFilterResult(
        accepted: false,
        smoothedSpeedMps: _currentSmoothedSpeed(),
        distanceDeltaM: 0,
        sustainedPeakMps: _sustainedPeakMps,
      );
    }

    final useImpliedFallback = !reportedSpeedValid ||
        (point.speedMps == 0.0 &&
            impliedSpeedMps >= 2.0 &&
            dtSec >= 0.5 &&
            dtSec <= 5.0);
    final rawSpeed = useImpliedFallback
        ? math.min(impliedSpeedMps, maxPlausibleSpeedMps)
        : math.min(point.speedMps, maxPlausibleSpeedMps);

    if (dtSec <= 10.0 && dtSec >= 0.5 && _previousValidSpeedMps != null) {
      final accel = (rawSpeed - _previousValidSpeedMps!).abs() / dtSec;
      if (accel > maxAccelerationMps2) {
        return GpsFilterResult(
          accepted: false,
          smoothedSpeedMps: _currentSmoothedSpeed(),
          distanceDeltaM: 0,
          sustainedPeakMps: _sustainedPeakMps,
        );
      }
    }

    _recordAccepted(point, rawSpeed);
    return GpsFilterResult(
      accepted: true,
      smoothedSpeedMps: _currentSmoothedSpeed(),
      distanceDeltaM: distanceM,
      sustainedPeakMps: _sustainedPeakMps,
    );
  }

  /*
  GpsFilterResult ingest(RoutePointData point) {
    if (point.accuracyM > maxAccuracyMeters || point.accuracyM < 0) {
      return GpsFilterResult(
        accepted: false,
        smoothedSpeedMps: _currentSmoothedSpeed(),
        distanceDeltaM: 0,
        sustainedPeakMps: _sustainedPeakMps,
      );
    }

    final prev = _previousAccepted;
    if (prev == null) {
      final rawSpeed = point.speedMps >= 0
          ? math.min(point.speedMps, maxPlausibleSpeedMps)
          : 0.0;
      _recordAccepted(point, rawSpeed);
      return GpsFilterResult(
        accepted: true,
        smoothedSpeedMps: _currentSmoothedSpeed(),
        distanceDeltaM: 0,
        sustainedPeakMps: _sustainedPeakMps,
      );
    }

    final dtSec = (point.recordedAtMs - prev.recordedAtMs) / 1000.0;
    if (dtSec <= 0) {
      return GpsFilterResult(
        accepted: false,
        smoothedSpeedMps: _currentSmoothedSpeed(),
        distanceDeltaM: 0,
        sustainedPeakMps: _sustainedPeakMps,
      );
    }

    final distanceM = GeoMath.haversineMeters(
      prev.lat,
      prev.lng,
      point.lat,
      point.lng,
    );
    final impliedSpeedMps = distanceM / dtSec;

    if (impliedSpeedMps > maxPlausibleSpeedMps) {
      return GpsFilterResult(
        accepted: false,
        smoothedSpeedMps: _currentSmoothedSpeed(),
        distanceDeltaM: 0,
        sustainedPeakMps: _sustainedPeakMps,
      );
    }

    final rawSpeed = point.speedMps >= 0
        ? math.min(point.speedMps, maxPlausibleSpeedMps)
        : math.min(impliedSpeedMps, maxPlausibleSpeedMps);

    if (dtSec <= 10.0 && dtSec >= 0.5 && _previousValidSpeedMps != null) {
      final accel = (rawSpeed - _previousValidSpeedMps!).abs() / dtSec;
      if (accel > maxAccelerationMps2) {
        return GpsFilterResult(
          accepted: false,
          smoothedSpeedMps: _currentSmoothedSpeed(),
          distanceDeltaM: 0,
          sustainedPeakMps: _sustainedPeakMps,
        );
      }
    }

    _recordAccepted(point, rawSpeed);
    return GpsFilterResult(
      accepted: true,
      smoothedSpeedMps: _currentSmoothedSpeed(),
      distanceDeltaM: distanceM,
      sustainedPeakMps: _sustainedPeakMps,
    );
  }
  */

  void _recordAccepted(RoutePointData point, double rawSpeed) {
    final prevSpeed = _previousValidSpeedMps;
    if (prevSpeed != null) {
      // Require two consecutive valid points to confirm a peak speed PR.
      final confirmed = math.min(prevSpeed, rawSpeed);
      if (confirmed > _sustainedPeakMps) {
        _sustainedPeakMps = confirmed;
      }
    }
    _previousValidSpeedMps = rawSpeed;
    _previousAccepted = point;

    _recentSpeeds.addLast(rawSpeed);
    if (_recentSpeeds.length > 3) {
      _recentSpeeds.removeFirst();
    }
  }

  double _currentSmoothedSpeed() {
    if (_recentSpeeds.isEmpty) return 0;
    var sum = 0.0;
    for (final s in _recentSpeeds) {
      sum += s;
    }
    return sum / _recentSpeeds.length;
  }
}

abstract final class GeoMath {
  static const double _earthRadiusMeters = 6371000.0;

  static double haversineMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final dLat = _toRad(lat2 - lat1);
    final dLng = _toRad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRad(lat1)) *
            math.cos(_toRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusMeters * c;
  }

  static double _toRad(double deg) => deg * (math.pi / 180.0);

  static double computeElevationGain(
    List<RoutePointData> points, {
    double deadbandMeters = 3.0,
  }) {
    if (points.length < 2) return 0;
    var gain = 0.0;
    var anchorAlt = points.first.altitudeM;

    for (var i = 1; i < points.length; i++) {
      final alt = points[i].altitudeM;
      final diff = alt - anchorAlt;
      if (diff >= deadbandMeters) {
        gain += diff;
        anchorAlt = alt;
      } else if (diff <= -deadbandMeters) {
        anchorAlt = alt;
      }
    }
    return gain;
  }

  // Gene - Dec, 23, 2026: iterative stack to avoid stack overflow on long drives
  static List<LatLng> douglasPeuckerSimplify(
    List<LatLng> points,
    double toleranceMeters,
  ) {
    if (points.length <= 2 || toleranceMeters <= 0) {
      return List<LatLng>.from(points);
    }

    final keep = List<bool>.filled(points.length, false);
    keep[0] = true;
    keep[points.length - 1] = true;

    final stack = <(int, int)>[(0, points.length - 1)];
    while (stack.isNotEmpty) {
      final (startIdx, endIdx) = stack.removeLast();
      if (endIdx - startIdx <= 1) continue;

      final start = points[startIdx];
      final end = points[endIdx];
      var maxDist = 0.0;
      var splitIdx = startIdx;

      for (var i = startIdx + 1; i < endIdx; i++) {
        final d = _perpendicularDistanceMeters(points[i], start, end);
        if (d > maxDist) {
          maxDist = d;
          splitIdx = i;
        }
      }

      if (maxDist > toleranceMeters && splitIdx > startIdx) {
        keep[splitIdx] = true;
        stack.add((startIdx, splitIdx));
        stack.add((splitIdx, endIdx));
      }
    }

    return [
      for (var i = 0; i < points.length; i++)
        if (keep[i]) points[i],
    ];
  }

  /*
  static List<LatLng> douglasPeuckerSimplify(
    List<LatLng> points,
    double toleranceMeters,
  ) {
    if (points.length <= 2 || toleranceMeters <= 0) {
      return List<LatLng>.from(points);
    }

    var maxDist = 0.0;
    var index = 0;
    final start = points.first;
    final end = points.last;

    for (var i = 1; i < points.length - 1; i++) {
      final d = _perpendicularDistanceMeters(points[i], start, end);
      if (d > maxDist) {
        maxDist = d;
        index = i;
      }
    }

    if (maxDist > toleranceMeters) {
      final left = douglasPeuckerSimplify(
        points.sublist(0, index + 1),
        toleranceMeters,
      );
      final right = douglasPeuckerSimplify(
        points.sublist(index),
        toleranceMeters,
      );
      return [...left.sublist(0, left.length - 1), ...right];
    }

    return [start, end];
  }
  */

  static double _perpendicularDistanceMeters(
    LatLng point,
    LatLng lineStart,
    LatLng lineEnd,
  ) {
    if (lineStart.latitude == lineEnd.latitude &&
        lineStart.longitude == lineEnd.longitude) {
      return haversineMeters(
        point.latitude,
        point.longitude,
        lineStart.latitude,
        lineStart.longitude,
      );
    }

    // Equirectangular local projection in meters around lineStart.
    final refLatRad = _toRad(lineStart.latitude);
    final metersPerLat = 111132.92;
    final metersPerLng = 111319.49 * math.cos(refLatRad);

    final px = (point.longitude - lineStart.longitude) * metersPerLng;
    final py = (point.latitude - lineStart.latitude) * metersPerLat;
    final ex = (lineEnd.longitude - lineStart.longitude) * metersPerLng;
    final ey = (lineEnd.latitude - lineStart.latitude) * metersPerLat;

    final num = (ey * px - ex * py).abs();
    final den = math.sqrt(ex * ex + ey * ey);
    return den == 0 ? 0 : num / den;
  }

  static List<TelemetrySample> downsampleTelemetry(
    List<RoutePointData> points, {
    int maxSamples = 350,
  }) {
    if (points.isEmpty) return const [];

    final total = points.length;
    final startMs = points.first.recordedAtMs;
    final cumulative = <double>[0.0];
    for (var i = 1; i < total; i++) {
      final seg = haversineMeters(
        points[i - 1].lat,
        points[i - 1].lng,
        points[i].lat,
        points[i].lng,
      );
      cumulative.add(cumulative.last + seg);
    }

    // Gene - Dec, 26, 2026: preserve IMU G-force, lean angle, and lap markers when downsampling
    if (total <= maxSamples) {
      return [
        for (var i = 0; i < total; i++)
          TelemetrySample(
            lat: points[i].lat,
            lng: points[i].lng,
            speedMps: math.max(0, points[i].speedMps),
            altitudeM: points[i].altitudeM,
            distanceFromStartM: cumulative[i],
            elapsedSec: math.max(
              0,
              ((points[i].recordedAtMs - startMs) / 1000).round(),
            ),
            latG: points[i].latG,
            lonG: points[i].lonG,
            leanDeg: points[i].leanDeg,
            lapIndex: points[i].lapIndex,
          ),
      ];
    }

    final samples = <TelemetrySample>[];
    final step = (total - 1) / (maxSamples - 1);
    var lastIndex = -1;
    for (var s = 0; s < maxSamples; s++) {
      final idx = s == maxSamples - 1 ? total - 1 : (s * step).round();
      if (idx == lastIndex) continue;
      lastIndex = idx;
      final p = points[idx];
      samples.add(
        TelemetrySample(
          lat: p.lat,
          lng: p.lng,
          speedMps: math.max(0, p.speedMps),
          altitudeM: p.altitudeM,
          distanceFromStartM: cumulative[idx],
          elapsedSec: math.max(0, ((p.recordedAtMs - startMs) / 1000).round()),
          latG: p.latG,
          lonG: p.lonG,
          leanDeg: p.leanDeg,
          lapIndex: p.lapIndex,
        ),
      );
    }
    return samples;
    /*
    if (total <= maxSamples) {
      return [
        for (var i = 0; i < total; i++)
          TelemetrySample(
            lat: points[i].lat,
            lng: points[i].lng,
            speedMps: math.max(0, points[i].speedMps),
            altitudeM: points[i].altitudeM,
            distanceFromStartM: cumulative[i],
            elapsedSec: math.max(
              0,
              ((points[i].recordedAtMs - startMs) / 1000).round(),
            ),
          ),
      ];
    }

    final samples = <TelemetrySample>[];
    final step = (total - 1) / (maxSamples - 1);
    var lastIndex = -1;
    for (var s = 0; s < maxSamples; s++) {
      final idx = s == maxSamples - 1 ? total - 1 : (s * step).round();
      if (idx == lastIndex) continue;
      lastIndex = idx;
      final p = points[idx];
      samples.add(
        TelemetrySample(
          lat: p.lat,
          lng: p.lng,
          speedMps: math.max(0, p.speedMps),
          altitudeM: p.altitudeM,
          distanceFromStartM: cumulative[idx],
          elapsedSec: math.max(0, ((p.recordedAtMs - startMs) / 1000).round()),
        ),
      );
    }
    return samples;
    */
  }

  static String encodePolyline(List<LatLng> points) {
    final buffer = StringBuffer();
    var prevLat = 0;
    var prevLng = 0;

    for (final point in points) {
      final lat = (point.latitude * 1e5).round();
      final lng = (point.longitude * 1e5).round();
      _encodeValue(lat - prevLat, buffer);
      _encodeValue(lng - prevLng, buffer);
      prevLat = lat;
      prevLng = lng;
    }
    return buffer.toString();
  }

  static void _encodeValue(int value, StringBuffer buffer) {
    var v = value < 0 ? ~(value << 1) : (value << 1);
    while (v >= 0x20) {
      buffer.writeCharCode((0x20 | (v & 0x1f)) + 63);
      v >>= 5;
    }
    buffer.writeCharCode(v + 63);
  }

  static List<LatLng> decodePolyline(String encoded) {
    if (encoded.isEmpty) return const [];
    final points = <LatLng>[];
    var index = 0;
    var lat = 0;
    var lng = 0;

    while (index < encoded.length) {
      final latDelta = _decodeNext(encoded, () => index++);
      if (latDelta == null) break;
      final lngDelta = _decodeNext(encoded, () => index++);
      if (lngDelta == null) break;

      lat += latDelta;
      lng += lngDelta;
      points.add(LatLng(lat / 1e5, lng / 1e5));
    }

    return points;
  }

  static int? _decodeNext(String encoded, int Function() nextIdx) {
    var shift = 0;
    var result = 0;
    while (true) {
      final idx = nextIdx();
      if (idx >= encoded.length) return null;
      final b = encoded.codeUnitAt(idx) - 63;
      result |= (b & 0x1f) << shift;
      shift += 5;
      if (b < 0x20) break;
    }
    return (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
  }

  // Gene - Dec, 23, 2026: strip illegal XML control chars and namespace custom speed tag
  static final RegExp _xmlControlChars =
      RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]');

  static String _sanitizeXmlText(String input) =>
      input.replaceAll(_xmlControlChars, '');

  static String exportDriveToGpx(
    DriveRecord drive,
    List<RoutePointData> rawPoints,
  ) {
    final safeTitle = _sanitizeXmlText(drive.title);
    final safeNotes = drive.notes == null ? '' : _sanitizeXmlText(drive.notes!);
    final builder = XmlBuilder();
    builder.processing('xml', 'version="1.0" encoding="UTF-8"');
    builder.element(
      'gpx',
      attributes: {
        'version': '1.1',
        'creator': 'Vaya Telemetry',
        'xmlns': 'http://www.topografix.com/GPX/1/1',
        'xmlns:vaya': 'https://vaya.app/xmlschemas/Telemetry/v1',
      },
      nest: () {
        builder.element(
          'metadata',
          nest: () {
            builder.element('name', nest: safeTitle);
            if (safeNotes.trim().isNotEmpty) {
              builder.element('desc', nest: safeNotes.trim());
            }
            builder.element(
              'time',
              nest: drive.startedAt.toUtc().toIso8601String(),
            );
          },
        );
        builder.element(
          'trk',
          nest: () {
            builder.element('name', nest: safeTitle);
            builder.element('type', nest: drive.mode.label);
            builder.element(
              'trkseg',
              nest: () {
                if (rawPoints.isNotEmpty) {
                  for (final p in rawPoints) {
                    builder.element(
                      'trkpt',
                      attributes: {
                        'lat': p.lat.toStringAsFixed(6),
                        'lon': p.lng.toStringAsFixed(6),
                      },
                      nest: () {
                        builder.element(
                          'ele',
                          nest: p.altitudeM.toStringAsFixed(1),
                        );
                        builder.element(
                          'time',
                          nest: p.timestamp.toUtc().toIso8601String(),
                        );
                        builder.element(
                          'extensions',
                          nest: () {
                            builder.element(
                              'vaya:speed',
                              nest: (p.speedMps < 0 || !p.speedMps.isFinite
                                      ? 0.0
                                      : p.speedMps)
                                  .toStringAsFixed(2),
                            );
                          },
                        );
                      },
                    );
                  }
                } else {
                  for (final s in drive.telemetrySamples) {
                    final ptTime = drive.startedAt
                        .add(Duration(seconds: s.elapsedSec))
                        .toUtc()
                        .toIso8601String();
                    builder.element(
                      'trkpt',
                      attributes: {
                        'lat': s.lat.toStringAsFixed(6),
                        'lon': s.lng.toStringAsFixed(6),
                      },
                      nest: () {
                        builder.element(
                          'ele',
                          nest: s.altitudeM.toStringAsFixed(1),
                        );
                        builder.element('time', nest: ptTime);
                        builder.element(
                          'extensions',
                          nest: () {
                            builder.element(
                              'vaya:speed',
                              nest: (s.speedMps < 0 || !s.speedMps.isFinite
                                      ? 0.0
                                      : s.speedMps)
                                  .toStringAsFixed(2),
                            );
                          },
                        );
                      },
                    );
                  }
                }
              },
            );
          },
        );
      },
    );
    return builder.buildDocument().toXmlString(pretty: true);
  }

  // Gene - Dec, 26, 2026: parse GPX 1.1 tracks into a DriveRecord and raw RoutePointData list
  static ImportedGpxResult importGpxToDrive(
    String gpxXml, {
    required String userId,
    String? driveId,
    String? vehicleId,
    String? fallbackTitle,
    DriveMode mode = DriveMode.roadCruise,
  }) {
    if (gpxXml.trim().isEmpty) {
      throw const FormatException('GPX content is empty.');
    }

    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(gpxXml);
    } catch (_) {
      throw const FormatException(
        'Could not parse GPX file. Make sure it is valid GPX 1.1 XML.',
      );
    }

    String? findFirstText(String localName) {
      for (final el in doc.descendants.whereType<XmlElement>()) {
        if (el.name.local == localName) {
          final txt = el.innerText.trim();
          if (txt.isNotEmpty) return txt;
        }
      }
      return null;
    }

    final title = findFirstText('name') ?? fallbackTitle ?? 'Imported GPX Run';
    final notes = findFirstText('desc');
    final trkpts = doc.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local == 'trkpt')
        .toList();

    final parsed = <({
      double lat,
      double lng,
      double alt,
      int? timeMs,
      double? explicitSpeed,
    })>[];

    for (final pt in trkpts) {
      final lat = double.tryParse(pt.getAttribute('lat') ?? '');
      final lng = double.tryParse(pt.getAttribute('lon') ?? '');
      if (lat == null ||
          lng == null ||
          !lat.isFinite ||
          !lng.isFinite ||
          lat.abs() > 90.0 ||
          lng.abs() > 180.0 ||
          (lat == 0.0 && lng == 0.0)) {
        continue;
      }

      double alt = 0.0;
      int? timeMs;
      double? explicitSpeed;
      for (final child in pt.descendants.whereType<XmlElement>()) {
        switch (child.name.local) {
          case 'ele':
            final v = double.tryParse(child.innerText.trim());
            if (v != null && v.isFinite) alt = v;
            break;
          case 'time':
            final dt = DateTime.tryParse(child.innerText.trim());
            if (dt != null) timeMs = dt.toUtc().millisecondsSinceEpoch;
            break;
          case 'speed':
            final v = double.tryParse(child.innerText.trim());
            if (v != null && v.isFinite && v >= 0) explicitSpeed = v;
            break;
        }
      }

      parsed.add((
        lat: lat,
        lng: lng,
        alt: alt,
        timeMs: timeMs,
        explicitSpeed: explicitSpeed,
      ));
    }

    if (parsed.length < 2) {
      throw const FormatException(
        'GPX file needs at least 2 valid trackpoints to import.',
      );
    }

    final fallbackStartMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final rawPoints = <RoutePointData>[];
    var totalDistM = 0.0;
    var maxSpeedMps = 0.0;
    var maxAltM = parsed.first.alt;
    var movingSec = 0.0;

    for (var i = 0; i < parsed.length; i++) {
      final item = parsed[i];
      final recordedAtMs = item.timeMs ?? (fallbackStartMs + i * 1000);
      var headingDeg = 0.0;
      var speedMps = item.explicitSpeed ?? 0.0;

      if (i > 0) {
        final prev = rawPoints.last;
        final segDist = haversineMeters(prev.lat, prev.lng, item.lat, item.lng);
        totalDistM += segDist;
        final dtSec = (recordedAtMs - prev.recordedAtMs) / 1000.0;
        if (item.explicitSpeed == null && dtSec > 0.1) {
          speedMps = (segDist / dtSec).clamp(0.0, 115.0);
        }
        if (segDist > 0.2) {
          final phi1 = _toRad(prev.lat);
          final phi2 = _toRad(item.lat);
          final dLambda = _toRad(item.lng - prev.lng);
          final y = math.sin(dLambda) * math.cos(phi2);
          final x = math.cos(phi1) * math.sin(phi2) -
              math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);
          headingDeg = (math.atan2(y, x) * 180.0 / math.pi + 360.0) % 360.0;
        }
        if (speedMps >= 1.0 && dtSec > 0) {
          movingSec += dtSec;
        }
      }

      if (speedMps > maxSpeedMps) maxSpeedMps = speedMps;
      if (item.alt > maxAltM) maxAltM = item.alt;

      rawPoints.add(
        RoutePointData(
          seq: i,
          lat: item.lat,
          lng: item.lng,
          speedMps: speedMps,
          altitudeM: item.alt,
          headingDeg: headingDeg,
          accuracyM: 5.0,
          recordedAtMs: recordedAtMs,
        ),
      );
    }

    // Backfill point 0 speed if inferred from point 1.
    if (rawPoints.length >= 2 &&
        parsed.first.explicitSpeed == null &&
        rawPoints.first.speedMps == 0.0 &&
        rawPoints[1].speedMps > 0.0) {
      rawPoints[0] = rawPoints[0].copyWith(speedMps: rawPoints[1].speedMps);
    }

    final startedAt = DateTime.fromMillisecondsSinceEpoch(
      rawPoints.first.recordedAtMs,
      isUtc: true,
    );
    final endedAt = DateTime.fromMillisecondsSinceEpoch(
      rawPoints.last.recordedAtMs,
      isUtc: true,
    );
    final durationSec = math.max(
      1,
      ((rawPoints.last.recordedAtMs - rawPoints.first.recordedAtMs) / 1000)
          .round(),
    );
    final effectiveMovingSec =
        movingSec >= 1.0 ? movingSec.round() : durationSec;
    final avgSpeedMps = effectiveMovingSec > 0
        ? totalDistM / effectiveMovingSec
        : 0.0;
    final elevationGainM = computeElevationGain(rawPoints);
    final simplified = douglasPeuckerSimplify(
      [for (final p in rawPoints) LatLng(p.lat, p.lng)],
      5.0,
    );
    final polyline = encodePolyline(simplified);
    final samples = downsampleTelemetry(rawPoints, maxSamples: 350);
    final now = DateTime.now().toUtc();

    final drive = DriveRecord(
      id: driveId ?? 'gpx_${now.microsecondsSinceEpoch}',
      userId: userId,
      vehicleId: vehicleId,
      title: title.length > 120 ? title.substring(0, 120) : title,
      notes: notes,
      mode: mode,
      visibility: DriveVisibility.private,
      isRecording: false,
      startedAt: startedAt,
      endedAt: endedAt,
      distanceMeters: totalDistM,
      durationSec: durationSec,
      movingDurationSec: effectiveMovingSec,
      maxSpeedMps: maxSpeedMps,
      avgSpeedMps: avgSpeedMps,
      elevationGainM: elevationGainM,
      maxAltitudeM: maxAltM,
      startLat: rawPoints.first.lat,
      startLng: rawPoints.first.lng,
      endLat: rawPoints.last.lat,
      endLng: rawPoints.last.lng,
      encodedPolyline: polyline,
      telemetrySamples: samples,
      syncState: SyncState.localOnly,
      createdAt: now,
      updatedAt: now,
    );

    return ImportedGpxResult(drive: drive, rawPoints: rawPoints);
  }

  /*
  static String exportDriveToGpx(
    DriveRecord drive,
    List<RoutePointData> rawPoints,
  ) {
    final builder = XmlBuilder();
    builder.processing('xml', 'version="1.0" encoding="UTF-8"');
    builder.element(
      'gpx',
      attributes: {
        'version': '1.1',
        'creator': 'Vaya Telemetry',
        'xmlns': 'http://www.topografix.com/GPX/1/1',
      },
      nest: () {
        builder.element(
          'metadata',
          nest: () {
            builder.element('name', nest: drive.title);
            builder.element(
              'time',
              nest: drive.startedAt.toUtc().toIso8601String(),
            );
          },
        );
        builder.element(
          'trk',
          nest: () {
            builder.element('name', nest: drive.title);
            builder.element('type', nest: drive.mode.label);
            builder.element(
              'trkseg',
              nest: () {
                if (rawPoints.isNotEmpty) {
                  for (final p in rawPoints) {
                    builder.element(
                      'trkpt',
                      attributes: {
                        'lat': p.lat.toStringAsFixed(6),
                        'lon': p.lng.toStringAsFixed(6),
                      },
                      nest: () {
                        builder.element(
                          'ele',
                          nest: p.altitudeM.toStringAsFixed(1),
                        );
                        builder.element(
                          'time',
                          nest: p.timestamp.toUtc().toIso8601String(),
                        );
                        // Gene - Dec, 20, 2026: include per-point speed in GPX extensions
                        builder.element(
                          'extensions',
                          nest: () {
                            builder.element(
                              'speed',
                              nest: (p.speedMps < 0 ? 0.0 : p.speedMps)
                                  .toStringAsFixed(2),
                            );
                          },
                        );
                      },
                    );
                  }
                } else {
                  for (final s in drive.telemetrySamples) {
                    final ptTime = drive.startedAt
                        .add(Duration(seconds: s.elapsedSec))
                        .toUtc()
                        .toIso8601String();
                    builder.element(
                      'trkpt',
                      attributes: {
                        'lat': s.lat.toStringAsFixed(6),
                        'lon': s.lng.toStringAsFixed(6),
                      },
                      nest: () {
                        builder.element(
                          'ele',
                          nest: s.altitudeM.toStringAsFixed(1),
                        );
                        builder.element('time', nest: ptTime);
                        builder.element(
                          'extensions',
                          nest: () {
                            builder.element(
                              'speed',
                              nest: (s.speedMps < 0 ? 0.0 : s.speedMps)
                                  .toStringAsFixed(2),
                            );
                          },
                        );
                      },
                    );
                  }
                }
              },
            );
          },
        );
      },
    );
    return builder.buildDocument().toXmlString(pretty: true);
  }
  */
}
