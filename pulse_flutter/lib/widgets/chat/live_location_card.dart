import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/live_location.dart';
import 'package:pulse_flutter/providers/live_location_provider.dart';

class LiveLocationComposerView extends StatelessWidget {
  const LiveLocationComposerView({
    required this.onSelectDuration,
    this.onBack,
    this.onClose,
    super.key,
  });

  final ValueChanged<Duration> onSelectDuration;
  final VoidCallback? onBack;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    const List<({Duration duration, String title, String subtitle})> options = [
      (
        duration: Duration(minutes: 15),
        title: '15 минут',
        subtitle: 'Быстрая встреча или дорога',
      ),
      (
        duration: Duration(hours: 1),
        title: '1 час',
        subtitle: 'Долгая прогулка или поездка',
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (onBack != null) ...[
                IconButton.filledTonal(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () {
                    HapticService.tap();
                    onBack!();
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                  style: IconButton.styleFrom(
                    fixedSize: const Size(36, 36),
                    backgroundColor: scheme.surfaceContainerHigh,
                    foregroundColor: scheme.onSurface,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.primaryContainer,
                  shape: AppRadii.superellipse(11),
                ),
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    Icons.location_on_rounded,
                    size: 20,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  onBack != null ? 'Геопозиция' : 'Передавать геопозицию',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleLarge?.copyWith(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onClose != null)
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: scheme.surfaceContainerHigh,
              shape: AppRadii.superellipse(18),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Передача завершится автоматически. Остановить её можно в сообщении. Если приложение закрыто системой, координаты перестанут обновляться.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < options.length; i++) ...[
            Material(
              color: i == 0
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHigh,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(i == 0 ? 22 : 6),
                  bottom: Radius.circular(i == options.length - 1 ? 22 : 6),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  HapticService.tap();
                  onSelectDuration(options[i].duration);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: i == 0
                              ? scheme.primary.withValues(alpha: 0.14)
                              : scheme.secondaryContainer,
                          shape: AppRadii.superellipse(11),
                        ),
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: Icon(
                            Icons.schedule_rounded,
                            size: 19,
                            color: i == 0
                                ? scheme.onPrimaryContainer
                                : scheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              options[i].title,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: i == 0
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurface,
                              ),
                            ),
                            Text(
                              options[i].subtitle,
                              style: textTheme.bodySmall?.copyWith(
                                color: i == 0
                                    ? scheme.onPrimaryContainer.withValues(
                                        alpha: 0.78,
                                      )
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: i == 0
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (i < options.length - 1) const SizedBox(height: 2),
          ],
        ],
      ),
    );
  }
}

class LocationIcon extends StatelessWidget {
  const LocationIcon({this.color, super.key});
  final Color? color;
  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 10c0 6-8 12-8 12S4 16 4 10a8 8 0 1 1 16 0Z"/><circle cx="12" cy="10" r="3"/></svg>',
    width: 20,
    height: 20,
    colorFilter: ColorFilter.mode(
      color ?? Theme.of(context).colorScheme.onSurfaceVariant,
      BlendMode.srcIn,
    ),
  );
}

Future<void> startLiveLocationSharing(
  BuildContext context,
  WidgetRef ref,
  int chatId,
  Duration duration,
) async {
  final service = ref.read(liveLocationProvider);
  if (service == null || !context.mounted) return;
  try {
    AppToast.showInfo(context, 'Определяю геопозицию…');
    await service.start(chatId, duration);
    if (context.mounted) {
      AppToast.showSuccess(context, 'Передача геопозиции началась');
    }
  } catch (e) {
    if (context.mounted) AppToast.showError(context, e);
  }
}

Future<void> showLiveLocationComposer(
  BuildContext context,
  WidgetRef ref,
  int chatId,
) async {
  final service = ref.read(liveLocationProvider);
  if (service == null) return;
  final duration = await AppModal.showSheet<Duration>(
    context: context,
    builder: (ctx) => SafeArea(
      child: LiveLocationComposerView(
        onSelectDuration: (Duration selected) =>
            Navigator.of(ctx).pop(selected),
        onClose: () => Navigator.of(ctx).pop(),
      ),
    ),
  );
  if (duration == null || !context.mounted) return;
  await startLiveLocationSharing(context, ref, chatId, duration);
}

