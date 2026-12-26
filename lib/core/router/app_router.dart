// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
// Gene - Dec, 25, 2026: import semantic colors, auth recovery dialog, and router fallback
import 'package:vaya/core/theme/vaya_theme.dart';
// Gene - Dec, 6, 2026: import NeuSurface for sculpted bottom navigation dock
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/data/repositories/auth_repository.dart';
// Gene - Dec, 26, 2026: register Ghost Comparison route (/drives/:id/compare)
import 'package:vaya/features/drives/views/drive_compare_screen.dart';
import 'package:vaya/features/drives/views/drive_detail_screen.dart';
import 'package:vaya/features/drives/views/drives_screen.dart';
import 'package:vaya/features/garage/views/garage_screen.dart';
import 'package:vaya/features/garage/views/vehicle_detail_screen.dart';
import 'package:vaya/features/garage/views/vehicle_form_screen.dart';
import 'package:vaya/features/profile/views/profile_screen.dart';
import 'package:vaya/features/profile/views/settings_screen.dart';
import 'package:vaya/features/profile/widgets/auth_sheet.dart';
import 'package:vaya/features/recorder/providers/recorder_notifier.dart';
import 'package:vaya/features/recorder/views/live_recorder_screen.dart';
import 'package:vaya/features/share_card/views/brag_card_studio_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/drives',
    // Gene - Dec, 25, 2026: render styled fallback screen on unknown deep links
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page Not Found')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.explore_off_rounded, size: 48),
              const SizedBox(height: 12),
              Text(
                'That link could not be opened.',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => context.go('/drives'),
                icon: const Icon(Icons.route_rounded),
                label: const Text('Back to Drives'),
              ),
            ],
          ),
        ),
      ),
    ),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _VayaShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/drives',
                builder: (context, state) => const DrivesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/record',
                builder: (context, state) => const LiveRecorderScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/garage',
                builder: (context, state) => const GarageScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/drives/:id',
        builder: (context, state) => DriveDetailScreen(
          driveId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/drives/:id/share',
        builder: (context, state) => BragCardStudioScreen(
          driveId: state.pathParameters['id']!,
        ),
      ),
      // Gene - Dec, 26, 2026: route for Drive-vs-Drive and Lap-vs-Lap ghost comparison
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/drives/:id/compare',
        builder: (context, state) => DriveCompareScreen(
          primaryDriveId: state.pathParameters['id']!,
          initialGhostDriveId: state.uri.queryParameters['ghostId'],
          initialLapA: int.tryParse(state.uri.queryParameters['lapA'] ?? ''),
          initialLapB: int.tryParse(state.uri.queryParameters['lapB'] ?? ''),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/garage/new',
        builder: (context, state) => const VehicleFormScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/garage/:id',
        builder: (context, state) => VehicleDetailScreen(
          vehicleId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/garage/:id/edit',
        builder: (context, state) => VehicleFormScreen(
          vehicleId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});

// Gene - Dec, 20, 2026: watch recorder state to show a live dot on the Record tab
// class _VayaShellScaffold extends StatelessWidget {
class _VayaShellScaffold extends ConsumerWidget {
  const _VayaShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final isRecordingActive = ref.watch(
      recorderProvider.select((s) => s.isActive),
    );
    // Gene - Dec, 25, 2026: prompt for a new password when a Supabase recovery deep link arrives
    ref.listen<bool>(passwordRecoveryPendingProvider, (prev, pending) {
      if (pending && prev != true) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!context.mounted) return;
          final updated = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (_) => PasswordRecoveryDialog(
              onUpdatePassword: (pw) =>
                  ref.read(authRepositoryProvider).updatePassword(pw),
            ),
          );
          ref.read(passwordRecoveryPendingProvider.notifier).setPending(false);
          if (updated == true && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Password updated.')),
            );
          }
        });
      }
    });
    final items = const [
      (icon: Icons.route_outlined, activeIcon: Icons.route_rounded, label: 'Drives'),
      (
        icon: Icons.radio_button_checked_outlined,
        activeIcon: Icons.radio_button_checked_rounded,
        label: 'Record',
      ),
      (icon: Icons.garage_outlined, activeIcon: Icons.garage_rounded, label: 'Garage'),
      (icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'Profile'),
    ];

    // Gene - Dec, 6, 2026: replace flat NavigationBar with sculpted neumorphic bottom dock
    /*
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route_rounded),
            label: 'Drives',
          ),
          NavigationDestination(
            icon: Icon(Icons.radio_button_checked_outlined),
            selectedIcon: Icon(Icons.radio_button_checked_rounded),
            label: 'Record',
          ),
          NavigationDestination(
            icon: Icon(Icons.garage_outlined),
            selectedIcon: Icon(Icons.garage_rounded),
            label: 'Garage',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
    */
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: NeuSurface(
            style: NeuStyle.raised,
            borderRadius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: _NeuDockTab(
                      icon: i == navigationShell.currentIndex
                          ? items[i].activeIcon
                          : items[i].icon,
                      label: items[i].label,
                      selected: i == navigationShell.currentIndex,
                      showLiveDot: i == 1 && isRecordingActive,
                      liveDotColor: semantic.peak,
                      activeColor: scheme.primary,
                      inactiveColor: scheme.onSurfaceVariant,
                      onTap: () {
                        navigationShell.goBranch(
                          i,
                          initialLocation: i == navigationShell.currentIndex,
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Gene - Dec, 25, 2026: show visible high-contrast keyboard focus ring and light-safe live dot
class _NeuDockTab extends StatefulWidget {
  const _NeuDockTab({
    required this.icon,
    required this.label,
    required this.selected,
    this.showLiveDot = false,
    required this.liveDotColor,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool showLiveDot;
  final Color liveDotColor;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  @override
  State<_NeuDockTab> createState() => _NeuDockTabState();
}

class _NeuDockTabState extends State<_NeuDockTab> {
  bool _focused = false;

  // Gene - Dec, 23, 2026: add tab semantics, 48dp hit box, and InkWell keyboard focus
  @override
  Widget build(BuildContext context) {
    final color = widget.selected ? widget.activeColor : widget.inactiveColor;
    final semanticLabel =
        widget.showLiveDot ? '${widget.label}, recording active' : widget.label;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onFocusChange: (focused) {
            if (_focused != focused) setState(() => _focused = focused);
          },
          onTap: widget.onTap,
          child: Container(
            decoration: _focused
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: widget.activeColor, width: 2.5),
                  )
                : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: NeuSurface(
                style: widget.selected ? NeuStyle.inset : NeuStyle.flat,
                customColor: widget.selected ? null : Colors.transparent,
                borderRadius: 16,
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(widget.icon, size: 22, color: color),
                        if (widget.showLiveDot)
                          Positioned(
                            top: -2,
                            right: -4,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: widget.liveDotColor,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: widget.liveDotColor
                                        .withValues(alpha: 0.65),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                            widget.selected ? FontWeight.w700 : FontWeight.w500,
                        color: color,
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

  /*
  @override
  Widget build(BuildContext context) {
    final color = selected ? activeColor : inactiveColor;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: NeuSurface(
        style: selected ? NeuStyle.inset : NeuStyle.flat,
        customColor: selected ? null : Colors.transparent,
        borderRadius: 16,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 22, color: color),
                if (showLiveDot)
                  Positioned(
                    top: -2,
                    right: -4,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF3B7F),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF3B7F)
                                .withValues(alpha: 0.65),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
  */
}
