import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';

/// Defers non-critical screen work (network refresh, facet backfill, metadata
/// sync) until the enclosing route transition finishes, keeping the first
/// 150-300 ms of navigation locked at 120 FPS.
///
/// On desktop/web master-detail split panes where `ChatDetailScreen` is mounted
/// inside an `AnimatedSwitcher` rather than a pushed `PageRoute`,
/// `ModalRoute.of(context)?.animation` belongs to the outer shell and is
/// already `completed`. Pass `hasOwnRouteAnimation: false` in that case so we
/// defer using [fallbackDelay] instead.
class TransitionDefer {
  const TransitionDefer._();

  static VoidCallback schedule(
    BuildContext context, {
    required bool hasOwnRouteAnimation,
    required Duration fallbackDelay,
    required VoidCallback task,
    Duration failsafeDelay = const Duration(milliseconds: 420),
  }) {
    bool done = false;
    bool cancelled = false;
    Timer? guard;
    Animation<double>? watchedAnim;
    AnimationStatusListener? statusListener;

    void cleanup() {
      guard?.cancel();
      guard = null;
      if (watchedAnim != null && statusListener != null) {
        watchedAnim!.removeStatusListener(statusListener!);
        watchedAnim = null;
        statusListener = null;
      }
    }

    void fire() {
      if (done || cancelled) return;
      done = true;
      cleanup();
      task();
    }

    if (context.reduceMotion) {
      WidgetsBinding.instance.addPostFrameCallback((_) => fire());
      return () {
        cancelled = true;
        cleanup();
      };
    }

    if (!hasOwnRouteAnimation) {
      guard = Timer(fallbackDelay, fire);
      return () {
        cancelled = true;
        cleanup();
      };
    }

    final Animation<double>? anim = ModalRoute.of(context)?.animation;
    if (anim == null || anim.status == AnimationStatus.completed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => fire());
    } else {
      watchedAnim = anim;
      statusListener = (AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          fire();
        }
      };
      anim.addStatusListener(statusListener!);
      guard = Timer(failsafeDelay, fire);
    }

    return () {
      cancelled = true;
      cleanup();
    };
  }
}
