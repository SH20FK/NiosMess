import 'dart:async';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/services/permission_service.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Maximum recording duration for circle video (60 seconds).
const int _kMaxRecordSeconds = 60;

/// Why the live camera preview is not available.
///
/// A denied permission is fixed in system settings, while a busy camera is
/// fixed by closing the app that holds it. Both keep the screen open with a
/// localized explanation and a retry action instead of popping the route.
enum _RecorderFailure { permission, unavailable }

class CircleVideoRecorderScreen extends ConsumerStatefulWidget {
  const CircleVideoRecorderScreen({this.autoStart = false, super.key});

  /// If true, recording starts automatically after camera initializes.
  final bool autoStart;

  @override
  ConsumerState<CircleVideoRecorderScreen> createState() =>
      _CircleVideoRecorderScreenState();
}

class _CircleVideoRecorderScreenState
    extends ConsumerState<CircleVideoRecorderScreen>
    with TickerProviderStateMixin {
  static const String _kCameraLensPrefKey = 'circle_video_preferred_lens';

  CameraController? _controller;
  List<CameraDescription> _availableCameras = <CameraDescription>[];
  CameraLensDirection _currentLensDirection = CameraLensDirection.front;
  bool _isSwitchingCamera = false;
  bool _isRecording = false;
  bool _initialized = false;
  bool _initInFlight = false;
  _RecorderFailure? _failure;
  Timer? _recordingTimer;
  int _elapsedSec = 0;
  bool _motionAllowed = false;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;
  late AnimationController _progressController;
  late AnimationController _scrimController;
  late Animation<double> _scrimAnim;
  late AnimationController _flipController;
  late Animation<double> _flipAnim;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.06).animate(
      CurvedAnimation(
        parent: _pulseController,
        curve: M3SpringCurves.expressiveStandard,
      ),
    );

    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: _kMaxRecordSeconds),
    );

    _scrimController = AnimationController(
      vsync: this,
      duration: M3Durations.medium3,
    );
    _scrimAnim = CurvedAnimation(
      parent: _scrimController,
      curve: M3SpringCurves.expressiveDecel,
    );

    _flipController = AnimationController(
      vsync: this,
      duration: M3Durations.medium2,
    );
    _flipAnim = CurvedAnimation(
      parent: _flipController,
      curve: M3SpringCurves.expressiveStandard,
    );

    _initCamera();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motionAllowed =
        !context.reduceMotion && TickerMode.valuesOf(context).enabled;
    _syncPulse();
  }

  void _syncPulse() {
    if (_isRecording && _motionAllowed) {
      if (!_pulseController.isAnimating) _pulseController.repeat(reverse: true);
    } else {
      _pulseController.stop();
      _pulseController.value = 0;
    }
  }

  Future<void> _initCamera() async {
    if (_initInFlight) return;
    _initInFlight = true;

    if (mounted) {
      setState(() {
        _failure = null;
        _initialized = false;
      });
      _scrimController.forward();
    }

    try {
      if (!await _ensureCameraPermissions()) {
        _showFailure(_RecorderFailure.permission);
        return;
      }
      if (!mounted) return;

      final List<CameraDescription> cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        _showFailure(_RecorderFailure.unavailable);
        return;
      }
      _availableCameras = cameras;

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? savedLens = prefs.getString(_kCameraLensPrefKey);
      final CameraLensDirection targetDirection = savedLens == 'back'
          ? CameraLensDirection.back
          : CameraLensDirection.front;

      final CameraDescription defaultCam = _availableCameras.firstWhere(
        (CameraDescription c) => c.lensDirection == targetDirection,
        orElse: () => _availableCameras.firstWhere(
          (CameraDescription c) => c.lensDirection == CameraLensDirection.front,
          orElse: () => _availableCameras.first,
        ),
      );

      _currentLensDirection = defaultCam.lensDirection;

      // A retry replaces whatever the previous attempt left behind.
      final CameraController? previous = _controller;
      _controller = null;
      await previous?.dispose();
      if (!mounted) return;

      final CameraController controller = CameraController(
        defaultCam,
        ResolutionPreset.high,
        enableAudio: true,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      _controller = controller;

      await controller.initialize();
      if (!mounted) {
        // The screen went away during init: release the camera instead of
        // leaving a live controller behind.
        unawaited(controller.dispose());
        _controller = null;
        return;
      }

      setState(() => _initialized = true);
      _scrimController.forward();

      if (widget.autoStart) {
        // Small delay for smooth animation before auto-start
        Future<void>.delayed(const Duration(milliseconds: 350), () {
          if (mounted && !_isRecording) _startRecording();
        });
      }
    } on CameraException catch (e) {
      debugPrint(
        '[CircleVideoRecorder] Camera init failed: ${e.code} ${e.description}',
      );
      _showFailure(
        _isCameraPermissionCode(e.code)
            ? _RecorderFailure.permission
            : _RecorderFailure.unavailable,
      );
    } catch (e) {
      debugPrint('[CircleVideoRecorder] Camera init failed: $e');
      _showFailure(_RecorderFailure.unavailable);
    } finally {
      _initInFlight = false;
    }
  }

  /// Asks for the runtime permissions the circle recorder needs.
  ///
  /// Desktop systems gate camera and microphone in their own settings instead
  /// of a runtime prompt, so asking there would report a denial the user
  /// cannot grant from the app; the camera error path covers that case.
  Future<bool> _ensureCameraPermissions() async {
    if (kIsWeb) return true;
    final TargetPlatform platform = defaultTargetPlatform;
    final bool hasRuntimePrompt =
        platform == TargetPlatform.android ||
        platform == TargetPlatform.iOS ||
        platform == TargetPlatform.macOS;
    if (!hasRuntimePrompt) return true;

    try {
      // A video message carries sound, so both camera and microphone are
      // required. The service opens app settings after a permanent denial.
      return await PermissionService().requestCallPermissions(video: true);
    } catch (e) {
      debugPrint('[CircleVideoRecorder] Permission request failed: $e');
      return false;
    }
  }

  static bool _isCameraPermissionCode(String code) {
    final String lower = code.toLowerCase();
    return lower.contains('accessdenied') || lower.contains('accessrestricted');
  }

  void _showFailure(_RecorderFailure failure) {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    _pulseController.stop();
    _pulseController.value = 0;
    _progressController.stop();
    _progressController.value = 0;
    _elapsedSec = 0;

    final CameraController? controller = _controller;
    _controller = null;
    unawaited(controller?.dispose());

    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _initialized = false;
      _failure = failure;
    });
    _scrimController.forward();
  }

  Future<void> _startRecording() async {
    if (_controller == null || !_controller!.value.isInitialized) return;

    try {
      await _controller!.startVideoRecording();
      if (mounted && ref.read(uiSettingsProvider).haptics) {
        HapticService.tap();
      }
      if (mounted) {
        setState(() => _isRecording = true);
        _elapsedSec = 0;
        _syncPulse();
        _progressController.forward();
        _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) {
            setState(() => _elapsedSec++);
            if (_elapsedSec >= _kMaxRecordSeconds) {
              _stopRecording();
            }
          }
        });
      }
    } catch (e) {
      // The camera refused to record (audio in use, camera revoked): say so
      // instead of leaving the idle button looking like a dead tap.
      debugPrint('[CircleVideoRecorder] Start recording failed: $e');
      _recordingTimer?.cancel();
      _recordingTimer = null;
      _progressController.stop();
      _progressController.value = 0;
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _elapsedSec = 0;
      });
      _syncPulse();
      AppToast.showError(context, context.l10n.mediaCircleRecordFailed);
    }
  }

  Future<void> _stopRecording() async {
    if (!_isRecording || _controller == null) return;
    _recordingTimer?.cancel();
    _pulseController.stop();
    _pulseController.reset();
    _progressController.stop();

    try {
      if (mounted && ref.read(uiSettingsProvider).haptics) {
        HapticService.confirm();
      }
      final XFile video = await _controller!.stopVideoRecording();
      if (mounted) {
        Navigator.of(context).pop(video.path);
      }
    } catch (e) {
      // Never close with a null result here: that hides the lost recording
      // behind a screen the user thinks saved it.
      debugPrint('[CircleVideoRecorder] Stop recording failed: $e');
      _progressController.value = 0;
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _elapsedSec = 0;
      });
      _syncPulse();
      AppToast.showError(context, context.l10n.mediaCircleVideoSaveFailed);
    }
  }

  Future<void> _switchCamera() async {
    if (_controller == null || _isSwitchingCamera) return;
    if (_availableCameras.length < 2) {
      try {
        _availableCameras = await availableCameras();
      } catch (_) {}
      if (_availableCameras.length < 2) return;
    }

    if (mounted && ref.read(uiSettingsProvider).haptics) {
      HapticService.tap();
    }
    _flipController.forward(from: 0.0);

    final CameraDescription current = _controller!.description;
    final CameraDescription next = _availableCameras.firstWhere(
      (CameraDescription c) => c.lensDirection != current.lensDirection,
      orElse: () => _availableCameras.firstWhere(
        (CameraDescription c) => c != current,
        orElse: () => current,
      ),
    );
    if (next == current) return;

    setState(() => _isSwitchingCamera = true);

    try {
      // A live switch keeps the surface and the audio track; a full
      // re-initialization is the fallback.
      try {
        await _controller!.setDescription(next);
        _currentLensDirection = next.lensDirection;
      } catch (e) {
        debugPrint('[CircleVideoRecorder] Camera2 live switch fallback: $e');
        await _reinitializeController(next);
      }

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kCameraLensPrefKey,
        _currentLensDirection == CameraLensDirection.back ? 'back' : 'front',
      );
    } catch (e) {
      debugPrint('[CircleVideoRecorder] Camera switch error: $e');
    } finally {
      if (mounted) {
        setState(() => _isSwitchingCamera = false);
      }
    }
  }

  Future<void> _reinitializeController(CameraDescription description) async {
    final bool wasRecording = _controller?.value.isRecordingVideo ?? false;
    await _controller?.dispose();
    _controller = CameraController(
      description,
      ResolutionPreset.high,
      enableAudio: true,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    await _controller!.initialize();
    _currentLensDirection = description.lensDirection;
    if (wasRecording && mounted) {
      try {
        await _controller!.startVideoRecording();
      } catch (_) {}
    }
  }

  void _cancelAndPop() {
    if (mounted && ref.read(uiSettingsProvider).haptics) {
      HapticService.destructive();
    }
    if (_isRecording) {
      _recordingTimer?.cancel();
      _pulseController.stop();
      _progressController.stop();
      _controller?.stopVideoRecording().catchError((_) => XFile(''));
    }
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _pulseController.dispose();
    _progressController.dispose();
    _scrimController.dispose();
    _flipController.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _RecorderFailure? failure = _failure;
    if (failure != null) {
      return _RecorderFailureView(
        failure: failure,
        scrim: _scrimAnim,
        onRetry: _initCamera,
        onClose: _cancelAndPop,
      );
    }

    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final media = MediaQuery.of(context);
    final double circleSize = math.min(
      360.0,
      math.min(
        (media.size.width - 48).clamp(120.0, 360.0),
        (media.size.height - media.padding.vertical - 200).clamp(120.0, 360.0),
      ),
    );

    final String formatted =
        '${(_elapsedSec ~/ 60).toString().padLeft(2, '0')}:${(_elapsedSec % 60).toString().padLeft(2, '0')}';

    final double previewW;
    final double previewH;
    if (_initialized &&
        _controller != null &&
        _controller!.value.isInitialized) {
      final Size pSize = _controller!.value.previewSize!;
      // On mobile camera preview is usually reported landscape (width > height)
      if (pSize.width > pSize.height) {
        previewW = pSize.height;
        previewH = pSize.width;
      } else {
        previewW = pSize.width;
        previewH = pSize.height;
      }
    } else {
      previewW = circleSize;
      previewH = circleSize;
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SizedBox.expand(
        child: FadeTransition(
          opacity: _scrimAnim,
          child: Container(
            width: double.infinity,
            height: double.infinity,
            color: scheme.surface,
            child: Stack(
              fit: StackFit.expand,
              alignment: Alignment.center,
              children: <Widget>[
                // ── Camera circle with progress ring (True Screen Center) ──
                Center(
                  child: SizedBox(
                    width: circleSize + 16,
                    height: circleSize + 16,
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        // Circular progress indicator
                        if (_isRecording)
                          AnimatedBuilder(
                            animation: _progressController,
                            builder: (BuildContext context, Widget? child) {
                              return CustomPaint(
                                size: Size(circleSize + 16, circleSize + 16),
                                painter: _CircleProgressPainter(
                                  progress: _progressController.value,
                                  strokeWidth: 4.5,
                                  activeColor: scheme.error,
                                  trackColor: scheme.onSurface.withValues(
                                    alpha: 0.20,
                                  ),
                                ),
                              );
                            },
                          )
                        else
                          // Idle ring
                          Container(
                            width: circleSize + 10,
                            height: circleSize + 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: scheme.onSurface.withValues(alpha: 0.25),
                                width: 3.0,
                              ),
                            ),
                          ),

                        // Camera preview clipped strictly into circle with double-tap flip
                        GestureDetector(
                          onDoubleTap: _switchCamera,
                          child: ClipOval(
                            child: SizedBox(
                              width: circleSize,
                              height: circleSize,
                              child: AnimatedBuilder(
                                animation: _flipAnim,
                                builder: (BuildContext context, Widget? child) {
                                  final double value = _flipAnim.value;
                                  final double angle = value * math.pi;
                                  final bool isHalfway = value > 0.5;
                                  return Transform(
                                    transform: Matrix4.identity()
                                      ..setEntry(3, 2, 0.0015)
                                      ..rotateY(angle),
                                    alignment: Alignment.center,
                                    child: Transform(
                                      transform: Matrix4.identity()
                                        ..rotateY(isHalfway ? math.pi : 0.0),
                                      alignment: Alignment.center,
                                      child: child,
                                    ),
                                  );
                                },
                                child:
                                    _initialized &&
                                        _controller != null &&
                                        _controller!.value.isInitialized
                                    ? FittedBox(
                                        fit: BoxFit.cover,
                                        child: SizedBox(
                                          width: previewW,
                                          height: previewH,
                                          child: CameraPreview(_controller!),
                                        ),
                                      )
                                    : Container(
                                        color: scheme.surfaceContainerHighest,
                                        child: Center(
                                          child: AppLoadingIndicator(
                                            color: scheme.onSurface,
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
                ),

                // ── Top bar (Screen Top with SafeArea) ──
                Positioned(
                  top: MediaQuery.of(context).padding.top + 16,
                  left: 16,
                  right: 16,
                  child: Row(
                    children: <Widget>[
                      // Close button
                      _CircleButton(
                        icon: Icons.close_rounded,
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).closeButtonTooltip,
                        onTap: _cancelAndPop,
                        scheme: scheme,
                      ),
                      const SizedBox(width: 8),
                      // Timer badge or Camera Lens indicator badge
                      Expanded(
                        child: Center(
                          child: _isRecording
                              ? AnimatedBuilder(
                                  animation: _pulseAnim,
                                  builder:
                                      (BuildContext context, Widget? child) {
                                        return Transform.scale(
                                          scale: _pulseAnim.value,
                                          child: child,
                                        );
                                      },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.errorContainer,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: scheme.error,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            formatted,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.labelLarge?.copyWith(
                                              color: scheme.onErrorContainer,
                                              fontWeight: FontWeight.w600,
                                              fontFeatures: const <FontFeature>[
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              :
                                // Lens indicator badge (Front / Rear)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        _currentLensDirection ==
                                                CameraLensDirection.front
                                            ? Icons.face_rounded
                                            : Icons.photo_camera_back_rounded,
                                        size: 16,
                                        color: scheme.onSurface.withValues(
                                          alpha: 0.85,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          _currentLensDirection ==
                                                  CameraLensDirection.front
                                              ? context.l10n.mediaFrontCamera
                                              : context.l10n.mediaRearCamera,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.labelMedium
                                              ?.copyWith(
                                                color: scheme.onSurface
                                                    .withValues(alpha: 0.85),
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Symmetrical spacer to balance the close button on the left
                      const SizedBox(width: 48, height: 48),
                    ],
                  ),
                ),

                // ── Bottom controls (Screen Bottom with SafeArea) ──
                // Hidden until the preview is live: a record button that does
                // nothing while the camera initializes reads as broken.
                if (_initialized)
                  Positioned(
                    bottom: MediaQuery.of(context).padding.bottom + 32,
                    left: 0,
                    right: 0,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // Controls row: [SizedBox spacer, Record/Stop button, Flip button]
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 48),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              // Left spacer to symmetrically balance right flip button
                              const SizedBox(width: 48, height: 48),

                              // Record / Stop button
                              Tooltip(
                                message: _isRecording
                                    ? context.l10n.mediaRecordStop
                                    : context.l10n.mediaRecordStart,
                                child: Semantics(
                                  button: true,
                                  label: _isRecording
                                      ? context.l10n.mediaRecordStop
                                      : context.l10n.mediaRecordStart,
                                  child: GestureDetector(
                                    onTap: _isRecording
                                        ? _stopRecording
                                        : _startRecording,
                                    child: SizedBox(
                                      width: 80,
                                      height: 80,
                                      child: AnimatedBuilder(
                                        animation: _pulseAnim,
                                        builder: (context, child) =>
                                            Transform.scale(
                                              scale: _isRecording
                                                  ? _pulseAnim.value
                                                  : 1,
                                              child: child,
                                            ),
                                        child: AnimatedContainer(
                                          duration: context.reduceMotion
                                              ? Duration.zero
                                              : M3Durations.short3,
                                          curve: M3SpringCurves.expressiveDecel,
                                          decoration: BoxDecoration(
                                            color: _isRecording
                                                ? scheme.errorContainer
                                                : scheme.primaryContainer,
                                            borderRadius: BorderRadius.circular(
                                              _isRecording ? 26 : 40,
                                            ),
                                          ),
                                          child: Center(
                                            child: AnimatedContainer(
                                              duration: context.reduceMotion
                                                  ? Duration.zero
                                                  : M3Durations.short3,
                                              curve: M3SpringCurves
                                                  .expressiveDecel,
                                              width: _isRecording ? 26 : 36,
                                              height: _isRecording ? 26 : 36,
                                              decoration: BoxDecoration(
                                                color: _isRecording
                                                    ? scheme.error
                                                    : scheme.primary,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      _isRecording ? 7 : 18,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              // Flip camera button right next to user's thumb
                              _CircleButton(
                                icon: Icons.cameraswitch_rounded,
                                tooltip: context.l10n.mediaViewerFlipCamera,
                                onTap: _switchCamera,
                                scheme: scheme,
                                size: 48,
                                iconSize: 24,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Hint text
                        Text(
                          _isRecording
                              ? context.l10n.mediaViewerRecording
                              : context.l10n.mediaRecordStart,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurface.withValues(alpha: 0.70),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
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

// ── Failure view: localized reason + retry, never a silent pop ──
class _RecorderFailureView extends StatelessWidget {
  const _RecorderFailureView({
    required this.failure,
    required this.scrim,
    required this.onRetry,
    required this.onClose,
  });

  final _RecorderFailure failure;
  final Animation<double> scrim;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool permission = failure == _RecorderFailure.permission;
    final String title = permission
        ? context.l10n.mediaCircleCameraPermissionTitle
        : context.l10n.mediaCircleCameraUnavailableTitle;
    final String body = permission
        ? context.l10n.mediaCircleCameraPermissionBody
        : context.l10n.mediaCircleCameraUnavailableBody;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FadeTransition(
        opacity: scrim,
        child: Container(
          width: double.infinity,
          height: double.infinity,
          color: scheme.surface,
          child: SafeArea(
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          return SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(24, 96, 24, 40),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: math.max(
                                  0.0,
                                  constraints.maxHeight - 136,
                                ),
                              ),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 420,
                                  ),
                                  child: Container(
                                    key: const ValueKey<String>(
                                      'circle_recorder_failure',
                                    ),
                                    padding: const EdgeInsets.fromLTRB(
                                      24,
                                      28,
                                      24,
                                      24,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.surfaceContainerHigh,
                                      borderRadius: BorderRadius.circular(28),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Container(
                                          width: 56,
                                          height: 56,
                                          decoration: BoxDecoration(
                                            color: scheme.errorContainer,
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                          ),
                                          child: Icon(
                                            permission
                                                ? Icons.no_photography_rounded
                                                : Icons.videocam_off_rounded,
                                            size: 28,
                                            color: scheme.onErrorContainer,
                                          ),
                                        ),
                                        const SizedBox(height: 18),
                                        Text(
                                          title,
                                          textAlign: TextAlign.center,
                                          style: textTheme.titleMedium
                                              ?.copyWith(
                                                color: scheme.onSurface,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          body,
                                          textAlign: TextAlign.center,
                                          style: textTheme.bodyMedium?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(height: 20),
                                        FilledButton.icon(
                                          key: const ValueKey<String>(
                                            'circle_recorder_retry',
                                          ),
                                          onPressed: onRetry,
                                          icon: const Icon(
                                            Icons.refresh_rounded,
                                            size: 18,
                                          ),
                                          label: Text(
                                            context.l10n.mediaCircleCameraRetry,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 16,
                  child: _CircleButton(
                    icon: Icons.close_rounded,
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    onTap: onClose,
                    scheme: scheme,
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

// ── Circular translucent icon button ──
class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.onTap,
    required this.scheme,
    this.tooltip,
    this.size = 48,
    this.iconSize = 24,
  });

  final IconData icon;
  final VoidCallback onTap;
  final ColorScheme scheme;
  final String? tooltip;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    Widget button = Material(
      color: scheme.surfaceContainerHigh,
      shape: const CircleBorder(),
      clipBehavior: Clip.none,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Icon(icon, color: scheme.onSurface, size: iconSize),
          ),
        ),
      ),
    );

    if (tooltip != null) {
      button = Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

// ── Circular progress ring painter ──
class _CircleProgressPainter extends CustomPainter {
  _CircleProgressPainter({
    required this.progress,
    required this.strokeWidth,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final double strokeWidth;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (size.width - strokeWidth) / 2;

    // Track
    final Paint trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    // Active arc
    if (progress > 0) {
      final Paint activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2, // Start from top
        2 * math.pi * progress,
        false,
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(_CircleProgressPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor;
}
