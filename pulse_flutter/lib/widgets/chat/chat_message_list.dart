import 'package:pulse_flutter/models/interactive_message.dart';
import 'package:pulse_flutter/services/bluetooth_mesh/bluetooth_mesh_service.dart';
import 'dart:async';
import 'package:pulse_flutter/widgets/chat/chat_history_scroll_controller.dart';
import 'package:pulse_flutter/widgets/chat/ordinary_encryption_settings_button.dart';
import 'package:pulse_flutter/core/storage/chat_history_anchor.dart';
import 'package:pulse_flutter/widgets/chat/message_layout_store.dart';
export 'package:pulse_flutter/widgets/chat/message_layout_store.dart';
import 'package:pulse_flutter/core/media/animated_media_controller_pool.dart';
import 'package:pulse_flutter/core/media/media_album.dart';
import 'package:pulse_flutter/core/motion/frame_budget_scope.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/performance/adaptive_performance_provider.dart';
import 'package:pulse_flutter/core/network/web_socket_client.dart';
import 'package:pulse_flutter/core/utils/app_time.dart';
import 'package:pulse_flutter/core/utils/datetime_helpers.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/providers/upload_queue_provider.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/services/e2ee_service.dart';
import 'package:pulse_flutter/widgets/chat/sticker_set_details_sheet.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/features/chats/presentation/widgets/message_bubble/message_bubble.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_event_pill.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';

class ChatMessageList extends ConsumerStatefulWidget {
  const ChatMessageList({
    required this.messages,
    required this.scrollController,
    required this.authUserId,
    required this.amAdminOrOwner,
    required this.isChannel,
    this.isGroup = false,
    this.followingLatest = true,
    this.onRequestMessage,
    this.highlightMessageId,
    this.initialScrollAnchor,
    this.onScrollAnchorChanged,
    this.canSaveScrollAnchor,
    this.bottomPadding = const AlwaysStoppedAnimation<double>(56.0),
    this.topPadding = 48.0,
    this.onOpenComments,
    this.onReactionTap,
    required this.onOpenMedia,
    required this.onLongPressMedia,
    required this.onLongPress,
    required this.onSwipeToReply,
    required this.onCallbackQuery,
    required this.onRetrySend,
    required this.displayTextBuilder,
    required this.mediaUrlBuilder,
    required this.isImageMediaBuilder,
    required this.mediaLabelBuilder,
    required this.replyPreviewBuilder,
    required this.dateSeparatorBuilder,
    required this.animatedMessageBuilder,
    super.key,
  });

  final List<ApiMessage> messages;
  final ScrollController scrollController;
  final int authUserId;
  final bool amAdminOrOwner;
  final bool isChannel;
  final bool isGroup;
  final bool followingLatest;
  final Future<bool> Function(int)? onRequestMessage;
  final int? highlightMessageId;
  final ChatHistoryAnchor? initialScrollAnchor;
  final ValueChanged<ChatHistoryAnchor>? onScrollAnchorChanged;
  final bool Function()? canSaveScrollAnchor;

  /// Space kept free under the newest message. A listenable, so a change
  /// moves the list without rebuilding its rows.
  final ValueListenable<double> bottomPadding;
  final double topPadding;
  final void Function(ApiMessage message, String emoji)? onReactionTap;
  final void Function(ApiMessage)? onOpenComments;
  final void Function(ApiMessage) onOpenMedia;
  final void Function(ApiMessage, bool isMine, bool amAdminOrOwner)
  onLongPressMedia;
  final void Function(
    ApiMessage,
    bool isMine,
    bool isChannel,
    bool amAdminOrOwner,
  )
  onLongPress;
  final void Function(ApiMessage) onSwipeToReply;
  final FutureOr<void> Function(ApiMessage, String data) onCallbackQuery;
  final void Function(ApiMessage) onRetrySend;
  final String Function(ApiMessage) displayTextBuilder;
  final String? Function(ApiMessage) mediaUrlBuilder;
  final bool Function(ApiMessage, String url) isImageMediaBuilder;
  final String? Function(ApiMessage, String url) mediaLabelBuilder;
  final String? Function(ApiMessage, Map<int, ApiMessage> byId)
  replyPreviewBuilder;
  final Widget Function(DateTime date, DateTime now) dateSeparatorBuilder;

  /// Wraps a row in its entrance animation. Messages that arrive together
  /// enter oldest first: `staggerIndex` is the row's place in that batch.
  final Widget Function({
    required int messageId,
    required bool animate,
    required int staggerIndex,
    required bool isMine,
    required Widget child,
  })
  animatedMessageBuilder;

  @override
  ConsumerState<ChatMessageList> createState() => _ChatMessageListState();
}

