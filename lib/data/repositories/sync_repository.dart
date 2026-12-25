import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/core/providers/database_provider.dart';
import 'package:vaya/core/providers/settings_providers.dart';
// Gene - Dec, 23, 2026: map sync failures to clean messages
import 'package:vaya/core/utils/error_mapper.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/remote/supabase_client_provider.dart';
import 'package:vaya/data/remote/supabase_sync_service.dart';
import 'package:vaya/data/repositories/auth_repository.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';

enum SyncEnginePhase {
  unconfigured,
  localGuest,
  idle,
  syncing,
  synced,
  offline,
  error,
}

class SyncStatusSnapshot {
  const SyncStatusSnapshot({
    this.phase = SyncEnginePhase.localGuest,
    this.pendingCount = 0,
    this.lastSyncedAt,
    this.lastError,
  });

  final SyncEnginePhase phase;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final String? lastError;

  SyncStatusSnapshot copyWith({
    SyncEnginePhase? phase,
    int? pendingCount,
    DateTime? lastSyncedAt,
    String? lastError,
  }) {
    return SyncStatusSnapshot(
      phase: phase ?? this.phase,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: lastError,
    );
  }
}

class SyncRepository {
  // Gene - Dec, 6, 2026: use Dart 3.14 private named initializing formals
  /*
  SyncRepository({
    required AppDatabase db,
    required SharedPreferences prefs,
    required SupabaseSyncService? remote,
  })  : this._db = db,
        this._prefs = prefs,
        this._remote = remote;
  */
  SyncRepository({
    required this._db,
    required this._prefs,
    required this._remote,
  });

  final AppDatabase _db;
  final SharedPreferences _prefs;
  final SupabaseSyncService? _remote;

  static const _kLastSyncedPrefix = 'vaya_last_synced_';

  DateTime? getLastSynced(String userId) {
    final raw = _prefs.getString('$_kLastSyncedPrefix$userId');
    return raw == null ? null : DateTime.tryParse(raw)?.toUtc();
  }

  // Gene - Dec, 25, 2026: clear sync watermark when signing out or deleting an account
  Future<void> clearLastSynced(String userId) async {
    await _prefs.remove('$_kLastSyncedPrefix$userId');
  }

  // Gene - Dec, 23, 2026: isolate users, cap retries, pull profile, and use server watermark
  static const int maxAutoRetries = 5;

