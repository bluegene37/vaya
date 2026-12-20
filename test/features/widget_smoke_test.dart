import 'package:drift/native.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/app.dart';
import 'package:vaya/core/providers/database_provider.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/utils/demo_route_generator.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/share_card/widgets/brag_card_canvas.dart';

class _TestTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(TileProvider.transparentImage);
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('4-tab navigation, garage creation, and sample drive flow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
          mapTileProviderProvider.overrideWithValue(_TestTileProvider()),
        ],
        child: const VayaApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Starts on Drives tab with empty state.
    expect(find.text('VAYA'), findsOneWidget);
    expect(find.text('No drives logged yet'), findsOneWidget);

    // Navigate to Record tab.
    await tester.tap(find.text('Record'));
    await tester.pumpAndSettle();
    expect(find.text('Start Drive'), findsOneWidget);
    expect(find.text('Demo'), findsOneWidget);

    // Navigate to Garage tab and add a vehicle.
    await tester.tap(find.text('Garage'));
    await tester.pumpAndSettle();
    expect(find.text('Your garage is empty'), findsOneWidget);

    await tester.tap(find.text('Add Your First Vehicle'));
    await tester.pumpAndSettle();
    expect(find.text('Add to Garage'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Garage Nickname'),
      'Canyon M2',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Make *'),
      'BMW',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Model *'),
      'M2',
    );
    await tester.dragUntilVisible(
      find.text('Add Vehicle to Garage'),
      find.byType(ListView),
      const Offset(0, -250),
    );
    await tester.tap(find.text('Add Vehicle to Garage'));
    await tester.pumpAndSettle();

    expect(find.text('Canyon M2'), findsOneWidget);

    // Navigate to Profile tab.
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Driver Profile'), findsOneWidget);
    expect(find.text('Personal Records Trophy Case'), findsOneWidget);

    // Unmount widget tree and flush Drift's zero-duration stream cleanup timers.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 5));
    await db.close();
    await tester.pump(const Duration(milliseconds: 5));
  });

  testWidgets('BragCardCanvas renders all 3 templates and ratios without overflow', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 12, 6, 9, 30);
    final points = DemoRouteGenerator.generateCanyonDrive(
      startedAt: now,
      pointCount: 40,
    );
    final summary = DemoRouteGenerator.summarize(points);
    final drive = DriveRecord(
      id: 'd_brag',
      userId: 'u1',
      vehicleId: 'v1',
      title: 'Pacific Coast Highway Blast',
      mode: DriveMode.twisties,
      visibility: DriveVisibility.public,
      startedAt: now,
      distanceMeters: summary.distanceM,
      durationSec: summary.durationSec,
      movingDurationSec: summary.durationSec,
      maxSpeedMps: summary.maxSpeedMps,
      avgSpeedMps: summary.avgSpeedMps,
      elevationGainM: summary.elevationGainM,
      maxAltitudeM: summary.maxAltitudeM,
      telemetrySamples: summary.samples,
      createdAt: now,
      updatedAt: now,
    );
    final vehicle = Vehicle(
      id: 'v1',
      userId: 'u1',
      type: VehicleType.motorcycle,
      nickname: 'V4S',
      make: 'Ducati',
      model: 'Panigale V4S',
      year: 2025,
      colorHex: '#EF4444',
      createdAt: now,
      updatedAt: now,
    );

    for (final template in BragTemplate.values) {
      for (final ratio in BragAspectRatio.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 340,
                  child: BragCardCanvas(
                    drive: drive,
                    vehicle: vehicle,
                    unit: UnitSystem.metric,
                    template: template,
                    aspectRatio: ratio,
                    // Gene - Dec, 20, 2026: exercise optional elevation climb stat
                    showElevation: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('VAYA'), findsOneWidget);
        expect(find.text('Pacific Coast Highway Blast'), findsOneWidget);
      }
    }
  });
}
