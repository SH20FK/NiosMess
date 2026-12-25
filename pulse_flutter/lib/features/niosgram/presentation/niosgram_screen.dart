import 'package:flutter/services.dart';
import 'package:pulse_flutter/widgets/app_refresh_indicator.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/widgets/notifications/notification_center.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/router/app_navigation.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/media/predictive_image_predecoder.dart';
import 'package:pulse_flutter/core/network/api_constants.dart';
import 'package:pulse_flutter/core/performance/adaptive_performance_provider.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/core/utils/image_cache_sizing.dart';
import 'package:pulse_flutter/core/utils/smooth_scroll.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/widgets/motion/m3_animated_badge.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/models/api/post_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/niosgram_provider.dart';
import 'package:pulse_flutter/providers/notifications_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/widgets/app_error_banner.dart';
import 'package:pulse_flutter/widgets/empty_feed_widget.dart';
import 'package:pulse_flutter/features/niosgram/presentation/widgets/post_card/post_card.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:pulse_flutter/shared/widgets/pulse_skeleton.dart';
import 'package:pulse_flutter/screens/niosgram_saved_screen.dart';
import 'package:pulse_flutter/screens/create_post_screen.dart';

class NiosgramScreen extends ConsumerStatefulWidget {
  const NiosgramScreen({super.key});

  @override
  ConsumerState<NiosgramScreen> createState() => _NiosgramScreenState();
}

class _NiosgramScreenState extends ConsumerState<NiosgramScreen> {
  final ScrollController _scrollController = SmoothScrollController();
  final ValueNotifier<bool> _showScrollTop = ValueNotifier<bool>(false);
  final PredictiveImagePredecoder _predecoder = PredictiveImagePredecoder();
  final Stopwatch _predecodeClock = Stopwatch()..start();
  int? _lastPredecodeUs;
  List<int>? _lastFeedIds;
  int _lastFeedIdsLen = -1;
  Map<int, int> _cachedIdToIndex = const <int, int>{};

  Map<int, int> _resolveIdToIndex(List<int> ids) {
    if (identical(_lastFeedIds, ids) && _lastFeedIdsLen == ids.length) {
      return _cachedIdToIndex;
    }
    final Map<int, int> map = <int, int>{
      for (int i = 0; i < ids.length; i++) ids[i]: i + 1,
    };
    _lastFeedIds = ids;
    _lastFeedIdsLen = ids.length;
    _cachedIdToIndex = map;
    return map;
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _predecoder.clearAll();
    _predecodeClock.stop();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showScrollTop.dispose();
    super.dispose();
  }

