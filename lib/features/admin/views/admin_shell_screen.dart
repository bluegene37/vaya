import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
// Gene - Dec, 23, 2026: map raw auth and db errors to friendly messages
import 'package:vaya/core/utils/error_mapper.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/kpi_card.dart';
// Gene - Dec, 6, 2026: wrap admin setup and tables in NeuSurface
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/core/widgets/status_badge.dart';
import 'package:vaya/core/widgets/vaya_logo_mark.dart';
import 'package:vaya/data/remote/supabase_client_provider.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/features/admin/providers/admin_providers.dart';
// Gene - Dec, 25, 2026: reuse password recovery dialog for web admin reset links
import 'package:vaya/features/profile/widgets/auth_sheet.dart';

class AdminShellScreen extends ConsumerStatefulWidget {
  const AdminShellScreen({super.key});

  @override
  ConsumerState<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends ConsumerState<AdminShellScreen> {
  int _selectedSection = 0;
  String _driverSearch = '';
  VehicleType? _vehicleFilter;
  DriveVisibility? _driveVisibilityFilter;

  @override
  Widget build(BuildContext context) {
    // Gene - Dec, 25, 2026: prompt for a new password on web password-recovery links
    ref.listen<bool>(adminPasswordRecoveryPendingProvider, (prev, pending) {
      if (pending && prev != true) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!context.mounted) return;
          final updated = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (_) => PasswordRecoveryDialog(
              onUpdatePassword: (pw) =>
                  ref.read(adminSessionProvider.notifier).updatePassword(pw),
            ),
          );
          ref
              .read(adminPasswordRecoveryPendingProvider.notifier)
              .setPending(false);
          if (updated == true && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Admin password updated.')),
            );
          }
        });
      }
    });

    // Gene - Dec, 23, 2026: honor test auth override and block non-admin accounts
    final authOverride = ref.watch(adminAuthOverrideProvider);
    final isConfigured =
        authOverride?.isConfigured ?? (ref.watch(supabaseClientProvider) != null);
    if (!isConfigured) {
      return const _AdminUnconfiguredView();
    }

    final hasUser = authOverride != null
        ? authOverride.userId != null
        : (ref.watch(adminSessionProvider) != null);
    if (!hasUser) {
      return const _AdminSignInView();
    }

    final dashboardAsync = ref.watch(adminDashboardProvider);
    // Gene - Dec, 25, 2026: check AccessDenied before isLoading (Riverpod 3 keeps isLoading true while retrying errors)
    if (dashboardAsync.hasError &&
        dashboardAsync.error is AdminAccessDeniedException) {
      return _AdminAccessDeniedView(
        message: (dashboardAsync.error! as AdminAccessDeniedException).message,
        onRetry: () => ref.read(adminDashboardProvider.notifier).refresh(),
        onSignOut: () => ref.read(adminSessionProvider.notifier).signOut(),
      );
    }
    if (dashboardAsync.isLoading &&
        !dashboardAsync.hasValue &&
        !dashboardAsync.hasError) {
      return const _AdminVerifyingView();
    }

    final unit = ref.watch(appSettingsProvider).unitSystem;
    final scheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;
        final showUnitsInBar = constraints.maxWidth >= 520;

        final content = dashboardAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      ErrorMapper.friendlyMessage(err),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () =>
                          ref.read(adminDashboardProvider.notifier).refresh(),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          data: (data) => switch (_selectedSection) {
            0 => _AdminOverviewPane(data: data, unit: unit),
            1 => _AdminDriversPane(
                drivers: data.drivers,
                totalCount: data.totalDrivers,
                hasMore: data.hasMoreDrivers,
                onLoadMore: () =>
                    ref.read(adminDashboardProvider.notifier).loadMoreDrivers(),
                search: _driverSearch,
                onSearchChanged: (v) => setState(() => _driverSearch = v),
              ),
            2 => _AdminVehiclesPane(
                vehicles: data.vehicles,
                totalCount: data.totalVehicles,
                hasMore: data.hasMoreVehicles,
                onLoadMore: () => ref
                    .read(adminDashboardProvider.notifier)
                    .loadMoreVehicles(),
                filter: _vehicleFilter,
                onFilterChanged: (v) => setState(() => _vehicleFilter = v),
              ),
            _ => _AdminDrivesPane(
                drives: data.drives,
                totalCount: data.totalDrives,
                hasMore: data.hasMoreDrives,
                onLoadMore: () =>
                    ref.read(adminDashboardProvider.notifier).loadMoreDrives(),
                unit: unit,
                filter: _driveVisibilityFilter,
                onFilterChanged: (v) =>
                    setState(() => _driveVisibilityFilter = v),
              ),
          },
        );

        return Scaffold(
          appBar: AppBar(
            title: const Row(
              children: [
                VayaLogoMark(
                  size: 28,
                  borderRadius: 7,
                  excludeFromSemantics: true,
                ),
                SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'VAYA ADMIN',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: [
              // Gene - Dec, 23, 2026: drop compact density and move unit toggle on narrow widths
              if (showUnitsInBar) ...[
                SegmentedButton<UnitSystem>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: UnitSystem.metric, label: Text('km/h')),
                    ButtonSegment(value: UnitSystem.imperial, label: Text('mph')),
                  ],
                  selected: {unit},
                  onSelectionChanged: (set) => ref
                      .read(appSettingsProvider.notifier)
                      .setUnitSystem(set.first),
                ),
                const SizedBox(width: 8),
              ] else
                IconButton(
                  tooltip: unit == UnitSystem.metric
                      ? 'Switch units to mph'
                      : 'Switch units to km/h',
                  onPressed: () => ref
                      .read(appSettingsProvider.notifier)
                      .setUnitSystem(
                        unit == UnitSystem.metric
                            ? UnitSystem.imperial
                            : UnitSystem.metric,
                      ),
                  icon: ExcludeSemantics(
                    child: Text(
                      unit == UnitSystem.metric ? 'KM/H' : 'MPH',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Refresh data',
                onPressed: () =>
                    ref.read(adminDashboardProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh_rounded),
              ),
              IconButton(
                tooltip: 'Sign out',
                onPressed: () =>
                    ref.read(adminSessionProvider.notifier).signOut(),
                icon: const Icon(Icons.logout_rounded),
              ),
              const SizedBox(width: 8),
            ],
          ),
          bottomNavigationBar: isWide
              ? null
              : NavigationBar(
                  selectedIndex: _selectedSection,
                  onDestinationSelected: (i) =>
                      setState(() => _selectedSection = i),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard_rounded),
                      label: 'Overview',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.group_outlined),
                      selectedIcon: Icon(Icons.group_rounded),
                      label: 'Drivers',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.garage_outlined),
                      selectedIcon: Icon(Icons.garage_rounded),
                      label: 'Fleet',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.route_outlined),
                      selectedIcon: Icon(Icons.route_rounded),
                      label: 'Drives',
                    ),
                  ],
                ),
          body: Row(
            children: [
              if (isWide)
                FocusTraversalGroup(
                  child: NavigationRail(
                    selectedIndex: _selectedSection,
                    backgroundColor: scheme.surfaceContainerLow,
                    extended: constraints.maxWidth >= 1080,
                    onDestinationSelected: (i) =>
                        setState(() => _selectedSection = i),
                    destinations: const [
                      NavigationRailDestination(
                        icon: Icon(Icons.dashboard_outlined),
                        selectedIcon: Icon(Icons.dashboard_rounded),
                        label: Text('Overview'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.group_outlined),
                        selectedIcon: Icon(Icons.group_rounded),
                        label: Text('Drivers'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.garage_outlined),
                        selectedIcon: Icon(Icons.garage_rounded),
                        label: Text('Garage Fleet'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.route_outlined),
                        selectedIcon: Icon(Icons.route_rounded),
                        label: Text('Drives'),
                      ),
                    ],
                  ),
                ),
              if (isWide)
                VerticalDivider(width: 1, color: scheme.outlineVariant),
              Expanded(
                child: FocusTraversalGroup(child: content),
              ),
            ],
          ),
        );
      },
    );
  }
}

