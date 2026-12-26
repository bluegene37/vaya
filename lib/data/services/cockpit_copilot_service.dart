import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/domain/models/enums.dart';

// Gene - Dec, 26, 2026: audio ducking TTS and haptic co-pilot for eyes-on-road telemetry callouts
abstract class CockpitCoPilotService {
  Future<void> announceSpeedAlert({
    required double speedMps,
    required UnitSystem unit,
    required bool voiceEnabled,
    required bool hapticEnabled,
  });

  Future<void> announceNewTopSpeed({
    required double speedMps,
    required UnitSystem unit,
    required bool voiceEnabled,
    required bool hapticEnabled,
  });

  Future<void> announceLapCompleted({
    required int lapNumber,
    required double lapDurationSec,
    double? deltaSec,
    required bool isBestLap,
    required bool voiceEnabled,
    required bool hapticEnabled,
  });

  Future<void> announceAutoPause({
    required bool paused,
    required bool voiceEnabled,
    required bool hapticEnabled,
  });

  Future<void> stop();
  void dispose();
}

class NativeCockpitCoPilotService implements CockpitCoPilotService {
  FlutterTts? _tts;
  bool _configured = false;
  DateTime? _lastSpeedAlertAt;
  DateTime? _lastTopSpeedAt;
  DateTime? _lastAutoPauseAt;

  static const Duration _speedAlertCooldown = Duration(seconds: 12);
  static const Duration _topSpeedCooldown = Duration(seconds: 15);
  static const Duration _autoPauseCooldown = Duration(seconds: 6);

