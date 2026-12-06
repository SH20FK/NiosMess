import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';

/// Identifies a particular attachment, even when several messages share a URL.
String chatMediaHeroTag(int chatId, int messageId) =>
    'chat-media:$chatId:$messageId';

class MediaHero extends StatelessWidget {
  const MediaHero({required this.tag, required this.child, super.key});

  final String? tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (tag == null || context.reduceMotion) return child;
    return Hero(
      tag: tag!,
      transitionOnUserGestures: true,
      flightShuttleBuilder: (context, animation, direction, from, to) {
        final Hero hero =
            (direction == HeroFlightDirection.push ? from : to).widget as Hero;
        return AnimatedBuilder(
          animation: animation,
          builder: (BuildContext _, Widget? shuttleChild) {
            // Smoothly morph rounded chat thumbnail corners -> fullscreen edges.
            final double radius = 16.0 * (1.0 - animation.value).clamp(0.0, 1.0);
            return ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: Material(
                type: MaterialType.transparency,
                child: shuttleChild,
              ),
            );
          },
          child: hero.child,
        );
      },
      child: child,
    );
  }
}
