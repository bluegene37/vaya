import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// Gene - Dec, 25, 2026: add redirectTo on password reset, recovery state, server KPIs, and pagination
import 'package:vaya/core/config/app_env.dart';
import 'package:vaya/data/remote/supabase_client_provider.dart';
import 'package:vaya/domain/models/enums.dart';

@immutable
class AdminDriverItem {
  const AdminDriverItem({
    required this.id,
    required this.username,
    required this.displayName,
    required this.preferredUnit,
    required this.createdAt,
  });

  final String id;
  final String username;
  final String displayName;
  final UnitSystem preferredUnit;
  final DateTime createdAt;

  factory AdminDriverItem.fromJson(Map<String, dynamic> json) {
    return AdminDriverItem(
      id: json['id'] as String? ?? '',
      username: json['username'] as String? ?? '',
      displayName: json['display_name'] as String? ?? 'Driver',
      preferredUnit: UnitSystem.fromKey(json['preferred_unit'] as String?),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

@immutable
class AdminVehicleItem {
  const AdminVehicleItem({
    required this.id,
    required this.userId,
    required this.type,
    required this.nickname,
    required this.make,
    required this.model,
    this.year,
    this.engineSpec,
    this.horsepower,
    this.isPrimary = false,
  });

  final String id;
  final String userId;
  final VehicleType type;
  final String nickname;
  final String make;
  final String model;
  final int? year;
  final String? engineSpec;
  final int? horsepower;
  final bool isPrimary;

  String get displayLabel {
    final base = [if (year != null) year.toString(), make, model].join(' ').trim();
    if (nickname.trim().isNotEmpty) return '$nickname ($base)';
    return base.isNotEmpty ? base : 'Vehicle';
  }

  factory AdminVehicleItem.fromJson(Map<String, dynamic> json) {
    return AdminVehicleItem(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      type: VehicleType.fromKey(json['type'] as String?),
      nickname: json['nickname'] as String? ?? '',
      make: json['make'] as String? ?? '',
      model: json['model'] as String? ?? '',
      year: (json['year'] as num?)?.toInt(),
      engineSpec: json['engine_spec'] as String?,
      horsepower: (json['horsepower'] as num?)?.toInt(),
      isPrimary: json['is_primary'] as bool? ?? false,
    );
  }
}

@immutable
class AdminDriveItem {
  const AdminDriveItem({
    required this.id,
    required this.userId,
    required this.title,
    required this.mode,
    required this.visibility,
    required this.startedAt,
    required this.distanceMeters,
    required this.durationSec,
    required this.maxSpeedMps,
    required this.avgSpeedMps,
  });

  final String id;
  final String userId;
  final String title;
  final DriveMode mode;
  final DriveVisibility visibility;
  final DateTime startedAt;
  final double distanceMeters;
  final int durationSec;
  final double maxSpeedMps;
  final double avgSpeedMps;

  factory AdminDriveItem.fromJson(Map<String, dynamic> json) {
    return AdminDriveItem(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      title: json['title'] as String? ?? 'Drive',
      mode: DriveMode.fromKey(json['mode'] as String?),
      visibility: DriveVisibility.fromKey(json['visibility'] as String?),
      startedAt: DateTime.tryParse(json['started_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      distanceMeters: (json['distance_m'] as num?)?.toDouble() ?? 0,
      durationSec: (json['duration_sec'] as num?)?.toInt() ?? 0,
      maxSpeedMps: (json['max_speed_mps'] as num?)?.toDouble() ?? 0,
      avgSpeedMps: (json['avg_speed_mps'] as num?)?.toDouble() ?? 0,
    );
  }
}

@immutable
class AdminExactTotals {
  const AdminExactTotals({
    required this.totalDrivers,
    required this.totalVehicles,
    required this.totalCars,
    required this.totalMotorcycles,
    required this.totalDrives,
    required this.publicDrives,
    required this.totalDistanceMeters,
    required this.peakSpeedMps,
  });

  final int totalDrivers;
  final int totalVehicles;
  final int totalCars;
  final int totalMotorcycles;
  final int totalDrives;
  final int publicDrives;
  final double totalDistanceMeters;
  final double peakSpeedMps;

  factory AdminExactTotals.fromJson(Map<String, dynamic> json) {
    return AdminExactTotals(
      totalDrivers: (json['total_drivers'] as num?)?.toInt() ?? 0,
      totalVehicles: (json['total_vehicles'] as num?)?.toInt() ?? 0,
      totalCars: (json['total_cars'] as num?)?.toInt() ?? 0,
      totalMotorcycles: (json['total_motorcycles'] as num?)?.toInt() ?? 0,
      totalDrives: (json['total_drives'] as num?)?.toInt() ?? 0,
      publicDrives: (json['public_drives'] as num?)?.toInt() ?? 0,
      totalDistanceMeters: (json['total_distance_m'] as num?)?.toDouble() ?? 0,
      peakSpeedMps: (json['peak_speed_mps'] as num?)?.toDouble() ?? 0,
    );
  }
}

@immutable
class AdminOverviewData {
  const AdminOverviewData({
    this.drivers = const [],
    this.vehicles = const [],
    this.drives = const [],
    this.exactTotals,
    this.hasMoreDrivers = false,
    this.hasMoreVehicles = false,
    this.hasMoreDrives = false,
  });

  final List<AdminDriverItem> drivers;
  final List<AdminVehicleItem> vehicles;
  final List<AdminDriveItem> drives;
  final AdminExactTotals? exactTotals;
  final bool hasMoreDrivers;
  final bool hasMoreVehicles;
  final bool hasMoreDrives;

  int get totalDrivers => exactTotals?.totalDrivers ?? drivers.length;
  int get totalVehicles => exactTotals?.totalVehicles ?? vehicles.length;
  int get totalCars =>
      exactTotals?.totalCars ??
      vehicles.where((v) => v.type == VehicleType.car).length;
  int get totalMotorcycles =>
      exactTotals?.totalMotorcycles ??
      vehicles.where((v) => v.type == VehicleType.motorcycle).length;
  int get totalDrives => exactTotals?.totalDrives ?? drives.length;
  int get publicDrivesCount =>
      exactTotals?.publicDrives ??
      drives.where((d) => d.visibility == DriveVisibility.public).length;

  double get totalDistanceMeters =>
      exactTotals?.totalDistanceMeters ??
      drives.fold(0.0, (sum, d) => sum + d.distanceMeters);

  double get peakSpeedMps {
    if (exactTotals != null) return exactTotals!.peakSpeedMps;
    var maxSpeed = 0.0;
    for (final d in drives) {
      if (d.maxSpeedMps > maxSpeed) maxSpeed = d.maxSpeedMps;
    }
    return maxSpeed;
  }

  AdminOverviewData copyWith({
    List<AdminDriverItem>? drivers,
    List<AdminVehicleItem>? vehicles,
    List<AdminDriveItem>? drives,
    AdminExactTotals? exactTotals,
    bool? hasMoreDrivers,
    bool? hasMoreVehicles,
    bool? hasMoreDrives,
  }) {
    return AdminOverviewData(
      drivers: drivers ?? this.drivers,
      vehicles: vehicles ?? this.vehicles,
      drives: drives ?? this.drives,
      exactTotals: exactTotals ?? this.exactTotals,
      hasMoreDrivers: hasMoreDrivers ?? this.hasMoreDrivers,
      hasMoreVehicles: hasMoreVehicles ?? this.hasMoreVehicles,
      hasMoreDrives: hasMoreDrives ?? this.hasMoreDrives,
    );
  }
}

// Gene - Dec, 23, 2026: enforce admin role check and add testable overrides
enum AdminAccessStatus {
  unconfigured,
  unauthenticated,
  verifying,
  authorized,
  denied,
}

class AdminAccessDeniedException implements Exception {
  const AdminAccessDeniedException([
    this.message =
        'Admin privileges are required to use the Vaya Admin Console.',
  ]);

  final String message;

  @override
  String toString() => message;
}

@immutable
class AdminAuthSnapshot {
  const AdminAuthSnapshot({
    required this.isConfigured,
    this.userId,
    this.isAdmin,
  });

  final bool isConfigured;
  final String? userId;
  final bool? isAdmin;
}

/// Optional test override so widget tests can exercise unauth, denied, and
/// authorized states without a live Supabase instance.
final adminAuthOverrideProvider = Provider<AdminAuthSnapshot?>((ref) => null);

typedef AdminOverviewLoader = Future<AdminOverviewData> Function(
  SupabaseClient client,
  User user,
);

final adminOverviewLoaderProvider = Provider<AdminOverviewLoader>(
  (ref) => _defaultLoadAdminOverview,
);

const int _adminPageSize = 50;

Future<AdminOverviewData> _defaultLoadAdminOverview(
  SupabaseClient client,
  User user,
) async {
  final roleRow = await client
      .from('profiles')
      .select('role')
      .eq('id', user.id)
      .maybeSingle();
  if (roleRow?['role'] != 'admin') {
    throw const AdminAccessDeniedException();
  }

  AdminExactTotals? exactTotals;
  try {
    final rpcData = await client.rpc('admin_dashboard_summary');
    if (rpcData is List && rpcData.isNotEmpty && rpcData.first is Map) {
      exactTotals = AdminExactTotals.fromJson(
        Map<String, dynamic>.from(rpcData.first as Map),
      );
    } else if (rpcData is Map) {
      exactTotals = AdminExactTotals.fromJson(
        Map<String, dynamic>.from(rpcData),
      );
    }
  } catch (_) {
    // Fall back to loaded page totals if migration 0004 is not applied yet.
  }

  final results = await Future.wait<List<dynamic>>([
    client
        .from('profiles')
        .select('id, username, display_name, preferred_unit, created_at')
        .order('created_at', ascending: false)
        .range(0, _adminPageSize),
    client
        .from('vehicles')
        .select(
          'id, user_id, type, nickname, make, model, year, engine_spec, horsepower, is_primary, deleted_at',
        )
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false)
        .range(0, _adminPageSize),
    client
        .from('drives')
        .select(
          'id, user_id, title, mode, visibility, started_at, distance_m, duration_sec, max_speed_mps, avg_speed_mps, deleted_at',
        )
        .isFilter('deleted_at', null)
        .order('started_at', ascending: false)
        .range(0, _adminPageSize),
  ]);

  final rawDrivers = results[0]
      .whereType<Map<String, dynamic>>()
      .map(AdminDriverItem.fromJson)
      .toList();
  final rawVehicles = results[1]
      .whereType<Map<String, dynamic>>()
      .map(AdminVehicleItem.fromJson)
      .toList();
  final rawDrives = results[2]
      .whereType<Map<String, dynamic>>()
      .map(AdminDriveItem.fromJson)
      .toList();

  return AdminOverviewData(
    drivers: rawDrivers.take(_adminPageSize).toList(),
    vehicles: rawVehicles.take(_adminPageSize).toList(),
    drives: rawDrives.take(_adminPageSize).toList(),
    exactTotals: exactTotals,
    hasMoreDrivers: rawDrivers.length > _adminPageSize,
    hasMoreVehicles: rawVehicles.length > _adminPageSize,
    hasMoreDrives: rawDrives.length > _adminPageSize,
  );
}

class AdminPasswordRecoveryNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setPending(bool value) => state = value;
}

final adminPasswordRecoveryPendingProvider =
    NotifierProvider<AdminPasswordRecoveryNotifier, bool>(
  AdminPasswordRecoveryNotifier.new,
);

class AdminSessionNotifier extends Notifier<User?> {
  StreamSubscription<AuthState>? _sub;

  @override
  User? build() {
    final client = ref.watch(supabaseClientProvider);
    _sub?.cancel();
    if (client == null) return null;

    _sub = client.auth.onAuthStateChange.listen((event) {
      if (event.event == AuthChangeEvent.passwordRecovery) {
        ref.read(adminPasswordRecoveryPendingProvider.notifier).setPending(true);
      }
      state = event.session?.user;
    });
    ref.onDispose(() => _sub?.cancel());

    return client.auth.currentUser;
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) {
      throw StateError('Supabase is not configured in this build.');
    }
    await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> resetPassword(String email) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) {
      throw StateError('Supabase is not configured in this build.');
    }
    await client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: AppEnv.effectiveAuthRedirectUrl,
    );
  }