// Gene - Dec, 25, 2026: neutral loading view while verifying admin role before mounting admin chrome
class _AdminVerifyingView extends StatelessWidget {
  const _AdminVerifyingView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Semantics(
            container: true,
            liveRegion: true,
            label: 'Verifying admin access',
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                VayaLogoMark(
                  size: 48,
                  borderRadius: 12,
                  excludeFromSemantics: true,
                ),
                SizedBox(height: 16),
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('Verifying admin access...'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminAccessDeniedView extends StatelessWidget {
  const _AdminAccessDeniedView({
    required this.message,
    required this.onRetry,
    required this.onSignOut,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    return Scaffold(
      // Gene - Dec, 23, 2026: allow scrolling on small screens and large text scales
      /*
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
      */
      body: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: NeuSurface(
                style: NeuStyle.raised,
                borderRadius: 22,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        VayaLogoMark(
                          size: 44,
                          borderRadius: 10,
                          excludeFromSemantics: true,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Vaya Admin Console',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Semantics(
                      container: true,
                      liveRegion: true,
                      child: StatusBadge(
                        label: 'Access Denied',
                        color: semantic.error,
                        icon: Icons.lock_outline_rounded,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(message),
                    const SizedBox(height: 8),
                    Text(
                      'Ask a project owner to grant your profile the admin role, then sign in again or retry.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: onSignOut,
                          icon: const Icon(Icons.logout_rounded),
                          label: const Text('Sign Out'),
                        ),
                        OutlinedButton.icon(
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminUnconfiguredView extends StatelessWidget {
  const _AdminUnconfiguredView();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      // Gene - Dec, 23, 2026: wrap setup card in scroll view for narrow/short displays
      /*
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
      */
      body: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: NeuSurface(
                style: NeuStyle.raised,
                borderRadius: 22,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Gene - Dec, 6, 2026: wrap title text in Expanded to prevent narrow-screen overflow
                    /*
                    const Row(
                      children: [
                        VayaLogoMark(size: 44, borderRadius: 10),
                        SizedBox(width: 12),
                        Text(
                          'Vaya Admin Console',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    */
                    const Row(
                      children: [
                        VayaLogoMark(
                          size: 44,
                          borderRadius: 10,
                          excludeFromSemantics: true,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Vaya Admin Console',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const StatusBadge(
                      label: 'Supabase Not Configured',
                      color: VayaColors.warning,
                      icon: Icons.cloud_off_rounded,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Launch the Web Admin Console with your Supabase environment defines:',
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const SelectableText(
                        'flutter run -d chrome --dart-define-from-file=.env.local',
                        style: TextStyle(fontFamily: 'monospace', fontSize: 12),
                      ),
                    ),
                    // Gene - Dec, 8, 2026: mention Vercel env vars in the setup card
                    const SizedBox(height: 12),
                    Text(
                      'For Vercel deployments, set SUPABASE_URL and SUPABASE_ANON_KEY in Project Settings > Environment Variables.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminSignInView extends ConsumerStatefulWidget {
  const _AdminSignInView();

  @override
  ConsumerState<_AdminSignInView> createState() => _AdminSignInViewState();
}

class _AdminSignInViewState extends ConsumerState<_AdminSignInView> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;
  String? _infoMessage;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      setState(() {
        _error = 'Enter a valid email and password to sign in.';
        _infoMessage = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _infoMessage = null;
    });
    try {
      await ref.read(adminSessionProvider.notifier).signIn(
            email: _emailCtrl.text,
            password: _passCtrl.text,
          );
    } catch (e) {
      // Gene - Dec, 23, 2026: show mapped auth error instead of raw exception text
      // if (mounted) setState(() => _error = e.toString());
      if (mounted) setState(() => _error = ErrorMapper.friendlyMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailCtrl.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() {
        _error = 'Enter your email address first to reset your password.';
        _infoMessage = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _infoMessage = null;
    });
    try {
      await ref.read(adminSessionProvider.notifier).resetPassword(email);
      if (mounted) {
        setState(() {
          // Gene - Dec, 24, 2026: avoid confirming whether an email has an account
          // _infoMessage = 'Password reset link sent to $email.';
          _infoMessage =
              'If an account exists for $email, a password reset link has been sent.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ErrorMapper.friendlyMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      // Gene - Dec, 23, 2026: scroll sign-in card when keyboard or small screen shrinks viewport
      /*
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
      */
      body: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              margin: const EdgeInsets.all(24),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          VayaLogoMark(
                            size: 44,
                            borderRadius: 10,
                            excludeFromSemantics: true,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Vaya Admin Console',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text('Sign in with your Supabase account'),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (_error != null) ...[
                        Semantics(
                          container: true,
                          liveRegion: true,
                          child: Card(
                            color: scheme.errorContainer,
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text(
                                _error!,
                                style: TextStyle(color: scheme.onErrorContainer),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_infoMessage != null) ...[
                        Semantics(
                          container: true,
                          liveRegion: true,
                          child: Card(
                            color: scheme.primaryContainer,
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text(
                                _infoMessage!,
                                style:
                                    TextStyle(color: scheme.onPrimaryContainer),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        controller: _emailCtrl,
                        autofocus: true,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(labelText: 'Email'),
                        validator: (v) {
                          final trimmed = v?.trim() ?? '';
                          return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                  .hasMatch(trimmed)
                              ? null
                              : 'Enter valid email';
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _passCtrl,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        decoration: InputDecoration(
                          labelText: 'Password',
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword
                                ? 'Show password'
                                : 'Hide password',
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (v) =>
                            v == null || v.length < 6 ? 'Min 6 characters' : null,
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: _loading ? null : _submit,
                        icon: _loading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.login_rounded),
                        label: const Text('Sign In to Admin'),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _loading ? null : _forgotPassword,
                          child: const Text('Forgot password?'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminOverviewPane extends StatelessWidget {
  const _AdminOverviewPane({required this.data, required this.unit});

  final AdminOverviewData data;
  final UnitSystem unit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final recentDrives = data.drives.take(8).toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Semantics(
          header: true,
          child: Text(
            'Fleet & Telemetry Overview',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 14),
        // Gene - Dec, 25, 2026: replace fixed 210px KPI boxes with responsive min/max constraints and full screen-reader labels
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 210, maxWidth: 300),
              child: KpiCard(
                label: 'Drivers',
                value: data.totalDrivers.toString(),
                icon: Icons.group_rounded,
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 210, maxWidth: 300),
              child: Semantics(
                label:
                    'Garage Vehicles, ${data.totalVehicles} total, ${data.totalCars} cars and ${data.totalMotorcycles} motorcycles',
                excludeSemantics: true,
                child: KpiCard(
                  label: 'Garage Vehicles',
                  value: '${data.totalVehicles}',
                  unit: '(${data.totalCars}C / ${data.totalMotorcycles}M)',
                  icon: Icons.garage_rounded,
                  accentColor: scheme.secondary,
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 210, maxWidth: 300),
              child: KpiCard(
                label: 'Logged Drives',
                value: data.totalDrives.toString(),
                unit: '${data.publicDrivesCount} public',
                icon: Icons.route_rounded,
                // Gene - Dec, 23, 2026: use theme-aware semantic colors for light contrast
                // accentColor: VayaColors.success,
                accentColor: semantic.success,
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 210, maxWidth: 300),
              child: KpiCard(
                label: 'Total Distance',
                value: UnitsFormatter.formatDistance(
                  data.totalDistanceMeters,
                  unit,
                  includeUnit: false,
                ),
                unit: UnitsFormatter.distanceUnit(unit),
                icon: Icons.straighten_rounded,
                accentColor: scheme.secondary,
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 210, maxWidth: 300),
              child: KpiCard(
                label: 'Top Recorded Speed',
                value: data.peakSpeedMps > 0
                    ? UnitsFormatter.formatSpeed(
                        data.peakSpeedMps,
                        unit,
                        includeUnit: false,
                      )
                    : '--',
                unit: data.peakSpeedMps > 0
                    ? UnitsFormatter.speedUnit(unit)
                    : null,
                icon: Icons.bolt_rounded,
                // accentColor: VayaColors.speedPeak,
                accentColor: semantic.peak,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'Recent Drives',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        _TableCard(
          emptyLabel: 'No drives synced to Supabase yet.',
          isEmpty: recentDrives.isEmpty,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Drive')),
              DataColumn(label: Text('Mode')),
              DataColumn(label: Text('Visibility')),
              DataColumn(label: Text('Distance'), numeric: true),
              DataColumn(label: Text('Peak Speed'), numeric: true),
              DataColumn(label: Text('Started')),
            ],
            rows: [
              for (final d in recentDrives)
                DataRow(
                  cells: [
                    DataCell(Text(d.title)),
                    DataCell(Text(d.mode.label)),
                    DataCell(Text(d.visibility.label)),
                    DataCell(
                      Text(UnitsFormatter.formatDistance(d.distanceMeters, unit)),
                    ),
                    DataCell(
                      Text(UnitsFormatter.formatSpeed(d.maxSpeedMps, unit)),
                    ),
                    DataCell(
                      Text(
                        DateFormat('MMM d, y HH:mm')
                            .format(d.startedAt.toLocal()),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// Gene - Dec, 23, 2026: keep search controller in sync when clearing driver filter
// Gene - Dec, 25, 2026: show total vs loaded counts and Load More pagination button
class _AdminDriversPane extends StatefulWidget {
  const _AdminDriversPane({
    required this.drivers,
    required this.totalCount,
    required this.hasMore,
    required this.onLoadMore,
    required this.search,
    required this.onSearchChanged,
  });

  final List<AdminDriverItem> drivers;
  final int totalCount;
  final bool hasMore;
  final Future<void> Function() onLoadMore;
  final String search;
  final ValueChanged<String> onSearchChanged;

  @override
  State<_AdminDriversPane> createState() => _AdminDriversPaneState();
}

class _AdminDriversPaneState extends State<_AdminDriversPane> {
  late final TextEditingController _searchCtrl;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.search);
  }

  @override
  void didUpdateWidget(covariant _AdminDriversPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.search != _searchCtrl.text) {
      _searchCtrl.value = TextEditingValue(
        text: widget.search,
        selection: TextSelection.collapsed(offset: widget.search.length),
      );
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.search.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.drivers
        : widget.drivers
            .where(
              (d) =>
                  d.displayName.toLowerCase().contains(q) ||
                  d.username.toLowerCase().contains(q),
            )
            .toList();
    final countLabel = widget.totalCount > widget.drivers.length && q.isEmpty
        ? '${filtered.length} of ${widget.totalCount}'
        : '${filtered.length}';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Drivers ($countLabel)',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: TextField(
                controller: _searchCtrl,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: 'Filter by name or @handle',
                  isDense: true,
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  suffixIcon: widget.search.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear driver filter',
                          onPressed: () {
                            _searchCtrl.clear();
                            widget.onSearchChanged('');
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                ),
                onChanged: widget.onSearchChanged,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _TableCard(
          emptyLabel: 'No matching drivers.',
          isEmpty: filtered.isEmpty,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Display Name')),
              DataColumn(label: Text('Username')),
              DataColumn(label: Text('Preferred Units')),
              DataColumn(label: Text('Joined')),
            ],
            rows: [
              for (final d in filtered)
                DataRow(
                  cells: [
                    DataCell(Text(d.displayName)),
                    DataCell(Text('@${d.username}')),
                    DataCell(Text(d.preferredUnit.label)),
                    DataCell(
                      Text(DateFormat('MMM d, y').format(d.createdAt.toLocal())),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (widget.hasMore) ...[
          const SizedBox(height: 14),
          Center(
            child: OutlinedButton.icon(
              onPressed: _loadingMore
                  ? null
                  : () async {
                      setState(() => _loadingMore = true);
                      try {
                        await widget.onLoadMore();
                      } finally {
                        if (mounted) setState(() => _loadingMore = false);
                      }
                    },
              icon: _loadingMore
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more_rounded),
              label: const Text('Load More Drivers'),
            ),
          ),
        ],
      ],
    );
  }
}

class _AdminVehiclesPane extends StatefulWidget {
  const _AdminVehiclesPane({
    required this.vehicles,
    required this.totalCount,
    required this.hasMore,
    required this.onLoadMore,
    required this.filter,
    required this.onFilterChanged,
  });

  final List<AdminVehicleItem> vehicles;
  final int totalCount;
  final bool hasMore;
  final Future<void> Function() onLoadMore;
  final VehicleType? filter;
  final ValueChanged<VehicleType?> onFilterChanged;

  @override
  State<_AdminVehiclesPane> createState() => _AdminVehiclesPaneState();
}

class _AdminVehiclesPaneState extends State<_AdminVehiclesPane> {
  bool _loadingMore = false;

  @override
  Widget build(BuildContext context) {
    final filtered = widget.filter == null
        ? widget.vehicles
        : widget.vehicles.where((v) => v.type == widget.filter).toList();
    final countLabel =
        widget.totalCount > widget.vehicles.length && widget.filter == null
            ? '${filtered.length} of ${widget.totalCount}'
            : '${filtered.length}';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Garage Fleet ($countLabel)',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            ChoiceChip(
              label: const Text('All'),
              selected: widget.filter == null,
              onSelected: (_) => widget.onFilterChanged(null),
            ),
            ChoiceChip(
              label: const Text('Cars'),
              selected: widget.filter == VehicleType.car,
              onSelected: (_) => widget.onFilterChanged(VehicleType.car),
            ),
            ChoiceChip(
              label: const Text('Motorcycles'),
              selected: widget.filter == VehicleType.motorcycle,
              onSelected: (_) => widget.onFilterChanged(VehicleType.motorcycle),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _TableCard(
          emptyLabel: 'No vehicles available for this account.',
          isEmpty: filtered.isEmpty,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Vehicle')),
              DataColumn(label: Text('Type')),
              DataColumn(label: Text('Engine')),
              DataColumn(label: Text('HP'), numeric: true),
              DataColumn(label: Text('Primary')),
            ],
            rows: [
              for (final v in filtered)
                DataRow(
                  cells: [
                    DataCell(Text(v.displayLabel)),
                    DataCell(Text(v.type.label)),
                    DataCell(Text(v.engineSpec ?? '--')),
                    DataCell(Text(v.horsepower?.toString() ?? '--')),
                    DataCell(Text(v.isPrimary ? 'Yes' : 'No')),
                  ],
                ),
            ],
          ),
        ),
        if (widget.hasMore) ...[
          const SizedBox(height: 14),
          Center(
            child: OutlinedButton.icon(
              onPressed: _loadingMore
                  ? null
                  : () async {
                      setState(() => _loadingMore = true);
                      try {
                        await widget.onLoadMore();
                      } finally {
                        if (mounted) setState(() => _loadingMore = false);
                      }
                    },
              icon: _loadingMore
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more_rounded),
              label: const Text('Load More Vehicles'),
            ),
          ),
        ],
      ],
    );
  }
}

class _AdminDrivesPane extends StatefulWidget {
  const _AdminDrivesPane({
    required this.drives,
    required this.totalCount,
    required this.hasMore,
    required this.onLoadMore,
    required this.unit,
    required this.filter,
    required this.onFilterChanged,
  });

  final List<AdminDriveItem> drives;
  final int totalCount;
  final bool hasMore;
  final Future<void> Function() onLoadMore;
  final UnitSystem unit;
  final DriveVisibility? filter;
  final ValueChanged<DriveVisibility?> onFilterChanged;

  @override
  State<_AdminDrivesPane> createState() => _AdminDrivesPaneState();
}

class _AdminDrivesPaneState extends State<_AdminDrivesPane> {
  bool _loadingMore = false;

  @override
  Widget build(BuildContext context) {
    final filtered = widget.filter == null
        ? widget.drives
        : widget.drives.where((d) => d.visibility == widget.filter).toList();
    final countLabel =
        widget.totalCount > widget.drives.length && widget.filter == null
            ? '${filtered.length} of ${widget.totalCount}'
            : '${filtered.length}';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Recorded Drives ($countLabel)',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            ChoiceChip(
              label: const Text('All'),
              selected: widget.filter == null,
              onSelected: (_) => widget.onFilterChanged(null),
            ),
            for (final vis in DriveVisibility.values)
              ChoiceChip(
                label: Text(vis.label),
                selected: widget.filter == vis,
                onSelected: (_) => widget.onFilterChanged(vis),
              ),
          ],
        ),
        const SizedBox(height: 14),
        _TableCard(
          emptyLabel: 'No recorded drives found.',
          isEmpty: filtered.isEmpty,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Title')),
              DataColumn(label: Text('Mode')),
              DataColumn(label: Text('Visibility')),
              DataColumn(label: Text('Distance'), numeric: true),
              DataColumn(label: Text('Peak Speed'), numeric: true),
              DataColumn(label: Text('Avg Speed'), numeric: true),
              DataColumn(label: Text('Duration'), numeric: true),
              DataColumn(label: Text('Started')),
            ],
            rows: [
              for (final d in filtered)
                DataRow(
                  cells: [
                    DataCell(Text(d.title)),
                    DataCell(Text(d.mode.label)),
                    DataCell(Text(d.visibility.label)),
                    DataCell(
                      Text(
                        UnitsFormatter.formatDistance(
                          d.distanceMeters,
                          widget.unit,
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        UnitsFormatter.formatSpeed(d.maxSpeedMps, widget.unit),
                      ),
                    ),
                    DataCell(
                      Text(
                        UnitsFormatter.formatSpeed(d.avgSpeedMps, widget.unit),
                      ),
                    ),
                    DataCell(Text(UnitsFormatter.formatDuration(d.durationSec))),
                    DataCell(
                      Text(
                        DateFormat('MMM d, y HH:mm')
                            .format(d.startedAt.toLocal()),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (widget.hasMore) ...[
          const SizedBox(height: 14),
          Center(
            child: OutlinedButton.icon(
              onPressed: _loadingMore
                  ? null
                  : () async {
                      setState(() => _loadingMore = true);
                      try {
                        await widget.onLoadMore();
                      } finally {
                        if (mounted) setState(() => _loadingMore = false);
                      }
                    },
              icon: _loadingMore
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more_rounded),
              label: const Text('Load More Drives'),
            ),
          ),
        ],
      ],
    );
  }
}

// Gene - Dec, 23, 2026: show horizontal scrollbar on wide admin tables
class _TableCard extends StatefulWidget {
  const _TableCard({
    required this.child,
    required this.emptyLabel,
    required this.isEmpty,
  });

  final Widget child;
  final String emptyLabel;
  final bool isEmpty;

  @override
  State<_TableCard> createState() => _TableCardState();
}

class _TableCardState extends State<_TableCard> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 18,
      child: widget.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                widget.emptyLabel,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            )
          : Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                child: widget.child,
              ),
            ),
    );
  }
}

/*
class _TableCard extends StatelessWidget {
  const _TableCard({
    required this.child,
    required this.emptyLabel,
    required this.isEmpty,
  });

  final Widget child;
  final String emptyLabel;
  final bool isEmpty;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 18,
      child: isEmpty
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                emptyLabel,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: child,
            ),
    );
  }
}
*/
