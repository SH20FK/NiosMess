import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/services/ordinary_e2ee/ordinary_e2ee_service.dart';

class OrdinaryE2eeNotice extends ConsumerWidget {
  const OrdinaryE2eeNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(ordinaryE2eeProvider);
    if (service == null) return const SizedBox.shrink();
    final l = context.l10n;
    return ListenableBuilder(
      listenable: service,
      builder: (BuildContext context, _) {
        final bool visible = service.initialised && service.locked;
        return AnimatedSize(
          duration: context.reduceMotion
              ? Duration.zero
              : M3Durations.short4,
          curve: M3SpringCurves.spatialDefault,
          alignment: Alignment.topCenter,
          child: visible
              ? _NoticeSurface(
                  message: service.autoWaiting
                      ? l.inboxE2eeWaitingActiveDevice
                      : l.inboxE2eeWaitingKeys,
                  actionLabel: l.noticeOpen,
                  onOpen: () => context.push('/settings/e2ee'),
                )
              : const SizedBox.shrink(),
        );
      },
    );
  }
}

class _NoticeSurface extends StatelessWidget {
  const _NoticeSurface({
    required this.message,
    required this.actionLabel,
    required this.onOpen,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: scheme.surfaceContainerLow,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.28),
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Row(
            children: <Widget>[
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.primaryContainer,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                child: SizedBox.square(
                  dimension: 34,
                  child: Icon(
                    Icons.key_rounded,
                    size: 18,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: onOpen,
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                  visualDensity: const VisualDensity(
                    horizontal: -2,
                    vertical: -2,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  minimumSize: const Size(0, AppHeights.controlCompact),
                  elevation: 0,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  actionLabel,
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onPrimaryContainer,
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
