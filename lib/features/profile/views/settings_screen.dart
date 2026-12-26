// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Gene - Dec, 25, 2026: show privacy policy and terms disclosure in settings
import 'package:vaya/core/config/app_env.dart';
import 'package:vaya/core/providers/settings_providers.dart';
// Gene - Dec, 8, 2026: import VayaLogoMark for About Vaya tile and dialog
import 'package:vaya/core/widgets/vaya_logo_mark.dart';
import 'package:vaya/domain/models/enums.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Units', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<UnitSystem>(
            segments: const [
              ButtonSegment(
                value: UnitSystem.metric,
                label: Text('Metric (km/h)'),
              ),
              ButtonSegment(
                value: UnitSystem.imperial,
                label: Text('Imperial (mph)'),
              ),
            ],
            selected: {settings.unitSystem},
            onSelectionChanged: (set) => notifier.setUnitSystem(set.first),
          ),
          const SizedBox(height: 20),
          Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
              ButtonSegment(value: ThemeMode.light, label: Text('Light')),
              ButtonSegment(value: ThemeMode.system, label: Text('System')),
            ],
            selected: {settings.themeMode},
            onSelectionChanged: (set) => notifier.setThemeMode(set.first),
          ),
          const SizedBox(height: 20),
          Text('Map Style', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          // Gene - Dec, 6, 2026: use RadioGroup instead of deprecated RadioListTile groupValue/onChanged
          /*
          for (final style in MapTileStyle.values)
            RadioListTile<MapTileStyle>(
              value: style,
              groupValue: settings.mapTileStyle,
              title: Text(style.label),
              onChanged: (v) {
                if (v != null) notifier.setMapTileStyle(v);
              },
            ),
          */
          RadioGroup<MapTileStyle>(
            groupValue: settings.mapTileStyle,
            onChanged: (v) {
              if (v != null) notifier.setMapTileStyle(v);
            },
            child: Column(
              children: [
                for (final style in MapTileStyle.values)
                  RadioListTile<MapTileStyle>(
                    value: style,
                    title: Text(style.label),
                  ),
              ],
            ),
          ),
          const Divider(height: 24),
          SwitchListTile(
            title: const Text('Auto-Pause at Stops'),
            subtitle: const Text(
              'Pause moving time when stopped at traffic lights',
            ),
            value: settings.autoPause,
            onChanged: notifier.setAutoPause,
          ),
          const SizedBox(height: 12),
          Text('GPS Sampling', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          /*
          for (final profile in GpsSamplingProfile.values)
            RadioListTile<GpsSamplingProfile>(
              value: profile,
              groupValue: settings.gpsProfile,
              title: Text(profile.label),
              onChanged: (v) {
                if (v != null) notifier.setGpsProfile(v);
              },
            ),
          */
          RadioGroup<GpsSamplingProfile>(
            groupValue: settings.gpsProfile,
            onChanged: (v) {
              if (v != null) notifier.setGpsProfile(v);
            },
            child: Column(
              children: [
                for (final profile in GpsSamplingProfile.values)
                  RadioListTile<GpsSamplingProfile>(
                    value: profile,
                    title: Text(profile.label),
                  ),
              ],
            ),
          ),
          // Gene - Dec, 20, 2026: add tracelet GPS smoothing, events, wakelock, and speed alert controls
          const Divider(height: 24),
          Text(
            'Tracelet GPS & Telemetry',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Kalman GPS Smoothing'),
            subtitle: const Text(
              'Smooth jitter and reject phantom position jumps',
            ),
            value: settings.kalmanSmoothing,
            onChanged: notifier.setKalmanSmoothing,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Driving Dynamics Detection'),
            subtitle: const Text(
              'Flag hard braking, hard pulls, and sharp corners',
            ),
            value: settings.drivingEventsEnabled,
            onChanged: notifier.setDrivingEventsEnabled,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Keep Screen Awake'),
            subtitle: const Text(
              'Keep the display on while recording a drive',
            ),
            value: settings.keepScreenAwake,
            onChanged: notifier.setKeepScreenAwake,
          ),
          // Gene - Dec, 26, 2026: add audio and haptic co-pilot toggles
          const Divider(height: 24),
          Text(
            'Motorsport Cockpit & Co-Pilot',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Voice Co-Pilot Callouts'),
            subtitle: const Text(
              'Speak lap splits, new top speed PRs, and speed alerts while ducking music',
            ),
            value: settings.voiceCoPilotEnabled,
            onChanged: notifier.setVoiceCoPilotEnabled,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Haptic Cockpit Alerts'),
            subtitle: const Text(
              'Vibrate on lap crossings, PRs, speed alerts, and auto-pause',
            ),
            value: settings.hapticCoPilotEnabled,
            onChanged: notifier.setHapticCoPilotEnabled,
          ),
          const SizedBox(height: 8),
          Text(
            'Speed Alert',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Off'),
                selected: settings.speedAlertKmh == null,
                onSelected: (_) => notifier.setSpeedAlertKmh(null),
              ),
              for (final preset in (settings.unitSystem == UnitSystem.metric
                  ? const <(String, double)>[
                      ('80 km/h', 80),
                      ('100 km/h', 100),
                      ('120 km/h', 120),
                      ('140 km/h', 140),
                    ]
                  : const <(String, double)>[
                      ('55 mph', 88.5139),
                      ('65 mph', 104.6074),
                      ('75 mph', 120.7008),
                      ('85 mph', 136.7942),
                    ]))
                ChoiceChip(
                  label: Text(preset.$1),
                  selected: settings.speedAlertKmh != null &&
                      (settings.speedAlertKmh! - preset.$2).abs() < 1.0,
                  onSelected: (_) => notifier.setSpeedAlertKmh(preset.$2),
                ),
            ],
          ),
          // Gene - Dec, 25, 2026: add privacy policy and terms dialog required for store review
          const Divider(height: 28),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy Policy & Terms'),
            subtitle: const Text('How Vaya handles GPS, photos, and cloud data'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Privacy Policy & Terms'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Vaya records precise GPS location only while you actively record a drive. Garage details, route traces, and photos stay on your device in Guest Mode unless you sign in to Vaya Cloud.',
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Cloud data is stored privately under your account and you can delete your cloud account and uploaded photos anytime from the Profile tab.',
                      ),
                      const SizedBox(height: 12),
                      SelectableText('Privacy Policy: ${AppEnv.privacyPolicyUrl}'),
                      const SizedBox(height: 4),
                      SelectableText('Terms of Service: ${AppEnv.termsUrl}'),
                    ],
                  ),
                ),
                actions: [
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
          ),
          // Gene - Dec, 8, 2026: add About Vaya branding tile and dialog
          const Divider(height: 16),
          ListTile(
            // Gene - Dec, 23, 2026: skip redundant logo label next to Vaya title
            leading: const VayaLogoMark(
              size: 36,
              borderRadius: 9,
              excludeFromSemantics: true,
            ),
            title: const Text('Vaya'),
            subtitle: const Text('Driving & riding telemetry · v1.0.0'),
            trailing: const Icon(Icons.info_outline_rounded),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'Vaya',
              applicationVersion: '1.0.0',
              // Gene - Dec, 25, 2026: avoid duplicate logo readout next to AboutDialog title
              applicationIcon: const VayaLogoMark(
                size: 48,
                borderRadius: 12,
                excludeFromSemantics: true,
              ),
              children: const [
                Text(
                  'Offline-first driving and riding telemetry, personal garage, and brag card studio.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
