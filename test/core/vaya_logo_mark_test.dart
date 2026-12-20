import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/widgets/vaya_logo_mark.dart';
import 'package:vaya/features/profile/views/settings_screen.dart';
import 'package:vaya/features/profile/widgets/auth_sheet.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('VayaLogoMark renders badge, transparent, and monochrome variants', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              VayaLogoMark(size: 40, borderRadius: 10),
              VayaLogoMark(size: 40, showBackground: false),
              VayaLogoMark(
                size: 40,
                showBackground: false,
                monochromeColor: Colors.white,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(VayaLogoMark), findsNWidgets(3));
    expect(find.bySemanticsLabel('Vaya logo'), findsNWidgets(3));
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).color == VayaColors.darkCanvas,
      ),
      findsOneWidget,
    );
  });

  testWidgets('SettingsScreen displays About Vaya tile and AboutDialog logo', (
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
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('Vaya'),
      find.byType(ListView),
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();

    expect(find.text('Vaya'), findsOneWidget);
    expect(find.byType(VayaLogoMark), findsOneWidget);

    await tester.tap(find.text('Vaya'));
    await tester.pumpAndSettle();

    expect(find.byType(AboutDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AboutDialog),
        matching: find.byType(VayaLogoMark),
      ),
      findsOneWidget,
    );
  });

  testWidgets('AuthSheet displays VayaLogoMark in sign-in header', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: VayaTheme.dark,
          home: const Scaffold(
            body: AuthSheet(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign In to Vaya Cloud'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AuthSheet),
        matching: find.byType(VayaLogoMark),
      ),
      findsOneWidget,
    );
  });

  testWidgets('VayaLogoMark renders transparent light-theme variant cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: VayaTheme.light,
        home: const Scaffold(
          body: VayaLogoMark(size: 40, showBackground: false),
        ),
      ),
    );

    expect(find.byType(VayaLogoMark), findsOneWidget);
    expect(find.bySemanticsLabel('Vaya logo'), findsOneWidget);
    final customPaint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(VayaLogoMark),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(customPaint.painter, isNotNull);
  });
}
