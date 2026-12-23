import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
// Gene - Dec, 23, 2026: allow custom tile server URL via dart-define
import 'package:vaya/core/config/app_env.dart';
import 'package:vaya/domain/models/enums.dart';

class VayaMapTileLayer extends StatelessWidget {
  const VayaMapTileLayer({
    super.key,
    required this.style,
    required this.tileProvider,
  });

  final MapTileStyle style;
  final TileProvider tileProvider;

  // Luminance-inverted Machined Slate matrix so OSM tiles match dark mode
  // cleanly while leaving route polylines and markers unfiltered above.
  static const List<double> _darkSlateOsmMatrix = <double>[
    -0.182, -0.358, -0.070, 0, 184,
    -0.191, -0.376, -0.073, 0, 197,
    -0.197, -0.387, -0.075, 0, 211,
    0, 0, 0, 1, 0,
  ];

  @override
  Widget build(BuildContext context) {
    final useCustom = AppEnv.hasCustomTileServer && style != MapTileStyle.openTopo;
    final urlTemplate =
        useCustom ? AppEnv.customTileUrlTemplate : style.urlTemplate;
    final subdomains =
        useCustom ? const <String>[] : style.subdomains;

    final layer = TileLayer(
      urlTemplate: urlTemplate,
      subdomains: subdomains,
      maxNativeZoom: style.maxNativeZoom,
      userAgentPackageName: 'com.vaya.vaya',
      tileProvider: tileProvider,
    );

    if (!style.applyDarkSlateFilter) return layer;

    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(_darkSlateOsmMatrix),
      child: layer,
    );
  }
}

class VayaMapAttribution extends StatelessWidget {
  const VayaMapAttribution({super.key, required this.style});

  final MapTileStyle style;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = AppEnv.hasCustomTileServer &&
            AppEnv.customTileAttribution.isNotEmpty &&
            style != MapTileStyle.openTopo
        ? AppEnv.customTileAttribution
        : style.attribution;
    // Gene - Dec, 23, 2026: bump attribution backdrop opacity and font size for readability
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: scheme.surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: scheme.onSurface,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
    /*
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: scheme.surface.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          style.attribution,
          style: TextStyle(
            fontSize: 10,
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
    */
  }
}
