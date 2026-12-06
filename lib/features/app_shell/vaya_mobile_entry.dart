import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/router/app_router.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/data/repositories/sync_repository.dart';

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