  Future<void> syncAll(String userId, {bool forceRetry = false}) async {
    final remote = _remote;
    if (remote == null || userId == DriverProfile.guestId) return;

    Object? firstError;
    final failedVehicleIds = <String>{};

    // 1. Push pending outbox items in dependency order.
    // Gene - Dec, 25, 2026: push non-primary and deleted vehicles before active primary vehicles
    final rawPending = await _db.syncOutboxDao.getPendingOrdered();
    final vehiclePrimaryFlag = <String, bool>{};
    for (final item in rawPending) {
      if (item.entityType == 'vehicle') {
        final v = await _db.vehiclesDao.getById(item.entityId);
        vehiclePrimaryFlag[item.entityId] =
            v != null && v.isPrimary && v.deletedAt == null;
      }
    }
    const entityPriority = {'profile': 0, 'vehicle': 1, 'drive': 2};
    final pending = List<SyncOutboxRow>.from(rawPending)
      ..sort((a, b) {
        final pa = entityPriority[a.entityType] ?? 9;
        final pb = entityPriority[b.entityType] ?? 9;
        if (pa != pb) return pa.compareTo(pb);
        if (a.entityType == 'vehicle' && b.entityType == 'vehicle') {
          final aPrim = (vehiclePrimaryFlag[a.entityId] ?? false) ? 1 : 0;
          final bPrim = (vehiclePrimaryFlag[b.entityId] ?? false) ? 1 : 0;
          if (aPrim != bPrim) return aPrim.compareTo(bPrim);
        }
        return a.createdAt.compareTo(b.createdAt);
      });
    for (final item in pending) {
      if (!forceRetry && item.retryCount >= maxAutoRetries) {
        continue;
      }

      try {
        switch (item.entityType) {
          case 'profile':
            final profile = await _db.profileDao.getById(item.entityId);
            if (profile != null && profile.id != userId) {
              // Belongs to another signed-in user; leave it queued.
              continue;
            }
            if (profile != null) {
              await remote.upsertProfile(profile);
            }
            break;
          case 'vehicle':
            final vehicle = await _db.vehiclesDao.getById(item.entityId);
            if (vehicle != null && vehicle.userId != userId) {
              continue;
            }
            if (vehicle != null) {
              final url = vehicle.deletedAt == null
                  ? await remote.uploadVehiclePhoto(vehicle)
                  : vehicle.photoUrl;
              await remote.upsertVehicle(vehicle, photoUrl: url);
              await _db.vehiclesDao.upsertVehicle(
                vehicle.copyWith(photoUrl: url, syncState: SyncState.synced),
                queueSync: false,
              );
            }
            break;
          case 'drive':
            final drive = await _db.drivesDao.getById(item.entityId);
            if (drive != null && drive.userId != userId) {
              continue;
            }
            if (drive != null &&
                drive.vehicleId != null &&
                failedVehicleIds.contains(drive.vehicleId)) {
              // Wait until the parent vehicle uploads cleanly.
              continue;
            }
            if (drive != null && !drive.isRecording) {
              final urls = drive.deletedAt == null
                  ? await remote.uploadDrivePhotos(drive)
                  : drive.photoUrls;
              await remote.upsertDrive(drive, photoUrls: urls);
              await _db.drivesDao.upsertDrive(
                drive.copyWith(photoUrls: urls, syncState: SyncState.synced),
                queueSync: false,
              );
            }
            break;
        }
        await _db.syncOutboxDao.markDone(item.id);
      } catch (e) {
        if (item.entityType == 'vehicle') {
          failedVehicleIds.add(item.entityId);
        }
        firstError ??= e;
        await _db.syncOutboxDao.recordError(
          item.id,
          ErrorMapper.friendlyMessage(e),
        );
      }
    }

    // 2. Pull remote changes updated since last sync using LWW on updatedAt.
    final since = getLastSynced(userId);
    DateTime? latestServerUpdatedAt = since;

    void trackWatermark(DateTime candidate) {
      final utc = candidate.toUtc();
      if (latestServerUpdatedAt == null ||
          utc.isAfter(latestServerUpdatedAt!)) {
        latestServerUpdatedAt = utc;
      }
    }

    final remoteProfile = await remote.pullProfile(userId);
    if (remoteProfile != null) {
      trackWatermark(remoteProfile.updatedAt);
      final localProfile = await _db.profileDao.getById(userId);
      if (localProfile == null ||
          remoteProfile.updatedAt.isAfter(localProfile.updatedAt)) {
        await _db.profileDao.upsertProfile(remoteProfile);
      }
    }

    final remoteVehicles = await remote.pullVehicles(userId, since: since);
    for (final rv in remoteVehicles) {
      trackWatermark(rv.updatedAt);
      final local = await _db.vehiclesDao.getById(rv.id);
      if (local == null || rv.updatedAt.isAfter(local.updatedAt)) {
        await _db.vehiclesDao.upsertVehicle(
          rv.copyWith(photoPath: local?.photoPath),
          queueSync: false,
        );
      }
    }

    final remoteDrives = await remote.pullDrives(userId, since: since);
    for (final rd in remoteDrives) {
      trackWatermark(rd.updatedAt);
      final local = await _db.drivesDao.getById(rd.id);
      if (local == null || rd.updatedAt.isAfter(local.updatedAt)) {
        await _db.drivesDao.upsertDrive(
          rd.copyWith(photoPaths: local?.photoPaths ?? const []),
          queueSync: false,
        );
      }
    }

    // Keep a 2-second overlap against clock skew without moving backwards.
    final rawNext = latestServerUpdatedAt;
    if (rawNext != null) {
      final candidate = rawNext.subtract(const Duration(seconds: 2));
      final nextWatermark =
          since != null && candidate.isBefore(since) ? since : candidate;
      await _prefs.setString(
        '$_kLastSyncedPrefix$userId',
        nextWatermark.toUtc().toIso8601String(),
      );
    }

    if (firstError != null) {
      throw StateError(ErrorMapper.friendlyMessage(firstError));
    }
  }

