// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
// Gene - Dec, 25, 2026: surface friendly errors during account deletion and sync
import 'package:vaya/core/utils/error_mapper.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/kpi_card.dart';
// Gene - Dec, 6, 2026: use NeuSurface across Profile cards
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/core/widgets/status_badge.dart';
import 'package:vaya/data/repositories/auth_repository.dart';
import 'package:vaya/data/repositories/sync_repository.dart';
import 'package:vaya/domain/models/driver_profile.dart';
// Gene - Dec, 6, 2026: remove unused enums import
// import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/features/drives/providers/drives_providers.dart';
import 'package:vaya/features/profile/widgets/auth_sheet.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _editProfile(BuildContext context, WidgetRef ref, DriverProfile profile) async {
    final formKey = GlobalKey<FormState>();
    final handleRegex = RegExp(r'^[a-zA-Z0-9_]{3,24}$');
    final nameCtrl = TextEditingController(text: profile.displayName);
    final userCtrl = TextEditingController(text: profile.username);
    final bioCtrl = TextEditingController(text: profile.bio ?? '');

    // Gene - Dec, 20, 2026: dispose dialog text controllers cleanly
    // Gene - Dec, 24, 2026: validate profile fields before saving to match database constraints
    // Gene - Dec, 25, 2026: announce profile validation failures via live region
    try {
      String? validationBanner;
      final saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Edit Driver Profile'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (validationBanner != null) ...[
                      Semantics(
                        container: true,
                        liveRegion: true,
                        child: Text(
                          validationBanner!,
                          style: TextStyle(
                            color: Theme.of(ctx).colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    TextFormField(
                      controller: nameCtrl,
                      autofocus: true,
                      textInputAction: TextInputAction.next,
                      maxLength: 80,
                      decoration:
                          const InputDecoration(labelText: 'Display Name'),
                      validator: (v) {
                        final trimmed = v?.trim() ?? '';
                        if (trimmed.isEmpty) return 'Required';
                        if (trimmed.length > 80) return 'Max 80 characters';
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: userCtrl,
                      textInputAction: TextInputAction.next,
                      maxLength: 24,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        prefixText: '@',
                      ),
                      validator: (v) {
                        final trimmed = v?.trim() ?? '';
                        if (!handleRegex.hasMatch(trimmed)) {
                          return 'Use 3-24 letters, numbers, or _';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: bioCtrl,
                      maxLines: 2,
                      maxLength: 500,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(labelText: 'Bio'),
                      validator: (v) => (v?.trim().length ?? 0) > 500
                          ? 'Max 500 characters'
                          : null,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (!formKey.currentState!.validate()) {
                    setDialogState(
                      () => validationBanner =
                          'Fix the highlighted fields before saving.',
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      );

      /*
      final saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Edit Driver Profile'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Display Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: userCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Username',
                  prefixText: '@',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bioCtrl,
                maxLines: 2,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(labelText: 'Bio'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      */

      if (saved == true) {
        await ref.read(authRepositoryProvider).updateProfile(
              current: profile,
              displayName: nameCtrl.text,
              username: userCtrl.text,
              bio: bioCtrl.text,
            );
      }
    } finally {
      nameCtrl.dispose();
      userCtrl.dispose();
      bioCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider).value;
    final records =
        ref.watch(personalRecordsProvider).value ?? const PersonalRecords();
    final syncStatus = ref.watch(syncStatusProvider);
    final unit = ref.watch(appSettingsProvider).unitSystem;
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final auth = ref.watch(authRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Profile'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Gene - Dec, 6, 2026: render driver header on raised neumorphic card
          NeuSurface(
            style: NeuStyle.raised,
            borderRadius: 20,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                NeuSurface(
                  style: NeuStyle.inset,
                  borderRadius: 28,
                  width: 56,
                  height: 56,
                  child: Center(
                    child: Icon(
                      Icons.sports_motorsports_rounded,
                      color: scheme.primary,
                      size: 28,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile?.displayName ?? 'Guest Driver',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        '@${profile?.username ?? 'driver'}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      if (profile?.bio != null &&
                          profile!.bio!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          profile.bio!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                if (profile != null)
                  IconButton(
                    tooltip: 'Edit Profile',
                    onPressed: () => _editProfile(context, ref, profile),
                    icon: const Icon(Icons.edit_rounded),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Personal Records Trophy Case',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          // Gene - Dec, 25, 2026: stack KPI cards on large text scales so values never clip
          if (MediaQuery.textScalerOf(context).scale(1.0) >= 1.5) ...[
            KpiCard(
              label: 'All-Time Top Speed',
              value: records.topSpeedMps > 0
                  ? UnitsFormatter.formatSpeed(
                      records.topSpeedMps,
                      unit,
                      includeUnit: false,
                    )
                  : '--',
              unit: records.topSpeedMps > 0
                  ? UnitsFormatter.speedUnit(unit)
                  : null,
              icon: Icons.bolt_rounded,
              accentColor: semantic.peak,
            ),
            const SizedBox(height: 10),
            KpiCard(
              label: 'Longest Drive',
              value: records.longestDistanceMeters > 0
                  ? UnitsFormatter.formatDistance(
                      records.longestDistanceMeters,
                      unit,
                      includeUnit: false,
                    )
                  : '--',
              unit: records.longestDistanceMeters > 0
                  ? UnitsFormatter.distanceUnit(unit)
                  : null,
              icon: Icons.emoji_events_rounded,
              accentColor: semantic.warning,
            ),
            const SizedBox(height: 10),
            KpiCard(
              label: 'Lifetime Distance',
              value: UnitsFormatter.formatDistance(
                records.totalDistanceMeters,
                unit,
                includeUnit: false,
              ),
              unit: UnitsFormatter.distanceUnit(unit),
              icon: Icons.straighten_rounded,
              accentColor: scheme.secondary,
            ),
            const SizedBox(height: 10),
            KpiCard(
              label: 'Highest Climb',
              value: records.highestElevationGainM > 0
                  ? UnitsFormatter.formatAltitude(
                      records.highestElevationGainM,
                      unit,
                      includeUnit: false,
                    )
                  : '--',
              unit: records.highestElevationGainM > 0
                  ? UnitsFormatter.altitudeUnit(unit)
                  : null,
              icon: Icons.terrain_rounded,
              accentColor: semantic.success,
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: KpiCard(
                    label: 'All-Time Top Speed',
                    value: records.topSpeedMps > 0
                        ? UnitsFormatter.formatSpeed(
                            records.topSpeedMps,
                            unit,
                            includeUnit: false,
                          )
                        : '--',
                    unit: records.topSpeedMps > 0
                        ? UnitsFormatter.speedUnit(unit)
                        : null,
                    icon: Icons.bolt_rounded,
                    // Gene - Dec, 23, 2026: use light-safe semantic accents on KPI cards
                    // accentColor: VayaColors.speedPeak,
                    accentColor: semantic.peak,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: KpiCard(
                    label: 'Longest Drive',
                    value: records.longestDistanceMeters > 0
                        ? UnitsFormatter.formatDistance(
                            records.longestDistanceMeters,
                            unit,
                            includeUnit: false,
                          )
                        : '--',
                    unit: records.longestDistanceMeters > 0
                        ? UnitsFormatter.distanceUnit(unit)
                        : null,
                    icon: Icons.emoji_events_rounded,
                    // accentColor: VayaColors.warning,
                    accentColor: semantic.warning,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: KpiCard(
                    label: 'Lifetime Distance',
                    value: UnitsFormatter.formatDistance(
                      records.totalDistanceMeters,
                      unit,
                      includeUnit: false,
                    ),
                    unit: UnitsFormatter.distanceUnit(unit),
                    icon: Icons.straighten_rounded,
                    accentColor: scheme.secondary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: KpiCard(
                    label: 'Highest Climb',
                    value: records.highestElevationGainM > 0
                        ? UnitsFormatter.formatAltitude(
                            records.highestElevationGainM,
                            unit,
                            includeUnit: false,
                          )
                        : '--',
                    unit: records.highestElevationGainM > 0
                        ? UnitsFormatter.altitudeUnit(unit)
                        : null,
                    icon: Icons.terrain_rounded,
                    // accentColor: VayaColors.success,
                    accentColor: semantic.success,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Cloud Backup & Sync',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          _CloudSyncCard(
            profile: profile,
            syncStatus: syncStatus,
            isSupabaseConfigured: auth.isSupabaseAvailable,
          ),
          const SizedBox(height: 16),
          NeuSurface(
            style: NeuStyle.raised,
            borderRadius: 18,
            child: ListTile(
              leading: const Icon(Icons.tune_rounded),
              title: const Text('Units, Maps & GPS Settings'),
              subtitle: Text(
                '${unit.label} • ${ref.watch(appSettingsProvider).mapTileStyle.label}',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/settings'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CloudSyncCard extends ConsumerWidget {
  const _CloudSyncCard({
    required this.profile,
    required this.syncStatus,
    required this.isSupabaseConfigured,
  });

  final DriverProfile? profile;
  final SyncStatusSnapshot syncStatus;
  final bool isSupabaseConfigured;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isGuest = profile == null || profile!.isGuest;

    if (!isSupabaseConfigured) {
      return NeuSurface(
        style: NeuStyle.raised,
        borderRadius: 18,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const StatusBadge(
              label: 'Offline Guest Mode',
              // Gene - Dec, 6, 2026: replace telemetryCyan with electricCobalt
              // color: VayaColors.telemetryCyan,
              color: VayaColors.electricCobalt,
              icon: Icons.cloud_off_rounded,
            ),
            const SizedBox(height: 10),
            Text(
              'Your garage, routes, and telemetry are stored locally in Drift SQLite.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'To enable Supabase cloud sync, run with --dart-define=SUPABASE_URL=... and --dart-define=SUPABASE_ANON_KEY=.... See supabase/README.md.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    if (isGuest) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const StatusBadge(
                label: 'Guest Mode (Not Signed In)',
                color: VayaColors.warning,
                icon: Icons.person_outline_rounded,
              ),
              const SizedBox(height: 10),
              const Text(
                'Sign in to back up your garage and drives to Supabase Cloud and sync across devices.',
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () {
                  showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => const AuthSheet(),
                  );
                },
                icon: const Icon(Icons.login_rounded),
                label: const Text('Sign In / Create Account'),
              ),
            ],
          ),
        ),
      );
    }

    final lastSyncStr = syncStatus.lastSyncedAt != null
        ? DateFormat('MMM d, h:mm a')
            .format(syncStatus.lastSyncedAt!.toLocal())
        : 'Never';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Gene - Dec, 25, 2026: wrap sync header and actions at 2x text scale, add Sync & Sign Out and Delete Account
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: syncStatus.phase == SyncEnginePhase.syncing
                      ? 'Syncing...'
                      : syncStatus.phase == SyncEnginePhase.error
                          ? 'Sync Error'
                          : 'Cloud Connected',
                  color: syncStatus.phase == SyncEnginePhase.error
                      ? VayaColors.error
                      : VayaColors.success,
                  icon: Icons.cloud_done_rounded,
                ),
                Text(
                  '${syncStatus.pendingCount} pending',
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text('Last synced: $lastSyncStr'),
            if (syncStatus.lastError != null) ...[
              const SizedBox(height: 6),
              Text(
                syncStatus.lastError!,
                style: TextStyle(color: scheme.error, fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            FutureBuilder<int>(
              future: ref.read(authRepositoryProvider).countUnclaimedGuestItems(),
              builder: (context, snapshot) {
                final count = snapshot.data ?? 0;
                if (count == 0) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      final moved = await ref
                          .read(authRepositoryProvider)
                          .claimGuestData(profile!.id);
                      await ref.read(syncStatusProvider.notifier).syncNow();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Imported $moved guest items to cloud.'),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.move_to_inbox_rounded),
                    label: Text('Import $count Local Guest Items'),
                  ),
                );
              },
            ),
            // Gene - Dec, 23, 2026: forceRetry on manual sync and warn before signing out with pending changes
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: syncStatus.phase == SyncEnginePhase.syncing
                      ? null
                      : () => ref
                          .read(syncStatusProvider.notifier)
                          .syncNow(forceRetry: true),
                  icon: const Icon(Icons.sync_rounded),
                  label: const Text('Sync Now'),
                ),
                TextButton(
                  onPressed: () async {
                    String? action = 'signout';
                    if (syncStatus.pendingCount > 0) {
                      action = await showDialog<String>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Unsynced changes'),
                          content: Text(
                            'You have ${syncStatus.pendingCount} unsynced item(s). Signing out clears local cached data for this account.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, 'cancel'),
                              child: const Text('Cancel'),
                            ),
                            OutlinedButton(
                              onPressed: () => Navigator.pop(ctx, 'sync_first'),
                              child: const Text('Sync & Sign Out'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, 'signout'),
                              child: const Text('Sign Out & Clear'),
                            ),
                          ],
                        ),
                      );
                    }
                    if (action == null || action == 'cancel') return;
                    if (action == 'sync_first') {
                      await ref
                          .read(syncStatusProvider.notifier)
                          .syncNow(forceRetry: true);
                      if (ref.read(syncStatusProvider).phase ==
                          SyncEnginePhase.error) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Sync failed. Stayed signed in so local changes are not lost.',
                              ),
                            ),
                          );
                        }
                        return;
                      }
                    }
                    await ref
                        .read(authRepositoryProvider)
                        .signOut(userId: profile?.id);
                  },
                  child: const Text('Sign Out'),
                ),
                TextButton(
                  onPressed: () => _confirmDeleteAccount(context, ref),
                  child: Text(
                    'Delete Account',
                    style: TextStyle(color: scheme.error),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmCtrl = TextEditingController();
    bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            final canDelete = confirmCtrl.text.trim().toUpperCase() == 'DELETE';
            return AlertDialog(
              title: const Text('Delete Account Permanently?'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'This permanently deletes your Vaya cloud account, garage vehicles, drives, and uploaded photos, and clears cached account data from this device. Local guest data is not affected.',
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Type DELETE to confirm',
                      ),
                      onChanged: (_) => setDialogState(() {}),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(ctx).colorScheme.error,
                    foregroundColor: Theme.of(ctx).colorScheme.onError,
                  ),
                  onPressed: canDelete ? () => Navigator.pop(ctx, true) : null,
                  child: const Text('Delete Account'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      confirmCtrl.dispose();
    }

    if (confirmed != true) return;
    try {
      await ref.read(authRepositoryProvider).deleteAccount();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your Vaya account has been deleted.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorMapper.friendlyMessage(e))),
        );
      }
    }
  }
}