  Future<void> updatePassword(String newPassword) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) {
      throw StateError('Supabase is not configured in this build.');
    }
    await client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> signOut() async {
    await ref.read(supabaseClientProvider)?.auth.signOut();
  }
}

final adminSessionProvider =
    NotifierProvider<AdminSessionNotifier, User?>(AdminSessionNotifier.new);

class AdminDashboardNotifier extends AsyncNotifier<AdminOverviewData> {
  @override
  Future<AdminOverviewData> build() async {
    final override = ref.watch(adminAuthOverrideProvider);
    if (override != null) {
      if (!override.isConfigured || override.userId == null) {
        return const AdminOverviewData();
      }
      if (override.isAdmin != true) {
        throw const AdminAccessDeniedException();
      }
      return const AdminOverviewData();
    }

    final client = ref.watch(supabaseClientProvider);
    final user = ref.watch(adminSessionProvider);
    if (client == null || user == null) {
      return const AdminOverviewData();
    }
    final loader = ref.read(adminOverviewLoaderProvider);
    return loader(client, user);
  }

  Future<void> refresh() async {
    final override = ref.read(adminAuthOverrideProvider);
    if (override != null) {
      if (override.isAdmin == false) {
        state = AsyncError(
          const AdminAccessDeniedException(),
          StackTrace.current,
        );
      }
      return;
    }
    final client = ref.read(supabaseClientProvider);
    final user = ref.read(adminSessionProvider);
    if (client == null || user == null) return;
    final loader = ref.read(adminOverviewLoaderProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => loader(client, user));
  }

