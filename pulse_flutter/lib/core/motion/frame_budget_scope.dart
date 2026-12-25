import 'dart:collection';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/media/animated_media_controller_pool.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';

/// LRU cache of measured message bubble heights keyed by
/// `(messageId, widthBucket32px, textScaleBucket0.1)`.
final class MessageExtentCache {
  MessageExtentCache({this.maxEntries = 4096});

  final int maxEntries;
  final LinkedHashMap<(int, int, int), double> _lru =
      LinkedHashMap<(int, int, int), double>();

  static int _widthBucket(double maxWidth) => (maxWidth / 32.0).round();
  static int _scaleBucket(double textScale) => (textScale * 10.0).round();

  void record(int messageId, double maxWidth, double textScale, double height) {
    if (!height.isFinite || height <= 0) return;
    final (int, int, int) key = (
      messageId,
      _widthBucket(maxWidth),
      _scaleBucket(textScale),
    );
    _lru.remove(key);
    _lru[key] = height;
    if (_lru.length > maxEntries) {
      _lru.remove(_lru.keys.first);
    }
  }

  double? get(int messageId, double maxWidth, double textScale) {
    final (int, int, int) key = (
      messageId,
      _widthBucket(maxWidth),
      _scaleBucket(textScale),
    );
    final double? value = _lru.remove(key);
    if (value != null) {
      _lru[key] = value;
    }
    return value;
  }

  void removeMessage(int messageId) {
    _lru.removeWhere(((int, int, int) key, double _) => key.$1 == messageId);
  }

  void clear() => _lru.clear();

  int get length => _lru.length;
}

/// Cancellable ticket queued inside [FrameBudgetController].
final class SlotTicket {
  SlotTicket(this._onActivate);

  final VoidCallback _onActivate;
  bool cancelled = false;

  void cancel() {
    cancelled = true;
  }

  void _run() {
    if (!cancelled) {
      cancelled = true;
      _onActivate();
    }
  }
}

/// Tracks scroll velocity with symmetric hysteresis and meters heavy slot
/// activations so at most `maxPerFrame` (1-2) heavy widgets mount per frame
/// within a 3.0 ms budget on 120 Hz displays.
class FrameBudgetController {
  FrameBudgetController({this.maxPerFrame = 2});

  static const double enterFastPxPerSec = 1800.0;
  static const double exitFastPxPerSec = 400.0;
  static const int _frameBudgetUs = 3000;

  final ValueNotifier<bool> isScrollingFast = ValueNotifier<bool>(false);
  int maxPerFrame;

  final Queue<SlotTicket> _queue = Queue<SlotTicket>();
  final Stopwatch _clock = Stopwatch()..start();
  int? _lastUs;
  int _slowSamples = 0;
  bool _pumping = false;
  bool _disposed = false;

