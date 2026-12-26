import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

// Gene - Dec, 26, 2026: hardware and simulated IMU sensor fusion with 3D mount zeroing
@immutable
class ImuTrailPoint {
  const ImuTrailPoint({
    required this.latG,
    required this.lonG,
  });

  final double latG;
  final double lonG;
}

@immutable
class ImuReading {
  const ImuReading({
    this.latG = 0,
    this.lonG = 0,
    this.leanDeg = 0,
    this.combinedG = 0,
    this.timestampMs = 0,
    this.trail = const [],
  });

  final double latG;
  final double lonG;
  final double leanDeg;
  final double combinedG;
  final int timestampMs;
  final List<ImuTrailPoint> trail;
}

/// Pure-Dart IMU signal processor: calibrates any 3D phone mount orientation,
/// removes gravity, smooths road vibration, and tracks lean angle via a
/// complementary filter.
class ImuProcessor {
  ImuProcessor({
    this.lowPassAlpha = 0.22,
    this.gyroWeight = 0.94,
  });

  static const double _gravity = 9.80665;
  static const int maxTrailPoints = 48;

  final double lowPassAlpha;
  final double gyroWeight;

  // Vehicle orthonormal basis expressed in raw phone coordinates.
  // Default assumes upright portrait mount: +X right, +Y up (gravity), +Z backward.
  double _upX = 0.0, _upY = 1.0, _upZ = 0.0;
  double _rightX = 1.0, _rightY = 0.0, _rightZ = 0.0;
  double _fwdX = 0.0, _fwdY = 0.0, _fwdZ = -1.0;

  double _lastRawAx = 0.0, _lastRawAy = _gravity, _lastRawAz = 0.0;
  bool _hasRawSample = false;
  bool _calibrated = false;

  double _smoothLatG = 0.0;
  double _smoothLonG = 0.0;
  double _leanDeg = 0.0;
  int? _lastGyroMs;
  final Queue<ImuTrailPoint> _trail = Queue<ImuTrailPoint>();

  List<ImuTrailPoint> get trail => List<ImuTrailPoint>.unmodifiable(_trail);

  void reset() {
    _upX = 0.0;
    _upY = 1.0;
    _upZ = 0.0;
    _rightX = 1.0;
    _rightY = 0.0;
    _rightZ = 0.0;
    _fwdX = 0.0;
    _fwdY = 0.0;
    _fwdZ = -1.0;
    _hasRawSample = false;
    _calibrated = false;
    _smoothLatG = 0.0;
    _smoothLonG = 0.0;
    _leanDeg = 0.0;
    _lastGyroMs = null;
    _trail.clear();
  }

  /// Captures the current gravity vector so any angled dash or handlebar mount
  /// zeroes cleanly to (0G, 0G, 0 deg).
  void calibrateMount() {
    if (!_hasRawSample) return;
    final mag = math.sqrt(
      _lastRawAx * _lastRawAx +
          _lastRawAy * _lastRawAy +
          _lastRawAz * _lastRawAz,
    );
    if (mag < 2.0 || !mag.isFinite) return;

    _upX = _lastRawAx / mag;
    _upY = _lastRawAy / mag;
    _upZ = _lastRawAz / mag;

    // Pick a reference vector not parallel to up to form right and forward axes.
    final refX = _upX.abs() < 0.85 ? 1.0 : 0.0;
    final refY = _upX.abs() < 0.85 ? 0.0 : 1.0;
    final refZ = 0.0;

    // forward = normalize(ref x up)
    var fx = refY * _upZ - refZ * _upY;
    var fy = refZ * _upX - refX * _upZ;
    var fz = refX * _upY - refY * _upX;
    final fMag = math.sqrt(fx * fx + fy * fy + fz * fz);
    if (fMag > 1e-6) {
      _fwdX = fx / fMag;
      _fwdY = fy / fMag;
      _fwdZ = fz / fMag;
    }

    // right = normalize(up x forward)
    final rx = _upY * _fwdZ - _upZ * _fwdY;
    final ry = _upZ * _fwdX - _upX * _fwdZ;
    final rz = _upX * _fwdY - _upY * _fwdX;
    final rMag = math.sqrt(rx * rx + ry * ry + rz * rz);
    if (rMag > 1e-6) {
      _rightX = rx / rMag;
      _rightY = ry / rMag;
      _rightZ = rz / rMag;
    }

    _smoothLatG = 0.0;
    _smoothLonG = 0.0;
    _leanDeg = 0.0;
    _calibrated = true;
    _trail.clear();
  }