  /*
  Future<void> syncAll(String userId) async {
    final remote = _remote;
    if (remote == null || userId == DriverProfile.guestId) return;

    // 1. Push pending outbox items in dependency order.
    final pending = await _db.syncOutboxDao.getPendingOrdered();
    for (final item in pending) {
      try {
        switch (item.entityType) {
          case 'profile':
            final profile = await _db.profileDao.getById(item.entityId);
            if (profile != null && profile.id == userId) {
              await remote.upsertProfile(profile);
            }
            break;
          case 'vehicle':
            final vehicle = await _db.vehiclesDao.getById(item.entityId);
            if (vehicle != null && vehicle.userId == userId) {
              final url = vehicle.deletedAt == null
                  ? await remote.uploadVehiclePhoto(vehicle)
                  : vehicle.photoUrl;
              await remote.upsertVehicle(vehicle, photoUrl: url);
              await _db.vehiclesDao.upsertVehicle(
                vehicle.copyWith(photoUrl: url, syncState: SyncState.synced),
                queueSync: false,
              );
            }
            break;
          case 'drive':
            final drive = await _db.drivesDao.getById(item.entityId);
            if (drive != null && drive.userId == userId && !drive.isRecording) {
              final urls = drive.deletedAt == null
                  ? await remote.uploadDrivePhotos(drive)
                  : drive.photoUrls;
              await remote.upsertDrive(drive, photoUrls: urls);
              await _db.drivesDao.upsertDrive(
                drive.copyWith(photoUrls: urls, syncState: SyncState.synced),
                queueSync: false,
              );
            }
            break;
        }
        await _db.syncOutboxDao.markDone(item.id);
      } catch (e) {
        await _db.syncOutboxDao.recordError(item.id, e.toString());
        rethrow;
      }
    }

    // 2. Pull remote changes updated since last sync using LWW on updatedAt.
    final since = getLastSynced(userId);
    final remoteVehicles = await remote.pullVehicles(userId, since: since);
    for (final rv in remoteVehicles) {
      final local = await _db.vehiclesDao.getById(rv.id);
      if (local == null || rv.updatedAt.isAfter(local.updatedAt)) {
        await _db.vehiclesDao.upsertVehicle(
          rv.copyWith(photoPath: local?.photoPath),
          queueSync: false,
        );
      }
    }

    final remoteDrives = await remote.pullDrives(userId, since: since);
    for (final rd in remoteDrives) {
      final local = await _db.drivesDao.getById(rd.id);
      if (local == null || rd.updatedAt.isAfter(local.updatedAt)) {
        await _db.drivesDao.upsertDrive(
          rd.copyWith(photoPaths: local?.photoPaths ?? const []),
          queueSync: false,
        );
      }
    }

    await _prefs.setString(
      '$_kLastSyncedPrefix$userId',
      DateTime.now().toUtc().toIso8601String(),
    );
  }
  */
}

final syncRepositoryProvider = Provider<SyncRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return SyncRepository(
    db: ref.watch(appDatabaseProvider),
    prefs: ref.watch(sharedPreferencesProvider),
    remote: client == null ? null : SupabaseSyncService(client),
  );
});

class SyncStatusNotifier extends Notifier<SyncStatusSnapshot> {
  StreamSubscription<int>? _outboxSub;
  StreamSubscription<int>? _freshOutboxSub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _autoSyncDebounce;
  bool _syncRunning = false;

