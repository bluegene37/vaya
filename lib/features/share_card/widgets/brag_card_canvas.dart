import 'dart:io';
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/route_thumbnail_painter.dart';
// Gene - Dec, 6, 2026: import Vaya logo mark for brag cards
import 'package:vaya/core/widgets/vaya_logo_mark.dart';
// Gene - Dec, 25, 2026: support remote synced cover photos on secondary devices
import 'package:vaya/data/remote/supabase_media_helper.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';

enum BragTemplate {
  telemetryDark('Telemetry Dark'),
  carbonPoster('Carbon Poster'),
  transparentSticker('Sticker Overlay');

  const BragTemplate(this.label);
  final String label;
}

enum BragAspectRatio {
  story('9:16 Story', 9 / 16),
  square('1:1 Square', 1.0);

  const BragAspectRatio(this.label, this.ratio);
  final String label;
  final double ratio;
}

class BragCardCanvas extends StatelessWidget {
  const BragCardCanvas({
    super.key,
    required this.drive,
    this.vehicle,
    required this.unit,
    required this.template,
    required this.aspectRatio,
    this.backgroundPhotoPath,
    this.backgroundRemoteImage,
    this.showTopSpeed = true,
    this.showAvgSpeed = true,
    this.showVehicle = true,
    this.showRoute = true,
    this.showDate = true,
    // Gene - Dec, 20, 2026: optional elevation climb stat on brag card
    this.showElevation = false,
  });

  final DriveRecord drive;
  final Vehicle? vehicle;
  final UnitSystem unit;
  final BragTemplate template;
  final BragAspectRatio aspectRatio;
  final String? backgroundPhotoPath;
  final ResolvedRemoteImage? backgroundRemoteImage;
  final bool showTopSpeed;
  final bool showAvgSpeed;
  final bool showVehicle;
  final bool showRoute;
  final bool showDate;
  final bool showElevation;

