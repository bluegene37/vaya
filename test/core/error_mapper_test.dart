import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// Gene - Dec, 25, 2026: test MediaServiceException, check constraint 23514, and AppLogger PII scrubbing
import 'package:vaya/core/utils/app_logger.dart';
import 'package:vaya/core/utils/error_mapper.dart';
import 'package:vaya/data/services/location_tracker_service.dart';
import 'package:vaya/data/services/media_service.dart';

void main() {
  group('ErrorMapper.friendlyMessage', () {
    test('maps LocationTrackerException directly', () {
      const err = LocationTrackerException(
        LocationErrorKind.permissionDenied,
        'Location permission denied.',
      );
      expect(ErrorMapper.friendlyMessage(err), 'Location permission denied.');
    });

    test('maps common AuthException messages', () {
      expect(
        ErrorMapper.friendlyMessage(
          const AuthException('Invalid login credentials'),
        ),
        'Invalid email or password.',
      );
      expect(
        ErrorMapper.friendlyMessage(
          const AuthException('Email not confirmed'),
        ),
        'Email not confirmed. Check your inbox first.',
      );
      expect(
        ErrorMapper.friendlyMessage(
          const AuthException('User already registered'),
        ),
        'An account with this email already exists.',
      );
      expect(
        ErrorMapper.friendlyMessage(
          const AuthException('Too many requests', statusCode: '429'),
        ),
        'Too many attempts. Wait a moment and try again.',
      );
    });

    test('maps PostgrestException codes', () {
      expect(
        ErrorMapper.friendlyMessage(
          const PostgrestException(
            message: 'duplicate key violates unique constraint username',
            code: '23505',
          ),
        ),
        'That username is already taken.',
      );
      expect(
        ErrorMapper.friendlyMessage(
          const PostgrestException(message: 'forbidden', code: '42501'),
        ),
        'You do not have permission for this action.',
      );
    });

    test('maps StorageException statuses', () {
      expect(
        ErrorMapper.friendlyMessage(
          const StorageException('too large', statusCode: '413'),
        ),
        'Image is too large. Max size is 10 MB.',
      );
      expect(
        ErrorMapper.friendlyMessage(
          const StorageException('bad type', statusCode: '415'),
        ),
        'Unsupported image format. Use JPEG, PNG, WebP, or HEIC.',
      );
    });

    test('maps network and timeout errors without leaking stack details', () {
      expect(
        ErrorMapper.friendlyMessage(const SocketException('Failed host lookup')),
        contains('Network connection failed'),
      );
      expect(
        ErrorMapper.friendlyMessage(TimeoutException('timed out')),
        contains('timed out'),
      );
    });

    test('returns safe fallback for unknown errors', () {
      expect(
        ErrorMapper.friendlyMessage(Exception('internal secret sql text')),
        'Something went wrong. Please try again.',
      );
    });

    test('maps MediaServiceException and Postgres 23514 check violations', () {
      expect(
        ErrorMapper.friendlyMessage(
          const MediaServiceException('Camera access is denied.'),
        ),
        'Camera access is denied.',
      );
      expect(
        ErrorMapper.friendlyMessage(
          const PostgrestException(
            message: 'violates check constraint drives_text_len_chk',
            code: '23514',
          ),
        ),
        contains('allowed length or range'),
      );
    });

    test('AppLogger scrubs emails and tokens before forwarding to error sink', () async {
      final captured = <Map<String, Object?>>[];
      AppLogger.resetSessionCounters();
      AppLogger.registerErrorSink((payload) async => captured.add(payload));
      addTearDown(() {
        AppLogger.registerErrorSink(null);
        AppLogger.resetSessionCounters();
      });

      AppLogger.error(
        'Auth',
        'Failed for driver@example.com with Bearer secret.jwt.token',
      );
      await Future<void>.delayed(Duration.zero);

      expect(captured.length, 1);
      final msg = captured.single['message'] as String;
      expect(msg, isNot(contains('driver@example.com')));
      expect(msg, isNot(contains('secret.jwt.token')));
      expect(msg, contains('[redacted-email]'));
      expect(msg, contains('Bearer [redacted]'));
    });
  });
}
