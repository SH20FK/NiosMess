import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/call_design_tokens.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/m3_modal_surface.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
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
    this.onInteraction,
    this.isVideoCall = false,
  });

  final CallSessionManager session;
  final CallSessionData data;
  final ColorScheme scheme;
  final VoidCallback onEnd;
  final VoidCallback? onToggleVideo;
  final VoidCallback? onFlipCamera;
  final VoidCallback? onInteraction;
  final bool isVideoCall;

  bool get _hasActiveExtraTool =>
      data.isScreenSharing ||
      data.forceRelay ||
      data.isHandRaised ||
      data.localReaction != null ||
      data.voiceEffect != VoiceFilterPreset.none;

  void _openMoreSheet(BuildContext parentContext) {
    onInteraction?.call();
    final ThemeData parentTheme = Theme.of(parentContext);
    final ThemeData darkSheetTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: AppTypography.build(scheme),
      extensions: parentTheme.extensions.values,
    );
    showModalBottomSheet<void>(
      context: parentContext,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      sheetAnimationStyle: parentContext.reduceMotion
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              curve: M3SpringCurves.expressiveDecel,
              reverseCurve: M3SpringCurves.expressiveAccel,
              duration: M3Durations.medium4,
              reverseDuration: M3Durations.short4,
            ),
      builder: (BuildContext sheetContext) {
        final MediaQueryData media = MediaQuery.of(sheetContext);
        final double available = (media.size.height - media.viewInsets.bottom - 24)
            .clamp(0.0, double.infinity);
        return Theme(
          data: darkSheetTheme,
          child: Padding(
            padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
            child: MediaQuery.removeViewInsets(
              context: sheetContext,
              removeBottom: true,
              child: M3ModalSurface(
                variant: ModalVariant.bottomSheet,
                tone: ModalTone.low,
                showDragHandle: true,
                maxHeight: available,
                isScrollable: true,
                child: _CallMoreToolsSheet(
                  parentContext: parentContext,
                  session: session,
                  initialData: data,
                  scheme: scheme,
                  isVideoCall: isVideoCall,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final bool isVideoActive = isVideoCall
        ? data.isSelfVideoEnabled
        : data.isVideo;

    return Center(
      child: Padding(
        padding: EdgeInsets.only(
          left: 12,
          right: 12,
          bottom: bottomInset > 0 ? bottomInset + 8 : 22,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CallQualityBadge(data: data),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final List<_DockButtonSpec> specs = <_DockButtonSpec>[
                  _DockButtonSpec(
                    icon: data.isMuted
                        ? Icons.mic_off_rounded
                        : Icons.mic_rounded,
                    tooltip: data.isMuted
                        ? context.l10n.callUnmute
                        : context.l10n.callMute,
                    isActive: data.isMuted,
                    activeBg: scheme.errorContainer,
                    activeFg: scheme.onErrorContainer,
                    onTap: () {
                      onInteraction?.call();
                      session.setMuted(!data.isMuted);
                    },
                  ),
                  if (!isVideoCall && !kIsWeb)
                    _DockButtonSpec(
                      icon: data.isSpeakerOn
                          ? Icons.volume_up_rounded
                          : Icons.volume_down_rounded,
                      tooltip: data.isSpeakerOn
                          ? context.l10n.callSpeakerOff
                          : context.l10n.callSpeakerOn,
                      isActive: data.isSpeakerOn,
                      activeBg: scheme.primaryContainer,
                      activeFg: scheme.onPrimaryContainer,
                      onTap: () {
                        onInteraction?.call();
                        session.setSpeakerOn(!data.isSpeakerOn);
                      },
                    ),
                  if (isVideoCall && onFlipCamera != null)
                    _DockButtonSpec(
                      icon: Icons.flip_camera_ios_rounded,
                      tooltip: context.l10n.mediaViewerFlipCamera,
                      isActive: false,
                      activeBg: scheme.primaryContainer,
                      activeFg: scheme.onPrimaryContainer,
                      onTap: () {
                        onInteraction?.call();
                        onFlipCamera!();
                      },
                    ),
                  if (onToggleVideo != null)
                    _DockButtonSpec(
                      icon: isVideoActive
                          ? Icons.videocam_rounded
                          : Icons.videocam_off_rounded,
                      tooltip: isVideoActive
                          ? context.l10n.activeCallCameraOff
                          : context.l10n.activeCallCameraOn,
                      isActive: isVideoActive,
                      activeBg: scheme.primaryContainer,
                      activeFg: scheme.onPrimaryContainer,
                      onTap: () {
                        onInteraction?.call();
                        onToggleVideo!();
                      },
                    ),
                  _DockButtonSpec(
                    icon: Icons.more_horiz_rounded,
                    tooltip: context.l10n.callMoreToolsTooltip,
                    isActive: _hasActiveExtraTool,
                    showBadgeDot: _hasActiveExtraTool,
                    activeBg: scheme.secondaryContainer,
                    activeFg: scheme.onSecondaryContainer,
                    onTap: () => _openMoreSheet(context),
                  ),
                ];

                final int count = specs.length;
                final double maxW = constraints.maxWidth;
                final double dockPadH = maxW < 360 ? 8.0 : 12.0;
                final double avail = (maxW - dockPadH * 2 - 2)
                    .clamp(0.0, double.infinity);
                // Gracefully adapt button size (48..54), end pill (64..80),
                // and spacing (6..10) so all 5 controls fit cleanly on 1 row.
                final double gap = maxW < 340
                    ? 5.0
                    : maxW < 380
                    ? 7.0
                    : 10.0;
                final double endW = maxW < 340
                    ? 64.0
                    : maxW < 380
                    ? 70.0
                    : CallTokens.meetEndButtonWidth;
                final double rawBtn =
                    (avail - endW - gap * count) / count;
                final double btnSize = rawBtn.clamp(48.0, 54.0);
                final double endH = btnSize;

                return DecoratedBox(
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
                    padding: EdgeInsets.symmetric(
                      horizontal: dockPadH,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        for (int i = 0; i < specs.length; i++) ...<Widget>[
                          _ExpressiveCallButton(
                            icon: specs[i].icon,
                            tooltip: specs[i].tooltip,
                            isActive: specs[i].isActive,
                            showBadgeDot: specs[i].showBadgeDot,
                            activeBg: specs[i].activeBg,
                            activeFg: specs[i].activeFg,
                            inactiveBg: CallTokens.darkSurfaceContainerHighest,
                            inactiveFg: scheme.onSurface,
                            badgeColor: scheme.primary,
                            size: btnSize,
                            onTap: specs[i].onTap,
                          ),
                          SizedBox(width: gap),
                        ],
                        // ── End Call Stadium Pill ──────────────────────────
                        Tooltip(
                          message: context.l10n.callEnd,
                          child: Semantics(
                            button: true,
                            label: context.l10n.callEnd,
                            child: TouchContainer(
                              width: endW,
                              height: endH,
                              borderRadius: BorderRadius.circular(endH / 2),
                              color: scheme.error,
                              scaleDown: 0.94,
                              releaseCurve: M3SpringCurves.spatialFast,
                              enableHaptics: false,
                              onTap: () {
                                HapticService.confirm();
                                onEnd();
                              },
                              child: Center(
                                child: Icon(
                                  Icons.call_end_rounded,
                                  color: scheme.onError,
                                  size: 26,
                                ),
                              ),
                            ),
                          ),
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
    );
  }
}

class _DockButtonSpec {
  const _DockButtonSpec({
    required this.icon,
    required this.tooltip,
    required this.isActive,
    required this.activeBg,
    required this.activeFg,
    required this.onTap,
    this.showBadgeDot = false,
  });

  final IconData icon;
  final String tooltip;
  final bool isActive;
  final Color activeBg;
  final Color activeFg;
  final VoidCallback onTap;
  final bool showBadgeDot;
}

/// Morphing M3E call button: soft circle at rest, expressive squircle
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
    required this.badgeColor,
    this.size = 54.0,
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
  final Color badgeColor;
  final double size;
  final bool showBadgeDot;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = context.reduceMotion;
    final Color bgColor = isActive ? activeBg : inactiveBg;
    final Color fgColor = isActive ? activeFg : inactiveFg;
    final double radius = isActive ? 18.0 : size / 2;

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        toggled: isActive,
        label: tooltip,
        child: TouchContainer(
          width: size,
          height: size,
          borderRadius: BorderRadius.circular(radius),
          color: Colors.transparent,
          scaleDown: 0.92,
          releaseCurve: M3SpringCurves.spatialFast,
          enableHaptics: true,
          onTap: onTap,
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: bgColor),
            duration: reduceMotion ? Duration.zero : M3Durations.short3,
            curve: M3SpringCurves.effectsFast,
            builder: (BuildContext _, Color? animatedBg, Widget? child) {
              return AnimatedContainer(
                duration: reduceMotion
                    ? Duration.zero
                    : M3Durations.spatialFast,
                curve: M3SpringCurves.spatialFast,
                decoration: ShapeDecoration(
                  color: animatedBg ?? bgColor,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(radius),
                  ),
                ),
                child: child,
              );
            },
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Icon(icon, color: fgColor, size: 24),
                if (showBadgeDot)
                  Positioned(
                    top: 9,
                    right: 9,
                    child: SizedBox.square(
                      dimension: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: badgeColor,
                          shape: BoxShape.circle,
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

class _CallMoreToolsSheet extends ConsumerWidget {
  const _CallMoreToolsSheet({
    required this.parentContext,
    required this.session,
    required this.initialData,
    required this.scheme,
    required this.isVideoCall,
  });

  final BuildContext parentContext;
  final CallSessionManager session;
  final CallSessionData initialData;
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
  Widget build(BuildContext context, WidgetRef ref) {
    final CallSessionData data =
        ref.watch(callSessionProvider)?.currentData ?? initialData;
    final AppLocalizations l10n = context.l10n;
    final TextTheme text = Theme.of(context).textTheme;

    final List<Widget> tiles = <Widget>[
      _BentoToolTile(
        icon: Icons.headset_mic_rounded,
        label: l10n.callDevicesTitle,
        subtitle: l10n.callDevicesSubtitle,
        scheme: scheme,
        onTap: () {
          Navigator.of(context).pop();
          if (!parentContext.mounted) return;
          showCallDevicesDialog(
            parentContext,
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
            if (!parentContext.mounted) return;
            final choice = await showScreenSharePicker(
              parentContext,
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
            if (!parentContext.mounted) return;
            final VoiceFilterPreset? picked = await showVoiceEffectPickerSheet(
              parentContext,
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
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: LayoutBuilder(
                builder: (BuildContext _, BoxConstraints constraints) {
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: constraints.maxWidth,
                      ),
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
                                  dimension: 48,
                                  child: Center(
                                    child: MediaQuery.withClampedTextScaling(
                                      maxScaleFactor: 1.3,
                                      child: Text(
                                        emoji,
                                        style: const TextStyle(fontSize: 22),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              l10n.callToolsSectionTitle,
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
