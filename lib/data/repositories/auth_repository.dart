import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// Gene - Dec, 25, 2026: support auth deep-link redirects, password recovery, sign-out data wipe, and account deletion
import 'package:vaya/core/config/app_env.dart';
import 'package:vaya/core/providers/database_provider.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/remote/supabase_client_provider.dart';
import 'package:vaya/data/remote/supabase_sync_service.dart';
import 'package:vaya/data/services/media_service.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';

class PasswordRecoveryNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setPending(bool value) => state = value;
}

final passwordRecoveryPendingProvider =
    NotifierProvider<PasswordRecoveryNotifier, bool>(
  PasswordRecoveryNotifier.new,
);

class ActiveUserIdNotifier extends Notifier<String> {
  StreamSubscription<AuthState>? _sub;

  @override
  String build() {
    final supabase = ref.watch(supabaseClientProvider);
    final db = ref.watch(appDatabaseProvider);

    // Ensure local guest profile is always present on launch.
    unawaited(db.profileDao.ensureGuestProfile());

    _sub?.cancel();
    if (supabase != null) {
      _sub = supabase.auth.onAuthStateChange.listen((event) {
        if (event.event == AuthChangeEvent.passwordRecovery) {
          ref.read(passwordRecoveryPendingProvider.notifier).setPending(true);
        }
        final nextId = event.session?.user.id ?? DriverProfile.guestId;
        if (state != nextId) {
          state = nextId;
        }
        if (event.session?.user != null) {
          unawaited(_ensureCloudLocalProfile(db, event.session!.user));
        }
      });
      ref.onDispose(() => _sub?.cancel());

      final currentUser = supabase.auth.currentUser;
      if (currentUser != null) {
        unawaited(_ensureCloudLocalProfile(db, currentUser));
        return currentUser.id;
      }
    }

    return DriverProfile.guestId;
  }

  Future<void> _ensureCloudLocalProfile(AppDatabase db, User user) async {
    final existing = await db.profileDao.getById(user.id);
    if (existing != null) return;

    final now = DateTime.now().toUtc();
    final meta = user.userMetadata ?? const <String, dynamic>{};
    final emailPrefix = (user.email ?? 'driver').split('@').first;
    final username = (meta['username'] as String?)?.trim().isNotEmpty == true
        ? (meta['username'] as String).trim()
        : 'driver_${user.id.replaceAll('-', '').substring(0, 8)}';
    final displayName =
        (meta['display_name'] as String?)?.trim().isNotEmpty == true
            ? (meta['display_name'] as String).trim()
            : emailPrefix;

    await db.profileDao.upsertProfile(
      DriverProfile(
        id: user.id,
        username: username,
        displayName: displayName,
        preferredUnit: UnitSystem.metric,
        isGuest: false,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }
}

final activeUserIdProvider =
    NotifierProvider<ActiveUserIdNotifier, String>(ActiveUserIdNotifier.new);

final activeProfileProvider = StreamProvider<DriverProfile?>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final userId = ref.watch(activeUserIdProvider);
  return db.profileDao.watchById(userId);
});

// Gene - Dec, 23, 2026: distinguish immediate sign-in from email confirmation
enum SignUpOutcome { signedIn, emailConfirmationRequired }

class AuthRepository {
  // Gene - Dec, 6, 2026: use Dart 3.14 private named initializing formals
  /*
  AuthRepository({
    required AppDatabase db,
    required SupabaseClient? supabase,
  })  : this._db = db,
        this._supabase = supabase;
  */
  AuthRepository({
    required this._db,
    required this._supabase,
    this._prefs,
  });

  final AppDatabase _db;
  final SupabaseClient? _supabase;
  final SharedPreferences? _prefs;

  static const _kLastSyncedPrefix = 'vaya_last_synced_';

