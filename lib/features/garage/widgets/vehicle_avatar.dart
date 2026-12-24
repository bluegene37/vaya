import 'dart:io';
// Gene - Dec, 24, 2026: read Supabase client for private vehicle photo headers
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/data/remote/supabase_client_provider.dart';
import 'package:vaya/data/remote/supabase_media_helper.dart';
import 'package:vaya/domain/models/vehicle.dart';

Color parseVehicleColor(String hex) {
  final cleaned = hex.replaceAll('#', '').trim();
  if (cleaned.length == 6) {
    final val = int.tryParse('FF$cleaned', radix: 16);
    if (val != null) return Color(val);
  }
  // Gene - Dec, 6, 2026: replace orange fallback with Electric Emerald
  // return const Color(0xFFFF4D1A);
  return const Color(0xFF10D9A3);
}

// Gene - Dec, 24, 2026: switch to ConsumerWidget to resolve private bucket photos with auth headers
/*
class VehicleCoverBanner extends StatelessWidget {
  const VehicleCoverBanner({
    super.key,
    required this.vehicle,
    this.height = 132,
    this.borderRadius = const BorderRadius.vertical(top: Radius.circular(16)),
  });

  final Vehicle vehicle;
  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
*/
class VehicleCoverBanner extends ConsumerWidget {
  const VehicleCoverBanner({
    super.key,
    required this.vehicle,
    this.height = 132,
    this.borderRadius = const BorderRadius.vertical(top: Radius.circular(16)),
  });

  final Vehicle vehicle;
  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = parseVehicleColor(vehicle.colorHex);
    final scheme = Theme.of(context).colorScheme;
    final hasLocalPhoto = vehicle.photoPath != null &&
        vehicle.photoPath!.isNotEmpty &&
        File(vehicle.photoPath!).existsSync();
    final hasRemotePhoto =
        vehicle.photoUrl != null && vehicle.photoUrl!.isNotEmpty;
    final resolvedRemote = (!hasLocalPhoto && hasRemotePhoto)
        ? SupabaseMediaHelper.resolveForClient(
            bucket: 'vehicle-photos',
            rawRef: vehicle.photoUrl!,
            client: ref.watch(supabaseClientProvider),
          )
        : null;

    Widget backdrop;
    // Gene - Dec, 23, 2026: show placeholder while remote vehicle photo loads and exclude decorative icon semantics
    if (hasLocalPhoto) {
      backdrop = Image.file(
        File(vehicle.photoPath!),
        fit: BoxFit.cover,
        width: double.infinity,
        height: height,
        semanticLabel: '${vehicle.displayName} cover photo',
      );
    } else if (resolvedRemote != null) {
      backdrop = Image.network(
        resolvedRemote.url,
        headers: resolvedRemote.headers,
        fit: BoxFit.cover,
        width: double.infinity,
        height: height,
        semanticLabel: '${vehicle.displayName} cover photo',
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return _stylizedBadge(accent, scheme);
        },
        errorBuilder: (_, _, _) => _stylizedBadge(accent, scheme),
      );
    } else {
      backdrop = _stylizedBadge(accent, scheme);
    }

    /*
    } else if (hasRemotePhoto) {
      backdrop = Image.network(
        vehicle.photoUrl!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: height,
        semanticLabel: '${vehicle.displayName} cover photo',
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return _stylizedBadge(accent, scheme);
        },
        errorBuilder: (_, _, _) => _stylizedBadge(accent, scheme),
      );
    */

    /*
    if (hasLocalPhoto) {
      backdrop = Image.file(
        File(vehicle.photoPath!),
        fit: BoxFit.cover,
        width: double.infinity,
        height: height,
      );
    } else if (hasRemotePhoto) {
      backdrop = Image.network(
        vehicle.photoUrl!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: height,
        // Gene - Dec, 6, 2026: single underscores per lint rule
        // errorBuilder: (_, __, ___) => _stylizedBadge(accent, scheme),
        errorBuilder: (_, _, _) => _stylizedBadge(accent, scheme),
      );
    } else {
      backdrop = _stylizedBadge(accent, scheme);
    }
    */

    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            backdrop,
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.55),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stylizedBadge(Color accent, ColorScheme scheme) {
    return ExcludeSemantics(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: 0.28),
              scheme.surfaceContainerHighest,
              scheme.surfaceContainerLow,
            ],
          ),
        ),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border:
                  Border.all(color: accent.withValues(alpha: 0.45), width: 1.5),
            ),
            child: Icon(vehicle.type.icon, size: 42, color: accent),
          ),
        ),
      ),
    );
  }
}
