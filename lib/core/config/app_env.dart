import 'dart:convert';
import 'package:flutter/foundation.dart';

// Runtime environment configuration supplied via --dart-define.
// Keeps secrets and project URLs out of source control.
abstract final class AppEnv {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');
  // Gene - Dec, 23, 2026: optional tile server override and supabase init flag
  static const String customTileUrlTemplate =
      String.fromEnvironment('TILE_URL_TEMPLATE');
  static const String customTileAttribution =
      String.fromEnvironment('TILE_ATTRIBUTION');
  // Gene - Dec, 25, 2026: configurable auth callback, crash report endpoint, and legal URLs
  static const String authRedirectUrl =
      String.fromEnvironment('AUTH_REDIRECT_URL');
  static const String crashReportUrl =
      String.fromEnvironment('CRASH_REPORT_URL');
  static const String privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
    defaultValue: 'https://vaya.app/privacy',
  );
  static const String termsUrl = String.fromEnvironment(
    'TERMS_URL',
    defaultValue: 'https://vaya.app/terms',
  );

  static bool _supabaseInitialized = false;

  // Gene - Dec, 24, 2026: reject non-HTTPS URLs and privileged keys at runtime
  /*
  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
  */
  static bool get hasSupabaseDefines =>
      supabaseUrl.isNotEmpty || supabaseAnonKey.isNotEmpty;

  static bool get isSupabaseConfigured =>
      isValidSupabaseUrl(supabaseUrl) &&
      supabaseAnonKey.isNotEmpty &&
      !isPrivilegedSupabaseKey(supabaseAnonKey);

  static bool get isSupabaseReady =>
      isSupabaseConfigured && _supabaseInitialized;

  static bool get hasCustomTileServer => customTileUrlTemplate.isNotEmpty;

  static bool get hasCrashReportEndpoint =>
      isValidSupabaseUrl(crashReportUrl, allowLocalHttp: false);

  static String? get effectiveAuthRedirectUrl {
    final configured = authRedirectUrl.trim();
    if (configured.isNotEmpty) return configured;
    if (kIsWeb) {
      final origin = Uri.base.origin;
      if (origin.startsWith('https://') || origin.startsWith('http://')) {
        return origin;
      }
      return null;
    }
    return 'com.vaya.vaya://auth-callback';
  }

  static bool isValidSupabaseUrl(
    String url, {
    bool allowLocalHttp = kDebugMode,
  }) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.host.isEmpty) return false;
    if (uri.scheme == 'https') return true;
    if (allowLocalHttp &&
        uri.scheme == 'http' &&
        (uri.host == 'localhost' || uri.host == '127.0.0.1')) {
      return true;
    }
    return false;
  }

  static bool isPrivilegedSupabaseKey(String key) {
    final trimmed = key.trim();
    if (trimmed.startsWith('sb_secret_') || trimmed.startsWith('sbp_')) {
      return true;
    }
    final parts = trimmed.split('.');
    if (parts.length != 3) return false;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(decoded);
      if (payload is Map<String, dynamic>) {
        final role = payload['role'];
        return role == 'service_role' || role == 'supabase_admin';
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  static void markSupabaseInitialized(bool value) {
    _supabaseInitialized = value;
  }
}

/*
abstract final class AppEnv {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
*/
