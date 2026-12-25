import 'dart:async';
import 'dart:developer' as dev;
import 'package:flutter/foundation.dart';
// Gene - Dec, 25, 2026: add scrubbed remote error sink and rate limit for release telemetry
import 'package:vaya/core/config/app_env.dart';
import 'package:vaya/core/utils/crash_transport.dart';

typedef CrashReportSink = Future<void> Function(Map<String, Object?> payload);

// Gene - Dec, 23, 2026: small logger using dart:developer so we drop print calls
abstract final class AppLogger {
  static const int _maxReportsPerSession = 10;
  static int _sentReports = 0;
  static CrashReportSink? _customSink;

  static final RegExp _emailPattern =
      RegExp(r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}');
  static final RegExp _bearerPattern =
      RegExp(r'Bearer\s+[A-Za-z0-9._-]+', caseSensitive: false);

  static void registerErrorSink(CrashReportSink? sink) {
    _customSink = sink;
  }

  @visibleForTesting
  static void resetSessionCounters() {
    _sentReports = 0;
  }

  static String scrubPii(String input) {
    return input
        .replaceAll(_bearerPattern, 'Bearer [redacted]')
        .replaceAll(_emailPattern, '[redacted-email]');
  }

  static void info(String tag, String message) {
    if (!kDebugMode) return;
    dev.log(message, name: 'vaya.$tag', level: 800);
  }

  static void warn(
    String tag,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    dev.log(
      message,
      name: 'vaya.$tag',
      level: 900,
      error: error,
      stackTrace: stackTrace,
    );
  }

  static void error(
    String tag,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    dev.log(
      message,
      name: 'vaya.$tag',
      level: 1000,
      error: error,
      stackTrace: stackTrace,
    );
    _forwardError(tag, message, error, stackTrace);
  }

  static void _forwardError(
    String tag,
    String message,
    Object? error,
    StackTrace? stackTrace,
  ) {
    final sink = _customSink;
    final hasEndpoint = !kDebugMode && AppEnv.hasCrashReportEndpoint;
    if (sink == null && !hasEndpoint) return;
    if (_sentReports >= _maxReportsPerSession) return;
    _sentReports++;

    final payload = <String, Object?>{
      'app': 'vaya',
      'tag': tag,
      'message': scrubPii(message),
      'error': error == null ? null : scrubPii(error.toString()),
      'stack': stackTrace == null
          ? null
          : scrubPii(stackTrace.toString()).split('\n').take(25).join('\n'),
      'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    };

    if (sink != null) {
      unawaited(sink(payload).catchError((_) {}));
    } else if (hasEndpoint) {
      unawaited(sendCrashPayload(AppEnv.crashReportUrl, payload));
    }
  }
}
