import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/call_design_tokens.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/navigation/direct_chat_navigator.dart';
import 'package:pulse_flutter/core/network/api_exception.dart';
import 'package:pulse_flutter/core/utils/app_error_formatter.dart';
import 'package:pulse_flutter/core/theme/app_surfaces.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/core/theme/avatar_shape.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/chat_actions_models.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/repositories/chat_repository.dart';
import 'package:pulse_flutter/services/calls/call_starter.dart';
import 'package:pulse_flutter/widgets/calls/call_ambient_mesh.dart';
import 'package:pulse_flutter/widgets/calls/call_audio_ripple.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

/// Arguments for launching the outgoing call screen.
class OutgoingCallArgs {
  const OutgoingCallArgs({
    required this.username,
    this.displayName = '',
    this.avatarUrl,
    this.chatId,
    this.isVideo = false,
  });

  final String username;
  final String displayName;
  final String? avatarUrl;
  final int? chatId;
  final bool isVideo;
}

/// Outgoing call screen rendered immediately in connecting state without
/// full-screen interstitial loading screens.
class OutgoingCallScreen extends ConsumerStatefulWidget {
  const OutgoingCallScreen({
    required this.args,
    super.key,
  });

  final OutgoingCallArgs args;

  @override
  ConsumerState<OutgoingCallScreen> createState() => _OutgoingCallScreenState();
}

