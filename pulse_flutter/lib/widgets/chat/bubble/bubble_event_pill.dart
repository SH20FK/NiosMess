import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/models/api/message_model.dart';

/// M3E centered event pill rendered inline in a chat stream for call records
/// and system notices without hairline borders.
class BubbleEventPill extends StatelessWidget {
  const BubbleEventPill({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.formattedTime,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.timeColor,
    super.key,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String formattedTime;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color timeColor;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        child: Material(
          color: backgroundColor,
          shape: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 16, color: iconColor),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: foregroundColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formattedTime,
                  style: AppTypography.tabular(
                    textTheme.labelSmall ?? const TextStyle(fontSize: 11),
                  ).copyWith(color: timeColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CallEventPill extends StatelessWidget {
  const CallEventPill({
    required this.message,
    required this.formattedTime,
    super.key,
  });

  final ApiMessage message;
  final String formattedTime;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isVideo = message.isCallVideo;
    final bool isMissed = message.isCallMissed;

    final IconData icon = isVideo
        ? (isMissed ? Icons.missed_video_call_rounded : Icons.videocam_rounded)
        : (isMissed ? Icons.phone_missed_rounded : Icons.phone_rounded);

    String cleanText = message.content.trim();
    if (cleanText.startsWith('📹') || cleanText.startsWith('📞')) {
      cleanText = cleanText.substring(2).trim();
    }
    if (cleanText.isEmpty) {
      cleanText = isVideo
          ? (isMissed
                ? context.l10n.callEventMissedVideo
                : context.l10n.chatVideoCall)
          : (isMissed
                ? context.l10n.callEventMissedVoice
                : context.l10n.chatVoiceCall);
    }

    final Color bg = isMissed
        ? scheme.errorContainer.withValues(alpha: isDark ? 0.52 : 0.78)
        : scheme.surfaceContainerHigh.withValues(alpha: 0.90);
    final Color fg = isMissed ? scheme.onErrorContainer : scheme.onSurface;
    final Color iconColor = isMissed ? scheme.error : scheme.primary;
    final Color timeColor = isMissed
        ? scheme.onErrorContainer.withValues(alpha: 0.72)
        : scheme.onSurfaceVariant.withValues(alpha: 0.78);

    return BubbleEventPill(
      icon: icon,
      iconColor: iconColor,
      label: cleanText,
      formattedTime: formattedTime,
      backgroundColor: bg,
      foregroundColor: fg,
      timeColor: timeColor,
    );
  }
}

class SystemEventPill extends StatelessWidget {
  const SystemEventPill({
    required this.message,
    required this.formattedTime,
    super.key,
  });

  final ApiMessage message;
  final String formattedTime;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isScreenshot = message.systemEventType == 'screenshot';

    final String text = message.content.isNotEmpty
        ? message.content
        : context.l10n.systemEventNotification;

    final Color bg = isScreenshot
        ? scheme.errorContainer.withValues(alpha: isDark ? 0.48 : 0.72)
        : scheme.surfaceContainerHigh.withValues(alpha: 0.90);
    final Color fg = isScreenshot ? scheme.onErrorContainer : scheme.onSurface;

    return BubbleEventPill(
      icon: isScreenshot
          ? Icons.screenshot_monitor_outlined
          : Icons.info_outline_rounded,
      iconColor: isScreenshot ? scheme.error : scheme.primary,
      label: text,
      formattedTime: formattedTime,
      backgroundColor: bg,
      foregroundColor: fg,
      timeColor: isScreenshot
          ? scheme.onErrorContainer.withValues(alpha: 0.72)
          : scheme.onSurfaceVariant.withValues(alpha: 0.78),
    );
  }
}
