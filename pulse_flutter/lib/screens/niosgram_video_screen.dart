import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/motion/nios_dismissible.dart';
import 'package:pulse_flutter/core/network/api_constants.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/widgets/media/m3_video_controls.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

/// Opens one feed video on a dark cinema stage only after the user chooses it.
/// Supports vertical swipe-to-dismiss, double-tap ±10s seek, and hold-for-2x
/// speed while keeping explicit tap-to-play semantics.
class NiosgramVideoScreen extends ConsumerStatefulWidget {
  const NiosgramVideoScreen({required this.url, super.key});
  final String url;

  @override
  ConsumerState<NiosgramVideoScreen> createState() =>
      _NiosgramVideoScreenState();
}

class _NiosgramVideoScreenState extends ConsumerState<NiosgramVideoScreen> {
  VideoPlayerController? _controller;
  bool _failed = false;
  int _generation = 0;

  bool _isHolding2x = false;
  bool _isScrubbing = false;
  double _savedSpeed = 1.0;

  Timer? _seekBadgeTimer;
  int _seekAccumulatedSec = 0;
  bool _seekForward = true;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      authProvider.select((s) => (s.session?.userId, s.session?.accessToken)),
      (before, after) {
        if (before == after) return;
        _generation++;
        final VideoPlayerController? controller = _controller;
        _controller = null;
        if (controller != null) unawaited(controller.dispose());
        if (mounted) setState(() => _failed = true);
      },
    );
    unawaited(_initialize());
  }

  @override
  void didUpdateWidget(covariant NiosgramVideoScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _generation++;
      final VideoPlayerController? oldController = _controller;
      _controller = null;
      if (oldController != null) unawaited(oldController.dispose());
      _failed = false;
      _isHolding2x = false;
      _isScrubbing = false;
      _seekAccumulatedSec = 0;
      unawaited(_initialize());
    }
  }

  Future<void> _initialize() async {
    final int generation = ++_generation;
    final String resolved = ApiConstants.resolve(widget.url);
    final Uri? uri = Uri.tryParse(resolved);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    // Feed media is public; a decoder may follow redirects, so it must never
    // receive the account bearer token for these URLs.
    final VideoPlayerController controller = VideoPlayerController.networkUrl(
      uri,
    );
    _controller = controller;
    controller.addListener(() {
      if (mounted &&
          generation == _generation &&
          controller.value.hasError &&
          !_failed) {
        setState(() => _failed = true);
      }
    });
    try {
      await controller.initialize();
      if (!mounted || generation != _generation) return;
      setState(() {});
    } catch (_) {
      if (mounted && generation == _generation) setState(() => _failed = true);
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
      if (mounted) setState(() => _seekAccumulatedSec = 0);
    });
  }

  void _startHold2x() {
    final VideoPlayerController? ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    HapticService.selection();
    _savedSpeed = ctrl.value.playbackSpeed;
    if (!ctrl.value.isPlaying) {
      unawaited(ctrl.play());
    }
    unawaited(ctrl.setPlaybackSpeed(2.0));
    setState(() => _isHolding2x = true);
  }

  void _endHold2x() {
    if (!_isHolding2x) return;
    final VideoPlayerController? ctrl = _controller;
    if (ctrl != null && ctrl.value.isInitialized) {
      unawaited(ctrl.setPlaybackSpeed(_savedSpeed));
    }
    setState(() => _isHolding2x = false);
  }

  @override
  void dispose() {
    _generation++;
    _seekBadgeTimer?.cancel();
    final VideoPlayerController? controller = _controller;
    _controller = null;
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData parentTheme = Theme.of(context);
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: parentTheme.colorScheme.primary,
      brightness: Brightness.dark,
    );
    final ThemeData cinemaTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: parentTheme.textTheme.bodyMedium?.fontFamily,
    );
    final TextTheme text = cinemaTheme.textTheme;
    final VideoPlayerController? controller = _controller;
    final double safeAspectRatio =
        controller != null &&
            controller.value.isInitialized &&
            controller.value.aspectRatio.isFinite &&
            controller.value.aspectRatio > 0
        ? controller.value.aspectRatio
        : (16 / 9);

    return Theme(
      data: cinemaTheme,
      child: NiosDismissible(
        ref: ref,
        enabled: !_isHolding2x && !_isScrubbing,
        direction: NiosDismissDirection.vertical,
        onDismissStart: () => _controller?.pause(),
        onDismissed: () {
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        },
        builder: (BuildContext _, Widget transformedBody, double progress) {
          final double scrimAlpha = (1.0 - progress.abs() * 1.15).clamp(
            0.0,
            1.0,
          );
          final SystemUiOverlayStyle lightOverlay =
              SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
          );
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: lightOverlay,
            child: Scaffold(
              backgroundColor: scheme.scrim.withValues(alpha: 0.96 * scrimAlpha),
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                scrolledUnderElevation: 0,
                foregroundColor: scheme.onSurface,
                systemOverlayStyle: lightOverlay,
                title: Text(context.l10n.niosgramVideoTitle),
              ),
              body: transformedBody,
            ),
          );
        },
        child: Center(
          child: _failed
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.surfaceContainerHigh,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.videocam_off_rounded,
                            size: 40,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            context.l10n.niosgramVideoUnavailable,
                            textAlign: TextAlign.center,
                            style: text.bodyMedium?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.tonal(
                            onPressed: () async {
                              final Uri? uri = Uri.tryParse(
                                ApiConstants.resolve(widget.url),
                              );
                              if (uri != null &&
                                  (uri.scheme == 'https' ||
                                      uri.scheme == 'http') &&
                                  uri.host.isNotEmpty &&
                                  uri.userInfo.isEmpty) {
                                try {
                                  if (await launchUrl(
                                    uri,
                                    mode: LaunchMode.externalApplication,
                                  )) {
                                    return;
                                  }
                                } catch (_) {}
                              }
                              if (context.mounted) {
                                AppToast.showError(
                                  context,
                                  context.l10n.niosgramVideoUnavailable,
                                );
                              }
                            },
                            child: Text(context.l10n.niosgramOpenVideoExternal),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : controller == null || !controller.value.isInitialized
              ? const AppLoadingIndicator(size: 36)
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Flexible(
                        child: Stack(
                          alignment: Alignment.center,
                          children: <Widget>[
                            AspectRatio(
                              aspectRatio: safeAspectRatio,
                              child: LayoutBuilder(
                                builder: (
                                  BuildContext _,
                                  BoxConstraints videoConstraints,
                                ) => GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onDoubleTapDown: (TapDownDetails d) {
                                    final double boxWidth =
                                        videoConstraints.maxWidth;
                                    final double ratio = boxWidth <= 0
                                        ? 0.5
                                        : d.localPosition.dx / boxWidth;
                                    if (ratio < 0.4) {
                                      _seekRelative(-10);
                                    } else if (ratio > 0.6) {
                                      _seekRelative(10);
                                    }
                                  },
                                  onDoubleTap: () {},
                                  onLongPressStart: (_) => _startHold2x(),
                                  onLongPressEnd: (_) => _endHold2x(),
                                  onLongPressCancel: _endHold2x,
                                  child: VideoPlayer(controller),
                                ),
                              ),
                            ),
                            if (_isHolding2x)
                              Positioned(
                                top: 12,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: ShapeDecoration(
                                      color: scheme.primaryContainer,
                                      shape: const StadiumBorder(),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 6,
                                      ),
                                      child: Text(
                                        context.l10n.videoSpeed2x,
                                        style: text.labelMedium?.copyWith(
                                          color: scheme.onPrimaryContainer,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Align(
                              alignment: _seekForward
                                  ? const Alignment(0.55, 0)
                                  : const Alignment(-0.55, 0),
                              child: IgnorePointer(
                                child: AnimatedOpacity(
                                  duration: context.reduceMotion
                                      ? Duration.zero
                                      : M3Durations.short2,
                                  opacity: _seekAccumulatedSec > 0 ? 1.0 : 0.0,
                                  child: DecoratedBox(
                                    decoration: ShapeDecoration(
                                      color: scheme.surfaceContainerHighest
                                          .withValues(alpha: 0.88),
                                      shape: RoundedSuperellipseBorder(
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 10,
                                      ),
                                      child: Text(
                                        context.l10n.videoSeekSeconds(
                                          _seekForward ? '+' : '-',
                                          _seekAccumulatedSec,
                                        ),
                                        style: text.labelLarge?.copyWith(
                                          color: scheme.onSurface,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                          child: Listener(
                            onPointerDown: (_) {
                              if (!_isScrubbing) {
                                setState(() => _isScrubbing = true);
                              }
                            },
                            onPointerUp: (_) {
                              if (_isScrubbing) {
                                setState(() => _isScrubbing = false);
                              }
                            },
                            onPointerCancel: (_) {
                              if (_isScrubbing) {
                                setState(() => _isScrubbing = false);
                              }
                            },
                            child: M3VideoPlaybackBar(
                              controller: controller,
                            ),
                          ),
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
