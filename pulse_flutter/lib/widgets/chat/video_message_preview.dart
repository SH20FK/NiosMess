import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:universal_io/io.dart';
import 'package:video_player/video_player.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/media/animated_media_controller_pool.dart';
import 'package:pulse_flutter/core/media/media_playback_source.dart';
import 'package:pulse_flutter/core/media/media_playback_visibility.dart';
import 'package:pulse_flutter/core/network/ws_media_fetcher.dart';
import 'package:pulse_flutter/core/performance/adaptive_performance_provider.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/core/utils/file_type_detector.dart';
import 'package:pulse_flutter/models/settings/auto_download.dart';
import 'package:pulse_flutter/providers/connectivity_provider.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/widgets/media/media_hero.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

/// A muted first frame, with the same viewport/decoder budget as other media.
/// No extracted frames or file keys are written into a shared thumbnail cache.
class VideoMessagePreview extends ConsumerStatefulWidget {
  const VideoMessagePreview({
    required this.url,
    this.fileKey,
    this.mimeType,
    this.duration,
    this.name,
    this.heroTag,
    this.borderRadius = 16.0,
    this.onOpen,
    this.onLongPress,
    super.key,
  });
  final String url;
  final String? fileKey, mimeType, name;

  /// Hero tag shared with the full-screen viewer so the first frame flies
  /// instead of the video appearing out of nowhere.
  final String? heroTag;
  final int? duration;
  final double borderRadius;
  final VoidCallback? onOpen, onLongPress;
  @override
  ConsumerState<VideoMessagePreview> createState() =>
      _VideoMessagePreviewState();
}

class _PreviewLease {
  VideoPlayerController? controller;
  MediaPlaybackSource? source;

  Future<void> close() async {
    final player = controller;
    final media = source;
    controller = null;
    source = null;
    try {
      await player?.dispose();
    } finally {
      await media?.close();
    }
  }
}

