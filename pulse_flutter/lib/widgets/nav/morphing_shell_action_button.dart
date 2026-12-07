import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/sound/app_sound.dart';
import 'package:pulse_flutter/core/theme/app_symbols.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/features/chats/presentation/compose_action_sheet.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/widgets/motion/m3_press_scale.dart';
import 'package:pulse_flutter/widgets/profile/my_qr_code_sheet.dart';

/// Morphing primary action button paired with the floating pill navigation bar.
///
/// Changes shape and icon smoothly per destination:
/// - Chats (`0`): 18dp squircle + compose icon
/// - NiosGram (`1`): 28dp circle + new post icon
/// - Settings (`2`): 14dp soft square + QR profile icon
class MorphingShellActionButton extends ConsumerStatefulWidget {
  const MorphingShellActionButton({
    required this.currentIndex,
    required this.hapticsEnabled,
    super.key,
  });

  final int currentIndex;
  final bool hapticsEnabled;

  @override
  ConsumerState<MorphingShellActionButton> createState() =>
      _MorphingShellActionButtonState();
}

class _MorphingShellActionButtonState
    extends ConsumerState<MorphingShellActionButton> {
  bool _pressed = false;

  double get _cornerRadius => switch (widget.currentIndex) {
    1 => 30.0,
    2 => 16.0,
    _ => 20.0,
  };

  IconData get _icon => switch (widget.currentIndex) {
    1 => AppSymbols.add,
    2 => AppSymbols.qrCode2,
    _ => AppSymbols.editSquare,
  };

  String _tooltip(BuildContext context) => switch (widget.currentIndex) {
    1 => context.l10n.commonCreate,
    2 => 'QR',
    _ => context.l10n.inboxCreateMenu,
  };

  void _handleTap() {
    if (ref.read(uiSettingsProvider).soundEffects) {
      unawaited(ref.read(appSoundProvider).playUiTick());
    }
    if (widget.hapticsEnabled) {
      HapticService.tap();
    }
    switch (widget.currentIndex) {
      case 1:
        context.push('/niosgram/create');
      case 2:
        MyQrCodeSheet.show(context);
      default:
        openComposeActions(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool animate = !context.reduceMotion;

    return Tooltip(
      message: _tooltip(context),
      child: M3PressScale(
        pressed: _pressed,
        scale: 0.91,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _handleTap,
            onHighlightChanged: (bool value) {
              if (mounted && value != _pressed) {
                setState(() => _pressed = value);
              }
            },
            customBorder: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(_cornerRadius),
            ),
            child: AnimatedContainer(
              duration: animate ? M3Durations.spatialFast : Duration.zero,
              curve: M3SpringCurves.spatialFast,
              width: 60,
              height: 60,
              decoration: ShapeDecoration(
                color: scheme.primary,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(_cornerRadius),
                ),
              ),
              child: Center(
                child: AnimatedSwitcher(
                  duration: animate ? M3Durations.effectsFast : Duration.zero,
                  switchInCurve: M3SpringCurves.effectsDefault,
                  switchOutCurve: M3SpringCurves.effectsDefault,
                  transitionBuilder:
                      (Widget child, Animation<double> animation) =>
                          FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(scale: animation, child: child),
                          ),
                  child: Icon(
                    _icon,
                    key: ValueKey<int>(widget.currentIndex),
                    size: 24,
                    color: scheme.onPrimary,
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
