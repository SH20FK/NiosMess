import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/performance/adaptive_performance_provider.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/widgets/nav/app_nav_destination.dart';
import 'package:pulse_flutter/widgets/nav/app_nav_item.dart';

export 'package:pulse_flutter/widgets/nav/app_nav_item.dart' show TabMorphIcon;

/// M3 Expressive floating pill navigation bar (HorizontalFloatingToolbar spec):
/// 64 dp tall pill in `surfaceContainerHigh`, paired with an optional
/// [trailingAction] (`MorphingShellActionButton`) separated by a 10 dp gap.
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
    final double barHeight = AppNavMetrics.itemExtentFor(context);

    final Widget pillBar = DecoratedBox(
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
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: SizedBox(
          height: barHeight - 8,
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
                          key: ValueKey<String>('nav-item-${destination.route}'),
                          destination: destination,
                          selected: destination.index == widget.currentIndex,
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
    );

    if (widget.trailingAction == null) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: SizedBox(height: barHeight, child: pillBar),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        12 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: SizedBox(height: barHeight, child: pillBar),
          ),
          const SizedBox(width: 10),
          widget.trailingAction!,
        ],
      ),
    );
  }
}