  void ingestGyroscope(
    double gxRadPerSec,
    double gyRadPerSec,
    double gzRadPerSec, {
    required int timestampMs,
  }) {
    if (!gxRadPerSec.isFinite ||
        !gyRadPerSec.isFinite ||
        !gzRadPerSec.isFinite) {
      return;
    }
    final prevMs = _lastGyroMs;
    _lastGyroMs = timestampMs;
    if (prevMs == null) return;
    final dtSec = (timestampMs - prevMs) / 1000.0;
    if (dtSec <= 0 || dtSec > 0.5) return;

    // Roll rate around the vehicle forward axis.
    final rollRateRad =
        gxRadPerSec * _fwdX + gyRadPerSec * _fwdY + gzRadPerSec * _fwdZ;
    final deltaDeg = rollRateRad * (180.0 / math.pi) * dtSec;
    _leanDeg = (_leanDeg + deltaDeg).clamp(-65.0, 65.0);
  }

  ImuReading ingestAccelerometer(
    double ax,
    double ay,
    double az, {
    required int timestampMs,
  }) {
    if (!ax.isFinite || !ay.isFinite || !az.isFinite) {
      return _snapshot(timestampMs);
    }
    _lastRawAx = ax;
    _lastRawAy = ay;
    _lastRawAz = az;
    _hasRawSample = true;

    if (!_calibrated) {
      calibrateMount();
    }

    // Project acceleration into calibrated vehicle frame (m/s^2).
    final latMps2 = ax * _rightX + ay * _rightY + az * _rightZ;
    final lonMps2 = ax * _fwdX + ay * _fwdY + az * _fwdZ;
    final upMps2 = ax * _upX + ay * _upY + az * _upZ;

    final rawLatG = (latMps2 / _gravity).clamp(-3.0, 3.0);
    final rawLonG = (lonMps2 / _gravity).clamp(-3.0, 3.0);

    _smoothLatG += lowPassAlpha * (rawLatG - _smoothLatG);
    _smoothLonG += lowPassAlpha * (rawLonG - _smoothLonG);

    // Blend gravity bank angle estimate into complementary lean angle.
    if (upMps2.abs() > 1.0) {
      final accelLeanDeg =
          (math.atan2(latMps2, upMps2) * 180.0 / math.pi).clamp(-65.0, 65.0);
      _leanDeg = (gyroWeight * _leanDeg + (1.0 - gyroWeight) * accelLeanDeg)
          .clamp(-65.0, 65.0);
    }

    _pushTrail(_smoothLatG, _smoothLonG);
    return _snapshot(timestampMs);
  }

  /// Accepts direct synthetic G and lean values during Demo / Track simulators.
  ImuReading ingestSynthetic({
    required double latG,
    required double lonG,
    required double leanDeg,
    required int timestampMs,
  }) {
    _smoothLatG = latG.isFinite ? latG.clamp(-3.0, 3.0) : 0.0;
    _smoothLonG = lonG.isFinite ? lonG.clamp(-3.0, 3.0) : 0.0;
    _leanDeg = leanDeg.isFinite ? leanDeg.clamp(-65.0, 65.0) : 0.0;
    _pushTrail(_smoothLatG, _smoothLonG);
    return _snapshot(timestampMs);
  }

  void _pushTrail(double latG, double lonG) {
    _trail.addLast(ImuTrailPoint(latG: latG, lonG: lonG));
    while (_trail.length > maxTrailPoints) {
      _trail.removeFirst();
    }
  }

  ImuReading _snapshot(int timestampMs) {
    final combined = math.sqrt(
      _smoothLatG * _smoothLatG + _smoothLonG * _smoothLonG,
    );
    return ImuReading(
      latG: _smoothLatG,
      lonG: _smoothLonG,
      leanDeg: _leanDeg,
      combinedG: combined,
      timestampMs: timestampMs,
      trail: trail,
    );
  }
}

abstract class ImuTelemetryService {
  Stream<ImuReading> get readings;
  ImuReading get latest;
  void start();
  void stop();
  void calibrateMount();
  void pushSynthetic({
    required double latG,
    required double lonG,
    required double leanDeg,
    required int timestampMs,
  });
  void dispose();
}

