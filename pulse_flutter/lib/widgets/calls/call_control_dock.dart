import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/call_design_tokens.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/call_session_provider.dart';
import 'package:pulse_flutter/services/audio/voice_filter_preset.dart';
import 'package:pulse_flutter/services/calls/call_session_types.dart';
import 'package:pulse_flutter/widgets/calls/call_devices_dialog.dart';
import 'package:pulse_flutter/widgets/calls/call_quality_badge.dart';
import 'package:pulse_flutter/widgets/calls/screen_share_picker_dialog.dart';
import 'package:pulse_flutter/widgets/calls/voice_effect_picker_sheet.dart';
import 'package:pulse_flutter/widgets/common/touch_container.dart';

/// Material 3 Expressive Call Control Dock (Android 16 Pixel style).
///
/// Keeps the primary row scannable and thumb-friendly (4-5 expressive morphing
/// controls + prominent red End Call pill) while folding secondary tools
/// (audio devices, screen share, voice effects, hand raise, reactions, VPN
/// relay) into a clean Bento tools bottom sheet.
class CallControlDock extends StatelessWidget {
  const CallControlDock({
    super.key,
    required this.session,
    required this.data,
    required this.scheme,
    required this.onEnd,
    this.onToggleVideo,
    this.onFlipCamera,
    this.onMinimize,
    this.isVideoCall = false,
  });

  final CallSessionManager session;
  final CallSessionData data;
  final ColorScheme scheme;
  final VoidCallback onEnd;
  final VoidCallback? onToggleVideo;
  final VoidCallback? onFlipCamera;
  final VoidCallback? onMinimize;
  final bool isVideoCall;

  bool get _hasActiveExtraTool =>
      data.isScreenSharing ||
      data.forceRelay ||
      data.isHandRaised ||
      data.localReaction != null ||
      data.voiceEffect != VoiceFilterPreset.none;

