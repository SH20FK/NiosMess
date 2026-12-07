import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show DeviceOrientation, SystemChrome;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/media/media_playback_source.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/network/ws_media_fetcher.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:universal_io/io.dart';
import 'package:video_player/video_player.dart';

/// Full-screen cinematic Material 3 Expressive video player built directly on
/// [VideoPlayerController] (no Chewie chrome):
/// - Defers decoder initialization until after the route's opening frame so
///   Hero / fade-in transitions stay smooth at 60-120 FPS.
/// - Double-tap left / right seeks -10s / +10s with animated burst indicator.
/// - Long-press anywhere activates temporary 2x playback speed (Telegram / YT).
/// - Auto-hides controls after 3.2s while playing and syncs with the viewer's
///   chrome visibility.
class CinematicVideoPlayer extends ConsumerStatefulWidget {
  const CinematicVideoPlayer({
    required this.url,
    this.e2eeFileKey,
    this.isActive = true,
    this.showChrome = true,
    this.onChromeChanged,
    this.onScrubbingChanged,
    this.onShare,
    this.onDownload,
    this.isSaving = false,
    this.extraBottomPadding = 0,
    super.key,
  });

  final String url;
  final Uint8List? e2eeFileKey;
  final bool isActive;
  final bool showChrome;
  final ValueChanged<bool>? onChromeChanged;
  final ValueChanged<bool>? onScrubbingChanged;
  final VoidCallback? onShare;
  final VoidCallback? onDownload;
  final bool isSaving;
  final double extraBottomPadding;

  @override
  ConsumerState<CinematicVideoPlayer> createState() =>
      CinematicVideoPlayerState();
}

class CinematicVideoPlayerState extends ConsumerState<CinematicVideoPlayer> {
  VideoPlayerController? _controller;
  MediaPlaybackSource? _playbackSource;
  bool _initialized = false;
  bool _unavailable = false;
  bool _loadFailed = false;

  bool _isScrubbing = false;
  double _scrubMs = 0;

  bool _isHolding2x = false;
  double _savedSpeedBeforeHold = 1.0;

  bool _isLandscape = false;
  bool _disposed = false;
  Timer? _autoHideTimer;

  // Double-tap seek feedback
  Timer? _seekBadgeTimer;
  int _seekAccumulatedSec = 0;
  bool _seekForward = true;

  void pauseForDismiss() {
    _autoHideTimer?.cancel();
    _controller?.pause();
  }

