import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';

class ChatDetailScrollToBottomFAB extends StatelessWidget {
  const ChatDetailScrollToBottomFAB({
    super.key,
    required this.show,
    required this.onPressed,
    required this.chatId,
    this.unreadCount = 0,
  });

  final bool show;
  final VoidCallback onPressed;
  final int chatId;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return IgnorePointer(
      ignoring: !show,
      child: RepaintBoundary(
        child: AnimatedOpacity(
          opacity: show ? 1.0 : 0.0,
          duration: context.reduceMotion
              ? Duration.zero
              : M3Durations.short4,
          curve: M3SpringCurves.effectsDefault,
          child: AnimatedScale(
            scale: show ? 1.0 : 0.7,
            duration: context.reduceMotion
                ? Duration.zero
                : M3Durations.medium1,
            curve: M3SpringCurves.spatialDefault,
            child: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text(
                unreadCount > 99 ? '99+' : '$unreadCount',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
              backgroundColor: scheme.primary,
              textColor: scheme.onPrimary,
              offset: const Offset(-2, -2),
              child: FloatingActionButton.small(
                onPressed: show ? onPressed : null,
                heroTag: 'scroll_down_$chatId',
                tooltip: context.l10n.chatScrollToBottom,
                backgroundColor: scheme.surfaceContainerHigh,
                foregroundColor: scheme.onSurface,
                elevation: 0,
                highlightElevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.35),
                    width: 1.0,
                  ),
                ),
                child: const Icon(Icons.keyboard_arrow_down_rounded, size: 22),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
