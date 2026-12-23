import 'dart:developer' as dev;
import 'package:flutter/foundation.dart';

// Gene - Dec, 23, 2026: small logger using dart:developer so we drop print calls
abstract final class AppLogger {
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
  }
}
