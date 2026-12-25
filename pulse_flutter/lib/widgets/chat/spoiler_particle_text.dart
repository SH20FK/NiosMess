import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';

@immutable
class SpoilerSegment {
  const SpoilerSegment({required this.text, required this.isSpoiler});
  final String text;
  final bool isSpoiler;
}

/// Renders messages containing `||spoiler||` syntax with a Telegram-style
/// shimmering particle cloud that dissolves on tap. Works 100% client-side
/// with zero server changes and zero per-frame blur rasterization (60-120 FPS).
class SpoilerParticleText extends StatelessWidget {
  const SpoilerParticleText({
    super.key,
    required this.text,
    required this.baseStyle,
    required this.particleColor,
  });

  final String text;
  final TextStyle baseStyle;
  final Color particleColor;

  static final RegExp _spoilerPattern = RegExp(r'\|\|(.+?)\|\|', dotAll: true);

  static bool containsSpoiler(String text) =>
      text.contains('||') && _spoilerPattern.hasMatch(text);

  static List<SpoilerSegment> splitSegments(String text) {
    final List<SpoilerSegment> segments = <SpoilerSegment>[];
    int lastEnd = 0;
    for (final RegExpMatch match in _spoilerPattern.allMatches(text)) {
      if (match.start > lastEnd) {
        segments.add(
          SpoilerSegment(
            text: text.substring(lastEnd, match.start),
            isSpoiler: false,
          ),
        );
      }
      final String hidden = match.group(1) ?? '';
      if (hidden.isNotEmpty) {
        segments.add(SpoilerSegment(text: hidden, isSpoiler: true));
      }
      lastEnd = match.end;
    }
    if (lastEnd < text.length) {
      segments.add(
        SpoilerSegment(text: text.substring(lastEnd), isSpoiler: false),
      );
    }
    return segments;
  }

  @override
  Widget build(BuildContext context) {
    final List<SpoilerSegment> segments = splitSegments(text);
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: <InlineSpan>[
          for (final SpoilerSegment seg in segments)
            if (!seg.isSpoiler)
              TextSpan(text: seg.text, style: baseStyle)
            else
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: _SpoilerParticleSpan(
                  text: seg.text,
                  style: baseStyle,
                  particleColor: particleColor,
                ),
              ),
        ],
      ),
    );
  }
}

class _SpoilerParticleSpan extends StatefulWidget {
  const _SpoilerParticleSpan({
    required this.text,
    required this.style,
    required this.particleColor,
  });

  final String text;
  final TextStyle style;
  final Color particleColor;

  @override
  State<_SpoilerParticleSpan> createState() => _SpoilerParticleSpanState();
}

class _SpoilerParticleSpanState extends State<_SpoilerParticleSpan>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _revealController;
  late final Animation<double> _revealOpacity;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _revealOpacity = CurvedAnimation(
      parent: _revealController,
      curve: Curves.easeOut,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  void _syncTicker() {
    final bool shouldAnimate =
        !_revealed && !context.reduceMotion && TickerMode.valuesOf(context).enabled;
    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldAnimate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _revealController.dispose();
    super.dispose();
  }

  void _reveal() {
    if (_revealed) return;
    HapticService.reaction();
    setState(() => _revealed = true);
    _controller.stop();
    if (context.reduceMotion) {
      _revealController.value = 1.0;
    } else {
      _revealController.forward(from: 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = context.reduceMotion;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _revealed ? null : _reveal,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: <Widget>[
          FadeTransition(
            opacity: _revealOpacity,
            child: Text(widget.text, style: widget.style),
          ),
          if (!_revealed)
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (BuildContext context, _) {
                    return CustomPaint(
                      painter: _SpoilerDustPainter(
                        phase: reduceMotion ? 0.0 : _controller.value,
                        color: widget.particleColor,
                        seed: widget.text.hashCode,
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SpoilerDustPainter extends CustomPainter {
  const _SpoilerDustPainter({
    required this.phase,
    required this.color,
    required this.seed,
  });

  final double phase;
  final Color color;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // Subtle tonal backdrop pill behind particles
    final Paint bgPaint = Paint()
      ..color = color.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6)),
      bgPaint,
    );

    final int count = (size.width * size.height / 24).round().clamp(16, 120);
    final math.Random rng = math.Random(seed);
    final Paint dotPaint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < count; i++) {
      final double bx = rng.nextDouble() * size.width;
      final double by = rng.nextDouble() * size.height;
      final double speed = 0.6 + rng.nextDouble() * 1.4;
      final double offset = rng.nextDouble() * math.pi * 2;
      final double radius = 0.8 + rng.nextDouble() * 0.9;

      final double angle = phase * math.pi * 2 * speed + offset;
      final double dx = math.cos(angle) * 2.2;
      final double dy = math.sin(angle) * 1.8;
      final double alpha = 0.35 + 0.55 * (0.5 + 0.5 * math.sin(angle * 1.5));

      dotPaint.color = color.withValues(alpha: alpha);
      canvas.drawCircle(
        Offset(
          (bx + dx).clamp(1.0, size.width - 1.0),
          (by + dy).clamp(1.0, size.height - 1.0),
        ),
        radius,
        dotPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpoilerDustPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.color != color ||
      oldDelegate.seed != seed;
}
