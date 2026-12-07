import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';

/// Soft theme-harmonized animated mesh canopy for User and Group profile
/// headers. Uses pure radial gradient shaders inside a [RepaintBoundary]
/// (60-120 FPS) and freezes cleanly when [context.reduceMotion] or weak-device
/// optimization is active, or when [intensity] collapses to zero.
class ProfileAmbientMesh extends StatefulWidget {
  const ProfileAmbientMesh({
    required this.scheme,
    this.intensity = 1.0,
    super.key,
  });

  final ColorScheme scheme;
  final double intensity;

  @override
  State<ProfileAmbientMesh> createState() => _ProfileAmbientMeshState();
}

class _ProfileAmbientMeshState extends State<ProfileAmbientMesh>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _shouldAnimate = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 15),
    )..addStatusListener(_handleAnimationStatus);
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _shouldAnimate && mounted) {
      _controller.forward(from: 0.0);
    }
  }

  bool _isWeakDeviceOptimized() {
    try {
      final ProviderContainer container = ProviderScope.containerOf(
        context,
        listen: false,
      );
      return container.read(
        uiSettingsProvider.select(
          (UiSettingsState s) => s.optimizeForWeakDevices,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  void _syncAnimation() {
    final double clampedIntensity = widget.intensity.clamp(0.0, 1.0);
    final bool animate =
        clampedIntensity > 0.01 &&
        !context.reduceMotion &&
        TickerMode.valuesOf(context).enabled &&
        !_isWeakDeviceOptimized();
    _shouldAnimate = animate;
    if (animate) {
      if (!_controller.isAnimating) {
        _controller.forward();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant ProfileAmbientMesh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.intensity != widget.intensity) {
      _syncAnimation();
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleAnimationStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double clampedIntensity = widget.intensity.clamp(0.0, 1.0);
    if (clampedIntensity <= 0.01) return const SizedBox.shrink();

    return RepaintBoundary(
      child: CustomPaint(
        painter: _ProfileMeshPainter(
          animation: _controller,
          isStatic: !_shouldAnimate,
          scheme: widget.scheme,
          intensity: clampedIntensity,
        ),
      ),
    );
  }
}

class _ProfileMeshPainter extends CustomPainter {
  _ProfileMeshPainter({
    required this.animation,
    required this.isStatic,
    required this.scheme,
    required this.intensity,
  }) : super(repaint: isStatic ? null : animation);

  final Animation<double> animation;
  final bool isStatic;
  final ColorScheme scheme;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final bool isDark = scheme.brightness == Brightness.dark;
    final double phase = isStatic ? 0.2 : animation.value;
    final double t = phase * math.pi * 2;
    final double diag = math.max(size.width, size.height);

    void drawOrb({
      required double cx,
      required double cy,
      required double radius,
      required Color color,
      required double alpha,
    }) {
      final double effectiveAlpha = (alpha * intensity).clamp(0.0, 1.0);
      if (effectiveAlpha <= 0.005) return;
      final Offset center = Offset(cx * size.width, cy * size.height);
      final Rect rect = Rect.fromCircle(center: center, radius: radius);
      final Paint paint = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            color.withValues(alpha: effectiveAlpha),
            color.withValues(alpha: effectiveAlpha * 0.42),
            color.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.52, 1.0],
        ).createShader(rect);
      canvas.drawCircle(center, radius, paint);
    }

    drawOrb(
      cx: 0.22 + 0.14 * math.cos(t),
      cy: 0.24 + 0.14 * math.sin(t),
      radius: diag * 0.58,
      color: scheme.primary,
      alpha: isDark ? 0.28 : 0.22,
    );
    drawOrb(
      cx: 0.80 + 0.12 * math.sin(t + 1.5),
      cy: 0.30 + 0.16 * math.cos(t + 0.8),
      radius: diag * 0.52,
      color: scheme.tertiary,
      alpha: isDark ? 0.24 : 0.18,
    );
    drawOrb(
      cx: 0.52 + 0.16 * math.cos(t + 2.8),
      cy: 0.86 + 0.10 * math.sin(t + 2.0),
      radius: diag * 0.46,
      color: scheme.secondary,
      alpha: isDark ? 0.20 : 0.14,
    );
  }

  @override
  bool shouldRepaint(covariant _ProfileMeshPainter oldDelegate) =>
      oldDelegate.isStatic != isStatic ||
      oldDelegate.scheme != scheme ||
      oldDelegate.intensity != intensity;
}