  bool _onFeedScrollNotification(
    ScrollNotification notification,
    List<int> ids,
    double contentWidth,
  ) {
    if (notification.depth != 0 || notification is! ScrollUpdateNotification) {
      return false;
    }
    final double? delta = notification.scrollDelta;
    if (delta == null || delta.abs() < 1.0) return false;
    final PerformanceTier tier = ref.read(adaptivePerformanceProvider).tier;
    final int lookahead = switch (tier) {
      PerformanceTier.tierA => 5,
      PerformanceTier.tierB => 3,
      PerformanceTier.tierC => 0,
    };
    if (lookahead == 0) return false;
    final int maxInFlight = tier == PerformanceTier.tierA ? 2 : 1;
    final int nowUs = _predecodeClock.elapsedMicroseconds;
    final int dtUs = nowUs - (_lastPredecodeUs ?? nowUs);
    _lastPredecodeUs = nowUs;
    final double velocity = dtUs > 0 ? delta.abs() * 1e6 / dtUs : 0.0;
    final Map<int, NgPost> postsById = ref.read(niosgramPostsByIdProvider);
    if (postsById.isEmpty || ids.isEmpty) return false;
    const double approxItemExtent = 420.0;
    final int approxIdx = (notification.metrics.pixels / approxItemExtent)
        .floor()
        .clamp(0, ids.length - 1);
    final bool forward = delta > 0;
    final List<String> nextUrls = <String>[];
    for (
      int step = 1;
      step <= lookahead + 2 && nextUrls.length < lookahead;
      step++
    ) {
      final int idx = forward ? approxIdx + step : approxIdx - step;
      if (idx < 0 || idx >= ids.length) break;
      final NgPost? post = postsById[ids[idx]];
      if (post == null || post.isVideo) continue;
      final String? raw = post.mediaUrls.isNotEmpty
          ? post.mediaUrls.first
          : post.mediaUrl;
      if (raw != null && raw.trim().isNotEmpty) {
        nextUrls.add(ApiConstants.resolve(raw));
      }
    }
    if (nextUrls.isEmpty) return false;
    final int qWidth = quantizedCacheWidth(
      contentWidth,
      MediaQuery.devicePixelRatioOf(context),
      maxPx: 900,
    );
    final PredictiveImagePredecoder active =
        (_predecoder.maxInFlight == maxInFlight &&
                _predecoder.lookahead == lookahead)
            ? _predecoder
            : PredictiveImagePredecoder(
                maxInFlight: maxInFlight,
                lookahead: lookahead,
              );
    active.onScroll(
      context: context,
      delta: delta,
      nextUrls: nextUrls,
      qWidth: qWidth,
      velocityPxPerSec: velocity,
    );
    return false;
  }

