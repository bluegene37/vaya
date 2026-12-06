import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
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
    final layer = TileLayer(
      urlTemplate: style.urlTemplate,
      subdomains: style.subdomains,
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
  }
}
