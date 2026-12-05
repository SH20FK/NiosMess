import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/models/api/upload_models.dart';
import 'package:pulse_flutter/providers/upload_queue_provider.dart';
import 'package:pulse_flutter/widgets/motion/m3_spring_switcher.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

/// Shared human-readable upload stage label used by both overlays and document cards.
String formatUploadStageLabel(
  BuildContext context, {
  required UploadStage stage,
  UploadMetrics? metrics,
  int? queuePosition,
  double? progress,
  int? bytesSent,
  int? totalBytes,
  String? Function(int bytes)? formatSize,
}) {
  final int percent = ((progress ?? 0.0).clamp(0.0, 1.0) * 100).toInt();
  if (stage == UploadStage.failed) {
    return context.l10n.uploadFailedShort;
  }
  if (stage == UploadStage.queued) {
    return context.l10n.uploadQueuedPosition(queuePosition ?? 1);
  }
  if (stage == UploadStage.processing) {
    return context.l10n.uploadProcessingFile;
  }
  if (stage == UploadStage.sendingMessage) {
    return context.l10n.uploadSendingMessage;
  }
  final String speedStr = UploadSpeedTracker.formatSpeed(
    metrics?.smoothedBytesPerSecond ?? 0,
  );
  final String etaStr = UploadSpeedTracker.formatEta(metrics?.eta);
  final List<String> parts = <String>[];
  if (totalBytes != null && totalBytes > 0 && formatSize != null) {
    if (bytesSent != null && bytesSent > 0) {
      parts.add('$percent% · ${formatSize(bytesSent)} / ${formatSize(totalBytes)}');
    } else {
      parts.add('$percent% · ${formatSize(totalBytes)}');
    }
  } else {
    parts.add('$percent%');
  }
  if (speedStr.isNotEmpty) parts.add(speedStr);
  if (etaStr.isNotEmpty) parts.add(etaStr);
  return parts.join(' · ');
}

class UploadProgressOverlay extends StatelessWidget {
  const UploadProgressOverlay({
    required this.stage,
    this.metrics,
    this.queuePosition,
    required this.progress,
    this.bytesSent,
    this.totalBytes,
    required this.isMine,
    required this.scheme,
    this.isCircle = false,
    this.onCancel,
    this.onRetry,
    super.key,
  });

  final UploadStage stage;
  final UploadMetrics? metrics;
  final int? queuePosition;
  final double? progress;
  final int? bytesSent;
  final int? totalBytes;
  final bool isMine;
  final ColorScheme scheme;
  final bool isCircle;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double p = (progress ?? 0.0).clamp(0.0, 1.0);
    final int percent = (p * 100).toInt();

    final String progressLabel = formatUploadStageLabel(
      context,
      stage: stage,
      metrics: metrics,
      queuePosition: queuePosition,
      progress: p,
    );

    final bool isBusyStage =
        stage == UploadStage.processing || stage == UploadStage.sendingMessage;

    return ColoredBox(
      color: scheme.scrim.withValues(alpha: 0.44),
      child: Stack(
        children: [
          Center(
            child: M3SpringSwitcher(
              type: M3SwitcherType.fadeScale,
              duration: M3Durations.short3,
              child: Column(
                key: ValueKey<UploadStage>(stage),
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (stage == UploadStage.failed) ...[
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: scheme.errorContainer.withValues(alpha: 0.94),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.error_outline_rounded,
                        color: scheme.onErrorContainer,
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: scheme.surfaceContainerHigh.withValues(alpha: 0.94),
                      shape: const StadiumBorder(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Text(
                          progressLabel,
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.error,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        if (onRetry != null)
                          FilledButton(
                            onPressed: onRetry,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 34),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            child: Text(context.l10n.commonRetry),
                          ),
                        if (onCancel != null)
                          FilledButton.tonal(
                            onPressed: onCancel,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 34),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            child: Text(context.l10n.commonCancel),
                          ),
                      ],
                    ),
                  ] else ...[
                    Material(
                      color: scheme.surfaceContainerHigh.withValues(alpha: 0.92),
                      shape: const CircleBorder(),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (stage == UploadStage.queued)
                              Icon(
                                Icons.hourglass_top_rounded,
                                size: 20,
                                color: scheme.primary,
                              )
                            else if (isBusyStage)
                              AppLoadingIndicator(
                                size: 30,
                                color: scheme.primary,
                              ),
                            if (onCancel != null)
                              IconButton(
                                tooltip: context.l10n.commonCancel,
                                onPressed: onCancel,
                                padding: EdgeInsets.zero,
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: scheme.onSurface,
                                  size: 20,
                                ),
                              )
                            else if (!isBusyStage && stage != UploadStage.queued)
                              Text(
                                '$percent%',
                                style: AppTypography.tabular(
                                  textTheme.labelSmall ??
                                      const TextStyle(fontSize: 11),
                                ).copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Material(
                      color: scheme.surfaceContainerHigh.withValues(alpha: 0.92),
                      shape: const StadiumBorder(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Text(
                          progressLabel,
                          style: AppTypography.tabular(
                            textTheme.labelSmall ??
                                const TextStyle(fontSize: 11),
                          ).copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (!isCircle && stage != UploadStage.failed)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: AppLoadingIndicator(
                value: isBusyStage
                    ? null
                    : (stage == UploadStage.queued
                          ? 0.0
                          : (p > 0.01 ? p : null)),
                minHeight: 3.0,
                color: scheme.primary,
                backgroundColor: scheme.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