class LiveLocationCard extends ConsumerStatefulWidget {
  const LiveLocationCard({
    required this.location,
    required this.chatId,
    required this.foreground,
    super.key,
  });
  final LiveLocation location;
  final int chatId;
  final Color foreground;
  @override
  ConsumerState<LiveLocationCard> createState() => _LiveLocationCardState();
}

class _LiveLocationCardState extends ConsumerState<LiveLocationCard> {
  Timer? _timer;
  bool _stopping = false;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant LiveLocationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (widget.location.activeAt(DateTime.now().toUtc())) {
      _timer = Timer.periodic(const Duration(seconds: 15), (_) {
        if (!mounted) return;
        if (!widget.location.activeAt(DateTime.now().toUtc())) {
          _timer?.cancel();
          _timer = null;
        }
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(liveLocationChangesProvider);
    final service = ref.read(liveLocationProvider);
    final location = widget.location;
    final sharing = service?.isSharing(widget.chatId, location.id) == true;
    final active =
        location.activeAt(DateTime.now().toUtc()) &&
        service?.stopped.contains(location.id) != true;
    final time = TimeOfDay.fromDateTime(
      location.updatedAt.toLocal(),
    ).format(context);
    final until = TimeOfDay.fromDateTime(
      location.expiresAt.toLocal(),
    ).format(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextTheme textTheme = theme.textTheme;
    final Color fg = widget.foreground;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: fg.withValues(alpha: 0.12),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: Icon(Icons.location_on_rounded, color: fg, size: 19),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.l10n.liveLocationTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: active
                      ? scheme.primary.withValues(alpha: 0.16)
                      : fg.withValues(alpha: 0.08),
                  shape: const StadiumBorder(),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (active) ...[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        active
                            ? context.l10n.liveLocationActiveBadge
                            : context.l10n.liveLocationExpiredBadge,
                        style: textTheme.labelSmall?.copyWith(
                          color: active ? scheme.primary : fg.withValues(alpha: 0.72),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: fg.withValues(alpha: 0.07),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${location.latitude.toStringAsFixed(5)}, ${location.longitude.toStringAsFixed(5)}',
                    style: AppTypography.tabular(
                      textTheme.bodyMedium ?? const TextStyle(fontSize: 14),
                    ).copyWith(color: fg, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${context.l10n.liveLocationUpdatedAgo(time)} · ${context.l10n.liveLocationAccuracyMeters(location.accuracy.round())}',
                    style: AppTypography.tabular(
                      textTheme.labelSmall ?? const TextStyle(fontSize: 11),
                    ).copyWith(color: fg.withValues(alpha: 0.78)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    active
                        ? context.l10n.liveLocationLeftShort(until)
                        : context.l10n.liveLocationExpiredBadge,
                    style: AppTypography.tabular(
                      textTheme.labelSmall ?? const TextStyle(fontSize: 11),
                    ).copyWith(color: fg.withValues(alpha: 0.72)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton.tonalIcon(
                onPressed: () async {
                  HapticService.tap();
                  // Explicit user click opens the external map; there are no automatic map requests.
                  final uri =
                      Uri.https('www.openstreetmap.org', '/', {
                        'mlat': '${location.latitude}',
                        'mlon': '${location.longitude}',
                      }).replace(
                        fragment:
                            'map=16/${location.latitude}/${location.longitude}',
                      );
                  if (!await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      ) &&
                      context.mounted) {
                    AppToast.showError(context, context.l10n.liveLocationOpenFailed);
                  }
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: const StadiumBorder(),
                  backgroundColor: fg.withValues(alpha: 0.14),
                  foregroundColor: fg,
                ),
                icon: const Icon(Icons.map_rounded, size: 17),
                label: Text(context.l10n.liveLocationOpenMap),
              ),
              if (sharing && active)
                FilledButton.tonalIcon(
                  onPressed: _stopping
                      ? null
                      : () async {
                          HapticService.destructive();
                          setState(() => _stopping = true);
                          try {
                            await service!.stop(widget.chatId);
                          } catch (_) {
                            if (context.mounted) {
                              AppToast.showInfo(
                                context,
                                context.l10n.liveLocationExpiredBadge,
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _stopping = false);
                          }
                        },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: const StadiumBorder(),
                    backgroundColor: scheme.errorContainer,
                    foregroundColor: scheme.onErrorContainer,
                  ),
                  icon: const Icon(Icons.stop_circle_outlined, size: 17),
                  label: Text(context.l10n.liveLocationStop),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
