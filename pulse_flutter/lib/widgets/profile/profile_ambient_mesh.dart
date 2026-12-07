import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/widgets/effects/ethereal_ripple_mesh.dart';

/// Soft theme-harmonized animated mesh canopy for User and Group profile
/// headers, powered by [EtherealRippleMesh]. Collapses cleanly when
/// [intensity] reaches zero and freezes under reduced motion / weak-device mode.
class ProfileAmbientMesh extends StatelessWidget {
  const ProfileAmbientMesh({
    required this.scheme,
    this.intensity = 1.0,
    super.key,
  });

  final ColorScheme scheme;
  final double intensity;

  @override
  Widget build(BuildContext context) {
    final double clampedIntensity = intensity.clamp(0.0, 1.0);
    if (clampedIntensity <= 0.01) {
      return const SizedBox.shrink();
    }

    return EtherealRippleMesh(
      scheme: scheme,
      haze: 0.95,
      grain: 0.45,
      opacity: clampedIntensity * 0.44,
      collapseWhenZero: true,
      staticTime: 2.0,
    );
  }
}
