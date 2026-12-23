import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vaya/core/utils/error_mapper.dart';
import 'package:vaya/data/services/location_tracker_service.dart';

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
  });
}
