import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/widgets/vaya_logo_mark.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/features/admin/providers/admin_providers.dart';
import 'package:vaya/features/admin/views/admin_shell_screen.dart';

class _SampleAdminDashboard extends AdminDashboardNotifier {
  @override
  Future<AdminOverviewData> build() async {
    final now = DateTime.utc(2026, 12, 23, 8, 0);
    return AdminOverviewData(
      drivers: [
        AdminDriverItem(
          id: 'u1',
          username: 'apex_driver',
          displayName: 'Alex Mercer',
          preferredUnit: UnitSystem.metric,
          createdAt: now,
        ),
        AdminDriverItem(
          id: 'u2',
          username: 'twistie_rider',
          displayName: 'Sam Rivera',
          preferredUnit: UnitSystem.imperial,
          createdAt: now,
        ),
      ],
      vehicles: const [
        AdminVehicleItem(
          id: 'v1',
          userId: 'u1',
          type: VehicleType.car,
          nickname: 'Track M2',
          make: 'BMW',
          model: 'M2',
          year: 2024,
          horsepower: 453,
          isPrimary: true,
        ),
        AdminVehicleItem(
          id: 'v2',
          userId: 'u2',
          type: VehicleType.motorcycle,
          nickname: 'Panigale',
          make: 'Ducati',
          model: 'V4S',
          year: 2025,
          horsepower: 215,
        ),
      ],
      drives: [
        AdminDriveItem(
          id: 'd1',
          userId: 'u1',
          title: 'Angeles Crest Run',
          mode: DriveMode.twisties,
          visibility: DriveVisibility.public,
          startedAt: now,
          distanceMeters: 24500,
          durationSec: 1200,
          maxSpeedMps: 42,
          avgSpeedMps: 21,
        ),
      ],
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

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

  // Gene - Dec, 23, 2026: test unauth validation, non-admin RBAC block, and responsive admin dashboard
  testWidgets('AdminShellScreen shows Sign In validation when unauthenticated', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          adminAuthOverrideProvider.overrideWithValue(
            const AdminAuthSnapshot(isConfigured: true),
          ),
        ],
        child: MaterialApp(
          theme: VayaTheme.dark,
          home: const AdminShellScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Sign In to Admin'), findsOneWidget);
    await tester.tap(find.text('Sign In to Admin'));
    await tester.pump();
    expect(find.text('Enter valid email'), findsOneWidget);
    expect(find.text('Min 6 characters'), findsOneWidget);
  });

  testWidgets('AdminShellScreen blocks non-admin account with Access Denied', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          adminAuthOverrideProvider.overrideWithValue(
            const AdminAuthSnapshot(
              isConfigured: true,
              userId: 'driver_1',
              isAdmin: false,
            ),
          ),
        ],
        child: MaterialApp(
          theme: VayaTheme.dark,
          home: const AdminShellScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Access Denied'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);
    expect(find.text('Fleet & Telemetry Overview'), findsNothing);
  });

  testWidgets('AdminShellScreen renders overview, driver search, and fleet filters across mobile and desktop', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    for (final size in const [Size(375, 812), Size(1440, 900)]) {
      await tester.binding.setSurfaceSize(size);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          // Gene - Dec, 23, 2026: reset admin state on each viewport size iteration
          key: ValueKey(size),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            adminAuthOverrideProvider.overrideWithValue(
              const AdminAuthSnapshot(
                isConfigured: true,
                userId: 'admin_1',
                isAdmin: true,
              ),
            ),
            adminDashboardProvider.overrideWith(_SampleAdminDashboard.new),
          ],
          child: MaterialApp(
            theme: VayaTheme.dark,
            home: const AdminShellScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Fleet & Telemetry Overview'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('Angeles Crest Run'),
        find.byType(ListView),
        const Offset(0, -250),
      );
      expect(find.text('Angeles Crest Run'), findsOneWidget);

      final navType = size.width >= 760 ? NavigationRail : NavigationBar;
      await tester.tap(
        find.descendant(
          of: find.byType(navType),
          matching: find.text('Drivers'),
        ),
      );
      await tester.pump();
      expect(find.text('Alex Mercer'), findsOneWidget);
      expect(find.text('Sam Rivera'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'alex');
      await tester.pump();
      expect(find.text('Alex Mercer'), findsOneWidget);
      expect(find.text('Sam Rivera'), findsNothing);

      await tester.tap(find.byTooltip('Clear driver filter'));
      await tester.pump();
      expect(find.text('Sam Rivera'), findsOneWidget);
    }

    await tester.binding.setSurfaceSize(null);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  // Gene - Dec, 25, 2026: verify authenticated admin console exact totals and WCAG guidelines across dark/light themes
  testWidgets(
      'AdminShellScreen displays exact RPC totals and meets WCAG guidelines', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final handle = tester.ensureSemantics();
    try {
      for (final mode in const [ThemeMode.dark, ThemeMode.light]) {
        for (final size in const [Size(390, 844), Size(1440, 900)]) {
          await tester.binding.setSurfaceSize(size);
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey('${mode.name}_${size.width}'),
              overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
                adminAuthOverrideProvider.overrideWithValue(
                  const AdminAuthSnapshot(
                    isConfigured: true,
                    userId: 'admin_1',
                    isAdmin: true,
                  ),
                ),
                adminDashboardProvider
                    .overrideWith(_ExactTotalsAdminDashboard.new),
              ],
              child: MaterialApp(
                theme: VayaTheme.light,
                darkTheme: VayaTheme.dark,
                themeMode: mode,
                home: const AdminShellScreen(),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(find.text('142'), findsOneWidget);
          expect(find.text('218'), findsOneWidget);

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
      }
    } finally {
      handle.dispose();
      await tester.binding.setSurfaceSize(null);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });
}

class _ExactTotalsAdminDashboard extends _SampleAdminDashboard {
  @override
  Future<AdminOverviewData> build() async {
    final base = await super.build();
    return AdminOverviewData(
      drivers: base.drivers,
      vehicles: base.vehicles,
      drives: base.drives,
      exactTotals: const AdminExactTotals(
        totalDrivers: 142,
        totalVehicles: 218,
        totalCars: 160,
        totalMotorcycles: 58,
        totalDrives: 912,
        publicDrives: 304,
        totalDistanceMeters: 52500000,
        peakSpeedMps: 76.5,
      ),
      hasMoreDrivers: true,
    );
  }
}
