import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';

/// Living Material 3 Expressive animated mesh gradient hero for Appearance
/// settings. Colors itself directly from the active [ColorScheme] (`primary`,
/// `secondary`, `tertiary`, `primaryContainer`, `surfaceContainerHigh`) and
/// drifts smoothly at 60-120 FPS using pure radial shaders. Freezes cleanly
/// when [context.reduceMotion], weak-device optimization, or inactive ticker
/// mode is active.
class SettingsThemeMeshHero extends ConsumerStatefulWidget {
  const SettingsThemeMeshHero({
    required this.modeLabel,
    required this.styleLabel,
    required this.isDynamic,
    super.key,
  });

  final String modeLabel;
  final String styleLabel;
  final bool isDynamic;

  @override
  ConsumerState<SettingsThemeMeshHero> createState() =>
      _SettingsThemeMeshHeroState();
}

class _SettingsThemeMeshHeroState extends ConsumerState<SettingsThemeMeshHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  ProviderSubscription<bool>? _weakDeviceSub;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _weakDevice = false;

  bool get _shouldAnimate => !_reduceMotion && _tickerEnabled && !_weakDevice;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
      value: 0.18,
    );
    _controller.addStatusListener(_handleStatus);
    _weakDevice = ref.read(
      uiSettingsProvider.select((UiSettingsState s) => s.optimizeForWeakDevices),
    );
    _weakDeviceSub = ref.listenManual<bool>(
      uiSettingsProvider.select((UiSettingsState s) => s.optimizeForWeakDevices),
      (_, bool next) {
        _weakDevice = next;
        _syncAnimation();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = context.reduceMotion;
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _syncAnimation();
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted && _shouldAnimate) {
      _controller.forward(from: 0.0);
    }
  }

  void _syncAnimation() {
    if (!_shouldAnimate) {
      if (_controller.isAnimating) _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.forward(
        from: _controller.value >= 1.0 ? 0.0 : _controller.value,
      );
    }
  }

  @override
  void dispose() {
    _weakDeviceSub?.close();
    _controller.removeStatusListener(_handleStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final bool frozen = !_shouldAnimate;

    final double radius = (AppRadii.of(context).xl + 4).clamp(24.0, 32.0);
    final bool isDark = scheme.brightness == Brightness.dark;
    final Color chipBg = (isDark ? scheme.surface : scheme.surfaceContainerLowest)
        .withValues(alpha: isDark ? 0.72 : 0.82);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: ClipPath.shape(
        shape: AppRadii.superellipse(radius),
        child: SizedBox(
          height: 158,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Living 60-120 FPS mesh canvas (isolated in RepaintBoundary;
              // driven directly by repaint listenable without widget rebuilds).
              RepaintBoundary(
                child: CustomPaint(
                  painter: _ThemeMeshPainter(
                    animation: _controller,
                    frozen: frozen,
                    scheme: scheme,
                  ),
                ),
              ),
              // Crisp minimal tonal badges over the mesh
              Padding(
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
                            icon: widget.isDynamic
                                ? Icons.wallpaper_rounded
                                : Icons.palette_rounded,
                            label: widget.styleLabel,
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
                          widget.modeLabel,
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
            ],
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

class _ThemeMeshPainter extends CustomPainter {
  const _ThemeMeshPainter({
    required this.animation,
    required this.frozen,
    required this.scheme,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final bool frozen;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    final bool isDark = scheme.brightness == Brightness.dark;

    // Rich tonal base derived from current ColorScheme
    final Paint basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          scheme.primaryContainer,
          isDark ? scheme.surfaceContainerHigh : scheme.secondaryContainer,
          scheme.tertiaryContainer,
        ],
      ).createShader(bounds);
    canvas.drawRect(bounds, basePaint);

    final double phase = frozen ? 0.18 : animation.value;
    final double t = phase * math.pi * 2;
    final double diag = math.max(size.width, size.height);

    void drawOrb({
      required double cx,
      required double cy,
      required double radius,
      required Color color,
      required double alpha,
    }) {
      final Offset center = Offset(cx * size.width, cy * size.height);
      final Rect orbRect = Rect.fromCircle(center: center, radius: radius);
      final Paint paint = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            color.withValues(alpha: alpha),
            color.withValues(alpha: alpha * 0.45),
            color.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.52, 1.0],
        ).createShader(orbRect);
      canvas.drawCircle(center, radius, paint);
    }

    // 4 smoothly orbiting theme orbs using pure radial shaders
    drawOrb(
      cx: 0.24 + 0.16 * math.cos(t),
      cy: 0.30 + 0.18 * math.sin(t * 1.0),
      radius: diag * 0.62,
      color: scheme.primary,
      alpha: isDark ? 0.65 : 0.55,
    );
    drawOrb(
      cx: 0.78 + 0.14 * math.sin(t + 1.2),
      cy: 0.28 + 0.22 * math.cos(t * 1.0 + 0.6),
      radius: diag * 0.58,
      color: scheme.tertiary,
      alpha: isDark ? 0.58 : 0.48,
    );
    drawOrb(
      cx: 0.62 + 0.18 * math.cos(t + 2.4),
      cy: 0.82 + 0.14 * math.sin(t + 1.9),
      radius: diag * 0.56,
      color: scheme.secondary,
      alpha: isDark ? 0.55 : 0.44,
    );
    drawOrb(
      cx: 0.18 + 0.12 * math.sin(t + 3.6),
      cy: 0.85 + 0.12 * math.cos(t + 2.7),
      radius: diag * 0.46,
      color: isDark ? scheme.primaryContainer : scheme.surface,
      alpha: isDark ? 0.52 : 0.46,
    );
  }

  @override
  bool shouldRepaint(covariant _ThemeMeshPainter oldDelegate) =>
      oldDelegate.frozen != frozen ||
      oldDelegate.scheme != scheme ||
      oldDelegate.animation != animation;
}
