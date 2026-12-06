import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/call_design_tokens.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';

/// Audio-reactive ambient mesh backdrop for NiosMess call screens.
///
/// Renders smooth radial theme orbs over [CallTokens.darkSurface] inside a
/// [RepaintBoundary] (pure radial shaders, zero blur pass) at 60-120 FPS.
/// Intensifies its glow smoothly while [isSpeaking] is true, tints amber/error
/// when [isReconnecting] is true, and freezes cleanly on [context.reduceMotion].
class CallAmbientMesh extends StatefulWidget {
  const CallAmbientMesh({
    required this.scheme,
    this.isSpeaking = false,
    this.isReconnecting = false,
    this.child,
    super.key,
  });

  final ColorScheme scheme;
  final bool isSpeaking;
  final bool isReconnecting;
  final Widget? child;

  @override
  State<CallAmbientMesh> createState() => _CallAmbientMeshState();
}

class _CallAmbientMeshState extends State<CallAmbientMesh>
    with TickerProviderStateMixin {
  late final AnimationController _driftController;
  late final AnimationController _energyController;

  @override
  void initState() {
    super.initState();
    _driftController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    );
    _energyController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: widget.isSpeaking ? 1.0 : 0.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool animate =
        !context.reduceMotion && TickerMode.valuesOf(context).enabled;
    if (animate) {
      if (!_driftController.isAnimating) {
        _driftController.repeat();
      }
    } else {
      if (_driftController.isAnimating) {
        _driftController.stop();
      }
    }
  }

  @override
  void didUpdateWidget(covariant CallAmbientMesh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isSpeaking != widget.isSpeaking) {
      if (context.reduceMotion) {
        _energyController.value = widget.isSpeaking ? 1.0 : 0.0;
      } else {
        _energyController.animateTo(
          widget.isSpeaking ? 1.0 : 0.0,
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  void dispose() {
    _driftController.dispose();
    _energyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = context.reduceMotion;
    final Listenable repaint = Listenable.merge(<Listenable>[
      _driftController,
      _energyController,
    ]);

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: repaint,
            builder: (BuildContext _, Widget? _) => CustomPaint(
              painter: _CallMeshPainter(
                phase: reduceMotion ? 0.22 : _driftController.value,
                energy: _energyController.value,
                scheme: widget.scheme,
                isReconnecting: widget.isReconnecting,
              ),
            ),
          ),
        ),
        if (widget.child != null) widget.child!,
      ],
    );
  }
}

class _CallMeshPainter extends CustomPainter {
  const _CallMeshPainter({
    required this.phase,
    required this.energy,
    required this.scheme,
    required this.isReconnecting,
  });

  final double phase;
  final double energy;
  final ColorScheme scheme;
  final bool isReconnecting;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..color = CallTokens.darkSurface);

    final double t = phase * math.pi * 2;
    final double diag = math.max(size.width, size.height);
    final double boost = 1.0 + energy * 0.24;

    final Color primaryOrb = isReconnecting ? scheme.error : scheme.primary;
    final Color secondaryOrb = isReconnecting
        ? scheme.errorContainer
        : scheme.tertiary;
    final Color accentOrb = scheme.secondary;

    void drawOrb({
      required double cx,
      required double cy,
      required double radius,
      required Color color,
      required double alpha,
    }) {
      final Offset center = Offset(cx * size.width, cy * size.height);
      final Rect rect = Rect.fromCircle(center: center, radius: radius);
      final Paint paint = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            color.withValues(alpha: alpha.clamp(0.0, 1.0)),
            color.withValues(alpha: (alpha * 0.42).clamp(0.0, 1.0)),
            color.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.50, 1.0],
        ).createShader(rect);
      canvas.drawCircle(center, radius, paint);
    }

    // Center-top voice aura orb (breathes behind avatar when speaking)
    drawOrb(
      cx: 0.50 + 0.14 * math.cos(t),
      cy: 0.36 + 0.09 * math.sin(t),
      radius: diag * 0.52 * boost,
      color: primaryOrb,
      alpha: 0.28 + energy * 0.16,
    );

    // Opposite drifting tertiary orb
    drawOrb(
      cx: 0.20 + 0.16 * math.sin(t + 1.4),
      cy: 0.68 + 0.12 * math.cos(t + 0.8),
      radius: diag * 0.48,
      color: secondaryOrb,
      alpha: 0.22 + energy * 0.08,
    );

    // Lower-right accent balance orb
    drawOrb(
      cx: 0.82 + 0.12 * math.cos(t + 2.6),
      cy: 0.78 + 0.10 * math.sin(t + 2.1),
      radius: diag * 0.44,
      color: accentOrb,
      alpha: 0.18 + energy * 0.06,
    );
  }

  @override
  bool shouldRepaint(covariant _CallMeshPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.energy != energy ||
      oldDelegate.scheme != scheme ||
      oldDelegate.isReconnecting != isReconnecting;
}
