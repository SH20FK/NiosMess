import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';

/// Morphs a variable-font Material Symbol smoothly between outline (`fill: 0`)
/// and filled (`fill: 1`) states along an effects curve with zero overshoot.
class AnimatedSymbolIcon extends StatelessWidget {
  const AnimatedSymbolIcon({
    required this.icon,
    required this.filled,
    this.size = 24.0,
    this.color,
    this.duration = M3Durations.effectsDefault,
    this.animate = true,
    this.outlineWeight = 400.0,
    this.filledWeight = 600.0,
    super.key,
  });

  final IconData icon;
  final bool filled;
  final double size;
  final Color? color;
  final Duration duration;
  final bool animate;
  final double outlineWeight;
  final double filledWeight;

  @override
  Widget build(BuildContext context) {
    final bool shouldAnimate = animate && !context.reduceMotion;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: filled ? 1.0 : 0.0),
      duration: shouldAnimate ? duration : Duration.zero,
      curve: M3SpringCurves.effectsDefault,
      builder: (BuildContext context, double t, Widget? _) {
        final double clamped = t.clamp(0.0, 1.0);
        return Icon(
          icon,
          size: size,
          color: color,
          fill: clamped,
          weight: lerpDouble(outlineWeight, filledWeight, clamped),
          opticalSize: size.clamp(20.0, 48.0),
        );
      },
    );
  }
}
