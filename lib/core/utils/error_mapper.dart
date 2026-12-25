import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vaya/data/services/location_tracker_service.dart';
// Gene - Dec, 25, 2026: map media permission/size errors and Postgres check violations
import 'package:vaya/data/services/media_service.dart';

// Gene - Dec, 23, 2026: turn raw exceptions into short user-facing messages
abstract final class ErrorMapper {
  static String friendlyMessage(Object error) {
    if (error is LocationTrackerException) {
      return error.message;
    }

    if (error is MediaServiceException) {
      return error.message;
    }

    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('invalid login credentials') ||
          msg.contains('invalid email or password')) {
        return 'Invalid email or password.';
      }
      if (msg.contains('email not confirmed')) {
        return 'Email not confirmed. Check your inbox first.';
      }
      if (msg.contains('already registered') ||
          msg.contains('already exists')) {
        return 'An account with this email already exists.';
      }
      if (msg.contains('rate limit') ||
          msg.contains('too many requests') ||
          error.statusCode == '429') {
        return 'Too many attempts. Wait a moment and try again.';
      }
      if (msg.contains('password')) {
        return error.message;
      }
      final trimmed = error.message.trim();
      return trimmed.isNotEmpty
          ? trimmed
          : 'Sign-in failed. Please try again.';
    }

    if (error is PostgrestException) {
      if (error.code == '23505') {
        if (error.message.toLowerCase().contains('username')) {
          return 'That username is already taken.';
        }
        if (error.message.toLowerCase().contains('primary')) {
          return 'Primary vehicle conflict while syncing. Tap Sync Now to retry.';
        }
        return 'That record already exists.';
      }
      if (error.code == '23514') {
        return 'Some details exceed the allowed length or range. Check your inputs and try again.';
      }
      if (error.code == '42501') {
        return 'You do not have permission for this action.';
      }
      if (error.code == '23503') {
        return 'A linked record is missing. Refresh and try again.';
      }
      if (error.code == 'PGRST116') {
        return 'The requested record was not found.';
      }
      return 'Database request failed. Please try again.';
    }

    if (error is StorageException) {
      final status = error.statusCode;
      if (status == '413') {
        return 'Image is too large. Max size is 10 MB.';
      }
      if (status == '415') {
        return 'Unsupported image format. Use JPEG, PNG, WebP, or HEIC.';
      }
      return 'Could not upload media. Check your connection and try again.';
    }

    if (error is TimeoutException) {
      return 'Network request timed out. Changes stay saved locally and will sync when online.';
    }

    if (_isNetworkError(error)) {
      return 'Network connection failed. Changes stay saved locally and will sync when online.';
    }

    if (error is StateError) {
      final msg = error.message.trim();
      return msg.isNotEmpty ? msg : 'Something went wrong. Please try again.';
    }

    final typeName = error.runtimeType.toString();
    if (typeName.contains('AdminAccessDeniedException')) {
      return error.toString();
    }

    return 'Something went wrong. Please try again.';
  }

  // Avoid importing dart:io here so web builds keep working.
  static bool _isNetworkError(Object error) {
    final typeName = error.runtimeType.toString();
    if (typeName.contains('SocketException') ||
        typeName.contains('ClientException') ||
        typeName.contains('HandshakeException')) {
      return true;
    }
    final text = error.toString().toLowerCase();
    return text.contains('socketexception') ||
        text.contains('failed host lookup') ||
        text.contains('connection refused') ||
        text.contains('network is unreachable') ||
        text.contains('xmlhttprequest error') ||
        text.contains('failed to fetch');
  }
}
