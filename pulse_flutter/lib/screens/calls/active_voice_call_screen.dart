import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/theme/app_surfaces.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/call_design_tokens.dart';
import 'package:pulse_flutter/core/theme/app_colors.dart';
import 'package:pulse_flutter/core/theme/avatar_shape.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/sound/app_sound.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/call_session_provider.dart';
import 'package:pulse_flutter/router/app_router.dart';
import 'package:pulse_flutter/services/calls/call_session_types.dart';
import 'package:pulse_flutter/widgets/calls/call_ambient_mesh.dart';
import 'package:pulse_flutter/widgets/calls/call_audio_ripple.dart';
import 'package:pulse_flutter/widgets/calls/call_control_dock.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

class ActiveVoiceCallScreen extends ConsumerStatefulWidget {
  const ActiveVoiceCallScreen({super.key});

  @override
  ConsumerState<ActiveVoiceCallScreen> createState() =>
      _ActiveVoiceCallScreenState();
}

class _ActiveVoiceCallScreenState extends ConsumerState<ActiveVoiceCallScreen>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  final ValueNotifier<int> _timerNotifier = ValueNotifier<int>(0);
  StreamSubscription<CallSessionData>? _stateSubscription;
  late final AnimationController _rippleController;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: CallTokens.rippleAnimationDuration,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _listenToState());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = !context.reduceMotion &&
        TickerMode.valuesOf(context).enabled;
    if (animate && !_rippleController.isAnimating) {
      _rippleController.repeat();
    } else if (!animate) {
      _rippleController.stop();
      _rippleController.value = 0;
    }
  }

  int _retryCount = 0;
  bool _endedHandled = false;

  // Seed-derived scheme (CAM16) is expensive and this screen rebuilds on every
  // call tick, so it is memoized per seed color.
  Color? _cachedSeed;
  ThemeData? _cachedCallTheme;

  void _listenToState() {
    final session = ref.read(callSessionProvider)?.session;
    if (session == null) {
      if (_retryCount++ < 5) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _listenToState();
        });
      }
      return;
    }

    CallSessionState lastState = session.currentData.state;
    _timerNotifier.value = session.currentData.durationSeconds;
    _stateSubscription = session.stateStream.listen((CallSessionData data) {
      if (!mounted) return;
      if (data.state == CallSessionState.connected &&
          lastState != CallSessionState.connected) {
        ref.read(appSoundProvider).playEvent(SoundEvent.callConnected);
      }
      lastState = data.state;
      if (data.state == CallSessionState.ended) {
        _handleCallEnded(fatalError: data.fatalError);
      }
      // The screen rebuilds from callSessionProvider and the timer is a
      // ValueNotifier, so this setState only doubled the per-tick cost.
      _timerNotifier.value = data.durationSeconds;
    });
  }

  @override
  void dispose() {
    _rippleController.dispose();
    _stateSubscription?.cancel();
    _timerNotifier.dispose();
    super.dispose();
  }

  void _popOrGoHome() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      ref.read(appRouterProvider).go('/main/chats');
    }
  }

  void _exitCallScreen() {
    if (!mounted) return;
    final Route<dynamic>? myRoute = ModalRoute.of(context);
    final NavigatorState rootNav = Navigator.of(context, rootNavigator: true);
    if (myRoute != null && !myRoute.isCurrent && rootNav.canPop()) {
      rootNav.popUntil((Route<dynamic> r) => r == myRoute || r.isFirst);
    }
    if (mounted) _popOrGoHome();
  }

  void _handleCallEnded({String? fatalError}) {
    if (_endedHandled) return;
    _endedHandled = true;
    ref.read(appSoundProvider).playEvent(SoundEvent.callEnded);
    if (fatalError != null && mounted) {
      AppToast.showError(
        context,
        context.l10n.callFailureMessage(fatalError),
      );
    }
    _exitCallScreen();
  }

  Future<void> _endCall() async {
    if (_endedHandled) return;
    _endedHandled = true;
    ref.read(appSoundProvider).playEvent(SoundEvent.callEnded);
    final manager = ref.read(callSessionProvider);
    await manager?.end();
    if (mounted) _exitCallScreen();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final session = ref.watch(callSessionProvider)?.session;
    final ThemeData parentTheme = Theme.of(context);
    final ColorScheme appScheme = parentTheme.colorScheme;
    if (_cachedCallTheme == null || _cachedSeed != appScheme.primary) {
      _cachedSeed = appScheme.primary;
      final ColorScheme scheme = AppSurfaces.neutralize(
        ColorScheme.fromSeed(
          seedColor: appScheme.primary,
          brightness: Brightness.dark,
        ),
      );
      _cachedCallTheme = ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: scheme,
        scaffoldBackgroundColor: CallTokens.darkSurface,
        textTheme: AppTypography.build(scheme),
        extensions: parentTheme.extensions.values,
      );
    }
    final ThemeData callTheme = _cachedCallTheme!;
    final ColorScheme callScheme = callTheme.colorScheme;
    final TextTheme textTheme = callTheme.textTheme;

    if (session == null) {
      return Theme(
        data: callTheme,
        child: const Scaffold(backgroundColor: CallTokens.darkSurface),
      );
    }

    final CallSessionData data = session.currentData;
    final participants = data.remoteParticipants;
    final String participantName = participants.isNotEmpty
        ? participants
            .map((p) => p.audioEnabled ? p.nickname : '${p.nickname} 🔇')
            .join(', ')
        : (data.peerName?.isNotEmpty == true
              ? data.peerName!
              : context.l10n.callsInProgress);

    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final bool isSpeaking = participants.any((p) => p.isSpeaking);

    return Theme(
      data: callTheme,
      child: Scaffold(
      backgroundColor: CallTokens.darkSurface,
      body: CallAmbientMesh(
        scheme: callScheme,
        isSpeaking: isSpeaking,
        isReconnecting: data.state == CallSessionState.reconnecting,
        child: SafeArea(
          child: Column(
            children: <Widget>[
              // ── Top Navigation & Status Bar ──────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: <Widget>[
                    Material(
                      color: CallTokens.darkSurfaceContainerHigh.withValues(
                        alpha: 0.72,
                      ),
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: IconButton(
                        icon: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: callScheme.onSurface,
                          size: 28,
                        ),
                        tooltip: context.l10n.callMinimize,
                        onPressed: () {
                          HapticService.tap();
                          _popOrGoHome();
                        },
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: callScheme.surfaceContainerHigh.withValues(
                          alpha: 0.85,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: callScheme.outlineVariant.withValues(
                            alpha: 0.20,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.lock_rounded,
                            size: 13,
                            color: callScheme.primary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            context.l10n.callProtectedInTransit,
                            style: TextStyle(
                              color: callScheme.onSurface,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ── Central Hero Stage ───────────────────────────────────
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // Avatar with animated breathing ripples
                        CallAudioRipple(
                          animation: _rippleController,
                          scheme: callScheme,
                          isActive:
                              data.state == CallSessionState.inCall ||
                              data.state == CallSessionState.connecting ||
                              data.state == CallSessionState.connected,
                          size: 140,
                          child: Container(
                            width: 140,
                            height: 140,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: participants.any((p) => p.isSpeaking)
                                    ? callScheme.primary
                                    : callScheme.primary.withValues(alpha: 0.35),
                                width: participants.any((p) => p.isSpeaking)
                                    ? 4.0
                                    : 2.5,
                              ),
                            ),
                            child: ClipOval(
                              child: PulseAvatar(
                                name: participantName,
                                avatarUrl: data.peerAvatarUrl,
                                radius: 70,
                                // The speaking ring around it is a circle:
                                // an avatar of another shape would be cut
                                // by the clip and lose its corners.
                                shape: AvatarShape.circle,
                                fallbackColor: callScheme.primaryContainer,
                                textColor: callScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Participant Name
                        Text(
                          participantName,
                          style: textTheme.headlineMedium?.copyWith(
                            color: callScheme.onSurface,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),

                        // Username (if present)
                        if (data.peerUsername != null &&
                            data.peerUsername!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '@${data.peerUsername}',
                            style: textTheme.bodyMedium?.copyWith(
                              color: callScheme.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                        const SizedBox(height: 14),
                        if (data.isHandRaised ||
                            data.localReaction != null ||
                            participants.any(
                              (p) => p.handRaised || p.reaction != null,
                            ))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                if (data.isHandRaised)
                                  Chip(
                                    avatar: const Icon(
                                      Icons.front_hand_rounded,
                                      size: 16,
                                    ),
                                    label: Text(context.l10n.callYouRaisedHand),
                                  ),
                                if (data.localReaction != null)
                                  Chip(label: Text(data.localReaction!)),
                                for (final p in participants) ...[
                                  if (p.handRaised)
                                    Chip(
                                      avatar: const Icon(
                                        Icons.front_hand_rounded,
                                        size: 16,
                                      ),
                                      label: Text(p.nickname),
                                    ),
                                  if (p.reaction != null)
                                    Chip(
                                      label: Text('${p.nickname} ${p.reaction}'),
                                    ),
                                ],
                              ],
                            ),
                          ),

                        // Call Status Pill
                        ValueListenableBuilder<int>(
                          valueListenable: _timerNotifier,
                          builder: (context, seconds, _) {
                            if (data.state == CallSessionState.inCall) {
                              final int m = seconds ~/ 60;
                              final int s = seconds % 60;
                              final timerText =
                                  '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: callScheme.surfaceContainerHigh
                                      .withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: callScheme.outlineVariant.withValues(
                                      alpha: 0.22,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: AppColors.statusOnline,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      timerText,
                                      style: textTheme.labelLarge?.copyWith(
                                        color: callScheme.onSurface,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                        fontFeatures: const <FontFeature>[
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }

                            if (data.state == CallSessionState.reconnecting) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: callScheme.errorContainer.withValues(
                                    alpha: 0.70,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: callScheme.error,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      context.l10n.callReconnecting,
                                      style: TextStyle(
                                        color: callScheme.onErrorContainer,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }

                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: callScheme.surfaceContainerHigh
                                    .withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: callScheme.outlineVariant.withValues(
                                    alpha: 0.22,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  AppLoadingIndicator(
                                    size: 14,
                                    color: callScheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    data.direction == CallDirection.outgoing
                                        ? context.l10n.callCalling
                                        : context.l10n.callConnecting,
                                    style: TextStyle(
                                      color: callScheme.onSurfaceVariant,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),

                        // Verification Emojis (if present)
                        if (data.verificationEmojis.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Tooltip(
                            message: context.l10n.callSecurityCodeDtls,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: callScheme.surfaceContainerHigh
                                    .withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: callScheme.outlineVariant.withValues(
                                    alpha: 0.2,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified_user_rounded,
                                    size: 14,
                                    color: callScheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  ...data.verificationEmojis.map(
                                    (String e) => Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                      child: Text(
                                        e,
                                        style: const TextStyle(fontSize: 16),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],

                        // Listener Notice (if microphone unavailable)
                        if (data.isListener) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: callScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.hearing_rounded,
                                  size: 14,
                                  color: callScheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  context.l10n.callListenerModeNotice,
                                  style: TextStyle(
                                    color: callScheme.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // ── Bottom Control Dock ──────────────────────────────────
              CallControlDock(
                session: session,
                data: data,
                scheme: callScheme,
                onEnd: _endCall,
                onToggleVideo: session.toggleVideo,
              ),
              SizedBox(height: bottomInset > 0 ? 0 : 8),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