  @override
  void initState() {
    super.initState();
    // Wait for the first frame of the opening transition before spawning the
    // native video decoder so route push stays jank-free.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_init());
      }
    });
  }

  @override
  void didUpdateWidget(covariant CinematicVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      if (!widget.isActive) {
        _autoHideTimer?.cancel();
        _controller?.pause();
        if (_isLandscape && !kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
          _isLandscape = false;
          unawaited(
            SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
              DeviceOrientation.portraitUp,
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]),
          );
        }
      } else if (_initialized && _controller != null && !kIsWeb) {
        _controller!.play();
        _scheduleAutoHide();
      }
    }
    if (oldWidget.showChrome != widget.showChrome && widget.showChrome) {
      _scheduleAutoHide();
    }
  }

  Future<void> _init() async {
    if (WsMediaFetcher.isMediaKnownUnavailable(widget.url)) {
      if (mounted) {
        setState(() {
          _unavailable = true;
          _initialized = true;
        });
      }
      return;
    }
    try {
      final MediaPlaybackSource source =
          await WsMediaFetcher.acquirePlaybackSource(
            filePath: widget.url,
            wsClient: ref.read(webSocketClientProvider),
            e2eeFileKey: widget.e2eeFileKey,
          );
      if (!mounted || _disposed) {
        await source.close();
        return;
      }
      final VideoPlayerController controller = source.uri != null
          ? VideoPlayerController.networkUrl(source.uri!)
          : VideoPlayerController.file(File(source.filePath!));
      await controller.initialize();
      if (!mounted || _disposed) {
        await controller.dispose();
        await source.close();
        return;
      }
      _playbackSource = source;
      _controller = controller;
      if (widget.isActive && !kIsWeb) {
        await controller.play();
        if (!mounted || _disposed) return;
        _scheduleAutoHide();
      }
      setState(() => _initialized = true);
    } catch (e) {
      if (!mounted) return;
      final bool unavailable =
          WsMediaFetcher.isUnavailableHttpError(e) ||
          WsMediaFetcher.isMediaKnownUnavailable(widget.url);
      setState(() {
        _unavailable = unavailable;
        _loadFailed = !unavailable;
        _initialized = true;
      });
    }
  }

  void _scheduleAutoHide() {
    _autoHideTimer?.cancel();
    final VideoPlayerController? ctrl = _controller;
    if (ctrl == null || !ctrl.value.isPlaying || _isScrubbing || _isHolding2x) {
      return;
    }
    _autoHideTimer = Timer(const Duration(milliseconds: 3200), () {
      if (!mounted) return;
      if (_controller?.value.isPlaying == true &&
          !_isScrubbing &&
          !_isHolding2x) {
        widget.onChromeChanged?.call(false);
      }
    });
  }

  void _togglePlayPause() {
    final VideoPlayerController? ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    HapticService.tap();
    final VideoPlayerValue val = ctrl.value;
    if (val.isPlaying) {
      _autoHideTimer?.cancel();
      unawaited(ctrl.pause());
      widget.onChromeChanged?.call(true);
    } else {
      if (val.duration > Duration.zero && val.position >= val.duration) {
        unawaited(ctrl.seekTo(Duration.zero));
      }
      unawaited(ctrl.play());
      _scheduleAutoHide();
    }
  }

  void _seekRelative(int seconds) {
    final VideoPlayerController? ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final Duration duration = ctrl.value.duration;
    if (duration <= Duration.zero) return;

    final Duration nextPos = Duration(
      milliseconds: (ctrl.value.position.inMilliseconds + seconds * 1000).clamp(
        0,
        duration.inMilliseconds,
      ),
    );
    unawaited(ctrl.seekTo(nextPos));
    HapticService.selection();

    final bool forward = seconds >= 0;
    setState(() {
      if (_seekBadgeTimer?.isActive == true && _seekForward == forward) {
        _seekAccumulatedSec += seconds.abs();
      } else {
        _seekAccumulatedSec = seconds.abs();
      }
      _seekForward = forward;
    });
    _seekBadgeTimer?.cancel();
    _seekBadgeTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) {
        setState(() => _seekAccumulatedSec = 0);
      }
    });
    _scheduleAutoHide();
  }

  void _handleDoubleTapDown(TapDownDetails details, double width) {
    final double ratio = width <= 0 ? 0.5 : details.localPosition.dx / width;
    if (ratio < 0.35) {
      _seekRelative(-10);
    } else if (ratio > 0.65) {
      _seekRelative(10);
    } else {
      _togglePlayPause();
    }
  }

  void _startHold2x() {
    final VideoPlayerController? ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    HapticService.selection();
    _savedSpeedBeforeHold = ctrl.value.playbackSpeed;
    if (!ctrl.value.isPlaying) {
      unawaited(ctrl.play());
    }
    unawaited(ctrl.setPlaybackSpeed(2.0));
    _autoHideTimer?.cancel();
    setState(() => _isHolding2x = true);
  }

  void _endHold2x() {
    if (!_isHolding2x) return;
    final VideoPlayerController? ctrl = _controller;
    if (ctrl != null && ctrl.value.isInitialized) {
      unawaited(ctrl.setPlaybackSpeed(_savedSpeedBeforeHold));
    }
    setState(() => _isHolding2x = false);
    _scheduleAutoHide();
  }

  Future<void> _toggleOrientation() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    HapticService.tap();
    final bool nextLandscape = !_isLandscape;
    setState(() => _isLandscape = nextLandscape);
    if (nextLandscape) {
      await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
    if (!mounted) return;
    _scheduleAutoHide();
  }

  String _formatDuration(Duration duration) {
    final int totalSec = duration.inSeconds.clamp(0, 359999);
    final int hours = totalSec ~/ 3600;
    final int minutes = (totalSec % 3600) ~/ 60;
    final int seconds = totalSec % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatSpeed(double speed) {
    if (speed == speed.roundToDouble()) return '${speed.toInt()}×';
    return '${speed.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '')}×';
  }

  @override
  void dispose() {
    _disposed = true;
    _autoHideTimer?.cancel();
    _seekBadgeTimer?.cancel();
    if (_isLandscape && !kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      unawaited(
        SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
          DeviceOrientation.portraitUp,
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]),
      );
    }
    final VideoPlayerController? controller = _controller;
    final MediaPlaybackSource? source = _playbackSource;
    _controller = null;
    _playbackSource = null;
    if (controller != null || source != null) {
      unawaited(() async {
        await controller?.dispose();
        await source?.close();
      }());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final AppLocalizations l10n = context.l10n;

    if (!_initialized) {
      return const Center(child: AppLoadingIndicator(size: 36));
    }

    if (_unavailable) {
      return _UnavailableVideoCard(scheme: scheme, text: text);
    }

    if (_loadFailed || _controller == null || !_controller!.value.isInitialized) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.videocam_off_rounded,
                size: 44,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                context.l10n.mediaViewerCannotPreview,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (widget.onDownload != null) ...<Widget>[
                const SizedBox(height: 16),
                FilledButton.tonalIcon(
                  onPressed: widget.onDownload,
                  icon: const Icon(Icons.download_rounded),
                  label: Text(context.l10n.mediaViewerDownload),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final VideoPlayerController ctrl = _controller!;
    final bool reduceMotion = context.reduceMotion;
    final bool isMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);

    final double aspectRatio = ctrl.value.aspectRatio > 0
        ? ctrl.value.aspectRatio
        : 16 / 9;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // ── Video Surface (never rebuilt per playback tick) ───────
            Center(
              child: AspectRatio(
                aspectRatio: aspectRatio,
                child: VideoPlayer(ctrl),
              ),
            ),

            // ── Gesture Surface (Tap / Double-Tap ±10s / Hold 2x) ────
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  final bool nextVisible = !widget.showChrome;
                  widget.onChromeChanged?.call(nextVisible);
                  if (nextVisible) _scheduleAutoHide();
                },
                onDoubleTapDown: (TapDownDetails d) =>
                    _handleDoubleTapDown(d, constraints.maxWidth),
                onDoubleTap: () {},
                onLongPressStart: (_) => _startHold2x(),
                onLongPressEnd: (_) => _endHold2x(),
                onLongPressCancel: _endHold2x,
              ),
            ),

            // ── Temporary 2x Speed Pill (YouTube / Telegram style) ───
            Positioned(
              top: MediaQuery.paddingOf(context).top + 64,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  duration: reduceMotion ? Duration.zero : M3Durations.short2,
                  opacity: _isHolding2x ? 1.0 : 0.0,
                  child: Center(
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: scheme.primaryContainer,
                        shape: const StadiumBorder(),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.fast_forward_rounded,
                              size: 16,
                              color: scheme.onPrimaryContainer,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l10n.videoSpeed2x,
                              style: text.labelLarge?.copyWith(
                                color: scheme.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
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

            // ── Double-Tap ±10s Seek Burst Indicator ─────────────────
            if (_seekAccumulatedSec > 0)
              Align(
                alignment: _seekForward
                    ? const Alignment(0.55, 0)
                    : const Alignment(-0.55, 0),
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.88,
                      ),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            _seekForward
                                ? Icons.forward_10_rounded
                                : Icons.replay_10_rounded,
                            size: 30,
                            color: scheme.onSurface,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.videoSeekSeconds(
                              _seekForward ? '+' : '-',
                              _seekAccumulatedSec,
                            ),
                            style: text.labelMedium?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // ── Center Expressive Play / Pause / Buffering Button ────
            Center(
              child: ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: ctrl,
                builder: (BuildContext context, VideoPlayerValue val, _) {
                  final String actionLabel = val.isPlaying
                      ? context.l10n.filePreviewPause
                      : context.l10n.filePreviewPlay;
                  return IgnorePointer(
                    ignoring: !widget.showChrome && !val.isBuffering,
                    child: AnimatedOpacity(
                      duration: reduceMotion
                          ? Duration.zero
                          : M3Durations.short3,
                      curve: M3SpringCurves.expressiveDecel,
                      opacity: (widget.showChrome || val.isBuffering) &&
                              !_isHolding2x
                          ? 1.0
                          : 0.0,
                      child: val.isBuffering
                          ? DecoratedBox(
                              decoration: ShapeDecoration(
                                color: scheme.surfaceContainerHigh.withValues(
                                  alpha: 0.78,
                                ),
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(18),
                                child: AppLoadingIndicator(size: 32),
                              ),
                            )
                          : Semantics(
                              button: true,
                              label: actionLabel,
                              child: Tooltip(
                                message: actionLabel,
                                child: Material(
                                  color: scheme.primaryContainer.withValues(
                                    alpha: 0.92,
                                  ),
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.circular(26),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: _togglePlayPause,
                                    child: SizedBox.square(
                                      dimension: 68,
                                      child: Center(
                                        child: AnimatedSwitcher(
                                          duration: reduceMotion
                                              ? Duration.zero
                                              : M3Durations.short2,
                                          child: Icon(
                                            val.isPlaying
                                                ? Icons.pause_rounded
                                                : Icons.play_arrow_rounded,
                                            key: ValueKey<bool>(val.isPlaying),
                                            size: 36,
                                            color: scheme.onPrimaryContainer,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                  );
                },
              ),
            ),

            // ── Bottom Cinematic Scrim + Controls Bar ────────────────
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                ignoring: !widget.showChrome || _isHolding2x,
                child: AnimatedOpacity(
                  duration: reduceMotion ? Duration.zero : M3Durations.short3,
                  curve: M3SpringCurves.expressiveDecel,
                  opacity: (widget.showChrome && !_isHolding2x) ? 1.0 : 0.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: <Color>[
                          scheme.scrim.withValues(alpha: 0.88),
                          scheme.scrim.withValues(alpha: 0.45),
                          scheme.scrim.withValues(alpha: 0.0),
                        ],
                        stops: const <double>[0.0, 0.62, 1.0],
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          24,
                          16,
                          10 + widget.extraBottomPadding,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 640),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                // Timeline scrubber + tabular timecodes
                                ValueListenableBuilder<VideoPlayerValue>(
                                  valueListenable: ctrl,
                                  builder: (
                                    BuildContext context,
                                    VideoPlayerValue val,
                                    _,
                                  ) {
                                    final double maxMs = val
                                        .duration
                                        .inMilliseconds
                                        .toDouble();
                                    final double posMs = (_isScrubbing
                                            ? _scrubMs
                                            : val.position.inMilliseconds
                                                  .toDouble())
                                        .clamp(0.0, maxMs > 0 ? maxMs : 1.0);
                                    final Duration displayPos = Duration(
                                      milliseconds: posMs.round(),
                                    );
                                    return Row(
                                      children: <Widget>[
                                        Text(
                                          _formatDuration(displayPos),
                                          style: text.labelSmall?.copyWith(
                                            color: scheme.onSurface,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: const <FontFeature>[
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          child: SliderTheme(
                                            data: SliderTheme.of(context)
                                                .copyWith(
                                                  trackHeight: 4,
                                                  thumbShape:
                                                      const RoundSliderThumbShape(
                                                        enabledThumbRadius: 7,
                                                      ),
                                                  overlayShape:
                                                      const RoundSliderOverlayShape(
                                                        overlayRadius: 16,
                                                      ),
                                                  activeTrackColor:
                                                      scheme.primary,
                                                  inactiveTrackColor: scheme
                                                      .onSurface
                                                      .withValues(alpha: 0.24),
                                                  thumbColor: scheme.primary,
                                                ),
                                            child: Semantics(
                                              label: context
                                                  .l10n
                                                  .mediaPlaybackPosition,
                                              child: Slider(
                                                value: posMs,
                                                max: maxMs > 0 ? maxMs : 1.0,
                                                onChangeStart: (double v) {
                                                  _autoHideTimer?.cancel();
                                                  setState(() {
                                                    _isScrubbing = true;
                                                    _scrubMs = v;
                                                  });
                                                  widget.onScrubbingChanged
                                                      ?.call(true);
                                                },
                                                onChanged: maxMs > 0
                                                    ? (double v) {
                                                        setState(
                                                          () => _scrubMs = v,
                                                        );
                                                        unawaited(
                                                          ctrl.seekTo(
                                                            Duration(
                                                              milliseconds:
                                                                  v.round(),
                                                            ),
                                                          ),
                                                        );
                                                      }
                                                    : null,
                                                onChangeEnd: (double v) {
                                                  setState(() {
                                                    _isScrubbing = false;
                                                    _scrubMs = v;
                                                  });
                                                  widget.onScrubbingChanged
                                                      ?.call(false);
                                                  _scheduleAutoHide();
                                                },
                                              ),
                                            ),
                                          ),
                                        ),
                                        Text(
                                          _formatDuration(val.duration),
                                          style: text.labelSmall?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: const <FontFeature>[
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 6),
                                // Expressive tonal action pill bar
                                LayoutBuilder(
                                  builder: (
                                    BuildContext context,
                                    BoxConstraints barConstraints,
                                  ) {
                                    return SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          minWidth: barConstraints.maxWidth,
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: <Widget>[
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                ValueListenableBuilder<
                                                  VideoPlayerValue
                                                >(
                                                  valueListenable: ctrl,
                                                  builder: (
                                                    BuildContext _,
                                                    VideoPlayerValue val,
                                                    _,
                                                  ) => _PlayerPillButton(
                                                    icon: val.volume == 0
                                                        ? Icons
                                                              .volume_off_rounded
                                                        : Icons
                                                              .volume_up_rounded,
                                                    tooltip: val.volume == 0
                                                        ? context
                                                              .l10n
                                                              .mediaUnmute
                                                        : context
                                                              .l10n
                                                              .mediaMute,
                                                    active: val.volume == 0,
                                                    onTap: () {
                                                      HapticService.tap();
                                                      unawaited(
                                                        ctrl.setVolume(
                                                          val.volume == 0
                                                              ? 1.0
                                                              : 0.0,
                                                        ),
                                                      );
                                                      _scheduleAutoHide();
                                                    },
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                MenuAnchor(
                                                  onClose: _scheduleAutoHide,
                                                  menuChildren: <Widget>[
                                                    for (final double rate
                                                        in const <double>[
                                                          0.5,
                                                          0.75,
                                                          1.0,
                                                          1.25,
                                                          1.5,
                                                          2.0,
                                                        ])
                                                      MenuItemButton(
                                                        leadingIcon: Icon(
                                                          ctrl.value.playbackSpeed ==
                                                                  rate
                                                              ? Icons
                                                                    .check_rounded
                                                              : Icons
                                                                    .speed_rounded,
                                                          size: 18,
                                                        ),
                                                        onPressed: () {
                                                          HapticService.selection();
                                                          unawaited(
                                                            ctrl.setPlaybackSpeed(
                                                              rate,
                                                            ),
                                                          );
                                                          _scheduleAutoHide();
                                                        },
                                                        child: Text(
                                                          _formatSpeed(rate),
                                                        ),
                                                      ),
                                                  ],
                                                  builder: (
                                                    BuildContext _,
                                                    MenuController menu,
                                                    Widget? _,
                                                  ) => ValueListenableBuilder<
                                                    VideoPlayerValue
                                                  >(
                                                    valueListenable: ctrl,
                                                    builder: (
                                                      BuildContext _,
                                                      VideoPlayerValue val,
                                                      _,
                                                    ) => _PlayerPillButton(
                                                      label: _formatSpeed(
                                                        val.playbackSpeed,
                                                      ),
                                                      tooltip: context
                                                          .l10n
                                                          .mediaPlaybackSpeed,
                                                      active:
                                                          val.playbackSpeed !=
                                                          1.0,
                                                      onTap: () {
                                                        _autoHideTimer
                                                            ?.cancel();
                                                        if (menu.isOpen) {
                                                          menu.close();
                                                        } else {
                                                          menu.open();
                                                        }
                                                      },
                                                    ),
                                                  ),
                                                ),
                                                if (isMobile) ...<Widget>[
                                                  const SizedBox(width: 8),
                                                  _PlayerPillButton(
                                                    icon: _isLandscape
                                                        ? Icons
                                                              .screen_lock_portrait_rounded
                                                        : Icons
                                                              .screen_rotation_rounded,
                                                    tooltip: l10n
                                                        .videoRotateScreenTooltip,
                                                    active: _isLandscape,
                                                    onTap: _toggleOrientation,
                                                  ),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(width: 12),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                if (widget.onShare != null &&
                                                    !kIsWeb) ...<Widget>[
                                                  _PlayerPillButton(
                                                    icon: Icons.share_rounded,
                                                    tooltip:
                                                        MaterialLocalizations.of(
                                                          context,
                                                        ).shareButtonLabel,
                                                    onTap: widget.onShare!,
                                                  ),
                                                  const SizedBox(width: 8),
                                                ],
                                                if (widget.onDownload != null)
                                                  _PlayerPillButton(
                                                    icon:
                                                        Icons.download_rounded,
                                                    tooltip: context
                                                        .l10n
                                                        .mediaViewerDownload,
                                                    loading: widget.isSaving,
                                                    onTap: widget.onDownload!,
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PlayerPillButton extends StatelessWidget {
  const _PlayerPillButton({
    required this.tooltip,
    required this.onTap,
    this.icon,
    this.label,
    this.active = false,
    this.loading = false,
  });

  final IconData? icon;
  final String? label;
  final String tooltip;
  final bool active;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color bg = active
        ? scheme.primaryContainer
        : scheme.surfaceContainerHigh.withValues(alpha: 0.78);
    final Color fg = active ? scheme.onPrimaryContainer : scheme.onSurface;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: loading ? null : onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: label != null ? 14 : 10,
                vertical: 8,
              ),
              child: Center(
                child: loading
                    ? const AppLoadingIndicator(size: 18)
                    : label != null
                    ? Text(
                        label!,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: fg,
                              fontWeight: FontWeight.w700,
                            ),
                      )
                    : Icon(icon, size: 20, color: fg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UnavailableVideoCard extends StatelessWidget {
  const _UnavailableVideoCard({required this.scheme, required this.text});

  final ColorScheme scheme;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: scheme.surfaceContainerHigh,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: scheme.surfaceContainerHighest,
                    shape: AppRadii.superellipse(18),
                  ),
                  child: SizedBox.square(
                    dimension: 56,
                    child: Icon(
                      Icons.cloud_off_rounded,
                      size: 28,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  context.l10n.chatVideoUnavailable,
                  textAlign: TextAlign.center,
                  style: text.titleMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.l10n.chatMediaRetentionExpired,
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