class _ChatMessageListState extends ConsumerState<ChatMessageList>
    with WidgetsBindingObserver {
  late final AdaptivePerformanceNotifier _performance;
  final Map<int, _HistoryAnchorBox> _anchors = {};
  Map<int, int> _rowIds = {};
  Map<(int, String), int> _clientRowIds = {};
  Map<int, int> _rowIndexes = {};
  // Row ids of the current window, kept as a real set so retaining them is a
  // hash lookup per element instead of a fresh scan of the message list.
  Set<int> _rowIdSet = <int>{};
  // Keep fallback keys exact on both native Dart and JavaScript targets.
  int _collisionId = -1;

  void _syncRowIds(List<ApiMessage> messages) {
    final next = <int, int>{};
    final clients = <(int, String), int>{};
    final indexes = <int, int>{};
    final idSet = <int>{};
    for (var i = 0; i < messages.length; i++) {
      final message = messages[i];
      final client = message.clientMessageId;
      final operation = client == null || client.isEmpty
          ? null
          : (message.senderId, client);
      var rowId =
          _rowIds[message.id] ??
          (operation == null ? null : _clientRowIds[operation]) ??
          message.id;
      if (indexes.containsKey(rowId)) {
        rowId = message.id;
        while (indexes.containsKey(rowId)) {
          rowId = _collisionId--;
        }
      }
      next[message.id] = rowId;
      indexes[rowId] = i;
      idSet.add(rowId);
      if (operation != null) clients.putIfAbsent(operation, () => rowId);
    }
    _rowIds = next;
    _clientRowIds = clients;
    _rowIndexes = indexes;
    _rowIdSet = idSet;
  }

  int _rowId(ApiMessage message) => _rowIds[message.id] ?? message.id;
  final Key _centerSliverKey = UniqueKey();
  int? _centerMessageId;
  double? _anchorFraction;

  Timer? _anchorCaptureTimer;
  ChatHistoryAnchor? _lastMeasuredAnchor;
  ChatHistoryAnchor? _lastPublishedAnchor;
  bool _explicitTarget = false;
  bool _restoringAnchor = false;
  double? _measuredViewportHeight;

  ChatHistoryAnchor? _measureScrollAnchor() {
    final scroll = widget.scrollController;
    final viewport = context.findRenderObject();
    if (!scroll.hasClients ||
        viewport is! RenderBox ||
        !viewport.attached ||
        !viewport.hasSize) {
      return null;
    }
    _measuredViewportHeight = viewport.size.height;
    final latest =
        widget.followingLatest &&
        scroll.position.pixels - scroll.position.minScrollExtent <= 60;
    if (latest && _store.messages.isNotEmpty) {
      return ChatHistoryAnchor(
        messageId: _store.messages.last.id,
        fraction: 0,
        followingLatest: true,
      );
    }
    final bounds = viewport.localToGlobal(Offset.zero) & viewport.size;
    _HistoryAnchorBox? chosen;
    double? closest;
    for (final row in _anchors.values) {
      if (!row.attached || !row.hasSize) continue;
      final rect = row.localToGlobal(Offset.zero) & row.size;
      if (rect.bottom <= bounds.top ||
          rect.top >= bounds.bottom - widget.bottomPadding.value) {
        continue;
      }
      final distance = (rect.top - bounds.top).abs();
      if (closest == null || distance < closest) {
        closest = distance;
        chosen = row;
      }
    }
    if (chosen == null || bounds.height <= 0) return null;
    final bottom = chosen.localToGlobal(Offset.zero).dy + chosen.size.height;
    return ChatHistoryAnchor(
      messageId: chosen.messageId,
      fraction: (bounds.bottom - bottom) / bounds.height,
    );
  }

  void _captureScrollAnchor({bool explicit = false}) {
    if (widget.onScrollAnchorChanged == null) return;
    if (_restoringAnchor ||
        (!explicit && _explicitTarget) ||
        widget.canSaveScrollAnchor?.call() == false) {
      return;
    }
    final anchor = _measureScrollAnchor();
    if (anchor == null) return;
    _lastMeasuredAnchor = anchor;
    if (anchor == _lastPublishedAnchor) return;
    _lastPublishedAnchor = anchor;
    widget.onScrollAnchorChanged?.call(anchor);
  }

  void _publishLastMeasuredAnchor() {
    final anchor = _lastMeasuredAnchor;
    if (anchor == null ||
        _restoringAnchor ||
        _explicitTarget ||
        widget.canSaveScrollAnchor?.call() == false ||
        anchor == _lastPublishedAnchor) {
      return;
    }
    _lastPublishedAnchor = anchor;
    widget.onScrollAnchorChanged?.call(anchor);
  }

  void _trackScrollGeometry(double? delta) {
    final anchor = _lastMeasuredAnchor;
    final height = _measuredViewportHeight;
    if (anchor == null ||
        delta == null ||
        height == null ||
        height <= 0 ||
        _restoringAnchor ||
        _explicitTarget ||
        widget.canSaveScrollAnchor?.call() == false) {
      return;
    }
    // Reversed scrolling translates every retained row by the exact same delta.
    // Keep close/background snapshots current without measuring rows per frame.
    final fraction = anchor.followingLatest
        ? widget.bottomPadding.value / height
        : anchor.fraction;
    _lastMeasuredAnchor = ChatHistoryAnchor(
      messageId: anchor.messageId,
      fraction: fraction - delta / height,
    );
  }

  void _scheduleAnchorCapture() {
    if (widget.onScrollAnchorChanged == null) return;
    _anchorCaptureTimer ??= Timer(const Duration(milliseconds: 180), () {
      _anchorCaptureTimer = null;
      if (mounted) _captureScrollAnchor();
    });
  }

  @override
  void deactivate() {
    _captureScrollAnchor();
    _publishLastMeasuredAnchor();
    super.deactivate();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _captureScrollAnchor();
    }
  }

  void _bindTailController() {
    final controller = widget.scrollController;
    if (controller is ChatHistoryScrollController) {
      controller.bindLatest(this, _moveToLoadedTail);
    }
  }

  Future<void> _moveToLoadedTail(bool animate) async {
    final controller = widget.scrollController;
    if (!mounted || !controller.hasClients || widget.messages.isEmpty) return;
    final distance = controller.offset - controller.position.minScrollExtent;
    // Smooth short moves; rebase large jumps directly instead of animating through
    // thousands of unmeasured rows and stopping at an obsolete estimated extent.
    if (animate && distance <= controller.position.viewportDimension * 2) {
      await controller.animateTo(
        controller.position.minScrollExtent,
        duration: M3Durations.medium2,
        curve: M3SpringCurves.expressiveDecel,
      );
    }
    if (!mounted || !controller.hasClients) return;
    setState(() {
      _centerMessageId = widget.messages.last.id;
      _anchorFraction = null;
      _explicitTarget = false;
    });
    controller.position.correctBy(-controller.position.pixels);
    WidgetsBinding.instance.ensureVisualUpdate();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !controller.hasClients) return;
    controller.jumpTo(
      0.0.clamp(
        controller.position.minScrollExtent,
        controller.position.maxScrollExtent,
      ),
    );
    _captureScrollAnchor(explicit: true);
  }

  void _rebaseAnchor(List<ApiMessage> next) {
    if (next.isEmpty) return;
    final scroll = widget.scrollController;
    if (!scroll.hasClients) {
      _centerMessageId = next.last.id;
      return;
    }
    final position = scroll.position;
    final atBottom = position.pixels - position.minScrollExtent <= 60;
    final viewport = context.findRenderObject();
    if (widget.followingLatest && atBottom) {
      _centerMessageId = next.last.id;
      _anchorFraction = null;
    } else if (viewport is RenderBox && viewport.hasSize) {
      final bounds = viewport.localToGlobal(Offset.zero) & viewport.size;
      // `_syncRowIds` already ran for `next`, so its message-id map answers
      // window membership in O(1) without building a set of every id here.
      _HistoryAnchorBox? chosen;
      double? best;
      for (final row in _anchors.values) {
        if (!_rowIds.containsKey(row.messageId) ||
            !row.attached ||
            !row.hasSize) {
          continue;
        }
        final rect = row.localToGlobal(Offset.zero) & row.size;
        if (rect.bottom <= bounds.top ||
            rect.top >= bounds.bottom - widget.bottomPadding.value) {
          continue;
        }
        final distance = (rect.top - bounds.top).abs();
        if (best == null || distance < best) {
          best = distance;
          chosen = row;
        }
      }
      if (chosen != null) {
        final bottom =
            chosen.localToGlobal(Offset.zero).dy + chosen.size.height;
        _centerMessageId = chosen.messageId;
        _anchorFraction = ((bounds.bottom - bottom) / bounds.height).clamp(
          0.0,
          1.0,
        );
      } else {
        _centerMessageId = next.last.id;
        _anchorFraction = null;
      }
    }
    // Rebase the coordinate system before layout. Unlike jumpTo, correctBy lets
    // ScrollPosition rebase its current ballistic activity with the new bounds.
    if (position.pixels.abs() >= 0.5) {
      position.correctBy(-position.pixels);
    }
  }

  final MessageLayoutStore _store = MessageLayoutStore();
  final MessageExtentCache _extentCache = MessageExtentCache();
  late final FrameBudgetController _frameBudget;
  double _lastMaxBubbleWidth = 360.0;
  double _lastTextScale = 1.0;
  final Set<int> _animatedMessageIds = <int>{};

  /// Newest rows that may play the entrance animation in one batch.
  static const int _maxEntranceBatch = 4;
  Timer? _highlightTimer;
  Timer? _scrollIdleTimer;
  static const Duration _scrollIdleDelay = Duration(milliseconds: 160);
  final Stopwatch _scrollClock = Stopwatch()..start();
  Duration? _previousScrollTime;
  bool _fastScrolling = false;

  void _setFastScrolling(bool value) {
    if (_fastScrolling == value) return;
    _fastScrolling = value;
    AnimatedMediaControllerPool.instance.setFastScrolling(value, source: this);
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    _frameBudget.onScrollNotification(notification);
    if (notification is ScrollUpdateNotification) {
      _trackScrollGeometry(notification.scrollDelta);
      _scheduleAnchorCapture();
      final now = _scrollClock.elapsed;
      final previous = _previousScrollTime;
      _previousScrollTime = now;
      final delta = notification.scrollDelta;
      if (previous != null && delta != null) {
        final elapsed = (now - previous).inMicroseconds;
        if (elapsed > 0) {
          final speed = delta.abs() * Duration.microsecondsPerSecond / elapsed;
          if (speed > 1800) {
            _setFastScrolling(true);
            _scheduleScrollIdle();
          } else if (speed < 900) {
            _scheduleScrollIdle();
          }
        }
      }
    } else if (notification is ScrollEndNotification) {
      _anchorCaptureTimer?.cancel();
      _anchorCaptureTimer = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _captureScrollAnchor();
      });
      _performance.setInteractionActive(this, false);
      _previousScrollTime = null;
      _scheduleScrollIdle();
    } else if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null) _explicitTarget = false;
      _performance.setInteractionActive(this, true);
      _previousScrollTime = _scrollClock.elapsed;
    }
    return false;
  }

  void _onScrollIdleTimer() {
    _scrollIdleTimer = null;
    _setFastScrolling(false);
  }

  void _scheduleScrollIdle() {
    // Debounce with a fresh timer: the delay must be measured from the last
    // scroll event. A re-armed "deadline" timer mixes the real Stopwatch with
    // fake-async test time and never expires in widget tests.
    _scrollIdleTimer?.cancel();
    _scrollIdleTimer = Timer(_scrollIdleDelay, _onScrollIdleTimer);
  }

  final ValueNotifier<int?> _highlightedIdNotifier = ValueNotifier<int?>(null);

  @override
  void initState() {
    super.initState();
    _bindTailController();
    WidgetsBinding.instance.addObserver(this);
    _performance = ref.read(adaptivePerformanceProvider.notifier);
    final PerformanceTier initialTier =
        ref.read(adaptivePerformanceProvider).tier;
    _frameBudget = FrameBudgetController(
      maxPerFrame: initialTier == PerformanceTier.tierA ? 2 : 1,
    );
    _centerMessageId = widget.messages.isEmpty ? null : widget.messages.last.id;
    _store.reset(widget.messages);
    _syncRowIds(widget.messages);
    final saved = widget.highlightMessageId == null
        ? widget.initialScrollAnchor
        : null;
    if (saved != null &&
        !saved.followingLatest &&
        _store.byId.containsKey(saved.messageId)) {
      _centerMessageId = saved.messageId;
      _anchorFraction = saved.fraction.clamp(0.0, 1.0);
      _restoringAnchor = true;
      _lastMeasuredAnchor = saved;
      _lastPublishedAnchor = saved;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.highlightMessageId != null) return;
      if (_restoringAnchor && saved != null) {
        final viewport = context.findRenderObject();
        final row = _anchors[saved.messageId];
        if (viewport is RenderBox &&
            viewport.attached &&
            viewport.hasSize &&
            row != null &&
            row.attached &&
            row.hasSize &&
            widget.scrollController.hasClients) {
          final bounds = viewport.localToGlobal(Offset.zero) & viewport.size;
          final actualBottom =
              row.localToGlobal(Offset.zero).dy + row.size.height;
          final desiredBottom = bounds.bottom - saved.fraction * bounds.height;
          final position = widget.scrollController.position;
          final target = (position.pixels + desiredBottom - actualBottom).clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          );
          if ((target - position.pixels).abs() > 0.01) {
            widget.scrollController.jumpTo(target);
          }
        }
        _restoringAnchor = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _captureScrollAnchor();
        });
      } else {
        _captureScrollAnchor();
      }
    });
    _animatedMessageIds.addAll(_rowIdSet);
    if (widget.highlightMessageId case final id?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_scrollToMessage(id));
      });
    }
  }

  @override
  void didUpdateWidget(ChatMessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      final previous = oldWidget.scrollController;
      if (previous is ChatHistoryScrollController) previous.unbindLatest(this);
      _bindTailController();
    }
    final id = widget.highlightMessageId;
    if (id != null && id != oldWidget.highlightMessageId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_scrollToMessage(id));
      });
    }
    if (!identical(widget.messages, oldWidget.messages)) {
      final int oldLen = oldWidget.messages.length;
      final int? oldTailRowId = oldWidget.messages.isEmpty
          ? null
          : _rowId(oldWidget.messages.last);
      final int? oldCenterRowId = _centerMessageId == null
          ? null
          : _rowIds[_centerMessageId];
      _syncRowIds(widget.messages);
      final int? newTailRowId = widget.messages.isEmpty
          ? null
          : _rowId(widget.messages.last);
      final bool sameWindowAndTail =
          oldLen == widget.messages.length && oldTailRowId == newTailRowId;
      if (sameWindowAndTail) {
        if (_centerMessageId != null &&
            !_rowIds.containsKey(_centerMessageId) &&
            oldCenterRowId != null &&
            widget.messages.isNotEmpty) {
          for (int i = widget.messages.length - 1; i >= 0; i--) {
            final ApiMessage msg = widget.messages[i];
            if (_rowId(msg) == oldCenterRowId) {
              _centerMessageId = msg.id;
              break;
            }
          }
        }
      } else {
        _rebaseAnchor(widget.messages);
      }
      _store.sync(widget.messages);
      _animatedMessageIds.retainAll(_rowIdSet);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _captureScrollAnchor();
      });
    }
  }

  @override
  void dispose() {
    final controller = widget.scrollController;
    if (controller is ChatHistoryScrollController) {
      controller.unbindLatest(this);
    }
    WidgetsBinding.instance.removeObserver(this);
    _anchorCaptureTimer?.cancel();
    _publishLastMeasuredAnchor();
    _highlightTimer?.cancel();
    _scrollIdleTimer?.cancel();
    _scrollClock.stop();
    _performance.setInteractionActive(this, false);
    AnimatedMediaControllerPool.instance.setFastScrolling(false, source: this);
    _frameBudget.dispose();
    _highlightedIdNotifier.dispose();
    super.dispose();
  }

  double _estimateMessageDistance(int fromId, int toId) {
    final int? fromIdx = _store.idToIndex[fromId];
    final int? toIdx = _store.idToIndex[toId];
    if (fromIdx == null || toIdx == null || fromIdx == toIdx) return 0.0;
    final int lo = fromIdx < toIdx ? fromIdx : toIdx;
    final int hi = fromIdx < toIdx ? toIdx : fromIdx;
    double sum = 0.0;
    for (int i = lo; i < hi; i++) {
      final ApiMessage m = _store.messages[i];
      sum +=
          _extentCache.get(m.id, _lastMaxBubbleWidth, _lastTextScale) ??
          estimateMessageHeight(
            m,
            _store.layout[i],
            _lastMaxBubbleWidth,
            _lastTextScale,
            isGroup: widget.isGroup,
          );
    }
    return fromIdx < toIdx ? sum : -sum;
  }

  Future<void> _scrollToMessage(int messageId) async {
    _explicitTarget = true;
    if (!_store.byId.containsKey(messageId) &&
        widget.onRequestMessage != null) {
      if (!await widget.onRequestMessage!(messageId) || !mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_scrollToMessage(messageId));
      });
      return;
    }
    _highlightTimer?.cancel();
    _highlightedIdNotifier.value = messageId;

    const double targetFraction = 0.35;
    if (widget.scrollController.hasClients) {
      final ScrollPosition position = widget.scrollController.position;
      final double estDistance = _centerMessageId == null
          ? double.infinity
          : _estimateMessageDistance(_centerMessageId!, messageId).abs();
      final _HistoryAnchorBox? mountedRow = _anchors[messageId];
      final RenderObject? viewportObj = context.findRenderObject();
      if (estDistance <= position.viewportDimension * 2 &&
          mountedRow != null &&
          mountedRow.attached &&
          mountedRow.hasSize &&
          viewportObj is RenderBox &&
          viewportObj.attached &&
          viewportObj.hasSize) {
        final Rect bounds =
            viewportObj.localToGlobal(Offset.zero) & viewportObj.size;
        final double actualTop = mountedRow.localToGlobal(Offset.zero).dy;
        final double desiredTop =
            bounds.top + (1.0 - targetFraction) * bounds.height - mountedRow.size.height;
        final double targetOffset = (position.pixels + actualTop - desiredTop)
            .clamp(position.minScrollExtent, position.maxScrollExtent);
        if ((targetOffset - position.pixels).abs() > 0.5) {
          await widget.scrollController.animateTo(
            targetOffset,
            duration: M3Durations.medium2,
            curve: M3SpringCurves.expressiveDecel,
          );
        }
        if (mounted) _captureScrollAnchor(explicit: true);
      } else {
        _centerMessageId = messageId;
        _anchorFraction = targetFraction;
        position.correctBy(-position.pixels);
        setState(() {});
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !widget.scrollController.hasClients) return;
          final _HistoryAnchorBox? row = _anchors[messageId];
          final RenderObject? vp = context.findRenderObject();
          if (row != null &&
              row.attached &&
              row.hasSize &&
              vp is RenderBox &&
              vp.attached &&
              vp.hasSize) {
            final Rect bounds = vp.localToGlobal(Offset.zero) & vp.size;
            final double actualBottom =
                row.localToGlobal(Offset.zero).dy + row.size.height;
            final double desiredBottom =
                bounds.bottom - targetFraction * bounds.height;
            final double residual = desiredBottom - actualBottom;
            if (residual.abs() > 0.5) {
              widget.scrollController.position.correctBy(residual);
            }
          }
          _captureScrollAnchor(explicit: true);
        });
      }
    }

    _highlightTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted && _highlightedIdNotifier.value == messageId) {
        _highlightedIdNotifier.value = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<ApiMessage> messages = _store.messages;
    final List<MessageLayoutData> layout = _store.layout;
    final Map<int, ApiMessage> byId = _store.byId;

    final PerformanceTier tier = ref.watch(
      adaptivePerformanceProvider.select((s) => s.tier),
    );
    final bool isWindows =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
    final double cacheExtent = switch (tier) {
      PerformanceTier.tierC => 250.0,
      PerformanceTier.tierB => isWindows ? 350.0 : 500.0,
      PerformanceTier.tierA => isWindows ? 350.0 : 750.0,
    };

    final DateTime now = AppTimeSettings.now();
    final double messageRadius = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.messageBubbleRadius),
    );
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final double maxBubbleWidth =
        screenWidth > 600 ? 520.0 : screenWidth * 0.78;
    final double textScale = MediaQuery.textScalerOf(context).scale(1.0);
    _lastMaxBubbleWidth = maxBubbleWidth;
    _lastTextScale = textScale;
    _frameBudget.maxPerFrame = tier == PerformanceTier.tierA ? 2 : 1;
    final mesh = ref.read(bluetoothMeshProvider);
    WebSocketClient? sharedWsClient;
    E2eeService? sharedE2eeService;

    bool isFresh(ApiMessage message) =>
        !_animatedMessageIds.contains(_rowId(message)) &&
        now.difference(message.resolvedSentAt).inSeconds < 4;
    // Consecutive new messages at the tail enter as one staggered batch.
    int freshBatch = 0;
    while (freshBatch < _maxEntranceBatch &&
        freshBatch < messages.length &&
        isFresh(messages[messages.length - 1 - freshBatch])) {
      freshBatch++;
    }

    Widget buildRow(BuildContext context, int index) {
      final int reversedIndex = messages.length - 1 - index;
      final ApiMessage message = messages[reversedIndex];
      final MessageLayoutData data = layout[reversedIndex];

      final bool isMine = message.senderId == widget.authUserId;

      final String? mediaUrl = widget.mediaUrlBuilder(message);
      final bool hasMedia = mediaUrl != null && mediaUrl.trim().isNotEmpty;
      final bool isImageMedia = hasMedia
          ? widget.isImageMediaBuilder(message, mediaUrl)
          : false;
      final String? mediaLabel = hasMedia
          ? widget.mediaLabelBuilder(message, mediaUrl)
          : null;

      final bool isVoice =
          message.msgType == 'voice' ||
          (message.mediaType ?? '').toLowerCase().startsWith('audio/');
      final bool isCircleVideo =
          message.msgType == 'circle' ||
          message.msgType == 'circle_video' ||
          message.msgType == 'video_note' ||
          message.msgType == 'round_video';
      final bool isSticker = message.isSticker;
      final int? mediaDuration = message.mediaDuration;
      final bool isLocalSending = message.isSending && message.id < 0;

      final String rawText =
          message.isE2ee && !message.isDecrypted && message.content.isEmpty
          ? context.l10n.secretUnavailable
          : widget.displayTextBuilder(message);
      final bool isCallMessage =
          message.isCallEvent ||
          rawText.startsWith('📹') ||
          rawText.startsWith('📞');

      if (isCallMessage) {
        final Widget callPill = CallEventPill(
          message: message,
          formattedTime: formatMessageTime(message.sentAt),
        );
        return RepaintBoundary(
          key: ValueKey<int>(_rowId(message)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (data.showDateSep)
                widget.dateSeparatorBuilder(message.resolvedSentAt, now),
              callPill,
            ],
          ),
        );
      }

      if (message.isSystemEvent) {
        final Widget systemPill = SystemEventPill(
          message: message,
          formattedTime: formatMessageTime(message.sentAt),
        );
        return RepaintBoundary(
          key: ValueKey<int>(_rowId(message)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (data.showDateSep)
                widget.dateSeparatorBuilder(message.resolvedSentAt, now),
              systemPill,
            ],
          ),
        );
      }

      final bool shouldAnimate = index < freshBatch && isFresh(message);
      if (shouldAnimate) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _animatedMessageIds.add(_rowId(message));
        });
      }

      Widget buildBubble({
        double? progress,
        int? bytesSent,
        int? totalBytes,
        UploadTask? uploadTask,
        int? queuePosition,
        required bool animateHighlight,
      }) {
        final WebSocketClient? bubbleWsClient = hasMedia || isCircleVideo
            ? (sharedWsClient ??= ref.watch(webSocketClientProvider))
            : null;
        final E2eeService? bubbleE2ee = hasMedia || isCircleVideo
            ? (sharedE2eeService ??= ref.watch(e2eeServiceProvider))
            : null;
        return MessageBubble(
          key: ValueKey<int>(_rowId(message)),
          chatId: message.chatId,
          text: InteractiveMessage.parse(rawText)?.preview ?? rawText,
          messageData: message,
          isMine: isMine,
          meshDeliveryStatus: isMine
              ? mesh?.deliveryStatus(message.clientMessageId)
              : null,
          isE2ee: message.isE2ee,
          showEncryptionSettings: needsOrdinaryEncryptionSettings(message),
          e2eeFileKey: message.e2eeFileKey,
          expiresAt: message.expiresAt,
          isPrevSame: data.isPrevSame,
          isNextSame: data.isNextSame,
          formattedTime: formatMessageTime(message.sentAt),
          isEdited: message.isEdited,
          isDeleted: message.isDeleted,
          isRead: message.isRead,
          replyPreview: widget.replyPreviewBuilder(message, byId),
          replyToId: message.replyToId,
          onReplyTap: message.replyToId != null
              ? () {
                  _scrollToMessage(message.replyToId!);
                }
              : null,
          reactions: message.reactions,
          onReactionTap: widget.onReactionTap != null
              ? (String emoji) => widget.onReactionTap!(message, emoji)
              : null,
          mediaUrl: mediaUrl,
          mediaIsImage: isImageMedia,
          mediaLabel: mediaLabel,
          mediaSize: totalBytes ?? message.mediaSize,
          isVoice: isVoice,
          isCircleVideo: isCircleVideo,
          isSticker: isSticker,
          sticker: message.sticker,
          onStickerTap: () {
            final int? stickerId = message.sticker?.id;
            final int? targetSetId =
                message.resolvedStickerSetId ?? message.sticker?.setId;
            if (targetSetId != null && targetSetId > 0) {
              StickerSetDetailsSheet.show(
                context,
                setId: targetSetId,
                stickerId: stickerId,
              );
            } else if (stickerId != null && stickerId > 0) {
              StickerSetDetailsSheet.showForSticker(
                context,
                stickerId: stickerId,
                knownSetId: targetSetId,
              );
            } else {
              AppToast.showError(context, context.l10n.chatStickerPackNotFound);
            }
          },
          mediaDuration: mediaDuration,
          senderBadges: message.senderBadges,
          senderDisplayName: widget.isGroup ? message.senderDisplayName : null,
          isChannel: widget.isChannel,
          commentsCount: message.commentsCount,
          onOpenComments: widget.onOpenComments != null
              ? () => widget.onOpenComments!(message)
              : null,
          isSending: isLocalSending,
          isFailed: message.isFailed,
          onRetrySend: () => widget.onRetrySend(message),
          uploadProgress: progress,
          uploadBytesSent: bytesSent,
          uploadTotalBytes: totalBytes,
          uploadTask: uploadTask,
          uploadQueuePosition: queuePosition,
          localId: isLocalSending ? message.id.toString() : null,
          onOpenMedia: hasMedia ? () => widget.onOpenMedia(message) : null,
          onLongPressMedia: hasMedia
              ? () => widget.onLongPressMedia(
                  message,
                  isMine,
                  widget.amAdminOrOwner,
                )
              : null,
          onLongPress: () => widget.onLongPress(
            message,
            isMine,
            widget.isChannel,
            widget.amAdminOrOwner,
          ),
          onSwipeToReply: () => widget.onSwipeToReply(message),
          replyMarkup: message.replyMarkup,
          onCallbackQuery: (String data) =>
              widget.onCallbackQuery(message, data),
          animateHighlight: animateHighlight,
          messageRadius: messageRadius,
          maxBubbleWidth: maxBubbleWidth,
          wsClient: bubbleWsClient,
          e2eeService: bubbleE2ee,
        );
      }

      final Key itemKey = ValueKey<int>(_rowId(message));

      final Widget bubble = ValueListenableBuilder<int?>(
        valueListenable: _highlightedIdNotifier,
        builder: (BuildContext context, int? highlightedId, Widget? _) {
          final bool isHighlighted = message.id == highlightedId;
          return isLocalSending
              ? Consumer(
                  builder: (context, ref, _) {
                    final String localIdStr = message.id.toString();
                    final uploadTask = ref.watch(
                      uploadTaskProvider(localIdStr),
                    );
                    final int queuePosition = ref.watch(
                      uploadQueuePositionProvider(localIdStr),
                    );
                    return buildBubble(
                      progress: uploadTask?.progress ?? 0.0,
                      bytesSent: uploadTask?.bytesSent,
                      totalBytes: uploadTask != null && uploadTask.fileSize > 0
                          ? uploadTask.fileSize
                          : message.mediaSize,
                      uploadTask: uploadTask,
                      queuePosition: queuePosition,
                      animateHighlight: isHighlighted,
                    );
                  },
                )
              : buildBubble(progress: null, animateHighlight: isHighlighted);
        },
      );

      final Widget animatedBubble = KeyedSubtree(
        key: itemKey,
        child: widget.animatedMessageBuilder(
          messageId: _rowId(message),
          animate: shouldAnimate,
          staggerIndex: shouldAnimate ? freshBatch - 1 - index : 0,
          isMine: isMine,
          child: bubble,
        ),
      );

      if (isMine) {
        return RepaintBoundary(
          key: ValueKey<int>(_rowId(message)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              if (data.showDateSep)
                widget.dateSeparatorBuilder(message.resolvedSentAt, now),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  if (message.isFailed)
                    Padding(
                      padding: const EdgeInsets.only(right: 4, bottom: 4),
                      child: IconButton(
                        icon: Icon(
                          Icons.refresh_rounded,
                          color: Theme.of(context).colorScheme.error,
                          size: 22,
                        ),
                        onPressed: () => widget.onRetrySend(message),
                      ),
                    ),
                  Flexible(child: animatedBubble),
                ],
              ),
            ],
          ),
        );
      }

      return RepaintBoundary(
        key: ValueKey<int>(_rowId(message)),
        child: Column(
          children: <Widget>[
            if (data.showDateSep)
              widget.dateSeparatorBuilder(message.resolvedSentAt, now),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                if (widget.isGroup) ...<Widget>[
                  if (!data.isNextSame) ...[
                    GestureDetector(
                      onTap: () {
                        final String username = message.senderUsername.trim();
                        if (username.isNotEmpty) {
                          context.push('/profile/$username');
                        } else if (message.senderId > 0) {
                          context.push('/profile/${message.senderId}');
                        }
                      },
                      // Group sender avatar goes through PulseAvatar so protected
                      // URLs use the account-scoped image cache key.
                      child: PulseAvatar(
                        name: message.senderDisplayName,
                        id: message.senderId.toString(),
                        avatarUrl: message.senderAvatarUrl,
                        radius: 14,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ] else
                    const SizedBox(width: 36),
                ],
                Flexible(child: animatedBubble),
              ],
            ),
          ],
        ),
      );
    }

    final centerReversed = _centerMessageId == null
        ? null
        : _store.idToIndex[_centerMessageId];
    final center = centerReversed == null
        ? messages.length - 1
        : messages.length - 1 - centerReversed;
    Widget anchored(BuildContext context, int ascending) => _HistoryAnchor(
      key: ValueKey<int>(_rowId(messages[ascending])),
      messageId: messages[ascending].id,
      registry: _anchors,
      extentCache: _extentCache,
      maxBubbleWidth: maxBubbleWidth,
      textScale: textScale,
      child: buildRow(context, messages.length - 1 - ascending),
    );
    int? ascendingIndex(Key key) =>
        key is ValueKey<int> ? _rowIndexes[key.value] : null;

    return FrameBudgetScope(
      controller: _frameBudget,
      child: ScrollNotificationObserver(
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // The slivers are reused when only the bottom inset changes, so
            // the rows are not rebuilt with it.
            final List<Widget> slivers = <Widget>[
              SliverToBoxAdapter(
                child: ValueListenableBuilder<double>(
                  valueListenable: widget.bottomPadding,
                  builder: (context, bottomPadding, _) =>
                      SizedBox(height: bottomPadding),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => anchored(context, center + 1 + index),
                    childCount: (messages.length - center - 1).clamp(
                      0,
                      messages.length,
                    ),
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: false,
                    findChildIndexCallback: (key) {
                      final index = ascendingIndex(key);
                      return index != null && index > center
                          ? index - center - 1
                          : null;
                    },
                  ),
                ),
              ),
              SliverPadding(
                key: _centerSliverKey,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => anchored(context, center - index),
                    childCount: center + 1,
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: false,
                    findChildIndexCallback: (key) {
                      final index = ascendingIndex(key);
                      return index != null && index <= center
                          ? center - index
                          : null;
                    },
                  ),
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: widget.topPadding)),
            ];
            return ValueListenableBuilder<double>(
              valueListenable: widget.bottomPadding,
              builder: (context, bottomPadding, _) {
                final defaultAnchor = (bottomPadding / constraints.maxHeight)
                    .clamp(0.0, 1.0);
                return RepaintBoundary(
                  child: CustomScrollView(
                    controller: widget.scrollController,
                    reverse: true,
                    center: _centerSliverKey,
                    anchor: _anchorFraction ?? defaultAnchor,
                    // ignore: deprecated_member_use
                    cacheExtent: cacheExtent,
                    slivers: slivers,
                  ),
                );
              },
            );
          },
        ),
      ),
      ),
    );
  }
}