class _OutgoingCallScreenState extends ConsumerState<OutgoingCallScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rippleController;
  bool _cancelled = false;
  bool _isListenerNotice = false;
  String? _errorMessage;

  Color? _cachedSeed;
  ThemeData? _cachedCallTheme;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: CallTokens.rippleAnimationDuration,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _startCallFlow();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool animate =
        !context.reduceMotion && TickerMode.valuesOf(context).enabled;
    if (animate && !_rippleController.isAnimating) {
      _rippleController.repeat();
    } else if (!animate) {
      _rippleController.stop();
      _rippleController.value = 0;
    }
  }

  @override
  void dispose() {
    _rippleController.dispose();
    super.dispose();
  }

  Future<void> _startCallFlow() async {
    final String targetUsername = widget.args.username.trim().toLowerCase();

    // 1. Resolve chatId (server validates whether a bot supports calls).
    int? resolvedChatId = widget.args.chatId;
    if (resolvedChatId == null || resolvedChatId <= 0) {
      final List<ApiChatSummary> chats =
          ref.read(chatsProvider).value ?? const <ApiChatSummary>[];
      // Prefer the regular direct chat over a secret one for calls.
      resolvedChatId = findDirectChatWithUser(chats, targetUsername)?.id;
    }

    if (resolvedChatId == null || resolvedChatId <= 0) {
      try {
        final DirectChatOpenResult? res = await ref
            .read(chatRepositoryProvider)
            .openDirectChat(username: widget.args.username);
        if (_cancelled || !mounted) return;
        if (res != null && res.chatId > 0) {
          resolvedChatId = res.chatId;
          unawaited(ref.read(chatsProvider.notifier).refresh());
        }
      } catch (e) {
        if (_cancelled || !mounted) return;
        setState(() {
          _errorMessage = _formatCallError(context, e);
        });
        return;
      }
    }

    if (resolvedChatId == null || resolvedChatId <= 0) {
      if (!mounted || _cancelled) return;
      setState(() {
        _errorMessage = context.l10n.callRedirectFailed;
      });
      return;
    }

    // 3. Initiate outgoing call (permissions requested in call_starter per ЗВН-4)
    try {
      final String peerName = widget.args.displayName.isNotEmpty
          ? widget.args.displayName
          : widget.args.username;

      final int callId = await startOutgoingCall(
        ref: ref,
        chatId: resolvedChatId,
        isVideo: widget.args.isVideo,
        peerName: peerName,
        peerAvatarUrl: widget.args.avatarUrl,
        peerUsername: widget.args.username,
        onPermissionResult: (bool isListener) {
          if (mounted && isListener) {
            setState(() {
              _isListenerNotice = true;
            });
          }
        },
      );

      if (_cancelled || !mounted) return;

      // Navigate to active call, replacing outgoing screen in the stack so 'back'
      // returns cleanly to the originating screen (e.g. profile).
      context.pushReplacement('/call/$callId');
    } on CallStartException catch (e) {
      if (_cancelled || !mounted) return;
      if (e.failure == CallStartFailure.cancelled) { _cancelAndPop(); return; }
      setState(() {
        if (e.failure == CallStartFailure.botForbidden) {
          _errorMessage = context.l10n.callsBotForbidden;
        } else if (e.failure == CallStartFailure.permissions) {
          _errorMessage = context.l10n.chatCallPermissionRequired;
        } else {
          _errorMessage = context.l10n.callRedirectFailed;
        }
      });
    } catch (e) {
      if (_cancelled || !mounted) return;
      setState(() {
        _errorMessage = _formatCallError(context, e);
      });
    }
  }

  String _formatCallError(BuildContext context, Object error) {
    if (error is ApiException) {
      final String lower = error.message.trim().toLowerCase();
      if (lower.contains('does not accept calls') ||
          lower.contains('calls_restricted')) {
        return context.l10n.chatCallsRestrictedByUser;
      }
      return AppErrorFormatter.format(
        error,
        fallbackTitle: context.l10n.callRedirectFailed,
        l10n: context.l10n,
      ).title;
    }
    return context.l10n.callRedirectFailed;
  }

  void _retryCallFlow() {
    HapticService.tap();
    setState(() {
      _cancelled = false;
      _errorMessage = null;
      _isListenerNotice = false;
    });
    unawaited(_startCallFlow());
  }

  void _cancelAndPop() {
    _cancelled = true;
    HapticService.tap();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/main/chats');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData parentTheme = Theme.of(context);
    final ColorScheme appScheme = parentTheme.colorScheme;
    if (_cachedCallTheme == null || _cachedSeed != appScheme.primary) {
      _cachedSeed = appScheme.primary;
      final ColorScheme darkScheme = AppSurfaces.neutralize(
        ColorScheme.fromSeed(
          seedColor: appScheme.primary,
          brightness: Brightness.dark,
        ),
      );
      _cachedCallTheme = ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: darkScheme,
        scaffoldBackgroundColor: CallTokens.darkSurface,
        textTheme: AppTypography.build(darkScheme),
        extensions: parentTheme.extensions.values,
      );
    }
    final ThemeData callTheme = _cachedCallTheme!;
    final ColorScheme scheme = callTheme.colorScheme;
    final TextTheme textTheme = callTheme.textTheme;

    final String displayName = widget.args.displayName.isNotEmpty
        ? widget.args.displayName
        : widget.args.username;

    return Theme(
      data: callTheme,
      child: Scaffold(
        backgroundColor: CallTokens.darkSurface,
        body: CallAmbientMesh(
          scheme: scheme,
          isReconnecting: _errorMessage != null,
          child: SafeArea(
            child: Column(
              children: <Widget>[
                // ── Top Bar ─────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Material(
                      color: CallTokens.darkSurfaceContainerHigh.withValues(
                        alpha: 0.72,
                      ),
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: IconButton(
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).backButtonTooltip,
                        icon: Icon(
                          Icons.arrow_back_rounded,
                          color: scheme.onSurface,
                          size: 24,
                        ),
                        onPressed: _cancelAndPop,
                      ),
                    ),
                  ),
                ),

                // ── Central User Information (Scrollable on short/1.8x) ─
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          CallAudioRipple(
                            animation: _rippleController,
                            scheme: scheme,
                            isActive: _errorMessage == null,
                            size: 132,
                            child: Container(
                              width: 132,
                              height: 132,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: scheme.primary.withValues(alpha: 0.4),
                                  width: 2.5,
                                ),
                              ),
                              child: ClipOval(
                                child: PulseAvatar(
                                  name: displayName,
                                  avatarUrl: widget.args.avatarUrl,
                                  radius: 66,
                                  shape: AvatarShape.circle,
                                  fallbackColor: scheme.primaryContainer,
                                  textColor: scheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            displayName,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.headlineSmall?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (widget.args.username.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              '@${widget.args.username}',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),

                          // Call type indicator pill
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(
                                CallTokens.pillBorderRadius,
                              ),
                              border: Border.all(
                                color: scheme.outlineVariant.withValues(
                                  alpha: 0.2,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  widget.args.isVideo
                                      ? Icons.videocam_rounded
                                      : Icons.phone_rounded,
                                  size: 16,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    widget.args.isVideo
                                        ? context.l10n.callIncomingVideo
                                        : context.l10n.callIncomingVoice,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelMedium?.copyWith(
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Status / Error
                          if (_errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.errorContainer,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.error_outline_rounded,
                                    size: 20,
                                    color: scheme.onErrorContainer,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      _errorMessage!,
                                      textAlign: TextAlign.center,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: scheme.onErrorContainer,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.tonalIcon(
                              onPressed: _retryCallFlow,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(context.l10n.commonRetry),
                            ),
                          ] else ...[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                AppLoadingIndicator(
                                  size: 18,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 12),
                                Flexible(
                                  child: Text(
                                    context.l10n.callsConnecting,
                                    style: textTheme.bodyLarge?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_isListenerNotice) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.hearing_rounded,
                                      size: 16,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        context.l10n.callListenerModeNotice,
                                        textAlign: TextAlign.center,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

                // ── Bottom Action Dock ──────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  child: Center(
                    child: Tooltip(
                      message: context.l10n.callEnd,
                      child: Semantics(
                        button: true,
                        label: context.l10n.callEnd,
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(
                            CallTokens.meetEndButtonHeight / 2,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(
                              CallTokens.meetEndButtonHeight / 2,
                            ),
                            onTap: _cancelAndPop,
                            child: Container(
                              width: CallTokens.meetEndButtonWidth,
                              height: CallTokens.meetEndButtonHeight,
                              decoration: BoxDecoration(
                                color: scheme.error,
                                borderRadius: BorderRadius.circular(
                                  CallTokens.meetEndButtonHeight / 2,
                                ),
                              ),
                              child: Center(
                                child: Icon(
                                  Icons.call_end_rounded,
                                  color: scheme.onError,
                                  size: 28,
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
            ),
          ),
        ),
      ),
    );
  }
}
