import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaya/core/config/app_env.dart';
import 'package:vaya/data/remote/supabase_media_helper.dart';

String _syntheticJwt(Map<String, Object?> payload) {
  String encode(Map<String, Object?> map) {
    return base64Url.encode(utf8.encode(jsonEncode(map))).replaceAll('=', '');
  }

  return '${encode({'alg': 'HS256', 'typ': 'JWT'})}.${encode(payload)}.sig';
}

void main() {
  group('AppEnv.isValidSupabaseUrl', () {
    test('accepts HTTPS URLs and rejects remote HTTP or unsafe schemes', () {
      expect(AppEnv.isValidSupabaseUrl('https://example.supabase.co'), isTrue);
      expect(
        AppEnv.isValidSupabaseUrl(
          'http://example.supabase.co',
          allowLocalHttp: true,
        ),
        isFalse,
      );
      expect(
        AppEnv.isValidSupabaseUrl(
          'http://localhost:54321',
          allowLocalHttp: true,
        ),
        isTrue,
      );
      expect(
        AppEnv.isValidSupabaseUrl(
          'http://127.0.0.1:54321',
          allowLocalHttp: false,
        ),
        isFalse,
      );
      expect(AppEnv.isValidSupabaseUrl('javascript:alert(1)'), isFalse);
      expect(AppEnv.isValidSupabaseUrl(''), isFalse);
    });
  });

  group('AppEnv.isPrivilegedSupabaseKey', () {
    test('rejects service_role, supabase_admin, sb_secret_, and sbp_ keys', () {
      expect(
        AppEnv.isPrivilegedSupabaseKey(_syntheticJwt({'role': 'service_role'})),
        isTrue,
      );
      expect(
        AppEnv.isPrivilegedSupabaseKey(
          _syntheticJwt({'role': 'supabase_admin'}),
        ),
        isTrue,
      );
      expect(AppEnv.isPrivilegedSupabaseKey('sb_secret_dummy_value'), isTrue);
      expect(AppEnv.isPrivilegedSupabaseKey('sbp_dummy_value'), isTrue);
    });

    test('accepts anon JWT and publishable keys', () {
      expect(
        AppEnv.isPrivilegedSupabaseKey(_syntheticJwt({'role': 'anon'})),
        isFalse,
      );
      expect(
        AppEnv.isPrivilegedSupabaseKey('sb_publishable_dummy_value'),
        isFalse,
      );
    });
  });

  group('SupabaseMediaHelper.resolve', () {
    const supabaseUrl = 'https://example.supabase.co';
    const anonKey = 'sb_publishable_dummy';
    const token = 'test-access-token';

    test('resolves relative private path with auth headers', () {
      final resolved = SupabaseMediaHelper.resolve(
        bucket: 'drive-photos',
        rawRef: 'user-1/drive-1/shot 1.jpg',
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: anonKey,
        accessToken: token,
        allowLocalHttp: false,
      );

      expect(resolved, isNotNull);
      expect(
        resolved!.url,
        'https://example.supabase.co/storage/v1/object/authenticated/drive-photos/user-1/drive-1/shot%201.jpg',
      );
      expect(resolved.headers, {
        'Authorization': 'Bearer $token',
        'apikey': anonKey,
      });
    });

    test('returns null for relative path without session token or with traversal', () {
      expect(
        SupabaseMediaHelper.resolve(
          bucket: 'drive-photos',
          rawRef: 'user-1/drive-1/photo.jpg',
          supabaseUrl: supabaseUrl,
          supabaseAnonKey: anonKey,
          accessToken: null,
          allowLocalHttp: false,
        ),
        isNull,
      );
      expect(
        SupabaseMediaHelper.resolve(
          bucket: 'drive-photos',
          rawRef: 'user-1/../other/photo.jpg',
          supabaseUrl: supabaseUrl,
          supabaseAnonKey: anonKey,
          accessToken: token,
          allowLocalHttp: false,
        ),
        isNull,
      );
      expect(
        SupabaseMediaHelper.resolve(
          bucket: 'drive-photos',
          rawRef: '/user-1/drive-1/photo.jpg',
          supabaseUrl: supabaseUrl,
          supabaseAnonKey: anonKey,
          accessToken: token,
          allowLocalHttp: false,
        ),
        isNull,
      );
    });

    test('rewrites legacy public URL on own Supabase origin to authenticated URL', () {
      final resolved = SupabaseMediaHelper.resolve(
        bucket: 'vehicle-photos',
        rawRef:
            'https://example.supabase.co/storage/v1/object/public/vehicle-photos/user-1/veh_1.jpg',
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: anonKey,
        accessToken: token,
        allowLocalHttp: false,
      );

      expect(resolved, isNotNull);
      expect(
        resolved!.url,
        'https://example.supabase.co/storage/v1/object/authenticated/vehicle-photos/user-1/veh_1.jpg',
      );
      expect(resolved.headers, {
        'Authorization': 'Bearer $token',
        'apikey': anonKey,
      });
    });

    test('never attaches auth headers to third-party URLs and rejects unsafe schemes', () {
      final thirdParty = SupabaseMediaHelper.resolve(
        bucket: 'drive-photos',
        rawRef: 'https://cdn.example.net/photo.jpg',
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: anonKey,
        accessToken: token,
        allowLocalHttp: false,
      );
      expect(thirdParty, isNotNull);
      expect(thirdParty!.url, 'https://cdn.example.net/photo.jpg');
      expect(thirdParty.headers, isNull);

      expect(
        SupabaseMediaHelper.resolve(
          bucket: 'drive-photos',
          rawRef: 'http://cdn.example.net/photo.jpg',
          supabaseUrl: supabaseUrl,
          supabaseAnonKey: anonKey,
          accessToken: token,
          allowLocalHttp: false,
        ),
        isNull,
      );
      expect(
        SupabaseMediaHelper.resolve(
          bucket: 'drive-photos',
          rawRef: 'javascript:alert(1)',
          supabaseUrl: supabaseUrl,
          supabaseAnonKey: anonKey,
          accessToken: token,
          allowLocalHttp: false,
        ),
        isNull,
      );
    });
  });
}
