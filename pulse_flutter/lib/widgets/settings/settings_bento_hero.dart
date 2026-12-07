import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/widgets/motion/m3_entrance.dart';
import 'package:pulse_flutter/widgets/settings/pressable_surface.dart';

/// Descriptor for one tile inside [SettingsBentoHero].
@immutable
class SettingsBentoMetric {
  const SettingsBentoMetric({
    required this.icon,
    required this.label,
    required this.value,
    this.subtitle,
    this.accent = false,
    this.warning = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? subtitle;
  final bool accent;
  final bool warning;
  final VoidCallback? onTap;
}

/// Unified Tonal Bento M3E status strip placed at the top of settings screens.
/// Displays 2-3 live scannable metrics using tonal container contrast (zero
/// shadows, superellipse corners, tactile press response when actionable).
class SettingsBentoHero extends StatelessWidget {
  const SettingsBentoHero({
    required this.metrics,
    this.animateEntrance = true,
    super.key,
  });

  final List<SettingsBentoMetric> metrics;
  final bool animateEntrance;

  @override
  Widget build(BuildContext context) {
    if (metrics.isEmpty) return const SizedBox.shrink();
    final double radius = (AppRadii.of(context).lg + 4).clamp(18.0, 28.0);
    final double textScale = MediaQuery.textScalerOf(context).scale(1.0);

    final Widget content = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool stackVertically =
            metrics.length > 1 &&
            (textScale >= 1.35 || constraints.maxWidth < 340);

        if (stackVertically) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (int i = 0; i < metrics.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: AppSpacing.sm),
                _BentoMetricTile(metric: metrics[i], radius: radius),
              ],
            ],
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < metrics.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _BentoMetricTile(metric: metrics[i], radius: radius),
                ),
              ],
            ],
          ),
        );
      },
    );

    final Widget wrapped = Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: content,
    );
    return animateEntrance ? M3Entrance(offsetY: 12, child: wrapped) : wrapped;
  }
}

class _BentoMetricTile extends StatelessWidget {
  const _BentoMetricTile({required this.metric, required this.radius});

  final SettingsBentoMetric metric;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;

    final Color bg = metric.warning
        ? scheme.errorContainer
        : metric.accent
        ? scheme.primaryContainer
        : scheme.surfaceContainer;
    final Color fg = metric.warning
        ? scheme.onErrorContainer
        : metric.accent
        ? scheme.onPrimaryContainer
        : scheme.onSurface;
    final Color sub = metric.warning
        ? scheme.onErrorContainer.withValues(alpha: 0.78)
        : metric.accent
        ? scheme.onPrimaryContainer.withValues(alpha: 0.78)
        : scheme.onSurfaceVariant;
    final Color iconBg = metric.warning
        ? scheme.error.withValues(alpha: 0.14)
        : metric.accent
        ? scheme.primary.withValues(alpha: 0.14)
        : scheme.surfaceContainerHighest;

    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox.square(
              dimension: 28,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: iconBg,
                  shape: AppRadii.superellipse(9),
                ),
                child: Center(child: Icon(metric.icon, size: 16, color: fg)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  metric.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelSmall?.copyWith(
                    color: sub,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          metric.value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: text.titleMedium?.copyWith(
            color: fg,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
            height: 1.2,
          ),
        ),
        if (metric.subtitle?.trim().isNotEmpty == true) ...<Widget>[
          const SizedBox(height: 3),
          Text(
            metric.subtitle!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall?.copyWith(color: sub, height: 1.25),
          ),
        ],
      ],
    );

    final RoundedSuperellipseBorder shape = AppRadii.superellipse(radius);

    if (metric.onTap != null) {
      return Semantics(
        button: true,
        container: true,
        child: ClipPath.shape(
          shape: shape,
          child: PressableSurface(
            color: bg,
            borderRadius: BorderRadius.circular(radius),
            padding: const EdgeInsets.all(14),
            onTap: metric.onTap,
            child: content,
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: ShapeDecoration(color: bg, shape: shape),
      child: Padding(padding: const EdgeInsets.all(14), child: content),
    );
  }
}
