import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/performance/adaptive_performance_provider.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/widgets/nav/app_nav_destination.dart';
import 'package:pulse_flutter/widgets/nav/app_nav_item.dart';

export 'package:pulse_flutter/widgets/nav/app_nav_item.dart' show TabMorphIcon;

/// M3 Expressive floating pill navigation bar (HorizontalFloatingToolbar spec):
/// 60 dp tall pill in `surfaceContainerHigh`, paired with an optional
/// [trailingAction] (`MorphingShellActionButton` 60x60) separated by a 10 dp gap.
class AppBottomNav extends ConsumerStatefulWidget {
  const AppBottomNav({
    required this.currentIndex,
    required this.onTap,
    required this.hapticsEnabled,
    this.onReselect,
    this.trailingAction,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Called when the active destination is tapped again. Returns whether the
  /// tap did anything; an idle tap gives no sound and no haptic.
  final bool Function(int index)? onReselect;
  final bool hapticsEnabled;

  /// Optional trailing morphing action button docked beside the floating pill.
  final Widget? trailingAction;

  @override
  ConsumerState<AppBottomNav> createState() => _AppBottomNavState();
}

class _AppBottomNavState extends ConsumerState<AppBottomNav> {
  final AppNavTapController _taps = AppNavTapController();

  @override
  Widget build(BuildContext context) {
    final tier = ref.watch(adaptivePerformanceProvider.select((s) => s.tier));
    final bool animate = !context.reduceMotion;
    final Duration duration = animate
        ? (tier.isTierC ? M3Durations.short4 : M3Durations.medium2)
        : Duration.zero;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // Standalone bottom bar mode (used when no trailing Morphing FAB is docked).
    if (widget.trailingAction == null) {
      final double barHeight = AppNavMetrics.itemExtentFor(context);
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: SizedBox(
          height: barHeight,
          child: DecoratedBox(
            key: const ValueKey('main-bottom-navigation'),
            decoration: ShapeDecoration(
              color: scheme.surfaceContainerHigh,
              shape: StadiumBorder(
                side: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.45),
                  width: 0.8,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final AppNavItemLayout layout =
                      constraints.maxWidth >= Breakpoints.compact
                      ? AppNavItemLayout.horizontal
                      : AppNavItemLayout.vertical;
                  return Semantics(
                    container: true,
                    explicitChildNodes: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final AppNavDestination destination
                            in AppNavDestination.values)
                          Expanded(
                            child: AppNavItem(
                              key: ValueKey<String>(
                                'nav-item-${destination.route}',
                              ),
                              destination: destination,
                              selected:
                                  destination.index == widget.currentIndex,
                              animate: animate,
                              duration: duration,
                              layout: layout,
                              onTap: () => _taps.handle(
                                ref,
                                index: destination.index,
                                currentIndex: widget.currentIndex,
                                onTap: widget.onTap,
                                onReselect: widget.onReselect,
                                haptics: widget.hapticsEnabled,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
    }

    // Detached M3 Expressive HorizontalFloatingToolbar + Morphing FAB (60dp == 60dp)
    const double floatingHeight = 60.0;
    final Widget floatingPillBar = SizedBox(
      height: floatingHeight,
      child: DecoratedBox(
        key: const ValueKey('main-bottom-navigation'),
        decoration: ShapeDecoration(
          color: scheme.surfaceContainerHigh,
          shape: StadiumBorder(
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.55),
              width: 1.0,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            child: _ExpandingFloatingPillTrack(
              currentIndex: widget.currentIndex,
              animate: animate,
              duration: duration,
              children: <Widget>[
                for (final AppNavDestination destination
                    in AppNavDestination.values)
                  AppNavItem(
                    key: ValueKey<String>('nav-item-${destination.route}'),
                    destination: destination,
                    selected: destination.index == widget.currentIndex,
                    animate: animate,
                    duration: duration,
                    layout: AppNavItemLayout.floatingPill,
                    onTap: () => _taps.handle(
                      ref,
                      index: destination.index,
                      currentIndex: widget.currentIndex,
                      onTap: widget.onTap,
                      onReselect: widget.onReselect,
                      haptics: widget.hapticsEnabled,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            scheme.surface.withValues(alpha: 0.0),
            scheme.surface.withValues(alpha: 0.86),
            scheme.surface,
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          12 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(child: floatingPillBar),
            const SizedBox(width: 10),
            widget.trailingAction!,
          ],
        ),
      ),
    );
  }
}

/// Smoothly distributes horizontal width inside the floating pill so the
/// active destination expands into a generous `icon + label` capsule while
/// inactive destinations stay spacious, uncrowded icon pills.
class _ExpandingFloatingPillTrack extends StatefulWidget {
  const _ExpandingFloatingPillTrack({
    required this.currentIndex,
    required this.animate,
    required this.duration,
    required this.children,
  });

  final int currentIndex;
  final bool animate;
  final Duration duration;
  final List<Widget> children;

  @override
  State<_ExpandingFloatingPillTrack> createState() =>
      _ExpandingFloatingPillTrackState();
}

class _ExpandingFloatingPillTrackState
    extends State<_ExpandingFloatingPillTrack>
    with SingleTickerProviderStateMixin {
  static const double _activeWeight = 1.95;
  static const double _inactiveWeight = 1.0;
  static const double _gap = 4.0;

  late final AnimationController _ctrl;
  late List<double> _fromWeights;
  late List<double> _toWeights;

  List<double> _weightsFor(int selected) => List<double>.generate(
    widget.children.length,
    (int i) => i == selected ? _activeWeight : _inactiveWeight,
    growable: false,
  );

  @override
  void initState() {
    super.initState();
    _fromWeights = _weightsFor(widget.currentIndex);
    _toWeights = _fromWeights;
    _ctrl = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant _ExpandingFloatingPillTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ctrl.duration = widget.duration;
    if (oldWidget.currentIndex != widget.currentIndex ||
        oldWidget.children.length != widget.children.length) {
      final List<double> current = _interpolatedWeights();
      _fromWeights = current;
      _toWeights = _weightsFor(widget.currentIndex);
      if (!widget.animate || widget.duration == Duration.zero) {
        _ctrl.value = 1.0;
      } else {
        _ctrl.forward(from: 0.0);
      }
    }
  }

  List<double> _interpolatedWeights() {
    final double raw = _ctrl.value;
    final double t = widget.animate
        ? M3SpringCurves.spatialFast.transform(raw)
        : raw;
    return List<double>.generate(widget.children.length, (int i) {
      final double a = i < _fromWeights.length
          ? _fromWeights[i]
          : _inactiveWeight;
      final double b = i < _toWeights.length ? _toWeights[i] : _inactiveWeight;
      return (a + (b - a) * t).clamp(0.6, 3.0);
    }, growable: false);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int count = widget.children.length;
        if (count == 0) return const SizedBox.shrink();
        final double totalGaps = _gap * (count - 1);
        final double available = (constraints.maxWidth - totalGaps).clamp(
          0.0,
          double.infinity,
        );

        return AnimatedBuilder(
          animation: _ctrl,
          builder: (BuildContext context, Widget? _) {
            final List<double> weights = _interpolatedWeights();
            final double sum = weights.fold<double>(
              0.0,
              (double a, double b) => a + b,
            );

            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < count; i++) ...[
                  if (i > 0) const SizedBox(width: _gap),
                  SizedBox(
                    width: sum > 0 ? available * (weights[i] / sum) : 0,
                    child: widget.children[i],
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}