  Future<void> _ensureConfigured() async {
    if (_configured || kIsWeb) return;
    _configured = true;
    try {
      final tts = FlutterTts();
      _tts = tts;
      await tts.setSpeechRate(0.52);
      await tts.setVolume(0.9);
      await tts.setPitch(1.0);
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await tts.setSharedInstance(true);
        await tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.mixWithOthers,
            IosTextToSpeechAudioCategoryOptions.duckOthers,
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
          ],
          IosTextToSpeechAudioMode.voicePrompt,
        );
      }
    } catch (_) {
      // Ignore missing native TTS engine on simulators or test runners.
    }
  }

  Future<void> _speak(String phrase) async {
    if (kIsWeb) return;
    try {
      await _ensureConfigured();
      await _tts?.speak(phrase);
    } catch (_) {
      // Never disrupt live GPS recording if audio focus fails.
    }
  }

  Future<void> _haptic(Future<void> Function() action) async {
    if (kIsWeb) return;
    try {
      await action();
    } catch (_) {}
  }

  @override
  Future<void> announceSpeedAlert({
    required double speedMps,
    required UnitSystem unit,
    required bool voiceEnabled,
    required bool hapticEnabled,
  }) async {
    final now = DateTime.now();
    if (_lastSpeedAlertAt != null &&
        now.difference(_lastSpeedAlertAt!) < _speedAlertCooldown) {
      return;
    }
    _lastSpeedAlertAt = now;

    if (hapticEnabled) {
      await _haptic(HapticFeedback.heavyImpact);
    }
    if (voiceEnabled) {
      final spd = UnitsFormatter.speedValue(speedMps, unit).round();
      final unitWords =
          unit == UnitSystem.metric ? 'kilometers per hour' : 'miles per hour';
      await _speak('Speed alert, $spd $unitWords');
    }
  }

  @override
  Future<void> announceNewTopSpeed({
    required double speedMps,
    required UnitSystem unit,
    required bool voiceEnabled,
    required bool hapticEnabled,
  }) async {
    final now = DateTime.now();
    if (_lastTopSpeedAt != null &&
        now.difference(_lastTopSpeedAt!) < _topSpeedCooldown) {
      return;
    }
    _lastTopSpeedAt = now;

    if (hapticEnabled) {
      await _haptic(HapticFeedback.mediumImpact);
    }
    if (voiceEnabled) {
      final spd = UnitsFormatter.speedValue(speedMps, unit).round();
      await _speak('New top speed, $spd');
    }
  }

  @override
  Future<void> announceLapCompleted({
    required int lapNumber,
    required double lapDurationSec,
    double? deltaSec,
    required bool isBestLap,
    required bool voiceEnabled,
    required bool hapticEnabled,
  }) async {
    if (hapticEnabled) {
      await _haptic(HapticFeedback.mediumImpact);
      await Future<void>.delayed(const Duration(milliseconds: 90));
      await _haptic(HapticFeedback.lightImpact);
    }
    if (voiceEnabled) {
      final mins = lapDurationSec ~/ 60;
      final rem = lapDurationSec - mins * 60;
      final timeWords = mins > 0
          ? '$mins minute ${rem.toStringAsFixed(1)} seconds'
          : '${rem.toStringAsFixed(1)} seconds';
      final deltaWords = deltaSec != null
          ? (deltaSec < 0
              ? ', minus ${deltaSec.abs().toStringAsFixed(1)} seconds'
              : ', plus ${deltaSec.toStringAsFixed(1)} seconds')
          : (isBestLap ? ', best lap' : '');
      await _speak('Lap $lapNumber, $timeWords$deltaWords');
    }
  }

  @override
  Future<void> announceAutoPause({
    required bool paused,
    required bool voiceEnabled,
    required bool hapticEnabled,
  }) async {
    final now = DateTime.now();
    if (_lastAutoPauseAt != null &&
        now.difference(_lastAutoPauseAt!) < _autoPauseCooldown) {
      return;
    }
    _lastAutoPauseAt = now;

    if (hapticEnabled) {
      await _haptic(HapticFeedback.selectionClick);
    }
    if (voiceEnabled) {
      await _speak(paused ? 'Auto paused' : 'Resumed');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  @override
  void dispose() {
    unawaited(stop());
  }
}

/// Test double that logs triggered co-pilot events without touching native TTS.
class RecordingCockpitCoPilotService implements CockpitCoPilotService {
  RecordingCockpitCoPilotService({this.onAnnouncement});

  final ValueChanged<String>? onAnnouncement;
  final List<String> events = [];

  void _record(String event) {
    events.add(event);
    onAnnouncement?.call(event);
  }

  @override
  Future<void> announceSpeedAlert({
    required double speedMps,
    required UnitSystem unit,
    required bool voiceEnabled,
    required bool hapticEnabled,
  }) async {
    if (voiceEnabled || hapticEnabled) {
      _record('speed:${speedMps.toStringAsFixed(1)}');
    }
  }

  @override
  Future<void> announceNewTopSpeed({
    required double speedMps,
    required UnitSystem unit,
    required bool voiceEnabled,
    required bool hapticEnabled,
  }) async {
    if (voiceEnabled || hapticEnabled) {
      _record('pr:${speedMps.toStringAsFixed(1)}');
    }
  }

  @override
  Future<void> announceLapCompleted({
    required int lapNumber,
    required double lapDurationSec,
    double? deltaSec,
    required bool isBestLap,
    required bool voiceEnabled,
    required bool hapticEnabled,
  }) async {
    if (voiceEnabled || hapticEnabled) {
      _record('lap:$lapNumber:${lapDurationSec.toStringAsFixed(1)}');
    }
  }

  @override
  Future<void> announceAutoPause({
    required bool paused,
    required bool voiceEnabled,
    required bool hapticEnabled,
  }) async {
    if (voiceEnabled || hapticEnabled) {
      _record(paused ? 'auto_pause' : 'auto_resume');
    }
  }

  @override
  Future<void> stop() async {}

  @override
  void dispose() {}
}

final cockpitCoPilotProvider = Provider<CockpitCoPilotService>((ref) {
  final service = NativeCockpitCoPilotService();
  ref.onDispose(service.dispose);
  return service;
});