  @override
  SyncStatusSnapshot build() {
    final supabase = ref.watch(supabaseClientProvider);
    final userId = ref.watch(activeUserIdProvider);
    final db = ref.watch(appDatabaseProvider);
    final repo = ref.watch(syncRepositoryProvider);

    _outboxSub?.cancel();
    _freshOutboxSub?.cancel();
    _autoSyncDebounce?.cancel();

    // Gene - Dec, 25, 2026: guard async listeners and auto-sync timer against firing after provider disposal
    var disposed = false;

    // Gene - Dec, 25, 2026: scope outbox count to active user and auto-sync new edits while online
    /*
    _outboxSub = db.syncOutboxDao.watchPendingCount().listen((count) {
      state = state.copyWith(pendingCount: count);
    });
    */
    if (userId != DriverProfile.guestId) {
      _outboxSub =
          db.syncOutboxDao.watchPendingCountForUser(userId).listen((count) {
        if (disposed) return;
        state = state.copyWith(pendingCount: count);
      });
    } else {
      _outboxSub = null;
    }

    _connSub?.cancel();
    if (supabase != null && userId != DriverProfile.guestId) {
      _freshOutboxSub = db.syncOutboxDao
          .watchFreshPendingCountForUser(userId)
          .listen((freshCount) {
        if (disposed) return;
        if (freshCount > 0 && !_syncRunning) {
          _autoSyncDebounce?.cancel();
          _autoSyncDebounce = Timer(const Duration(milliseconds: 1200), () {
            if (!disposed &&
                !_syncRunning &&
                state.phase != SyncEnginePhase.offline) {
              unawaited(syncNow());
            }
          });
        }
      });

      _connSub = Connectivity().onConnectivityChanged.listen((results) {
        if (disposed) return;
        final online = results.any((r) => r != ConnectivityResult.none);
        if (online && !_syncRunning) {
          unawaited(syncNow());
        } else if (!online) {
          state = state.copyWith(phase: SyncEnginePhase.offline);
        }
      });
    } else {
      _freshOutboxSub = null;
      _connSub = null;
    }

    ref.onDispose(() {
      disposed = true;
      _outboxSub?.cancel();
      _freshOutboxSub?.cancel();
      _connSub?.cancel();
      _autoSyncDebounce?.cancel();
    });

    if (supabase == null) {
      return const SyncStatusSnapshot(phase: SyncEnginePhase.unconfigured);
    }
    if (userId == DriverProfile.guestId) {
      return const SyncStatusSnapshot(phase: SyncEnginePhase.localGuest);
    }

    return SyncStatusSnapshot(
      phase: SyncEnginePhase.idle,
      lastSyncedAt: repo.getLastSynced(userId),
    );
  }

  // Gene - Dec, 23, 2026: pass forceRetry on manual sync and friendly error text
  Future<void> syncNow({bool forceRetry = false}) async {
    final supabase = ref.read(supabaseClientProvider);
    final userId = ref.read(activeUserIdProvider);
    if (supabase == null || userId == DriverProfile.guestId || _syncRunning) {
      return;
    }

    _syncRunning = true;
    state = state.copyWith(phase: SyncEnginePhase.syncing, lastError: null);

    try {
      final repo = ref.read(syncRepositoryProvider);
      await repo.syncAll(userId, forceRetry: forceRetry);
      state = state.copyWith(
        phase: SyncEnginePhase.synced,
        lastSyncedAt: repo.getLastSynced(userId) ?? DateTime.now().toUtc(),
      );
    } catch (e) {
      state = state.copyWith(
        phase: SyncEnginePhase.error,
        lastError: ErrorMapper.friendlyMessage(e),
      );
    } finally {
      _syncRunning = false;
    }
  }

  /*
  Future<void> syncNow() async {
    final supabase = ref.read(supabaseClientProvider);
    final userId = ref.read(activeUserIdProvider);
    if (supabase == null || userId == DriverProfile.guestId || _syncRunning) {
      return;
    }

    _syncRunning = true;
    state = state.copyWith(phase: SyncEnginePhase.syncing, lastError: null);

    try {
      final repo = ref.read(syncRepositoryProvider);
      await repo.syncAll(userId);
      state = state.copyWith(
        phase: SyncEnginePhase.synced,
        lastSyncedAt: repo.getLastSynced(userId) ?? DateTime.now().toUtc(),
      );
    } catch (e) {
      state = state.copyWith(
        phase: SyncEnginePhase.error,
        lastError: e.toString(),
      );
    } finally {
      _syncRunning = false;
    }
  }
  */
}

final syncStatusProvider =
    NotifierProvider<SyncStatusNotifier, SyncStatusSnapshot>(
  SyncStatusNotifier.new,
);