  @override
  Widget build(BuildContext context) {
    final isTransparent = template == BragTemplate.transparentSticker;
    final hasLocalPhoto = template == BragTemplate.carbonPoster &&
        backgroundPhotoPath != null &&
        File(backgroundPhotoPath!).existsSync();
    final hasRemotePhoto = template == BragTemplate.carbonPoster &&
        !hasLocalPhoto &&
        backgroundRemoteImage != null;
    final hasPhoto = hasLocalPhoto || hasRemotePhoto;

    final dateStr = DateFormat('MMM d, y').format(drive.startedAt.toLocal());
    final durationStr = UnitsFormatter.formatDuration(
      drive.movingDurationSec > 0 ? drive.movingDurationSec : drive.durationSec,
    );

    // Gene - Dec, 23, 2026: clamp text scale inside fixed-aspect export card and add summary label
    // Gene - Dec, 25, 2026: include duration, avg speed, and climb in card semantics summary
    final cardSummary =
        'Brag card preview for ${drive.title}, ${UnitsFormatter.formatDistance(drive.distanceMeters, unit)}, duration $durationStr'
        '${showTopSpeed ? ', peak ${UnitsFormatter.formatSpeed(drive.maxSpeedMps, unit)}' : ''}'
        '${showAvgSpeed ? ', average ${UnitsFormatter.formatSpeed(drive.avgSpeedMps, unit)}' : ''}'
        '${showElevation ? ', climb ${UnitsFormatter.formatAltitude(drive.elevationGainM, unit)}' : ''}'
        '${showVehicle && vehicle != null ? ', ${vehicle!.fullModelName}' : ''}.';

    // Gene - Dec, 23, 2026: scale fixed 340px design canvas inside AspectRatio so small screens never overflow
    final canvasWidth = 340.0;
    final canvasHeight = canvasWidth / aspectRatio.ratio;

    return Semantics(
      container: true,
      label: cardSummary,
      image: true,
      child: ExcludeSemantics(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.0,
          child: AspectRatio(
            aspectRatio: aspectRatio.ratio,
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: canvasWidth,
                height: canvasHeight,
                child: Container(
              // Gene - Dec, 6, 2026: use Machined Slate neumorphic card backdrop
              decoration: BoxDecoration(
                color: isTransparent ? Colors.transparent : VayaColors.darkCanvas,
                borderRadius: BorderRadius.circular(isTransparent ? 0 : 24),
                gradient: isTransparent || hasPhoto
                    ? null
                    : const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF232935),
                          Color(0xFF171B22),
                        ],
                      ),
                image: hasLocalPhoto
                    ? DecorationImage(
                        image: FileImage(File(backgroundPhotoPath!)),
                        fit: BoxFit.cover,
                      )
                    : (hasRemotePhoto
                        ? DecorationImage(
                            image: NetworkImage(
                              backgroundRemoteImage!.url,
                              headers: backgroundRemoteImage!.headers,
                            ),
                            fit: BoxFit.cover,
                          )
                        : null),
              ),
              child: Container(
                // Gene - Dec, 25, 2026: darken carbonPoster top scrim so white header text stays >= 4.5:1 over bright skies
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(isTransparent ? 0 : 24),
                  gradient: hasPhoto
                      ? LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.68),
                            Colors.black.withValues(alpha: 0.90),
                          ],
                        )
                      : null,
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Gene - Dec, 6, 2026: add Vaya logo emblem alongside VAYA header badge
                        const VayaLogoMark(
                          size: 24,
                          borderRadius: 6,
                          excludeFromSemantics: true,
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          // Gene - Dec, 6, 2026: switch Brag Card badge to Electric Emerald
                          decoration: BoxDecoration(
                            color: VayaColors.electricEmerald,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'VAYA',
                            style: TextStyle(
                              color: Color(0xFF04241B),
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.4,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            drive.mode.label.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        if (showDate)
                          Text(
                            dateStr,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      drive.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    if (showVehicle && vehicle != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            vehicle!.type.icon,
                            size: 14,
                            // Gene - Dec, 25, 2026: brighten cobalt label to pass 4.5:1 on dark sticker backdrop
                            color: VayaSemanticColors.dark.cobalt,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              vehicle!.fullModelName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: VayaSemanticColors.dark.cobalt,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    Expanded(
                      child: showRoute
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: SizedBox.expand(
                                child: CustomPaint(
                                  painter: RouteThumbnailPainter(
                                    samples: drive.telemetrySamples,
                                    strokeWidth: 4.0,
                                    showGrid: !isTransparent,
                                    monochromeColor:
                                        isTransparent ? Colors.white : null,
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    if (showTopSpeed) ...[
                      const Text(
                        'PEAK SPEED',
                        style: TextStyle(
                          color: Colors.white60,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        UnitsFormatter.formatSpeed(drive.maxSpeedMps, unit),
                        style: VayaTypography.tabularStyle(
                          const TextStyle(
                            color: VayaColors.electricEmerald,
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            height: 1.0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        _BragStat(
                          label: 'DISTANCE',
                          value: UnitsFormatter.formatDistance(
                            drive.distanceMeters,
                            unit,
                          ),
                        ),
                        _BragStat(label: 'TIME', value: durationStr),
                        if (showAvgSpeed)
                          _BragStat(
                            label: 'AVG SPEED',
                            value: UnitsFormatter.formatSpeed(
                              drive.avgSpeedMps,
                              unit,
                            ),
                          ),
                        if (showElevation)
                          _BragStat(
                            label: 'CLIMB',
                            value: UnitsFormatter.formatAltitude(
                              drive.elevationGainM,
                              unit,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    /*
    return AspectRatio(
      aspectRatio: aspectRatio.ratio,
      child: Container(
        decoration: BoxDecoration(
          color: isTransparent ? Colors.transparent : VayaColors.darkCanvas,
          borderRadius: BorderRadius.circular(isTransparent ? 0 : 24),
          ...
        ),
      ),
    );
    */
  }
}

class _BragStat extends StatelessWidget {
  const _BragStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VayaTypography.tabularStyle(
              const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
