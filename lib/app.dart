// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Gene - Dec, 6, 2026: delegate root app entry by platform (mobile driver app vs web admin console)
/*
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/router/app_router.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/data/repositories/sync_repository.dart';

class VayaApp extends ConsumerWidget {
  const VayaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(appSettingsProvider.select((s) => s.themeMode));
    // Keep sync engine lifecycle active at root.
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
import 'package:vaya/features/app_shell/vaya_platform_root.dart';

class VayaApp extends ConsumerWidget {
  const VayaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const VayaPlatformRoot();
  }
}
