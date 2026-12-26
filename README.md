<p align="center">
  <img src="assets/branding/vaya_logo.png" alt="Vaya Logo" width="110" />
</p>

# Vaya

**Vaya** is an offline-first route, speed, and telemetry tracker built for car drivers and motorcycle riders. Manage your vehicles in **My Garage**, record live drives with a digital cockpit HUD, inspect speed-colored routes and scrubbable telemetry charts, and export high-DPI **Brag Cards** to share your runs.

**Target Platforms:**
- **iOS & Android**: Driver app (Offline-First Garage, Live GPS Telemetry HUD, Route Replay, Brag Card Studio, Supabase Cloud Sync).
- **Web (`kIsWeb`)**: Dedicated **Vaya Admin Console** for reviewing drivers, garage fleets, and recorded route telemetry via Supabase.

---

## Features

- **My Garage (Cars & Motorcycles)**
  - Track cars and motorcycles with cover photos, year/make/model/trim, engine specs, horsepower, custom accent colors, mod tags, and primary-vehicle selection.
  - Automatic per-vehicle lifetime rollups: total drives, total distance, and highest recorded speed.
- **Live Drive Recorder & Demo Simulator**
  - Interactive `flutter_map` canvas with live speed-colored route polylines and pulsing position marker.
  - Digital tachometer/speedometer HUD with tabular figures (`km/h` or `mph`), top speed, average speed, distance, moving/elapsed time, and elevation gain.
  <!-- Gene - Dec, 26, 2026: document IMU gauges, Track Day lap timer, landscape HUD, co-pilot, Replay 2.0, ghost compare, and GPX import -->
  - **Motorsport Cockpit & Landscape Mount HUD**: live IMU G-Force friction circle (G-Ball) and motorcycle lean angle gauge (`sensors_plus`) with one-tap 3D mount zeroing, fullscreen dashboard mount layout, and audio-ducking voice + haptic co-pilot (`flutter_tts`).
  - **Track Day Lap & Sector Timer**: manual start/finish gate drop or automatic closed-circuit loop detection, 3-sector splitting (`S1`/`S2`/`S3`), live delta-to-best-lap bar, and a 3-lap Track Day Circuit Demo simulator.
  - **Anti-glitch GPS filter**: drops low-accuracy fixes (`> 35 m`), rejects teleport spikes, and requires two consecutive valid readings before setting a Peak Speed PR.
  - **Crash-safe checkpointing**: batches raw GPS points into Drift SQLite every 5 seconds / 10 points with automatic recovery on relaunch.
  - Built-in **Demo Drive Simulator** (Canyon Twisties & Track Day Circuit) to test live telemetry, lapping, charts, and share cards indoors without driving.
- **Drive History, Replay 2.0 & Ghost Comparison**
  - Filterable drive feed with fast custom-painted route thumbnails, mode chips (`Road Cruise`, `Scenic Tour`, `Twisties`, `Track Day`), PR trophy badges, and **GPX 1.1 import & export**.
  - Full-route `flutter_map` Replay 2.0 with variable playback speeds (`0.5x`-`10x`), Follow Camera, clickable telemetry event pins, lap/sector breakdowns, extended benchmarks (`0-100`, `100-200`, `1/8 mi`, `1/4 mi`, `100-0` braking, peak G/lean), and a 4-mode scrubbable chart (`Speed`, `Elev`, `G`, `Lean`).
  - **Drive-vs-Drive & Lap-vs-Lap Ghost Comparison**: distance-aligned dual-route map replay, shaded Time Advantage delta curve, dual speed overlay, and head-to-head stat table.
- **Brag Card Studio**
  - Export crisp 3x PNG share graphics via `share_plus` in `9:16` Story or `1:1` Square formats across three templates:
    - **Telemetry Dark**: carbon backdrop, speed-colored route artwork, peak/avg stats, and vehicle badge.
    - **Carbon Poster**: full-bleed car/bike or drive background photo with dark gradient scrim.
    - **Sticker Overlay**: transparent-alpha route trace and stats ready to layer over social photos or stories.