  void onScrollNotification(ScrollNotification notification) {
    if (_disposed || notification.depth != 0) return;
    final int nowUs = _clock.elapsedMicroseconds;
    if (notification is ScrollStartNotification) {
      _lastUs = nowUs;
      _slowSamples = 0;
    } else if (notification is ScrollUpdateNotification &&
        notification.scrollDelta != null) {
      final int dtUs = nowUs - (_lastUs ?? nowUs);
      _lastUs = nowUs;
      if (dtUs <= 0) return;
      final double speed = notification.scrollDelta!.abs() * 1e6 / dtUs;
      if (speed > enterFastPxPerSec) {
        _slowSamples = 0;
        _setFast(true);
      } else if (speed < exitFastPxPerSec && isScrollingFast.value) {
        _slowSamples++;
        if (_slowSamples >= 2) {
          _setFast(false);
        }
      }
    } else if (notification is ScrollEndNotification) {
      _lastUs = null;
      _slowSamples = 0;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) {
          _setFast(false);
        }
      });
    }
  }

  /// Exposed for deterministic unit tests and scroll listeners.
  void setScrollingFast(bool fast) {
    if (_disposed) return;
    _setFast(fast);
  }

  void _setFast(bool value) {
    if (isScrollingFast.value == value) return;
    isScrollingFast.value = value;
    AnimatedMediaControllerPool.instance.setFastScrolling(value, source: this);
    if (!value) {
      _pump();
    }
  }

  SlotTicket enqueue(VoidCallback onActivate) {
    final SlotTicket ticket = SlotTicket(onActivate);
    if (_disposed) {
      ticket.cancel();
      return ticket;
    }
    _queue.addLast(ticket);
    if (!isScrollingFast.value) {
      _pump();
    }
    return ticket;
  }

  void cancel(SlotTicket? ticket) {
    ticket?.cancel();
  }

  void _pump() {
    if (_disposed || _pumping || _queue.isEmpty || isScrollingFast.value) {
      return;
    }
    _pumping = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _pumping = false;
      if (_disposed || isScrollingFast.value || _queue.isEmpty) return;
      final int startUs = _clock.elapsedMicroseconds;
      int activated = 0;
      while (_queue.isNotEmpty &&
          activated < maxPerFrame &&
          (_clock.elapsedMicroseconds - startUs) < _frameBudgetUs) {
        final SlotTicket ticket = _queue.removeFirst();
        if (!ticket.cancelled) {
          ticket._run();
          activated++;
        }
      }
      if (_queue.isNotEmpty && !isScrollingFast.value) {
        _pump();
      }
    });
  }

  @visibleForTesting
  int get pendingCount => _queue.where((SlotTicket t) => !t.cancelled).length;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final SlotTicket ticket in _queue) {
      ticket.cancel();
    }
    _queue.clear();
    AnimatedMediaControllerPool.instance.setFastScrolling(false, source: this);
    isScrollingFast.dispose();
    _clock.stop();
  }
}

class FrameBudgetScope extends InheritedWidget {
  const FrameBudgetScope({
    required this.controller,
    required super.child,
    super.key,
  });

  final FrameBudgetController controller;

  static FrameBudgetController? maybeOf(BuildContext context) => context
      .getInheritedWidgetOfExactType<FrameBudgetScope>()
      ?.controller;

  @override
  bool updateShouldNotify(covariant FrameBudgetScope oldWidget) =>
      !identical(controller, oldWidget.controller);
}

/// Defers mounting heavy bubble content (video circles, stickers, albums,
/// waveforms) while scrolling fast and reveals it with a compositor-only
/// [FadeTransition] once the frame budget allows.
class DeferredHeavySlot extends StatefulWidget {
  const DeferredHeavySlot({
    this.width,
    required this.height,
    this.borderRadius,
    required this.placeholder,
    required this.builder,
    super.key,
  });

  final double? width;
  final double height;
  final BorderRadius? borderRadius;
  final Widget placeholder;
  final WidgetBuilder builder;

  @override
  State<DeferredHeavySlot> createState() => _DeferredHeavySlotState();
}

class _DeferredHeavySlotState extends State<DeferredHeavySlot>
    with SingleTickerProviderStateMixin {
  FrameBudgetController? _budget;
  SlotTicket? _ticket;
  bool _ready = false;
  late final AnimationController _fadeController;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: M3Durations.short4,
    );
    _opacity = _fadeController.drive(
      CurveTween(curve: M3SpringCurves.effectsDefault),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final FrameBudgetController? next = FrameBudgetScope.maybeOf(context);
    if (!identical(next, _budget)) {
      _budget?.isScrollingFast.removeListener(_trySchedule);
      _budget = next;
      _budget?.isScrollingFast.addListener(_trySchedule);
    }
    _trySchedule();
  }

  void _trySchedule() {
    if (_ready || _ticket != null) return;
    final FrameBudgetController? budget = _budget;
    if (budget == null) {
      _activate();
      return;
    }
    if (!budget.isScrollingFast.value) {
      _ticket = budget.enqueue(_activate);
    }
  }

  void _activate() {
    _ticket = null;
    if (!mounted || _ready) return;
    setState(() => _ready = true);
    if (context.reduceMotion) {
      _fadeController.value = 1.0;
    } else {
      _fadeController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _budget?.isScrollingFast.removeListener(_trySchedule);
    _budget?.cancel(_ticket);
    _ticket = null;
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: _ready
          ? FadeTransition(
              opacity: _opacity,
              child: widget.builder(context),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: widget.borderRadius,
              ),
              child: widget.placeholder,
            ),
    );
  }
}