  void _onScroll() {
    final bool shouldShow = _scrollController.offset > 200;
    if (shouldShow != _showScrollTop.value) {
      _showScrollTop.value = shouldShow;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      niosgramProvider.select((value) => value.value?.reactionFailureSerial),
      (previous, next) {
        if (next != null &&
            next > (previous ?? 0) &&
            ModalRoute.of(context)?.isCurrent != false) {
          AppToast.showError(context, context.l10n.niosgramReactionFailed);
        }
      },
    );
    final AsyncValue<NiosgramFeedLayout> feedAsync = ref.watch(
      niosgramProvider.select(
        (value) => value.whenData(NiosgramFeedLayout.new),
      ),
    );
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final SystemUiOverlayStyle overlayStyle =
        (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent);
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final bool isWide = screenWidth >= Breakpoints.medium;
    final double horizontalGutter = isWide ? 24.0 : 16.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        systemOverlayStyle: overlayStyle,
        title: Text(
          context.l10n.niosgramTitle,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: scheme.onSurface,
          ),
        ),
        centerTitle: false,
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        actions: <Widget>[
          IconButton.filledTonal(
            tooltip: context.l10n.niosgramSavedTitle,
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurfaceVariant,
            ),
            icon: const Icon(Icons.bookmark_outline_rounded, size: 20),
            onPressed: () {
              if (ref.read(uiSettingsProvider).haptics) HapticService.tap();
              pushAppRoute<void>(
                context,
                '/niosgram/saved',
                fallback: (_) => const NiosgramSavedScreen(),
              );
            },
          ),
          const SizedBox(width: 4),
          const _NotificationsBell(),
          const SizedBox(width: 12),
        ],
      ),
      body: Stack(
        children: <Widget>[
          Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: AnimatedSwitcher(
            // Skeleton, error and feed cross-fade instead of swapping.
            duration: context.motionDuration(M3Durations.effectsDefault),
            switchInCurve: M3SpringCurves.effectsDefault,
            switchOutCurve: M3SpringCurves.effectsDefault,
            layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
              alignment: Alignment.topCenter,
              children: <Widget>[...previous, ?current],
            ),
            child: feedAsync.when(
              loading: () => const PostFeedSkeleton(count: 4),
              error: (Object e, _) => AppErrorBanner(
                message: context.l10n.niosgramFailedLoad,
                variant: AppErrorBannerVariant.centered,
                onRetry: () => ref.invalidate(niosgramProvider),
              ),
              data: (NiosgramFeedLayout feedState) {
                if (feedState.ids.isEmpty) {
                  return AppRefreshIndicator(
                    onRefresh: () =>
                        ref.read(niosgramProvider.notifier).refresh(),
                    child: ListView(
                      controller: _scrollController,
                      padding: EdgeInsets.only(
                        top: 4,
                        bottom:
                            (isWide ? 84 : 108) +
                            MediaQuery.viewPaddingOf(context).bottom,
                      ),
                      children: <Widget>[
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalGutter,
                          ),
                          child: const _CompactQuickCreateBar(),
                        ),
                        const SizedBox(height: 24),
                        EmptyFeedWidget(
                          title: context.l10n.niosgramEmptyFeed,
                          description: context.l10n.niosgramEmptyFeedDesc,
                        ),
                      ],
                    ),
                  );
                }
                final Map<int, int> idToIndex = _resolveIdToIndex(feedState.ids);
                return NotificationListener<ScrollNotification>(
                  onNotification: (ScrollNotification n) =>
                      _onFeedScrollNotification(
                        n,
                        feedState.ids,
                        screenWidth - horizontalGutter * 2,
                      ),
                  child: AppRefreshIndicator(
                  onRefresh: () => ref.read(niosgramProvider.notifier).refresh(),
                  child: ListView.builder(
                    controller: _scrollController,
                    // PostCard already isolates its paint; keep one boundary per post.
                    addRepaintBoundaries: false,
                    findChildIndexCallback: (key) =>
                        key is ValueKey<int> ? idToIndex[key.value] : null,
                    padding: EdgeInsets.only(
                      top: 4,
                      bottom:
                          (isWide ? 84 : 108) +
                          MediaQuery.viewPaddingOf(context).bottom,
                    ),
                    itemCount:
                        1 +
                        feedState.ids.length +
                        (feedState.isLoadingMore ? 1 : 0) +
                        (feedState.hasMore && !feedState.isLoadingMore ? 1 : 0),
                    itemBuilder: (BuildContext context, int index) {
                      if (index == 0) {
                        return Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalGutter,
                            vertical: 6,
                          ),
                          child: const _CompactQuickCreateBar(),
                        );
                      }
                      final int postIndex = index - 1;
                      if (postIndex == feedState.ids.length) {
                        if (feedState.isLoadingMore) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: AppLoadingIndicator(size: 32),
                          );
                        }
                        if (feedState.loadMoreFailed) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Column(
                              children: [
                                Text(context.l10n.niosgramPageLoadFailed),
                                TextButton(
                                  onPressed: () => ref
                                      .read(niosgramProvider.notifier)
                                      .loadMore(retry: true),
                                  child: Text(context.l10n.commonRetry),
                                ),
                              ],
                            ),
                          );
                        }
                        return _LoadMoreTrigger(
                          onVisible: () =>
                              ref.read(niosgramProvider.notifier).loadMore(),
                        );
                      }
                      final postId = feedState.ids[postIndex];
                      return Padding(
                        key: ValueKey<int>(postId),
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalGutter,
                          vertical: isWide ? 8 : 6,
                        ),
                        child: _FeedPostEntry(postId: postId),
                      );
                    },
                  ),
                ),
                );
              },
            ),
          ),
        ),
        ),
        Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: Center(
              child: ValueListenableBuilder<bool>(
                valueListenable: _showScrollTop,
                builder: (BuildContext context, bool showTop, Widget? _) {
                  if (!showTop) return const SizedBox.shrink();
                  return Tooltip(
                    message: context.l10n.niosgramScrollTop,
                    child: Material(
                      color: scheme.surfaceContainerHigh,
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.45),
                          width: 0.8,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          if (ref.read(uiSettingsProvider).haptics) {
                            HapticService.tap();
                          }
                          if (context.reduceMotion) {
                            _scrollController.jumpTo(0);
                          } else {
                            _scrollController.animateTo(
                              0,
                              duration: M3Durations.medium2,
                              curve: M3SpringCurves.expressiveDecel,
                            );
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.keyboard_arrow_up_rounded,
                                size: 18,
                                color: scheme.onSurface,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                context.l10n.niosgramScrollTop,
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _FeedPostEntry extends ConsumerWidget {
  const _FeedPostEntry({required this.postId});
  final int postId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final post = ref.watch(
      niosgramPostsByIdProvider.select((posts) => posts[postId]),
    );
    return post == null
        ? const SizedBox.shrink()
        : PostCard(key: ValueKey<int>(postId), post: post);
  }
}

// ── Load more trigger ─────────────────────────────────────────────────
class _LoadMoreTrigger extends StatefulWidget {
  const _LoadMoreTrigger({required this.onVisible});
  final VoidCallback onVisible;

  @override
  State<_LoadMoreTrigger> createState() => _LoadMoreTriggerState();
}

class _LoadMoreTriggerState extends State<_LoadMoreTrigger> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onVisible();
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

// ── Material 3 Expressive Activity & Notifications Bell ────────────────
class _NotificationsBell extends ConsumerWidget {
  const _NotificationsBell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int count = ref.watch(notificationsProvider).unreadCount;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        IconButton.filledTonal(
          style: IconButton.styleFrom(
            backgroundColor: count > 0
                ? scheme.primaryContainer
                : scheme.surfaceContainerHigh,
            foregroundColor: count > 0
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          ),
          icon: Icon(
            count > 0
                ? Icons.notifications_active_rounded
                : Icons.notifications_outlined,
            size: 20,
          ),
          tooltip: context.l10n.notificationsTitle,
          onPressed: () {
            if (ref.read(uiSettingsProvider).haptics) HapticService.tap();
            _showNotificationsSheet(context, ref);
          },
        ),
        Positioned(
          right: 6,
          top: 6,
          // The badge must not swallow taps meant for the bell.
          child: IgnorePointer(
            child: M3AnimatedBadge(
              count: count,
              label: count > 99 ? '99+' : null,
              backgroundColor: scheme.error,
              textColor: scheme.onError,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              minSize: 16,
              duration: M3Durations.spatialFast,
              textStyle: TextStyle(
                color: scheme.onError,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                height: 1.0,
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showNotificationsSheet(BuildContext context, WidgetRef ref) {
    showNotificationCenter(context);
  }
}

// One editor handles text, media, and polls, including restored drafts.
class _CompactQuickCreateBar extends ConsumerWidget {
  const _CompactQuickCreateBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final scheme = Theme.of(context).colorScheme;
    final name =
        auth.profile?.displayName ??
        auth.session?.displayName ??
        context.l10n.profileGuestName;
    return Material(
      key: const ValueKey('collapsed_quick_bar'),
      color: scheme.surfaceContainer,
      shape: AppRadii.superellipse(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: AppRadii.superellipse(24),
        onTap: () {
          if (ref.read(uiSettingsProvider).haptics) HapticService.tap();
          pushAppRoute<void>(
            context,
            '/niosgram/create',
            fallback: (_) => const CreatePostScreen(),
          );
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Row(
            children: <Widget>[
              PulseAvatar(
                name: name,
                avatarUrl: auth.profile?.avatarUrl,
                radius: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  context.l10n.postHint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: context.l10n.postAttachMedia,
                child: Material(
                  color: scheme.surfaceContainerHighest,
                  shape: AppRadii.superellipse(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      if (ref.read(uiSettingsProvider).haptics) {
                        HapticService.tap();
                      }
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              const CreatePostScreen(autoPickMedia: true),
                        ),
                      );
                    },
                    child: SizedBox.square(
                      dimension: 48,
                      child: Center(
                        child: Icon(
                          Icons.photo_library_outlined,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.primaryContainer,
                  shape: AppRadii.superellipse(12),
                ),
                child: SizedBox.square(
                  dimension: 38,
                  child: Center(
                    child: Icon(
                      Icons.edit_note_rounded,
                      size: 20,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