- **Offline-First Storage & Cloud Sync**
  - Works completely offline in **Guest Mode** using local Drift SQLite.
  - Optional **Supabase Cloud** integration (`profiles`, `vehicles`, `drives`, Storage buckets, and Row-Level Security) with a transactional outbox and one-tap **Guest → Cloud** data migration.

---

## Tech Stack

| Layer | Technology |
| --- | --- |
| Framework | Flutter (`3.50+`) & Dart (`3.14+`) |
| State Management | `flutter_riverpod` (Riverpod 3 `Notifier` / `StreamProvider`) |
| Local Database | `drift` + `drift_flutter` (SQLite) |
| Cloud Backend | `supabase_flutter` (Auth, Postgres + RLS, Storage) |
<!-- Gene - Dec, 6, 2026: document pure OpenStreetMap and OpenTopoMap free mapping -->
<!-- Gene - Dec, 20, 2026: switch GPS entry from geolocator to tracelet -->
<!-- | Maps & GPS | `flutter_map` (OpenStreetMap Dark, OpenStreetMap Standard, OpenTopoMap), `geolocator`, `latlong2` | -->
| Maps & GPS | `flutter_map` (OpenStreetMap Dark, OpenStreetMap Standard, OpenTopoMap), `tracelet`, `latlong2` |
<!-- Gene - Dec, 26, 2026: list sensors_plus, flutter_tts, and file_picker in Tech Stack -->
<!-- | Charts & Media | `fl_chart`, `share_plus`, `image_picker`, `wakelock_plus` | -->
| Charts, IMU & Media | `fl_chart`, `sensors_plus`, `flutter_tts`, `file_picker`, `share_plus`, `image_picker`, `wakelock_plus` |
| Routing | `go_router` (`StatefulShellRoute.indexedStack`) |

---

## Project Structure

```text
lib/
├── main.dart / app.dart
├── core/
│   ├── config/          # Runtime --dart-define environment config
│   ├── providers/       # Database, SharedPreferences, settings & map tile providers
│   ├── router/          # GoRouter shell and detail/studio routes
│   ├── theme/           # Dark & Light Material 3 motorsport themes
│   ├── utils/           # GeoMath, GpsNoiseFilter, Polyline, GPX, UnitsFormatter, SpeedColorRamp
│   └── widgets/         # KpiCard, StatusBadge, RouteThumbnailPainter, VayaLogoMark
├── data/
│   ├── local/           # Drift tables, DAOs, AppDatabase, mappers
│   ├── remote/          # Nullable SupabaseClient provider & sync service
│   ├── repositories/    # AuthRepository, VehicleRepository, DriveRepository, SyncRepository
│   └── services/        # LocationTrackerService (GPS + Demo Simulator), MediaService
├── domain/models/       # Vehicle, DriveRecord, TelemetrySample, DriverProfile, PersonalRecords
└── features/
    ├── admin/           # Web-only Vaya Admin Console (Overview, Drivers, Fleet, Drives)
    ├── app_shell/       # Platform conditional root (iOS/Android mobile vs Web Admin)
    ├── drives/          # Drives feed, DriveDetailScreen, TelemetryChart, SpeedZonesBar
    ├── garage/          # GarageScreen, VehicleFormScreen, VehicleDetailScreen
    ├── profile/         # ProfileScreen, AuthSheet, SettingsScreen
    ├── recorder/        # LiveRecorderScreen, SpeedometerGauge, RecorderNotifier, SaveDriveSheet
    └── share_card/      # BragCardStudioScreen, BragCardCanvas, BragCardRenderer
supabase/
├── migrations/          # Initial Postgres schema, triggers, RLS, and storage policies
└── README.md            # Supabase setup guide
test/                    # Unit, Drift DB, recorder lifecycle, and widget smoke tests
```

---

## Getting Started

### Prerequisites
- Flutter `3.50.1` or newer (`dart 3.14+`)
- Xcode (for iOS), Android Studio / Android SDK (for Android), and Chrome (for Web Admin)

### 1. Install Dependencies & Generate Drift Code

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

### 2. Run in Offline Guest Mode

