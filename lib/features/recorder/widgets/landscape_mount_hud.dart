import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/core/widgets/status_badge.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/recorder/providers/recorder_notifier.dart';
import 'package:vaya/features/recorder/widgets/g_force_ball_gauge.dart';
import 'package:vaya/features/recorder/widgets/lap_timer_hud_strip.dart';
import 'package:vaya/features/recorder/widgets/lean_angle_gauge.dart';
import 'package:vaya/features/recorder/widgets/speedometer_gauge.dart';

// Gene - Dec, 26, 2026: high-contrast fullscreen dashboard/handlebar mount HUD for landscape or portrait cockpit mode
class LandscapeMountHud extends StatelessWidget {
  const LandscapeMountHud({
    super.key,
    required this.state,
    required this.unit,
    required this.showLeanGauge,
    this.vehicle,
    required this.onToggleGauge,
    required this.onCalibrateMount,
    required this.onDropGate,
    required this.onToggleMute,
    required this.onTogglePause,
    required this.onFinish,
    required this.onExitCockpit,
  });

  final RecorderState state;
  final UnitSystem unit;
  final bool showLeanGauge;
  final Vehicle? vehicle;
  final VoidCallback onToggleGauge;
  final VoidCallback onCalibrateMount;
  final VoidCallback onDropGate;
  final VoidCallback onToggleMute;
  final VoidCallback onTogglePause;
  final VoidCallback onFinish;
  final VoidCallback onExitCockpit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape ||
            MediaQuery.sizeOf(context).width >= 600;
    final isRecording = state.status == RecorderStatus.recording;

    final dynamicsWidget = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showLeanGauge)
          LeanAngleGauge(
            leanDeg: state.currentLeanDeg,
            peakLeftDeg: state.peakLeftLeanDeg,
            peakRightDeg: state.peakRightLeanDeg,
            size: isLandscape ? 132 : 124,
          )
        else
          GForceBallGauge(
            latG: state.currentLatG,
            lonG: state.currentLonG,
            peakG: state.peakCombinedG,
            trail: state.gTrail,
            size: isLandscape ? 132 : 124,
          ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              onPressed: onToggleGauge,
              icon: Icon(
                showLeanGauge
                    ? Icons.track_changes_rounded
                    : Icons.two_wheeler_rounded,
                size: 16,
              ),
              label: Text(showLeanGauge ? 'G-Ball' : 'Lean'),
            ),
            TextButton.icon(
              onPressed: onCalibrateMount,
              icon: const Icon(Icons.center_focus_strong_rounded, size: 16),
              label: const Text('Zero'),
            ),
          ],
        ),
      ],
    );

    final statsPanel = NeuSurface(
      style: NeuStyle.inset,
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _MountStat(
                label: 'TOP SPEED',
                value: UnitsFormatter.formatSpeed(state.maxSpeedMps, unit),
                accent: semantic.peak,
              ),
              _MountStat(
                label: 'AVG SPEED',
                value: UnitsFormatter.formatSpeed(state.avgSpeedMps, unit),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _MountStat(
                label: 'DISTANCE',
                value: UnitsFormatter.formatDistance(state.distanceM, unit),
                accent: semantic.cobalt,
              ),
              _MountStat(
                label: 'ELAPSED',
                value: UnitsFormatter.formatDuration(state.elapsedSec),
              ),
            ],
          ),
          if (state.driveMode == DriveMode.trackDay || state.hasTimingGate) ...[
            const SizedBox(height: 12),
            LapTimerHudStrip(
              lapNumber: state.currentLapNumber,
              currentLapElapsedSec: state.currentLapElapsedSec,
              liveDeltaSec: state.liveLapDeltaSec,
              bestLap: state.bestLap,
              hasGate: state.hasTimingGate,
              onDropGate: onDropGate,
            ),
          ],
        ],
      ),
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusBadge(
                          label: state.driveMode.label,
                          color: VayaColors.electricEmerald,
                          icon: state.driveMode.icon,
                          compact: true,
                        ),
                        if (vehicle != null)
                          StatusBadge(
                            label: vehicle!.displayName,
                            color: scheme.secondary,
                            icon: vehicle!.type.icon,
                            compact: true,
                          ),
                        if (state.isSpeedAlertActive)
                          const StatusBadge(
                            label: 'SPEED ALERT',
                            color: VayaColors.redlineRose,
                            icon: Icons.warning_amber_rounded,
                            compact: true,
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: state.isCoPilotMuted
                        ? 'Unmute co-pilot'
                        : 'Mute co-pilot',
                    onPressed: onToggleMute,
                    icon: Icon(
                      state.isCoPilotMuted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Exit cockpit mount mode',
                    onPressed: onExitCockpit,
                    icon: const Icon(Icons.close_fullscreen_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: isLandscape
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SpeedometerGauge(
                            speedMps: state.currentSpeedMps,
                            maxSpeedMps: state.maxSpeedMps,
                            unit: unit,
                            size: 168,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: SingleChildScrollView(child: statsPanel),
                          ),
                          const SizedBox(width: 16),
                          dynamicsWidget,
                        ],
                      )
                    : SingleChildScrollView(
                        child: Column(
                          children: [
                            Wrap(
                              spacing: 14,
                              runSpacing: 12,
                              alignment: WrapAlignment.spaceEvenly,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                SpeedometerGauge(
                                  speedMps: state.currentSpeedMps,
                                  maxSpeedMps: state.maxSpeedMps,
                                  unit: unit,
                                  size: 138,
                                ),
                                dynamicsWidget,
                              ],
                            ),
                            const SizedBox(height: 14),
                            statsPanel,
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: NeuButton(
                      isPrimary: false,
                      onPressed: onTogglePause,
                      icon: isRecording
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      label: isRecording ? 'Pause' : 'Resume',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: NeuButton(
                      isPrimary: false,
                      onPressed: onDropGate,
                      icon: Icons.flag_rounded,
                      label: state.hasTimingGate ? 'Reset Gate' : 'Set Gate',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: NeuButton(
                      onPressed: onFinish,
                      icon: Icons.stop_rounded,
                      label: 'Finish',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MountStat extends StatelessWidget {
  const _MountStat({
    required this.label,
    required this.value,
    this.accent,
  });

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 10,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: VayaTypography.tabularStyle(
                textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: accent ?? scheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