  bool get isSupabaseAvailable => _supabase != null;

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final client = _supabase;
    if (client == null) {
      throw StateError('Supabase is not configured in this build.');
    }
    final res = await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = res.user;
    if (user != null) {
      await _syncProfileRow(user);
    }
  }

  // Gene - Dec, 23, 2026: handle email-confirmation signup flow and password resets
  /*
  Future<void> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
    required String username,
  }) async {
    final client = _supabase;
    if (client == null) {
      throw StateError('Supabase is not configured in this build.');
    }
    final res = await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'display_name': displayName.trim(),
        'username': username.trim(),
      },
    );
    final user = res.user;
    if (user != null) {
      await _syncProfileRow(
        user,
        overrideDisplayName: displayName.trim(),
        overrideUsername: username.trim(),
      );
    }
  }
  */
  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
    required String username,
  }) async {
    final client = _supabase;
    if (client == null) {
      throw StateError('Supabase is not configured in this build.');
    }
    final res = await client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: AppEnv.effectiveAuthRedirectUrl,
      data: {
        'display_name': displayName.trim(),
        'username': username.trim(),
      },
    );
    if (res.session == null) {
      return SignUpOutcome.emailConfirmationRequired;
    }
    final user = res.user;
    if (user != null) {
      await _syncProfileRow(
        user,
        overrideDisplayName: displayName.trim(),
        overrideUsername: username.trim(),
      );
    }
    return SignUpOutcome.signedIn;
  }

  Future<void> sendPasswordReset(String email) async {
    final client = _supabase;
    if (client == null) {
      throw StateError('Supabase is not configured in this build.');
    }
    await client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: AppEnv.effectiveAuthRedirectUrl,
    );
  }

  // Gene - Dec, 25, 2026: complete password recovery and clear local user cache on sign-out or deletion
  Future<void> updatePassword(String newPassword) async {
    final client = _supabase;
    if (client == null) {
      throw StateError('Supabase is not configured in this build.');
    }
    await client.auth.updateUser(UserAttributes(password: newPassword));
  }

  /*
  Future<void> signOut() async {
    await _supabase?.auth.signOut();
  }
  */
  Future<void> signOut({String? userId}) async {
    final activeId = userId ?? _supabase?.auth.currentUser?.id;
    await _supabase?.auth.signOut();
    if (activeId != null && activeId != DriverProfile.guestId) {
      await _wipeLocalUserCache(activeId);
    }
  }

  Future<void> deleteAccount() async {
    final client = _supabase;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) {
      throw StateError('Sign in to a cloud account before deleting it.');
    }
    try {
      await SupabaseSyncService(client).deleteUserStorageFolder(userId);
    } catch (_) {
      // Proceed with account deletion even if storage folders are already empty.
    }
    await client.rpc('delete_own_account');
    try {
      await client.auth.signOut();
    } catch (_) {
      // Session is already invalidated once auth.users row is deleted.
    }
    await _wipeLocalUserCache(userId);
  }

  Future<void> _wipeLocalUserCache(String userId) async {
    final mediaPaths = await _db.profileDao.clearLocalUserData(userId);
    for (final path in mediaPaths) {
      await MediaService.deleteLocalFile(path);
    }
    await _prefs?.remove('$_kLastSyncedPrefix$userId');
  }

  Future<void> updateProfile({
    required DriverProfile current,
    required String displayName,
    required String username,
    String? bio,
  }) async {
    final now = DateTime.now().toUtc();
    // Gene - Dec, 23, 2026: clear bio explicitly when user saves blank text
    /*
    final updated = current.copyWith(
      displayName: displayName.trim(),
      username: username.trim(),
      bio: bio?.trim().isEmpty == true ? null : bio?.trim(),
      updatedAt: now,
    );
    */
    final trimmedBio = bio?.trim();
    final updated = current.copyWith(
      displayName: displayName.trim(),
      username: username.trim(),
      bio: trimmedBio,
      clearBio: trimmedBio == null || trimmedBio.isEmpty,
      updatedAt: now,
    );

    await _db.transaction(() async {
      await _db.profileDao.upsertProfile(updated);
      if (!updated.isGuest) {
        await _db.syncOutboxDao.enqueue(
          entityType: 'profile',
          entityId: updated.id,
          operation: 'upsert',
        );
      }
    });
  }

  Future<int> countUnclaimedGuestItems() async {
    final guestVehicles =
        await _db.vehiclesDao.getPendingForUser(DriverProfile.guestId);
    final guestDrives = await _db.drivesDao
        .watchFinishedDrives(DriverProfile.guestId)
        .first;
    return guestVehicles.length + guestDrives.length;
  }

  Future<int> claimGuestData(String targetUserId) {
    return _db.profileDao.claimGuestData(targetUserId);
  }

  Future<void> _syncProfileRow(
    User user, {
    String? overrideDisplayName,
    String? overrideUsername,
  }) async {
    final existing = await _db.profileDao.getById(user.id);
    if (existing != null && overrideDisplayName == null) return;

    final now = DateTime.now().toUtc();
    final emailPrefix = (user.email ?? 'driver').split('@').first;
    await _db.profileDao.upsertProfile(
      DriverProfile(
        id: user.id,
        username: overrideUsername ??
            existing?.username ??
            'driver_${user.id.replaceAll('-', '').substring(0, 8)}',
        displayName:
            overrideDisplayName ?? existing?.displayName ?? emailPrefix,
        avatarUrl: existing?.avatarUrl,
        bio: existing?.bio,
        preferredUnit: existing?.preferredUnit ?? UnitSystem.metric,
        isGuest: false,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      ),
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    db: ref.watch(appDatabaseProvider),
    supabase: ref.watch(supabaseClientProvider),
    prefs: ref.watch(sharedPreferencesProvider),
  );
});