  // Gene - Dec, 25, 2026: support incremental pagination for drivers, vehicles, and drives
  Future<void> loadMoreDrivers() async {
    final current = state.value;
    final client = ref.read(supabaseClientProvider);
    if (current == null || client == null || !current.hasMoreDrivers) return;
    final offset = current.drivers.length;
    final raw = await client
        .from('profiles')
        .select('id, username, display_name, preferred_unit, created_at')
        .order('created_at', ascending: false)
        .range(offset, offset + _adminPageSize);
    final next = (raw as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(AdminDriverItem.fromJson)
        .toList();
    state = AsyncData(
      current.copyWith(
        drivers: [...current.drivers, ...next.take(_adminPageSize)],
        hasMoreDrivers: next.length > _adminPageSize,
      ),
    );
  }

  Future<void> loadMoreVehicles() async {
    final current = state.value;
    final client = ref.read(supabaseClientProvider);
    if (current == null || client == null || !current.hasMoreVehicles) return;
    final offset = current.vehicles.length;
    final raw = await client
        .from('vehicles')
        .select(
          'id, user_id, type, nickname, make, model, year, engine_spec, horsepower, is_primary, deleted_at',
        )
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false)
        .range(offset, offset + _adminPageSize);
    final next = (raw as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(AdminVehicleItem.fromJson)
        .toList();
    state = AsyncData(
      current.copyWith(
        vehicles: [...current.vehicles, ...next.take(_adminPageSize)],
        hasMoreVehicles: next.length > _adminPageSize,
      ),
    );
  }

  Future<void> loadMoreDrives() async {
    final current = state.value;
    final client = ref.read(supabaseClientProvider);
    if (current == null || client == null || !current.hasMoreDrives) return;
    final offset = current.drives.length;
    final raw = await client
        .from('drives')
        .select(
          'id, user_id, title, mode, visibility, started_at, distance_m, duration_sec, max_speed_mps, avg_speed_mps, deleted_at',
        )
        .isFilter('deleted_at', null)
        .order('started_at', ascending: false)
        .range(offset, offset + _adminPageSize);
    final next = (raw as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(AdminDriveItem.fromJson)
        .toList();
    state = AsyncData(
      current.copyWith(
        drives: [...current.drives, ...next.take(_adminPageSize)],
        hasMoreDrives: next.length > _adminPageSize,
      ),
    );
  }

  /*
  Future<AdminOverviewData> _fetch(SupabaseClient client) async {
    final results = await Future.wait<List<dynamic>>([
      client
          .from('profiles')
          .select('id, username, display_name, preferred_unit, created_at')
          .order('created_at', ascending: false)
          .limit(200),
      client
          .from('vehicles')
          .select(
            'id, user_id, type, nickname, make, model, year, engine_spec, horsepower, is_primary, deleted_at',
          )
          .isFilter('deleted_at', null)
          .order('created_at', ascending: false)
          .limit(200),
      client
          .from('drives')
          .select(
            'id, user_id, title, mode, visibility, started_at, distance_m, duration_sec, max_speed_mps, avg_speed_mps, deleted_at',
          )
          .isFilter('deleted_at', null)
          .order('started_at', ascending: false)
          .limit(200),
    ]);

    final drivers = results[0]
        .whereType<Map<String, dynamic>>()
        .map(AdminDriverItem.fromJson)
        .toList();
    final vehicles = results[1]
        .whereType<Map<String, dynamic>>()
        .map(AdminVehicleItem.fromJson)
        .toList();
    final drives = results[2]
        .whereType<Map<String, dynamic>>()
        .map(AdminDriveItem.fromJson)
        .toList();

    return AdminOverviewData(
      drivers: drivers,
      vehicles: vehicles,
      drives: drives,
    );
  }
  */
}

final adminDashboardProvider =
    AsyncNotifierProvider<AdminDashboardNotifier, AdminOverviewData>(
  AdminDashboardNotifier.new,
);
