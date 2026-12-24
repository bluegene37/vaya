// Gene - Dec, 24, 2026: resolve private Supabase media paths with auth headers only on the project origin
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vaya/core/config/app_env.dart';

class ResolvedRemoteImage {
  const ResolvedRemoteImage(this.url, {this.headers});

  final String url;
  final Map<String, String>? headers;
}

abstract final class SupabaseMediaHelper {
  static ResolvedRemoteImage? resolveForClient({
    required String bucket,
    required String rawRef,
    required SupabaseClient? client,
    bool allowLocalHttp = kDebugMode,
  }) {
    return resolve(
      bucket: bucket,
      rawRef: rawRef,
      supabaseUrl: AppEnv.supabaseUrl,
      supabaseAnonKey: AppEnv.supabaseAnonKey,
      accessToken: client?.auth.currentSession?.accessToken,
      allowLocalHttp: allowLocalHttp,
    );
  }

  static ResolvedRemoteImage? resolve({
    required String bucket,
    required String rawRef,
    required String supabaseUrl,
    required String supabaseAnonKey,
    String? accessToken,
    bool allowLocalHttp = kDebugMode,
  }) {
    final trimmed = rawRef.trim();
    if (trimmed.isEmpty) return null;

    final supabaseBase = Uri.tryParse(supabaseUrl.trim());

    // Relative storage path stored for private buckets (reject scheme prefixes like javascript: or data:).
    // if (!trimmed.contains('://')) {
    final hasScheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(trimmed);
    if (!hasScheme && !trimmed.contains('://')) {
      if (trimmed.startsWith('/') || trimmed.contains('..')) return null;
      if (!AppEnv.isValidSupabaseUrl(
        supabaseUrl,
        allowLocalHttp: allowLocalHttp,
      )) {
        return null;
      }
      if (supabaseBase == null ||
          accessToken == null ||
          accessToken.isEmpty ||
          supabaseAnonKey.isEmpty) {
        return null;
      }
      final segments =
          trimmed.split('/').where((segment) => segment.isNotEmpty).toList();
      if (segments.isEmpty) return null;
      final uri = supabaseBase.replace(
        pathSegments: [
          'storage',
          'v1',
          'object',
          'authenticated',
          bucket,
          ...segments,
        ],
        query: null,
        fragment: null,
      );
      return ResolvedRemoteImage(
        uri.toString(),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'apikey': supabaseAnonKey,
        },
      );
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return null;
    final isAllowedScheme = uri.scheme == 'https' ||
        (allowLocalHttp &&
            uri.scheme == 'http' &&
            (uri.host == 'localhost' || uri.host == '127.0.0.1'));
    if (!isAllowedScheme) return null;

    if (supabaseBase != null &&
        supabaseBase.hasScheme &&
        supabaseBase.host.isNotEmpty &&
        uri.origin == supabaseBase.origin) {
      final path = uri.path;
      final prefixes = [
        '/storage/v1/object/public/$bucket/',
        '/storage/v1/object/authenticated/$bucket/',
        '/storage/v1/object/$bucket/',
      ];
      for (final prefix in prefixes) {
        if (!path.startsWith(prefix)) continue;
        final subPath = path.substring(prefix.length);
        if (subPath.isEmpty || subPath.contains('..')) return null;
        if (accessToken == null ||
            accessToken.isEmpty ||
            supabaseAnonKey.isEmpty) {
          return null;
        }
        final segments =
            subPath.split('/').where((segment) => segment.isNotEmpty).toList();
        if (segments.isEmpty) return null;
        final authUri = supabaseBase.replace(
          pathSegments: [
            'storage',
            'v1',
            'object',
            'authenticated',
            bucket,
            ...segments,
          ],
          query: null,
          fragment: null,
        );
        return ResolvedRemoteImage(
          authUri.toString(),
          headers: {
            'Authorization': 'Bearer $accessToken',
            'apikey': supabaseAnonKey,
          },
        );
      }

      if (path.startsWith('/storage/v1/object/sign/')) {
        return ResolvedRemoteImage(uri.toString());
      }
    }

    // Never send Supabase auth headers to third-party hosts.
    return ResolvedRemoteImage(uri.toString());
  }
}