class _VideoMessagePreviewState extends ConsumerState<VideoMessagePreview> {
  _PreviewLease? _lease;
  StreamSubscription<(String, bool)>? _availabilitySub;
  ProviderSubscription<AdaptivePerformanceState>? _perfSub;
  ProviderSubscription<bool>? _autoDownloadSub;
  bool _visible = false,
      _attempted = false,
      _loading = false,
      _failed = false,
      _unavailable = false,
      _disposing = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _unavailable = WsMediaFetcher.isMediaKnownUnavailable(widget.url);
    AnimatedMediaControllerPool.instance.addListener(_onPoolOrPerfChanged);
    _perfSub = ref.listenManual(adaptivePerformanceProvider, (prev, next) {
      if (prev?.tier != next.tier) _onPoolOrPerfChanged();
    });
    _autoDownloadSub = ref.listenManual(
      autoDownloadAllowedProvider(AutoDownloadMediaType.video),
      (prev, next) {
        if (next && prev != next) _onPoolOrPerfChanged();
      },
    );
    _availabilitySub = WsMediaFetcher.availabilityChanges.listen((event) {
      if (!mounted || event.$1 != WsMediaFetcher.mediaIdentity(widget.url)) {
        return;
      }
      final bool isMissing =
          !event.$2 && WsMediaFetcher.isMediaKnownUnavailable(widget.url);
      if (event.$2 && (_unavailable || _failed)) {
        setState(() {
          _unavailable = false;
          _failed = false;
        });
      } else if (isMissing && !_unavailable) {
        setState(() {
          _unavailable = true;
          _loading = false;
        });
      }
    });
  }

  void _onPoolOrPerfChanged() {
    if (!mounted ||
        !_visible ||
        _attempted ||
        _unavailable ||
        AnimatedMediaControllerPool.instance.isFastScrolling) {
      return;
    }
    unawaited(_load());
  }

  void _visibility(bool visible) {
    _visible = visible;
    if (!visible) {
      _generation++;
      _attempted = false;
      final lease = _lease;
      if (lease != null) {
        unawaited(AnimatedMediaControllerPool.instance.release(lease));
      }
    } else {
      unawaited(_load());
    }
  }

  Future<void> _release(_PreviewLease lease) async {
    if (identical(_lease, lease)) {
      _lease = null;
      _loading = false;
      if (mounted && !_disposing) setState(() {});
    }
    await lease.close();
  }

  Future<void> _load() async {
    final pool = AnimatedMediaControllerPool.instance;
    if (!mounted ||
        !_visible ||
        _attempted ||
        _unavailable ||
        pool.isFastScrolling ||
        !ref.read(autoDownloadAllowedProvider(AutoDownloadMediaType.video))) {
      return;
    }
    _attempted = true;
    if (_failed && mounted) {
      setState(() => _failed = false);
    } else {
      _failed = false;
    }
    final generation = _generation;
    final lease = _PreviewLease();
    _lease = lease;
    final tier = ref.read(adaptivePerformanceProvider).tier;
    var granted = false;
    try {
      granted = await pool.acquireInitialization(
        id: lease,
        tier: tier,
        onRelease: () => _release(lease),
      );
      if (!granted) {
        if (identical(_lease, lease)) _lease = null;
        if (pool.isFastScrolling || tier != PerformanceTier.tierC) {
          _attempted = false;
          return;
        }
        // Decoder budget is 0 on weak devices, but we still check retention /
        // warm cache without allocating a VideoPlayerController when allowed.
        if (!widget.url.startsWith('local://') &&
            !widget.url.startsWith('nios-stream://')) {
          await WsMediaFetcher.fetchToLocalFile(
            filePath: widget.url,
            wsClient: ref.read(webSocketClientProvider),
            e2eeFileKey: widget.fileKey == null
                ? null
                : base64Decode(widget.fileKey!),
          );
        }
        return;
      }
      if (!mounted ||
          !_visible ||
          generation != _generation ||
          !identical(_lease, lease)) {
        await pool.release(lease);
        return;
      }
      setState(() => _loading = true);
      final source = await WsMediaFetcher.acquirePlaybackSource(
        filePath: widget.url,
        wsClient: ref.read(webSocketClientProvider),
        e2eeFileKey: widget.fileKey == null
            ? null
            : base64Decode(widget.fileKey!),
        mimeType: widget.mimeType,
      );
      if (!mounted ||
          !_visible ||
          generation != _generation ||
          !identical(_lease, lease)) {
        await source.close();
        await pool.release(lease);
        return;
      }
      lease.source = source;
      final controller = source.uri != null
          ? VideoPlayerController.networkUrl(source.uri!)
          : VideoPlayerController.file(File(source.filePath!));
      lease.controller = controller;
      await controller.initialize().timeout(const Duration(seconds: 12));
      if (!mounted ||
          !_visible ||
          generation != _generation ||
          !identical(_lease, lease)) {
        return;
      }
      await controller.setVolume(0);
      if (mounted && generation == _generation && identical(_lease, lease)) {
        setState(() => _loading = false);
      }
    } catch (e) {
      final bool stillCurrent =
          mounted && generation == _generation && (!granted || identical(_lease, lease));
      final bool isUnavailable = WsMediaFetcher.isUnavailableHttpError(e) ||
          WsMediaFetcher.isMediaKnownUnavailable(widget.url);
      if (granted) {
        await pool.release(lease);
      } else if (identical(_lease, lease)) {
        _lease = null;
      }
      if (stillCurrent && mounted) {
        setState(() {
          _loading = false;
          _failed = !isUnavailable;
          _unavailable = isUnavailable;
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant VideoMessagePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.fileKey != widget.fileKey) {
      _generation++;
      _attempted = false;
      _failed = false;
      _unavailable = WsMediaFetcher.isMediaKnownUnavailable(widget.url);
      final lease = _lease;
      unawaited(() async {
        if (lease != null) {
          await AnimatedMediaControllerPool.instance.release(lease);
        }
        if (mounted && _visible) await _load();
      }());
    }
  }

  @override
  void dispose() {
    _disposing = true;
    _visible = false;
    _generation++;
    AnimatedMediaControllerPool.instance.removeListener(_onPoolOrPerfChanged);
    _perfSub?.close();
    _autoDownloadSub?.close();
    unawaited(_availabilitySub?.cancel());
    final lease = _lease;
    if (lease != null) {
      unawaited(AnimatedMediaControllerPool.instance.release(lease));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final controller = _lease?.controller;
    final ready = controller?.value.isInitialized == true;
    final autoAllowed = ref.watch(
      autoDownloadAllowedProvider(AutoDownloadMediaType.video),
    );
    final duration =
        widget.duration ??
        (ready ? controller!.value.duration.inSeconds : null);
    final bool showUnavailable = !ready && _unavailable;
    final IconData badgeIcon = _failed
        ? Icons.refresh_rounded
        : (!ready && !autoAllowed
            ? Icons.download_rounded
            : Icons.play_arrow_rounded);
    final Color badgeColor = _failed ? scheme.error : scheme.onSurface;
    return MediaPlaybackVisibility(
      onChanged: _visibility,
      child: Semantics(
        label: showUnavailable
            ? context.l10n.chatVideoUnavailable
            : context.l10n.videoPreview,
        button: !showUnavailable,
        child: Tooltip(
          message: showUnavailable
              ? context.l10n.chatVideoUnavailable
              : (widget.name ?? context.l10n.videoPreview),
          child: MediaHero(
            tag: showUnavailable ? null : widget.heroTag,
            child: Material(
              color: scheme.surfaceContainerHigh,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(widget.borderRadius),
              ),
              clipBehavior: widget.borderRadius > 0 ? Clip.antiAlias : Clip.none,
              child: InkWell(
                onTap: showUnavailable ? null : widget.onOpen,
                onLongPress: widget.onLongPress,
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (ready)
                        FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: controller!.value.size.width,
                            height: controller.value.size.height,
                            child: VideoPlayer(controller),
                          ),
                        )
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                scheme.surfaceContainerHighest,
                                scheme.surfaceContainerHigh,
                              ],
                            ),
                          ),
                        ),
                      if (showUnavailable)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                DecoratedBox(
                                  decoration: ShapeDecoration(
                                    color: scheme.surface.withValues(
                                      alpha: 0.90,
                                    ),
                                    shape: RoundedSuperellipseBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: SizedBox.square(
                                    dimension: 44,
                                    child: Icon(
                                      Icons.cloud_off_rounded,
                                      size: 22,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  context.l10n.chatVideoUnavailable,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: textTheme.labelLarge?.copyWith(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  context.l10n.chatMediaRetentionExpired,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Center(
                          child: Material(
                            color: scheme.surface.withValues(alpha: 0.90),
                            shape: const CircleBorder(),
                            child: SizedBox.square(
                              dimension: 54,
                              child: _loading
                                  ? const Padding(
                                      padding: EdgeInsets.all(15),
                                      child: AppLoadingIndicator(size: 24),
                                    )
                                  : Icon(
                                      badgeIcon,
                                      size: _failed || !autoAllowed ? 26 : 32,
                                      color: badgeColor,
                                    ),
                            ),
                          ),
                        ),
                      if (duration != null && duration > 0)
                        Positioned(
                          left: 8,
                          top: 8,
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: scheme.surfaceContainerHigh.withValues(
                                alpha: 0.92,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              child: Text(
                                FileTypeDetector.formatDuration(duration),
                                style: AppTypography.tabular(
                                  textTheme.labelSmall ??
                                      const TextStyle(fontSize: 11),
                                ).copyWith(
                                  color: showUnavailable
                                      ? scheme.onSurfaceVariant
                                      : scheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
