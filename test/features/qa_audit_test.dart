import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaya/core/providers/database_provider.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/demo_route_generator.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/drives/views/drive_detail_screen.dart';
import 'package:vaya/features/drives/views/drives_screen.dart';
import 'package:vaya/features/garage/views/garage_screen.dart';
// Gene - Dec, 25, 2026: expand WCAG and 2x scale coverage to all screens and sheets
import 'package:vaya/features/garage/views/vehicle_detail_screen.dart';
import 'package:vaya/features/garage/views/vehicle_form_screen.dart';
import 'package:vaya/features/profile/views/profile_screen.dart';
import 'package:vaya/features/profile/views/settings_screen.dart';
import 'package:vaya/features/profile/widgets/auth_sheet.dart';
import 'package:vaya/features/recorder/views/live_recorder_screen.dart';
import 'package:vaya/features/recorder/widgets/save_drive_sheet.dart';
import 'package:vaya/features/share_card/views/brag_card_studio_screen.dart';
import 'package:vaya/features/admin/providers/admin_providers.dart';
import 'package:vaya/features/admin/views/admin_shell_screen.dart';

class _TestTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(TileProvider.transparentImage);
  }
}

class _QaHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _QaHttpClient();
}

class _QaHttpClient extends Fake implements HttpClient {
  @override
  bool autoUncompress = false;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  Duration? connectionTimeout;
  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _QaHttpRequest();
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _QaHttpRequest();
  @override
  void close({bool force = false}) {}
}

class _QaHttpRequest extends Fake implements HttpClientRequest {
  @override
  final HttpHeaders headers = _QaHttpHeaders();
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  int contentLength = 0;

  @override
  Future<HttpClientResponse> close() async => _QaHttpResponse();
}

class _QaHttpHeaders extends Fake implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
}

class _QaHttpResponse extends Fake implements HttpClientResponse {
  @override
  int get statusCode => HttpStatus.ok;
  @override
  int get contentLength => TileProvider.transparentImage.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(TileProvider.transparentImage).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
}

Future<void> _setViewport(
  WidgetTester tester,
  Size size, {
  double textScale = 1.0,
}) async {
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
}

Future<void> _resetViewport(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(null);
  tester.view.resetPhysicalSize();
  tester.view.resetDevicePixelRatio();
  tester.platformDispatcher.clearTextScaleFactorTestValue();
}

