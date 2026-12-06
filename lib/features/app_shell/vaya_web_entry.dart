import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/features/admin/views/admin_shell_screen.dart';

class VayaPlatformRoot extends ConsumerWidget {
  const VayaPlatformRoot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appSettingsProvider.select((s) => s.themeMode));

    return MaterialApp(
      title: 'Vaya Admin Console',
      debugShowCheckedModeBanner: false,
      theme: VayaTheme.light,
      darkTheme: VayaTheme.dark,
      themeMode: themeMode,
      home: const AdminShellScreen(),
    );
  }
}
