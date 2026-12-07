import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/providers/notification_preferences_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/call_design_tokens.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/services/push_notification_service.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:pulse_flutter/core/sound/app_sound.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/call_incoming_provider.dart';
import 'package:pulse_flutter/providers/call_session_provider.dart';
import 'package:pulse_flutter/repositories/call_repository.dart';
import 'package:pulse_flutter/router/app_router.dart';
import 'package:pulse_flutter/services/calls/call_starter.dart';
import 'package:pulse_flutter/widgets/common/touch_container.dart';

/// Material 3 Expressive heads-up incoming call overlay banner.
class IncomingCallOverlay extends ConsumerStatefulWidget {
  const IncomingCallOverlay({super.key});

  @override
  ConsumerState<IncomingCallOverlay> createState() =>
      _IncomingCallOverlayState();
}

class _IncomingCallOverlayState extends ConsumerState<IncomingCallOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _slideController;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  // Pulsing animated tonal ring around avatar
  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;
  late final Animation<double> _pulseOpacity;

  IncomingCallData? _lastIncoming;
  bool _reducedMotion = false;
  bool _tickerEnabled = false;
  bool _dismissing = false;
  bool _accepting = false;
  bool _initialSynced = false;
  int _transitionGeneration = 0;
  late final SoundService _sound;
  late final ProviderSubscription<IncomingCallData?> _incomingSubscription;

  @override
  void initState() {
    super.initState();
    _sound = ref.read(appSoundProvider);

    _slideController = AnimationController(
      vsync: this,
      duration: CallTokens.incomingOverlayAnimationDuration,
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, -1.2), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _slideController,
            curve: CallTokens.incomingOverlayCurve,
          ),
        );
    _fadeAnimation = CurvedAnimation(
      parent: _slideController,
      curve: M3SpringCurves.expressiveStandard,
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    _pulseScale = Tween<double>(begin: 1.0, end: 1.45).animate(
      CurvedAnimation(parent: _pulseController, curve: M3SpringCurves.expressiveDecel),
    );
    _pulseOpacity = Tween<double>(
      begin: 0.45,
      end: 0.0,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: M3SpringCurves.expressiveDecel,
    ));
    ref.listenManual(notificationPreferencesProvider, (_, next) {
      if (next.value?.sound == false) unawaited(_sound.stopLoop());
    });
    _incomingSubscription = ref.listenManual(
      incomingCallProvider,
      (_, incoming) => _onIncomingChanged(incoming),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = context.reduceMotion;
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    if (!_initialSynced) {
      _initialSynced = true;
      final IncomingCallData? initial = ref.read(incomingCallProvider);
      if (initial != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _onIncomingChanged(initial);
        });
      }
    }
    if (_reducedMotion) {
      if (_dismissing) {
        _transitionGeneration++;
        _lastIncoming = null;
        _dismissing = false;
      }
      _slideController.value = _lastIncoming == null ? 0 : 1;
    }
    _syncPulse();
  }

  void _syncPulse() {
    final animate = !_reducedMotion && _tickerEnabled &&
        _lastIncoming != null && !_dismissing;
    if (animate && !_pulseController.isAnimating) {
      _pulseController.repeat();
    } else if (!animate) {
      _pulseController.stop();
      _pulseController.value = 0;
    }
  }

  void _onIncomingChanged(IncomingCallData? incoming) {
    if (incoming != null) {
      final bool startRinging = _lastIncoming == null || _dismissing;
      _transitionGeneration++;
      _dismissing = false;
      _accepting = false;
      setState(() => _lastIncoming = incoming);
      _syncPulse();
      if (startRinging) {
        if (_reducedMotion) {
          _slideController.value = 1;
        } else {
          _slideController.forward();
        }
        if (ref.read(uiSettingsProvider).haptics) HapticService.notification();
        unawaited(_startNotificationRingtone(incoming));
      }
    } else if (_lastIncoming != null) {
      final int generation = ++_transitionGeneration;
      _dismissing = true;
      _syncPulse();
      unawaited(_sound.stopLoop());
      if (_reducedMotion) {
        _slideController.value = 0;
        setState(() => _lastIncoming = null);
      } else {
        _slideController.reverse().then((_) {
          if (mounted && generation == _transitionGeneration) {
            setState(() => _lastIncoming = null);
          }
        });
      }
    }
  }

  Future<void> _startNotificationRingtone(IncomingCallData incoming) async {
    final options = await ref.read(notificationPreferencesProvider.future);
    if (!mounted ||
        _lastIncoming?.roomId != incoming.roomId ||
        !options.sound) {
      return;
    }
    // Native call notifications already own the ringtone when OS permission is
    // granted. Web/desktop and denied-permission foreground calls use app audio.
    final nativeSound =
        !kIsWeb &&
        PushNotificationService.supportsPush &&
        await PushNotificationService.isPermissionGranted();
    if (!mounted ||
        _lastIncoming?.roomId != incoming.roomId ||
        nativeSound ||
        ref.read(notificationPreferencesProvider).value?.sound == false ||
        !PushNotificationService.isForeground) {
      return;
    }
    await _sound.startNotificationLoop(SoundEvent.callIncoming);
  }

  @override
  void dispose() {
    _incomingSubscription.close();
    _slideController.dispose();
    _pulseController.dispose();
    unawaited(_sound.stopLoop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = _lastIncoming;
    if (data == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final safeTop = MediaQuery.paddingOf(context).top;

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(top: safeTop + 10, left: 16, right: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SlideTransition(
            position: _slideAnimation,
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.surfaceContainerHigh,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(28),
                    side: BorderSide(
                      color: scheme.primary.withValues(alpha: 0.24),
                      width: 1.0,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: GestureDetector(
                    onVerticalDragEnd: (details) {
                      if (_accepting) return;
                      final v = details.primaryVelocity ?? 0;
                      if (v > 120) _acceptCall(context, ref, data);
                      if (v < -120) _declineCall(data);
                    },
                    child: Row(
                      children: [
                        // Pulsing Icon in M3 Shape
                        _PulsingCallIcon(
                          isVideo: data.isVideo,
                          pulseScale: _pulseScale,
                          pulseOpacity: _pulseOpacity,
                          scheme: scheme,
                        ),
                        const SizedBox(width: 14),

                        // Name + Subtitle
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                data.initiatorName,
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.1,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                data.isVideo
                                    ? context.l10n.callIncomingVideo
                                    : context.l10n.callIncomingVoice,
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant.withValues(
                                    alpha: 0.8,
                                  ),
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),

                        // Decline Button (M3 ErrorContainer)
                        Tooltip(
                          message: context.l10n.callEnd,
                          child: Semantics(
                            button: true,
                            label: context.l10n.callEnd,
                            child: TouchContainer(
                              scaleDown: 0.90,
                              enableHaptics: false,
                              onTap: () {
                                if (_accepting) return;
                                _declineCall(data);
                              },
                              child: Container(
                                width: CallTokens.incomingButtonSize,
                                height: CallTokens.incomingButtonSize,
                                decoration: BoxDecoration(
                                  color: scheme.errorContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.call_end_rounded,
                                    color: scheme.onErrorContainer,
                                    size: 24,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),

                        // Accept Button (M3 Primary)
                        Tooltip(
                          message: context.l10n.callJoin,
                          child: Semantics(
                            button: true,
                            label: context.l10n.callJoin,
                            child: TouchContainer(
                              scaleDown: 0.90,
                              enableHaptics: false,
                              onTap: () {
                                if (_accepting) return;
                                _acceptCall(context, ref, data);
                              },
                              child: Container(
                                width: CallTokens.incomingButtonSize,
                                height: CallTokens.incomingButtonSize,
                                decoration: BoxDecoration(
                                  color: scheme.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: _accepting
                                      ? AppLoadingIndicator(
                                          size: 22,
                                          color: scheme.onPrimary,
                                        )
                                      : Icon(
                                          data.isVideo
                                              ? Icons.videocam_rounded
                                              : Icons.phone_rounded,
                                          color: scheme.onPrimary,
                                          size: 24,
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
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _declineCall(IncomingCallData incoming) {
    HapticService.tap();
    ref.read(incomingCallProvider.notifier).set(null);
    unawaited(PushNotificationService.cancelCallNotification());
    unawaited(
      ref
          .read(callRepositoryProvider)
          .decline(
            chatId: incoming.chatId,
            roomId: incoming.roomId,
            messageId: incoming.callId,
          )
          .catchError((Object e) {
            debugPrint('[IncomingCallOverlay] decline signal failed: $e');
          }),
    );
  }

  Future<void> _acceptCall(
    BuildContext context,
    WidgetRef ref,
    IncomingCallData incoming,
  ) async {
    if (_accepting) return;
    final router = ref.read(appRouterProvider);
    HapticService.confirm();

    final isAlreadyInCall = ref.read(callSessionProvider)?.isActive ?? false;
    if (isAlreadyInCall) {
      if (context.mounted) {
        AppToast.showError(context, context.l10n.callAlreadyInCall);
      }
      return;
    }

    // Keep the overlay up in a connecting state until the session actually
    // starts; the user must never stare at a silent chat list wondering
    // whether the tap landed.
    setState(() => _accepting = true);
    try {
      await startIncomingCall(
        ref: ref,
        chatId: incoming.chatId,
        callId: incoming.callId,
        roomId: incoming.roomId,
        isVideo: incoming.isVideo,
        peerName: incoming.initiatorName,
      );

      ref.read(incomingCallProvider.notifier).set(null);
      unawaited(PushNotificationService.cancelCallNotification());
      router.push('/call/${incoming.callId}');
    } on CallStartException catch (e) {
      if (mounted) setState(() => _accepting = false);
      if (context.mounted) {
        AppToast.showError(
          context,
          e.failure == CallStartFailure.permissions
              ? context.l10n.chatCallPermissionRequired
              : context.l10n.chatCallFailed(e),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _accepting = false);
      final errorContext = context.mounted
          ? context
          : AppRouter.navigatorKey.currentContext;
      if (errorContext != null && errorContext.mounted) {
        AppToast.showError(
          errorContext,
          errorContext.l10n.callFailureMessage('connection_failed'),
        );
      }
    }
  }
}

// ── Pulsing Icon ─────────────────────────────────────────────────────────────

class _PulsingCallIcon extends StatelessWidget {
  const _PulsingCallIcon({
    required this.isVideo,
    required this.pulseScale,
    required this.pulseOpacity,
    required this.scheme,
  });

  final bool isVideo;
  final Animation<double> pulseScale;
  final Animation<double> pulseOpacity;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        // The pulse ring grows past the 48 dp box.
        clipBehavior: Clip.none,
        children: [
          ScaleTransition(
            scale: pulseScale,
            child: FadeTransition(
              opacity: pulseOpacity,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primary.withValues(alpha: 0.30),
                ),
              ),
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.primaryContainer,
            ),
            child: Center(
              child: Icon(
                isVideo ? Icons.videocam_rounded : Icons.phone_rounded,
                color: scheme.onPrimaryContainer,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
