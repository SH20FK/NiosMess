part of 'chat_input_bar.dart';

extension _ChatInputButtons on _ChatInputBarState {

  // ── Record button (mic/video toggle + long press to record) ──
  Widget _buildRecordButton(ColorScheme scheme) {
    if (!ref.watch(clientCapabilitiesProvider).nativeRecording) {
      return const SizedBox.shrink();
    }
    final bool isDesktop =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS);
    // Video mode is only meaningful with a circle handler; otherwise the
    // toggle would offer a recorder whose result goes nowhere.
    final bool circleEnabled =
        widget.onCircleSend != null && isCameraCaptureSupported;
    final bool videoMode = _isVideoMode && circleEnabled;

    final String tooltipMessage = isDesktop
        ? (videoMode
              ? context.l10n.recordCircleDesktopHint
              : context.l10n.recordVoiceDesktopHint)
        : (videoMode
              ? context.l10n.chatCircleVideo
              : context.l10n.chatVoiceMessage);

    final Widget mainRecordBtn = Tooltip(
      message: tooltipMessage,
      child: GestureDetector(
        onTap: () async {
          if (isDesktop) {
            if (videoMode) {
              if (widget.hapticsEnabled) HapticService.tap();
              _openCircleVideo(autoStart: true);
            } else {
              if (_isRecording) {
                await _sendVoiceRecording();
              } else {
                final bool started = await _startVoiceRecording();
                // Mic may be denied, or the widget may be gone mid-await: only
                // lock once the recording really runs.
                if (!mounted || !started) return;
                ref.read(appSoundProvider).playEvent(SoundEvent.recordLock);
                _updateState(() => _isRecordingLocked = true);
              }
            }
          } else {
            // Tap toggles mic ↔ video mode on mobile
            if (circleEnabled) {
              _updateState(() => _isVideoMode = !_isVideoMode);
            }
            if (widget.hapticsEnabled) HapticService.confirm();
          }
        },
        onSecondaryTap: isDesktop
            ? () {
                // Secondary click toggles mode on desktop
                if (circleEnabled) {
                  _updateState(() => _isVideoMode = !_isVideoMode);
                }
                if (widget.hapticsEnabled) HapticService.confirm();
              }
            : null,
        onLongPressStart: (LongPressStartDetails details) async {
          if (isDesktop) return; // Desktop uses single tap
          if (videoMode) {
            // Video mode: open circle recorder with auto-start
            if (widget.hapticsEnabled) HapticService.tap();
            _openCircleVideo(autoStart: true);
            return;
          }
          // Voice mode: start recording
          await _startVoiceRecording();
        },
        onLongPressMoveUpdate: (LongPressMoveUpdateDetails details) {
          if (isDesktop || !_isRecording || _isRecordingLocked) return;
          _dragOffsetNotifier.value = details.localOffsetFromOrigin;

          // Real-time lock detection: lock as soon as threshold is crossed
          if (details.localOffsetFromOrigin.dy < -60 && !_isRecordingLocked) {
            if (widget.hapticsEnabled) HapticService.confirm();
            ref.read(appSoundProvider).playEvent(SoundEvent.recordLock);
            _updateState(() => _isRecordingLocked = true);
          }
        },
        onLongPressCancel: () async {
          if (isDesktop) return;
          if (_isStartingRecording) {
            _cancelOnStart = true;
            return;
          }
          if (_isRecording && !_isRecordingLocked) {
            await _cancelVoiceRecording();
          }
        },
        onLongPressEnd: (LongPressEndDetails details) async {
          if (isDesktop) return;
          if (_isStartingRecording) {
            if (_dragOffsetNotifier.value.dx < -120) {
              _cancelOnStart = true;
            } else {
              _sendOnStart = true;
            }
            return;
          }
          if (!_isRecording || _isRecordingLocked) return;

          final double dx = _dragOffsetNotifier.value.dx;

          if (dx < -120) {
            // Slide left → cancel
            await _cancelVoiceRecording();
            return;
          }

          // Release → send
          await _sendVoiceRecording();
        },
        child: AnimatedContainer(
          duration: context.reduceMotion
              ? Duration.zero
              : M3Durations.short4,
          curve: M3SpringCurves.effectsDefault,
          width: 48,
          height: 48,
          decoration: ShapeDecoration(
            color: videoMode
                ? scheme.tertiaryContainer
                : scheme.secondaryContainer,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(videoMode ? 16 : 24),
            ),
          ),
          child: M3SpringSwitcher(
            type: M3SwitcherType.scale,
            duration: context.reduceMotion
                ? Duration.zero
                : M3Durations.short4,
            child: Icon(
              videoMode ? Icons.videocam_rounded : Icons.mic_rounded,
              key: ValueKey<bool>(videoMode),
              color: videoMode
                  ? scheme.onTertiaryContainer
                  : scheme.onSecondaryContainer,
              size: 22,
            ),
          ),
        ),
      ),
    );

    if (isDesktop) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (circleEnabled)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  _updateState(() => _isVideoMode = !_isVideoMode);
                  if (widget.hapticsEnabled) HapticService.selection();
                },
                child: Tooltip(
                  message: videoMode
                      ? context.l10n.recordSwitchVoice
                      : context.l10n.recordSwitchCircle,
                  child: Container(
                    width: 32,
                    height: 32,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.8,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      videoMode ? Icons.mic_rounded : Icons.videocam_rounded,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          mainRecordBtn,
        ],
      );
    }

    return mainRecordBtn;
  }

  // Icon swap: opacity on an effects curve, scale from 0.6 on the fast
  // spatial spring instead of a linear scale from zero.
  static Widget _iconSwapTransition(Widget child, Animation<double> anim) {
    return FadeTransition(
      opacity: anim.drive(CurveTween(curve: M3SpringCurves.effectsDefault)),
      child: ScaleTransition(
        scale: anim.drive(
          Tween<double>(
            begin: 0.6,
            end: 1.0,
          ).chain(CurveTween(curve: M3SpringCurves.spatialFast)),
        ),
        child: child,
      ),
    );
  }

  // ── Send / Commit edit button ──
  Widget _buildSendButton(ColorScheme scheme) {
    final bool isEditing = widget.editingMessageId != null;
    return AnimatedSwitcher(
      duration: context.reduceMotion
          ? Duration.zero
          : M3Durations.short4,
      transitionBuilder: _iconSwapTransition,
      child: _ExpressiveComposerAction(
        key: ValueKey<bool>(isEditing),
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        restingRadius: 20,
        pressedRadius: 14,
        onTap: isEditing ? widget.onCommitEdit : widget.onSend,
        onLongPress:
            isEditing ||
                widget.chatId == null ||
                widget.uploadingMedia ||
                ref.read(chatByIdProvider(widget.chatId!))?.isSecret == true
            ? null
            : () async {
                final draft = widget.inputController.text;
                if (draft.trim().isEmpty) return;
                final session = ref.read(authProvider).session;
                final account = (session?.userId, session?.accessToken);
                final saved = await showScheduledMessageComposer(
                  context,
                  ref,
                  chatId: widget.chatId!,
                  text: draft,
                  replyTo: widget.replyToMessageId,
                );
                if (!mounted ||
                    (
                          ref.read(authProvider).session?.userId,
                          ref.read(authProvider).session?.accessToken,
                        ) !=
                        account) {
                  return;
                }
                if (saved && widget.inputController.text == draft) {
                  widget.inputController.clear();
                  widget.onClearReply();
                }
              },
        child: AnimatedSwitcher(
          duration: context.reduceMotion
              ? Duration.zero
              : M3Durations.short4,
          transitionBuilder: _iconSwapTransition,
          child: Icon(
            isEditing ? Icons.check_rounded : Icons.arrow_upward_rounded,
            key: ValueKey<bool>(isEditing),
            color: scheme.onPrimary,
            size: 22,
          ),
        ),
      ),
    );
  }
}

class _ExpressiveComposerAction extends StatefulWidget {
  const _ExpressiveComposerAction({
    required this.backgroundColor,
    required this.foregroundColor,
    required this.restingRadius,
    required this.pressedRadius,
    required this.onTap,
    required this.onLongPress,
    required this.child,
    super.key,
  });

  final Color backgroundColor;
  final Color foregroundColor;
  final double restingRadius;
  final double pressedRadius;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Widget child;

  @override
  State<_ExpressiveComposerAction> createState() =>
      _ExpressiveComposerActionState();
}

class _ExpressiveComposerActionState extends State<_ExpressiveComposerAction> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final double radius = _pressed ? widget.pressedRadius : widget.restingRadius;
    return M3PressScale(
      pressed: _pressed,
      scale: 0.94,
      child: Material(
        color: widget.backgroundColor,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onHighlightChanged: (bool highlighted) {
            if (_pressed != highlighted && mounted) {
              setState(() => _pressed = highlighted);
            }
          },
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          splashColor: widget.foregroundColor.withValues(alpha: 0.16),
          child: SizedBox(width: 48, height: 48, child: Center(child: widget.child)),
        ),
      ),
    );
  }
}
