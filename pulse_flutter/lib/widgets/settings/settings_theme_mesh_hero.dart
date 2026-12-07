import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/widgets/effects/ethereal_ripple_mesh.dart';

/// Living Material 3 Expressive animated mesh gradient hero for Appearance
/// settings. Powered by [EtherealRippleMesh] (`M1-B Ethereal Veil +
/// B6 Harmonic Ripple`) in OKLab color space with smooth 580ms theme transitions.
class SettingsThemeMeshHero extends StatelessWidget {
  const SettingsThemeMeshHero({
    required this.modeLabel,
    required this.styleLabel,
    required this.isDynamic,
    this.targetScheme,
    super.key,
  });

  final String modeLabel;
  final String styleLabel;
  final bool isDynamic;

  /// Optional destination [ColorScheme] before ancestor `AnimatedTheme`
  /// interpolation so GPU colors and light/dark haze glide smoothly from frame 0.
  final ColorScheme? targetScheme;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;

    final double radius = (AppRadii.of(context).xl + 4).clamp(24.0, 32.0);
    final bool isDark = scheme.brightness == Brightness.dark;
    final Color chipBg = (isDark ? scheme.surface : scheme.surfaceContainerLowest)
        .withValues(alpha: isDark ? 0.72 : 0.84);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: ClipPath.shape(
        shape: AppRadii.superellipse(radius),
        child: SizedBox(
          height: 158,
          child: EtherealRippleMesh(
            scheme: targetScheme ?? scheme,
            haze: 1.15,
            grain: 1.0,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Flexible(
                        child: _MeshPill(
                          background: chipBg,
                          foreground: scheme.onSurface,
                          icon: isDynamic
                              ? Icons.wallpaper_rounded
                              : Icons.palette_rounded,
                          label: styleLabel,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      // Live 3-token M3E harmony dots (Primary / Secondary / Tertiary)
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: chipBg,
                          shape: const StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              _HarmonyDot(color: scheme.primary),
                              const SizedBox(width: 5),
                              _HarmonyDot(color: scheme.secondary),
                              const SizedBox(width: 5),
                              _HarmonyDot(color: scheme.tertiary),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: chipBg,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Text(
                        modeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MeshPill extends StatelessWidget {
  const _MeshPill({
    required this.background,
    required this.foreground,
    required this.icon,
    required this.label,
  });

  final Color background;
  final Color foreground;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HarmonyDot extends StatelessWidget {
  const _HarmonyDot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 12,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}
