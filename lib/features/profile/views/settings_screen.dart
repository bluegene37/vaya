// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
          // Gene - Dec, 8, 2026: add About Vaya branding tile and dialog
          const Divider(height: 28),
          ListTile(
            leading: const VayaLogoMark(size: 36, borderRadius: 9),
            title: const Text('Vaya'),
            subtitle: const Text('Driving & riding telemetry · v1.0.0'),
            trailing: const Icon(Icons.info_outline_rounded),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'Vaya',
              applicationVersion: '1.0.0',
              applicationIcon: const VayaLogoMark(size: 48, borderRadius: 12),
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
