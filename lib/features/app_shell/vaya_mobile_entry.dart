import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/router/app_router.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/data/repositories/sync_repository.dart';
// Gene - Dec, 23, 2026: flush active drive checkpoints when app goes to background
import 'package:vaya/features/recorder/providers/recorder_notifier.dart';

class VayaPlatformRoot extends ConsumerStatefulWidget {
  const VayaPlatformRoot({super.key});

  @override
  ConsumerState<VayaPlatformRoot> createState() => _VayaPlatformRootState();
}

class _VayaPlatformRootState extends ConsumerState<VayaPlatformRoot>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      if (ref.read(recorderProvider).isActive) {
        unawaited(ref.read(recorderProvider.notifier).flushCheckpointNow());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(appSettingsProvider.select((s) => s.themeMode));
    // Keep sync engine lifecycle active at root on iOS and Android.
    ref.watch(syncStatusProvider);

    return MaterialApp.router(
      title: 'Vaya',
      debugShowCheckedModeBanner: false,
      theme: VayaTheme.light,
      darkTheme: VayaTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}

/*
class VayaPlatformRoot extends ConsumerWidget {
  const VayaPlatformRoot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(appSettingsProvider.select((s) => s.themeMode));
    // Keep sync engine lifecycle active at root on iOS and Android.
    ref.watch(syncStatusProvider);

    return MaterialApp.router(
      title: 'Vaya',
      debugShowCheckedModeBanner: false,
      theme: VayaTheme.light,
      darkTheme: VayaTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
*/