class HardwareImuTelemetryService implements ImuTelemetryService {
  final ImuProcessor _processor = ImuProcessor();
  final StreamController<ImuReading> _controller =
      StreamController<ImuReading>.broadcast();

  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  ImuReading _latest = const ImuReading();
  int _lastEmitMs = 0;

  @override
  Stream<ImuReading> get readings => _controller.stream;

  @override
  ImuReading get latest => _latest;

  @override
  void start() {
    stop();
    _processor.reset();
    if (kIsWeb) return;
    final isMobile = defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
    if (!isMobile) return;

    // Gene - Dec, 26, 2026: guard sensors_plus async MethodChannel setup in runZonedGuarded for missing hardware hosts
    runZonedGuarded(() {
      _gyroSub = gyroscopeEventStream(
        samplingPeriod: const Duration(milliseconds: 40),
      ).listen(
        (event) {
          _processor.ingestGyroscope(
            event.x,
            event.y,
            event.z,
            timestampMs: event.timestamp.millisecondsSinceEpoch,
          );
        },
        onError: (_) {},
      );

      _accelSub = accelerometerEventStream(
        samplingPeriod: const Duration(milliseconds: 40),
      ).listen(
        (event) {
          final ts = event.timestamp.millisecondsSinceEpoch;
          final reading = _processor.ingestAccelerometer(
            event.x,
            event.y,
            event.z,
            timestampMs: ts,
          );
          _latest = reading;
          // Throttle UI notifications to ~12 Hz to keep frame times smooth.
          if (ts - _lastEmitMs >= 80 && !_controller.isClosed) {
            _lastEmitMs = ts;
            _controller.add(reading);
          }
        },
        onError: (_) {},
      );
    }, (_, _) {});
  }

  @override
  void stop() {
    _accelSub?.cancel();
    _accelSub = null;
    _gyroSub?.cancel();
    _gyroSub = null;
  }

  @override
  void calibrateMount() {
    _processor.calibrateMount();
    _latest = ImuReading(timestampMs: DateTime.now().millisecondsSinceEpoch);
    if (!_controller.isClosed) {
      _controller.add(_latest);
    }
  }

  @override
  void pushSynthetic({
    required double latG,
    required double lonG,
    required double leanDeg,
    required int timestampMs,
  }) {
    final reading = _processor.ingestSynthetic(
      latG: latG,
      lonG: lonG,
      leanDeg: leanDeg,
      timestampMs: timestampMs,
    );
    _latest = reading;
    if (!_controller.isClosed) {
      _controller.add(reading);
    }
  }

  @override
  void dispose() {
    stop();
    if (!_controller.isClosed) {
      _controller.close();
    }
  }
}

class SimulatedImuTelemetryService implements ImuTelemetryService {
  final ImuProcessor _processor = ImuProcessor();
  final StreamController<ImuReading> _controller =
      StreamController<ImuReading>.broadcast();
  ImuReading _latest = const ImuReading();

  @override
  Stream<ImuReading> get readings => _controller.stream;

  @override
  ImuReading get latest => _latest;

  @override
  void start() {
    _processor.reset();
    _latest = const ImuReading();
  }

  @override
  void stop() {}

  @override
  void calibrateMount() {
    _processor.calibrateMount();
    _latest = ImuReading(timestampMs: DateTime.now().millisecondsSinceEpoch);
    if (!_controller.isClosed) {
      _controller.add(_latest);
    }
  }

  @override
  void pushSynthetic({
    required double latG,
    required double lonG,
    required double leanDeg,
    required int timestampMs,
  }) {
    final reading = _processor.ingestSynthetic(
      latG: latG,
      lonG: lonG,
      leanDeg: leanDeg,
      timestampMs: timestampMs,
    );
    _latest = reading;
    if (!_controller.isClosed) {
      _controller.add(reading);
    }
  }

  @override
  void dispose() {
    if (!_controller.isClosed) {
      _controller.close();
    }
  }
}

final imuTelemetryServiceProvider = Provider<ImuTelemetryService>((ref) {
  final service = kIsWeb
      ? SimulatedImuTelemetryService()
      : HardwareImuTelemetryService();
  ref.onDispose(service.dispose);
  return service;
});