/// Deterministic fallback height estimate used when a message has not yet been
/// measured by [_HistoryAnchorBox] inside [MessageExtentCache].
double estimateMessageHeight(
  ApiMessage m,
  MessageLayoutData l,
  double maxWidth,
  double textScale, {
  required bool isGroup,
  double? aspectRatio,
}) {
  double h = 6.0 + (l.showDateSep ? 46.0 : 0.0);
  if (m.isCallEvent || m.isSystemEvent) return h + 38.0;
  final String mt = m.msgType.toLowerCase();
  final String mime = (m.mediaType ?? '').toLowerCase();
  final bool isCircle =
      mt == 'circle' ||
      mt == 'circle_video' ||
      mt == 'video_note' ||
      mt == 'round_video';
  final bool isVoice = mt == 'voice' || mime.startsWith('audio/');
  final bool isVideo = mt == 'video' || mime.startsWith('video/');
  final bool isImage = mt == 'image' || mime.startsWith('image/');
  final String mediaUrl = (m.mediaUrl ?? '').trim();

  if (m.isSticker) {
    h += 190.0;
  } else if (isCircle) {
    h += 180.0;
  } else if (MediaAlbum.isAlbum(m.mediaName)) {
    h += 230.0;
  } else if (isImage && mediaUrl.contains(',')) {
    h += 196.0;
  } else if (isImage) {
    h += (aspectRatio != null && aspectRatio > 0
            ? maxWidth / aspectRatio
            : 240.0)
        .clamp(160.0, 320.0);
  } else if (isVideo) {
    h += maxWidth.clamp(0.0, 320.0) / 1.6;
  } else if (isVoice) {
    h += 54.0;
  } else if (mediaUrl.isNotEmpty) {
    h += 64.0;
  }

  final String t = m.content.trim();
  if (t.isNotEmpty && !m.isSticker && !isCircle) {
    final int cpl = ((maxWidth - 28.0) / (7.6 * textScale)).floor().clamp(
      12,
      96,
    );
    int lines = 0;
    for (final String seg in t.split('\n')) {
      lines += (seg.length / cpl).ceil().clamp(1, 200);
    }
    h +=
        lines * (15.0 * 1.35 * textScale) +
        16.0 +
        ((t.length > 26 || t.contains('\n')) ? 18.0 : 0.0);
  }
  if (isGroup && !l.isPrevSame) h += 20.0;
  if (m.replyToId != null) h += 42.0;
  if (m.reactions.isNotEmpty) h += 34.0;
  if (m.commentsCount > 0) h += 34.0;
  return h;
}

