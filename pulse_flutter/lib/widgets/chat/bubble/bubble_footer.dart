import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';

class MessageBubbleFooter extends StatelessWidget {
  const MessageBubbleFooter({
    required this.isMine,
    required this.isE2ee,
    required this.isEdited,
    required this.isDeleted,
    required this.isRead,
    required this.formattedTime,
    required this.scheme,
    required this.textTheme,
    this.expiresAt,
    this.isSending = false,
    this.isFailed = false,
    this.meshDeliveryStatus,
    this.onRetrySend,
    this.isUnframed = false,
    super.key,
  });

  final bool isMine;
  final bool isE2ee;
  final bool isEdited;
  final bool isDeleted;
  final bool isRead;
  final String formattedTime;
  final ColorScheme scheme;
  final TextTheme textTheme;
  final DateTime? expiresAt;
  final bool isSending;
  final bool isFailed;
  final String? meshDeliveryStatus;
  final VoidCallback? onRetrySend;
  final bool isUnframed;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final Color footerTextColor = isMine && !isUnframed
        ? scheme.onPrimaryContainer.withValues(alpha: 0.70)
        : scheme.onSurfaceVariant.withValues(alpha: 0.75);

    final Color statusIconColor = isUnframed
        ? scheme.onSurfaceVariant
        : isMine
        ? (isSending
              ? scheme.onPrimaryContainer.withValues(alpha: 0.60)
              : (isDark
                    ? scheme.primary
                    : scheme.onPrimaryContainer.withValues(alpha: 0.85)))
        : scheme.onSurfaceVariant;

    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (isE2ee) ...[
          Icon(
            Icons.lock_rounded,
            size: 11,
            color: scheme.tertiary.withValues(alpha: 0.7),
          ),
          const SizedBox(width: 3),
        ],
        if (expiresAt != null) ...[
          SelfDestructCountdownPill(
            expiresAt: expiresAt!,
            color: footerTextColor,
          ),
          const SizedBox(width: 4),
        ],
        if (isEdited)
          Text(
            context.l10n.chatEdited,
            style: textTheme.labelSmall?.copyWith(color: footerTextColor),
          ),
        if (isEdited) const SizedBox(width: 4),
        if (meshDeliveryStatus != null) ...[
          Text(
            meshDeliveryStatus!,
            style: textTheme.labelSmall?.copyWith(
              color: footerTextColor,
              fontSize: 10,
            ),
          ),
          const SizedBox(width: 4),
        ],
        Text(
          formattedTime,
          style: AppTypography.tabular(
            textTheme.labelSmall ?? const TextStyle(fontSize: 11),
          ).copyWith(color: footerTextColor),
        ),
        if (isMine && !isDeleted) ...<Widget>[
          const SizedBox(width: 4),
          if (isFailed)
            onRetrySend == null
                ? Text(
                    context.l10n.inboxSendFailed,
                    style: textTheme.labelSmall?.copyWith(color: scheme.error),
                  )
                : TextButton(
                    onPressed: () {
                      HapticService.tap();
                      onRetrySend!();
                    },
                    style: TextButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.padded,
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      backgroundColor: scheme.errorContainer,
                      foregroundColor: scheme.onErrorContainer,
                      shape: const StadiumBorder(),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.refresh_rounded,
                          size: 14,
                          color: scheme.onErrorContainer,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            context.l10n.secretRetry,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: scheme.onErrorContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
          else
            Tooltip(
              excludeFromSemantics: true,
              message: isSending
                  ? context.l10n.inboxWaitingToSend
                  : isRead
                  ? context.l10n.deliveryRead
                  : context.l10n.deliverySent,
              child: Semantics(
                liveRegion: true,
                label: isSending
                    ? context.l10n.inboxWaitingToSend
                    : isRead
                    ? context.l10n.deliveryRead
                    : context.l10n.deliverySent,
                child: SizedBox(
                  key: const ValueKey('delivery-status-slot'),
                  width: 20,
                  height: 20,
                  child: AnimatedSwitcher(
                    duration: context.reduceMotion
                        ? Duration.zero
                        : M3Durations.short3,
                    switchInCurve: M3SpringCurves.effectsDefault,
                    switchOutCurve: M3SpringCurves.effectsDefault,
                    transitionBuilder:
                        (Widget child, Animation<double> anim) {
                          return FadeTransition(
                            opacity: anim,
                            child: ScaleTransition(
                              scale: Tween<double>(
                                begin: 0.72,
                                end: 1.0,
                              ).animate(anim),
                              child: child,
                            ),
                          );
                        },
                    child: Icon(
                      isSending
                          ? Icons.access_time_rounded
                          : isRead
                          ? Icons.done_all_rounded
                          : Icons.check_rounded,
                      key: ValueKey((isSending, isRead)),
                      size: 14,
                      color: statusIconColor,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class SelfDestructCountdownPill extends StatelessWidget {
  const SelfDestructCountdownPill({
    required this.expiresAt,
    required this.color,
    super.key,
  });

  final DateTime expiresAt;
  final Color color;

  static String _formatRemaining(Duration diff) {
    if (diff.isNegative) return '0с';
    final int secs = diff.inSeconds;
    if (secs < 60) return '$secsс';
    if (secs < 3600) return '${(secs / 60).ceil()}м';
    return '${(secs / 3600).ceil()}ч';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          Icons.local_fire_department_rounded,
          size: 11,
          color: color,
        ),
        const SizedBox(width: 2),
        // Only this text follows the shared ticker, inside its own repaint
        // boundary: the message row around the pill is not repainted.
        RepaintBoundary(
          child: ValueListenableBuilder<int>(
            valueListenable: _SecondTicker.instance,
            builder: (BuildContext context, int tick, Widget? child) {
              final Duration diff = expiresAt.difference(
                DateTime.now().toUtc(),
              );
              return Text(
                _formatRemaining(diff),
                style: AppTypography.tabular(
                  Theme.of(context).textTheme.labelSmall ??
                      const TextStyle(fontSize: 10),
                ).copyWith(fontWeight: FontWeight.w700, color: color),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// One periodic timer shared by every countdown pill on screen. It runs only
/// while at least one pill listens.
class _SecondTicker extends ValueNotifier<int> {
  _SecondTicker._() : super(0);

  static final _SecondTicker instance = _SecondTicker._();

  Timer? _timer;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => value++);
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) {
      _timer?.cancel();
      _timer = null;
    }
  }
}
