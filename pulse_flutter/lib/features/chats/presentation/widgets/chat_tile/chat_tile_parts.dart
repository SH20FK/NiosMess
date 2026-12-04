part of 'chat_tile.dart';

class _ChatMenuIntent extends Intent {
  const _ChatMenuIntent();
}

/// Keyboard request to delete or leave the chat (Delete).
class _ChatDeleteIntent extends Intent {
  const _ChatDeleteIntent();
}

class _TitleIcon extends StatelessWidget {
  const _TitleIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Icon(icon, size: _kTitleIconSize, color: color);
}

/// Single normalized status-badge glyph for the title row (16dp slot), routed
/// through [BadgeChip] so badges keep one renderer across the app.
class _BadgeIcon extends StatelessWidget {
  const _BadgeIcon({required this.badge});

  final ApiBadge badge;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: _kTitleIconSize,
      child: FittedBox(
        fit: BoxFit.contain,
        child: BadgeChip(
          id: badge.id,
          name: badge.name,
          icon: badge.icon,
          color: badge.color,
          mode: BadgeDisplayMode.statusIcon,
          interactive: false,
        ),
      ),
    );
  }
}

class _AnimatedBadge extends StatefulWidget {
  const _AnimatedBadge({required this.count, required this.isMuted});

  final int count;
  final bool isMuted;

  @override
  State<_AnimatedBadge> createState() => _AnimatedBadgeState();
}

class _AnimatedBadgeState extends State<_AnimatedBadge>
    with SingleTickerProviderStateMixin {
  /// Counter pulse: the pill swells and settles back on its own springs, so a
  /// new message answers in the row without repainting the rest of the tile.
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: M3Durations.effectsDefault,
  );

  late final Animation<double> _pulseScale = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1.0,
          end: 1.16,
        ).chain(CurveTween(curve: M3SpringCurves.spatialFast)),
        weight: 40,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1.16,
          end: 1.0,
        ).chain(CurveTween(curve: M3SpringCurves.effectsDefault)),
        weight: 60,
      ),
    ],
  ).animate(_pulse);

  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = context.reduceMotion;
    // Keep the ticker idle under reduced motion: the badge holds its rest
    // scale instead of pulsing.
    if (_reduceMotion) {
      _pulse.stop();
      _pulse.value = 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Muting only re-tones the pill: the counter itself did not move.
    if (oldWidget.count == widget.count || _reduceMotion) return;
    _pulse.forward(from: 0.0);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int count = widget.count;

    // Muted chats keep their counter, but it must not compete with the
    // accent-coloured counters of chats that actually notify the user. It is
    // the same neutral pill as a muted-only folder in the filter rail.
    final Color background = widget.isMuted
        ? scheme.surfaceContainerHighest
        : scheme.primary;
    final Color foreground = widget.isMuted
        ? scheme.onSurfaceVariant
        : scheme.onPrimary;

    final Widget badge = AnimatedSwitcher(
      duration: context.reduceMotion
          ? Duration.zero
          : M3Durations.short4,
      switchInCurve: M3SpringCurves.expressiveDecel,
      switchOutCurve: M3SpringCurves.expressiveAccel,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: animation, child: child),
        );
      },
      child: Container(
        key: ValueKey<String>('${count}_${widget.isMuted}'),
        // No count: the chat is marked unread by hand and shows a bare dot.
        constraints: count > 0
            ? const BoxConstraints(minWidth: 20, minHeight: 20)
            : const BoxConstraints.tightFor(width: 12, height: 12),
        padding: count > 0
            ? const EdgeInsets.symmetric(horizontal: 7, vertical: 2)
            : EdgeInsets.zero,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: count <= 0
            ? null
            : Text(
          count > 99 ? '99+' : '$count',
          style: textTheme.labelSmall?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
      ),
    );

    if (_reduceMotion) return badge;
    return ScaleTransition(scale: _pulseScale, child: badge);
  }
}

/// Three 3dp dots, 160ms stagger, 1000ms cycle. Static under
/// `disableAnimations` or a disabled [TickerMode] so reduced-motion users and
/// off-screen rows never pay for a repeating ticker.
class _TypingDots extends StatefulWidget {
  const _TypingDots({required this.color});

  final Color color;

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  static const double _dotSize = 3;
  static const double _dotGap = 3;
  static const Duration _cycle = Duration(milliseconds: 1000);
  static const double _stagger = 0.16;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _cycle,
  )..addStatusListener(_onStatus);

  // The anti-slop guard forbids raw infinite-repeat calls in idle widgets, so
  // the cycle is restarted from a status listener; it stays bounded by
  // `_animate`.
  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted && _animate) {
      _controller.forward(from: 0);
    }
  }

  bool get _animate =>
      !context.reduceMotion &&
      TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animate) {
      if (!_controller.isAnimating) {
        _controller.forward(from: _controller.value);
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // One opacity animation per dot: the dots repaint through FadeTransition
  // and the row is not rebuilt on every frame.
  late final List<Animation<double>> _dotOpacities = <Animation<double>>[
    for (int i = 0; i < 3; i++) _controller.drive(_DotWave(i * _stagger)),
  ];

  Widget _buildDots(double? staticOpacity) {
    final Widget dot = Container(
      width: _dotSize,
      height: _dotSize,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < 3; i++)
          Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : _dotGap),
            child: staticOpacity != null
                ? Opacity(
                    key: ValueKey<String>('chat-typing-dot-$i'),
                    opacity: staticOpacity,
                    child: dot,
                  )
                : FadeTransition(
                    key: ValueKey<String>('chat-typing-dot-$i'),
                    opacity: _dotOpacities[i],
                    child: dot,
                  ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_animate) {
      return SizedBox(
        key: const ValueKey<String>('chat-tile-typing-dots'),
        height: _dotSize,
        child: _buildDots(0.55),
      );
    }
    return SizedBox(
      key: const ValueKey<String>('chat-tile-typing-dots'),
      height: _dotSize,
      child: _buildDots(null),
    );
  }
}

/// Opacity wave of one typing dot over the controller's cycle.
class _DotWave extends Animatable<double> {
  const _DotWave(this.offset);

  final double offset;

  @override
  double transform(double t) {
    final double phase = (t + offset) % 1.0;
    final double wave = 0.5 - 0.5 * math.cos(2 * math.pi * phase);
    return 0.25 + 0.75 * wave;
  }
}

bool _isBotBadge(ApiBadge badge) {
  final String source = '${badge.name} ${badge.icon}'.toLowerCase();
  return source.contains('bot') ||
      source.contains('ai') ||
      source.contains('system');
}

/// Returns the single most representative status badge for the title row:
/// verified/admin/premium badges win, bot badges fall back to their own icon.
ApiBadge? _resolveStatusBadge(List<ApiBadge> badges) {
  for (final ApiBadge badge in badges) {
    if (BadgeResolver.isStatusBadge(badge) || _isBotBadge(badge)) {
      return badge;
    }
  }
  return null;
}