class _HistoryAnchor extends SingleChildRenderObjectWidget {
  const _HistoryAnchor({
    super.key,
    required this.messageId,
    required this.registry,
    required this.extentCache,
    required this.maxBubbleWidth,
    required this.textScale,
    required super.child,
  });
  final int messageId;
  final Map<int, _HistoryAnchorBox> registry;
  final MessageExtentCache extentCache;
  final double maxBubbleWidth;
  final double textScale;
  @override
  RenderObject createRenderObject(BuildContext context) => _HistoryAnchorBox(
    messageId,
    registry,
    extentCache,
    maxBubbleWidth,
    textScale,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _HistoryAnchorBox renderObject,
  ) {
    renderObject.updateParams(messageId, maxBubbleWidth, textScale);
  }
}

class _HistoryAnchorBox extends RenderProxyBox {
  _HistoryAnchorBox(
    this.messageId,
    this.registry,
    this.extentCache,
    this.maxBubbleWidth,
    this.textScale,
  );
  int messageId;
  final Map<int, _HistoryAnchorBox> registry;
  final MessageExtentCache extentCache;
  double maxBubbleWidth;
  double textScale;
  double _lastHeight = 0.0;

  void updateParams(int nextId, double nextMaxWidth, double nextTextScale) {
    if (messageId != nextId) {
      if (identical(registry[messageId], this)) registry.remove(messageId);
      messageId = nextId;
      _lastHeight = 0.0;
      if (attached) registry[messageId] = this;
    }
    maxBubbleWidth = nextMaxWidth;
    textScale = nextTextScale;
  }

  @override
  void performLayout() {
    super.performLayout();
    if (hasSize && (size.height - _lastHeight).abs() >= 0.5) {
      _lastHeight = size.height;
      extentCache.record(messageId, maxBubbleWidth, textScale, size.height);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    registry[messageId] = this;
  }

  @override
  void detach() {
    if (identical(registry[messageId], this)) registry.remove(messageId);
    super.detach();
  }
}