  void _openMoreSheet(BuildContext context) {
    HapticService.tap();
    AppModal.showSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) => Theme(
        data: Theme.of(sheetContext).copyWith(
          brightness: Brightness.dark,
          colorScheme: scheme,
        ),
        child: _CallMoreToolsSheet(
          session: session,
          data: data,
          scheme: scheme,
          isVideoCall: isVideoCall,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final bool isVideoActive = isVideoCall
        ? data.isSelfVideoEnabled
        : data.isVideo;
    final bool isRu = context.l10n.localeName.startsWith('ru');

    return Center(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: bottomInset > 0 ? bottomInset + 8 : 22,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CallQualityBadge(data: data),
            const SizedBox(height: 10),
            DecoratedBox(
              decoration: ShapeDecoration(
                color: CallTokens.darkSurfaceContainerHigh.withValues(
                  alpha: 0.92,
                ),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(32),
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.18),
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    // ── Mute / Unmute (morphs circle <-> squircle) ───────
                    _ExpressiveCallButton(
                      icon: data.isMuted
                          ? Icons.mic_off_rounded
                          : Icons.mic_rounded,
                      tooltip: data.isMuted
                          ? context.l10n.callUnmute
                          : context.l10n.callMute,
                      isActive: data.isMuted,
                      activeBg: scheme.errorContainer,
                      activeFg: scheme.onErrorContainer,
                      inactiveBg: CallTokens.darkSurfaceContainerHighest,
                      inactiveFg: scheme.onSurface,
                      onTap: () {
                        HapticService.tap();
                        session.setMuted(!data.isMuted);
                      },
                    ),

                    // ── Speaker (Voice) or Flip Camera (Video) ───────────
                    if (!isVideoCall && !kIsWeb)
                      _ExpressiveCallButton(
                        icon: data.isSpeakerOn
                            ? Icons.volume_up_rounded
                            : Icons.volume_down_rounded,
                        tooltip: data.isSpeakerOn
                            ? context.l10n.callSpeakerOff
                            : context.l10n.callSpeakerOn,
                        isActive: data.isSpeakerOn,
                        activeBg: scheme.primaryContainer,
                        activeFg: scheme.onPrimaryContainer,
                        inactiveBg: CallTokens.darkSurfaceContainerHighest,
                        inactiveFg: scheme.onSurface,
                        onTap: () {
                          HapticService.tap();
                          session.setSpeakerOn(!data.isSpeakerOn);
                        },
                      ),

                    if (isVideoCall && onFlipCamera != null)
                      _ExpressiveCallButton(
                        icon: Icons.flip_camera_ios_rounded,
                        tooltip: context.l10n.mediaViewerFlipCamera,
                        isActive: false,
                        activeBg: scheme.primaryContainer,
                        activeFg: scheme.onPrimaryContainer,
                        inactiveBg: CallTokens.darkSurfaceContainerHighest,
                        inactiveFg: scheme.onSurface,
                        onTap: () {
                          HapticService.tap();
                          onFlipCamera!();
                        },
                      ),

                    // ── Camera Toggle ────────────────────────────────────
                    if (onToggleVideo != null)
                      _ExpressiveCallButton(
                        icon: isVideoActive
                            ? Icons.videocam_rounded
                            : Icons.videocam_off_rounded,
                        tooltip: isVideoActive
                            ? context.l10n.activeCallCameraOff
                            : context.l10n.activeCallCameraOn,
                        isActive: isVideoActive,
                        activeBg: scheme.primaryContainer,
                        activeFg: scheme.onPrimaryContainer,
                        inactiveBg: CallTokens.darkSurfaceContainerHighest,
                        inactiveFg: scheme.onSurface,
                        onTap: () {
                          HapticService.tap();
                          onToggleVideo!();
                        },
                      ),

                    // ── More Tools Bento Sheet ───────────────────────────
                    _ExpressiveCallButton(
                      icon: Icons.more_horiz_rounded,
                      tooltip: isRu ? 'Ещё действия' : 'More tools',
                      isActive: _hasActiveExtraTool,
                      showBadgeDot: _hasActiveExtraTool,
                      activeBg: scheme.secondaryContainer,
                      activeFg: scheme.onSecondaryContainer,
                      inactiveBg: CallTokens.darkSurfaceContainerHighest,
                      inactiveFg: scheme.onSurface,
                      onTap: () => _openMoreSheet(context),
                    ),

                    // ── End Call Stadium Pill ────────────────────────────
                    Tooltip(
                      message: context.l10n.callEnd,
                      child: TouchContainer(
                        width: CallTokens.meetEndButtonWidth,
                        height: CallTokens.meetEndButtonHeight,
                        borderRadius: BorderRadius.circular(
                          CallTokens.meetEndButtonHeight / 2,
                        ),
                        color: scheme.error,
                        scaleDown: 0.94,
                        releaseCurve: M3SpringCurves.spatialFast,
                        enableHaptics: true,
                        onTap: () {
                          HapticService.confirm();
                          onEnd();
                        },
                        child: Center(
                          child: Icon(
                            Icons.call_end_rounded,
                            color: scheme.onError,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Morphing M3E call button: soft circle (27dp) at rest, expressive squircle
/// (18dp) when active/toggled.
class _ExpressiveCallButton extends StatelessWidget {
  const _ExpressiveCallButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.isActive,
    required this.activeBg,
    required this.activeFg,
    required this.inactiveBg,
    required this.inactiveFg,
    this.showBadgeDot = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool isActive;
  final Color activeBg;
  final Color activeFg;
  final Color inactiveBg;
  final Color inactiveFg;
  final bool showBadgeDot;

  @override
  Widget build(BuildContext context) {
    final Color bgColor = isActive ? activeBg : inactiveBg;
    final Color fgColor = isActive ? activeFg : inactiveFg;
    final double radius = isActive ? 18.0 : 27.0;

    return Tooltip(
      message: tooltip,
      child: TouchContainer(
        width: 54,
        height: 54,
        borderRadius: BorderRadius.circular(radius),
        color: Colors.transparent,
        scaleDown: 0.92,
        releaseCurve: M3SpringCurves.spatialFast,
        enableHaptics: true,
        onTap: onTap,
        child: AnimatedContainer(
          duration: context.reduceMotion ? Duration.zero : M3Durations.short3,
          curve: M3SpringCurves.spatialFast,
          decoration: ShapeDecoration(
            color: bgColor,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(radius),
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Icon(icon, color: fgColor, size: 24),
              if (showBadgeDot)
                Positioned(
                  top: 10,
                  right: 10,
                  child: SizedBox.square(
                    dimension: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        shape: BoxShape.circle,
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

class _CallMoreToolsSheet extends StatelessWidget {
  const _CallMoreToolsSheet({
    required this.session,
    required this.data,
    required this.scheme,
    required this.isVideoCall,
  });

  final CallSessionManager session;
  final CallSessionData data;
  final ColorScheme scheme;
  final bool isVideoCall;

  static const List<String> _reactions = <String>[
    '👍',
    '❤️',
    '🔥',
    '👏',
    '😂',
    '🤯',
  ];

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = context.l10n;
    final TextTheme text = Theme.of(context).textTheme;
    final bool isRu = l10n.localeName.startsWith('ru');

    final List<Widget> tiles = <Widget>[
      _BentoToolTile(
        icon: Icons.headset_mic_rounded,
        label: l10n.callDevicesTitle,
        subtitle: isRu ? 'Микрофон и звук' : 'Audio & camera',
        scheme: scheme,
        onTap: () {
          Navigator.of(context).pop();
          showCallDevicesDialog(
            context,
            video: isVideoCall,
            onApply: session.setDevices,
          );
        },
      ),
      if (!data.isListener)
        _BentoToolTile(
          icon: data.isScreenSharing
              ? Icons.stop_screen_share_rounded
              : Icons.screen_share_rounded,
          label: data.isScreenSharing
              ? l10n.callStopScreenShare
              : l10n.callScreenShare,
          active: data.isScreenSharing,
          scheme: scheme,
          onTap: () async {
            Navigator.of(context).pop();
            HapticService.tap();
            if (data.isScreenSharing) {
              await session.stopScreenShare();
              return;
            }
            final choice = await showScreenSharePicker(
              context,
              maxScreenHeight: data.maxScreenHeight,
            );
            if (choice == null) return;
            try {
              await session.startScreenShare(sourceId: choice.sourceId);
            } catch (_) {}
          },
        ),
      if (!data.isListener)
        _BentoToolTile(
          icon: Icons.graphic_eq_rounded,
          label: l10n.callVoiceFilter,
          subtitle: data.voiceEffect == VoiceFilterPreset.none
              ? null
              : data.voiceEffect.title,
          active: data.voiceEffect != VoiceFilterPreset.none,
          scheme: scheme,
          onTap: () async {
            Navigator.of(context).pop();
            HapticService.tap();
            final VoiceFilterPreset? picked = await showVoiceEffectPickerSheet(
              context,
              selected: data.voiceEffect,
              title: l10n.callVoiceFilterInCall,
            );
            if (picked != null) {
              await session.setVoiceEffect(picked);
            }
          },
        ),
      _BentoToolTile(
        icon: Icons.front_hand_rounded,
        label: data.isHandRaised ? l10n.callLowerHand : l10n.callRaiseHand,
        active: data.isHandRaised,
        scheme: scheme,
        onTap: () {
          Navigator.of(context).pop();
          HapticService.tap();
          session.toggleHandRaise();
        },
      ),
      _BentoToolTile(
        icon: Icons.vpn_lock_rounded,
        label: data.forceRelay ? l10n.callVpnRelayOn : l10n.callVpnRelayEnable,
        subtitle: 'TCP / TLS',
        active: data.forceRelay,
        scheme: scheme,
        onTap: () {
          Navigator.of(context).pop();
          HapticService.tap();
          session.setForceRelay(!data.forceRelay);
        },
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // ── Quick Call Reactions Strip ──────────────────────────────────
          DecoratedBox(
            decoration: ShapeDecoration(
              color: CallTokens.darkSurfaceContainerHighest,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: <Widget>[
                  for (final String emoji in _reactions)
                    Material(
                      color: data.localReaction == emoji
                          ? scheme.primaryContainer
                          : Colors.transparent,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          HapticService.reaction();
                          session.sendReaction(emoji);
                          Navigator.of(context).pop();
                        },
                        child: SizedBox.square(
                          dimension: 44,
                          child: Center(
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 22),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              isRu ? 'Инструменты звонка' : 'Call tools',
              style: text.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          // ── 2-Column Bento Tool Grid ────────────────────────────────────
          LayoutBuilder(
            builder: (BuildContext _, BoxConstraints constraints) {
              final double tileWidth = (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  for (final Widget tile in tiles)
                    SizedBox(width: tileWidth, child: tile),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BentoToolTile extends StatelessWidget {
  const _BentoToolTile({
    required this.icon,
    required this.label,
    required this.scheme,
    required this.onTap,
    this.subtitle,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final ColorScheme scheme;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Color bg = active
        ? scheme.primaryContainer
        : CallTokens.darkSurfaceContainerHighest;
    final Color fg = active ? scheme.onPrimaryContainer : scheme.onSurface;
    final Color sub = active
        ? scheme.onPrimaryContainer.withValues(alpha: 0.78)
        : scheme.onSurfaceVariant;

    return Material(
      color: bg,
      shape: AppRadii.superellipse(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 22, color: fg),
              const SizedBox(height: 10),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.labelLarge?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelSmall?.copyWith(color: sub),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
