import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/call_design_tokens.dart';

class CallAudioRipple extends StatelessWidget {
  const CallAudioRipple({
    super.key,
    required this.animation,
    required this.scheme,
    required this.isActive,
    required this.child,
    this.size = CallTokens.avatarLargeSize,
  });

  final Animation<double> animation;
  final ColorScheme scheme;
  final bool isActive;
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 2.5,
      height: size * 2.5,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (isActive)
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _AudioRipplePainter(
                    animation: animation,
                    primaryColor: scheme.primary,
                    tertiaryColor: scheme.tertiary,
                    baseSize: size,
                  ),
                ),
              ),
            ),
          Center(
            child: SizedBox(
              width: size,
              height: size,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _AudioRipplePainter extends CustomPainter {
  _AudioRipplePainter({
    required this.animation,
    required this.primaryColor,
    required this.tertiaryColor,
    required this.baseSize,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Color primaryColor;
  final Color tertiaryColor;
  final double baseSize;
  final Paint _strokePaint = Paint()..style = PaintingStyle.stroke;
  final Paint _fillPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final double progress = animation.value;
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = min(size.width, size.height) / 2;
    final baseRadius = baseSize * 0.52;

    const ringCount = 4;
    for (int i = 0; i < ringCount; i++) {
      final ringProgress = (progress + (i / ringCount)) % 1.0;
      final currentRadius = baseRadius + (maxRadius - baseRadius) * ringProgress;

      // Easing alpha out smoothly with sine curve
      final alpha = (sin(ringProgress * pi)).clamp(0.0, 1.0) * 0.32 * (1.0 - ringProgress * 0.5);
      final ringColor = Color.lerp(primaryColor, tertiaryColor, (i / ringCount))!
          .withValues(alpha: alpha);

      _strokePaint
        ..color = ringColor
        ..strokeWidth = (3.0 * (1.0 - ringProgress * 0.6)).clamp(1.0, 3.0);

      canvas.drawCircle(center, currentRadius, _strokePaint);

      // Subtle translucent inner wave
      if (i == 0) {
        _fillPaint.color = primaryColor.withValues(alpha: alpha * 0.18);
        canvas.drawCircle(center, currentRadius * 0.96, _fillPaint);
      }
    }
  }

  @override
  bool shouldRepaint(_AudioRipplePainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.tertiaryColor != tertiaryColor ||
        oldDelegate.baseSize != baseSize;
  }
}