Future<(SharedPreferences, AppDatabase, String)> _seedDb() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase(NativeDatabase.memory());
  final now = DateTime.utc(2026, 12, 23, 8, 0);

  await db.vehiclesDao.upsertVehicle(
    Vehicle(
      id: 'v_qa',
      userId: DriverProfile.guestId,
      type: VehicleType.car,
      nickname: 'Apex GT',
      make: 'Porsche',
      model: '911 GT3',
      year: 2024,
      colorHex: '#10D9A3',
      engineSpec: '4.0L Flat-6',
      horsepower: 502,
      isPrimary: true,
      createdAt: now,
      updatedAt: now,
    ),
    queueSync: false,
  );

  final pts = DemoRouteGenerator.generateCanyonDrive(
    startedAt: now,
    pointCount: 40,
  );
  final summary = DemoRouteGenerator.summarize(pts);
  await db.routePointsDao.insertBatch('d_qa', pts);
  await db.drivesDao.upsertDrive(
    DriveRecord(
      id: 'd_qa',
      userId: DriverProfile.guestId,
      vehicleId: 'v_qa',
      title: 'Angeles Crest Dawn Run',
      notes: 'Clear road, crisp air.',
      mode: DriveMode.twisties,
      visibility: DriveVisibility.private,
      startedAt: now,
      endedAt: now.add(Duration(seconds: summary.durationSec)),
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
    ),
    queueSync: false,
  );

  return (prefs, db, 'd_qa');
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    HttpOverrides.global = _QaHttpOverrides();
  });

  testWidgets('responsive sweep renders core screens at 320px/375px/768px/1440px under 1.5x text scale', (
    tester,
  ) async {
    final (prefs, db, driveId) = await _seedDb();
    addTearDown(() async {
      await _resetViewport(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 5));
      await db.close();
      await tester.pump(const Duration(milliseconds: 5));
    });

    final screens = <(String, Widget)>[
      ('Drives', const DrivesScreen()),
      ('Recorder', const LiveRecorderScreen()),
      ('Garage', const GarageScreen()),
      ('VehicleDetail', const VehicleDetailScreen(vehicleId: 'v_qa')),
      ('VehicleForm', const VehicleFormScreen()),
      ('Profile', const ProfileScreen()),
      ('Settings', const SettingsScreen()),
      ('DriveDetail', DriveDetailScreen(driveId: driveId)),
      ('BragStudio', BragCardStudioScreen(driveId: driveId)),
      ('SaveDriveSheet', const Scaffold(body: SaveDriveSheet())),
      ('AuthSheet', const Scaffold(body: AuthSheet())),
      ('Admin', const AdminShellScreen()),
    ];

    final configs = [
      (const Size(320, 568), 2.0, ThemeMode.dark),
      (const Size(375, 812), 1.5, ThemeMode.light),
      (const Size(768, 1024), 1.0, ThemeMode.dark),
      (const Size(1440, 900), 1.0, ThemeMode.light),
    ];

    for (final (size, scale, mode) in configs) {
      await _setViewport(tester, size, textScale: scale);
      for (final (name, widget) in screens) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appDatabaseProvider.overrideWithValue(db),
              mapTileProviderProvider.overrideWithValue(_TestTileProvider()),
              adminAuthOverrideProvider.overrideWithValue(
                const AdminAuthSnapshot(isConfigured: false),
              ),
            ],
            child: MaterialApp(
              theme: VayaTheme.light,
              darkTheme: VayaTheme.dark,
              themeMode: mode,
              home: widget,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          tester.takeException(),
          isNull,
          reason: '$name threw layout error at $size scale=$scale mode=$mode',
        );
      }
    }
  });

  testWidgets('meets WCAG tap target, label, and contrast guidelines in dark and light themes', (
    tester,
  ) async {
    final (prefs, db, driveId) = await _seedDb();
    await _setViewport(tester, const Size(390, 844));
    final semantics = tester.ensureSemantics();

    try {
      final screens = <(String, Widget)>[
        ('Drives', const DrivesScreen()),
        ('Recorder', const LiveRecorderScreen()),
        ('Garage', const GarageScreen()),
        ('VehicleDetail', const VehicleDetailScreen(vehicleId: 'v_qa')),
        ('VehicleForm', const VehicleFormScreen()),
        ('Profile', const ProfileScreen()),
        ('Settings', const SettingsScreen()),
        ('DriveDetail', DriveDetailScreen(driveId: driveId)),
        ('BragStudio', BragCardStudioScreen(driveId: driveId)),
        ('SaveDriveSheet', const Scaffold(body: SaveDriveSheet())),
        ('AuthSheet', const Scaffold(body: AuthSheet())),
        ('Admin', const AdminShellScreen()),
      ];

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        for (final (_, widget) in screens) {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
                appDatabaseProvider.overrideWithValue(db),
                mapTileProviderProvider.overrideWithValue(_TestTileProvider()),
                adminAuthOverrideProvider.overrideWithValue(
                  const AdminAuthSnapshot(isConfigured: false),
                ),
              ],
              child: MaterialApp(
                theme: VayaTheme.light,
                darkTheme: VayaTheme.dark,
                themeMode: mode,
                home: widget,
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
      }
    } finally {
      semantics.dispose();
      await _resetViewport(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 5));
      await db.close();
      await tester.pump(const Duration(milliseconds: 5));
    }
  });

  testWidgets('VehicleFormScreen enforces required, year, and horsepower bounds', (
    tester,
  ) async {
    final (prefs, db, _) = await _seedDb();
    await _setViewport(tester, const Size(390, 844));
    addTearDown(() async {
      await _resetViewport(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 5));
      await db.close();
      await tester.pump(const Duration(milliseconds: 5));
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: VayaTheme.dark,
          home: const VehicleFormScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.enterText(find.widgetWithText(TextFormField, 'Year'), '1850');
    await tester.enterText(find.widgetWithText(TextFormField, 'HP'), '9999');

    final submit = find.text('Add Vehicle to Garage');
    await tester.dragUntilVisible(
      submit,
      find.byType(ListView),
      const Offset(0, -250),
    );
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();

    expect(find.text('1900-2035'), findsOneWidget);
    expect(find.text('1-5000'), findsOneWidget);
    await tester.dragUntilVisible(
      find.widgetWithText(TextFormField, 'Make *'),
      find.byType(ListView),
      const Offset(0, 250),
    );
    expect(find.text('Required'), findsNWidgets(2));
  });

  testWidgets('AuthSheet validates email, username, and password rules', (
    tester,
  ) async {
    await _setViewport(tester, const Size(390, 844));
    addTearDown(() => _resetViewport(tester));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: VayaTheme.dark,
          home: const Scaffold(body: AuthSheet()),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('New driver? Create an Account'));
    await tester.pump();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Username'),
      'bad handle!',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'not-an-email',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'short',
    );

    await tester.tap(find.text('Create Account'));
    await tester.pump();

    expect(find.text('Required'), findsOneWidget);
    expect(find.text('Use 3-24 letters, numbers, or _'), findsOneWidget);
    expect(find.text('Enter valid email'), findsOneWidget);
    expect(find.text('Min 8 characters'), findsOneWidget);
  });
}
