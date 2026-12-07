import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/widgets/vaya_logo_mark.dart';
import 'package:vaya/features/admin/views/admin_shell_screen.dart';

void main() {
  testWidgets('AdminShellScreen renders unconfigured setup card and logo cleanly', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          theme: VayaTheme.dark,
          home: const AdminShellScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(VayaLogoMark), findsOneWidget);
    expect(find.text('Vaya Admin Console'), findsOneWidget);
    expect(find.text('Supabase Not Configured'), findsOneWidget);
    // Gene - Dec, 8, 2026: check Vercel env var hint renders on unconfigured card
    expect(find.textContaining('SUPABASE_URL'), findsOneWidget);
  });
}