Vaya runs out of the box with zero cloud setup required:

```bash
flutter run
```

### 3. Enable Supabase Cloud Sync (Optional)

<!-- Gene - Dec, 24, 2026: include 0003_security_hardening.sql and config push in setup docs -->
<!-- 1. Apply [`supabase/migrations/0001_initial_schema.sql`](supabase/migrations/0001_initial_schema.sql) and [`supabase/migrations/0002_production_hardening.sql`](supabase/migrations/0002_production_hardening.sql) to your Supabase project (see [`supabase/README.md`](supabase/README.md)). -->
1. Apply [`supabase/migrations/0001_initial_schema.sql`](supabase/migrations/0001_initial_schema.sql), [`supabase/migrations/0002_production_hardening.sql`](supabase/migrations/0002_production_hardening.sql), and [`supabase/migrations/0003_security_hardening.sql`](supabase/migrations/0003_security_hardening.sql) to your Supabase project, then push auth settings with `supabase config push` (see [`supabase/README.md`](supabase/README.md)).
   Make sure the project is active (unpaused), and enable **Leaked Password Protection**, **SSL Enforcement**, and your production **Redirect URLs** in the Supabase Dashboard.
2. Grant an admin role in the Supabase SQL Editor for Web Admin Console access:

```sql
update public.profiles set role = 'admin' where id = '<user-uuid>';
```

3. Pass your project URL and public anon key via `--dart-define` (never commit real keys):

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://your-project-ref.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your-public-anon-key
```

You can also override the default OpenStreetMap tile endpoint for production builds with `--dart-define=TILE_URL_TEMPLATE=https://tiles.example.com/{z}/{x}/{y}.png` and `--dart-define=TILE_ATTRIBUTION="..."`.

### 4. Run the Web Admin Console

```bash
flutter run -d chrome --dart-define-from-file=.env.local
```

*(Store `SUPABASE_URL` and `SUPABASE_ANON_KEY` in a gitignored `.env.local` file for local runs.)*

<!-- Gene - Dec, 8, 2026: document Vercel deployment for the web admin console -->
### 5. Deploy Web Admin Console to Vercel

[`vercel.json`](vercel.json) and the scripts under `scripts/` configure Vercel automatically (`Framework Preset: Other`, pinned Flutter `3.50.1`, output directory `build/web`, SPA rewrites, and `noindex`/security headers).

1. Import this repository in Vercel (or deploy from the root with `vercel --prod`).
2. Add these keys under **Project Settings -> Environment Variables**:
   - `SUPABASE_URL` *(required)*
   - `SUPABASE_ANON_KEY` *(required; use the public anon/publishable key only, never `service_role`)*
   - `FLUTTER_VERSION` *(optional; defaults to `3.50.1`)*
3. In your Supabase dashboard under **Authentication -> URL Configuration**, add your deployed Vercel domain to **Site URL** / **Redirect URLs** if you use email confirmation links or OAuth.
4. To test the Vercel build flow locally before pushing:

```bash
bash scripts/vercel_install.sh && bash scripts/vercel_build.sh
```

### iOS Signing & Privacy Note
When running on a physical iOS device, open `ios/Runner.xcworkspace` in Xcode and select your personal Apple Development Team locally under **Runner → Signing & Capabilities** (do not commit personal Team IDs to source control). App Store privacy declarations live in `ios/Runner/PrivacyInfo.xcprivacy`.

### Android Release Signing
Release builds enable R8 shrinking and read signing credentials from a gitignored `android/key.properties` file (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`) or environment variables (`VAYA_KEYSTORE_PATH`, `VAYA_KEYSTORE_PASSWORD`, `VAYA_KEY_ALIAS`, `VAYA_KEY_PASSWORD`). Local builds without those values fall back to the debug keystore.

---

## Verification & Tests

```bash
flutter analyze
flutter test
```

---

## Roadmap (Phase 2)
- Public driver profiles and follow graph
- Community route discovery feed with kudos and comments
- Closed-course Track Day segment leaderboards

<!-- Gene - Dec, 6, 2026: original Flutter template README archived below
# vaya

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
-->
