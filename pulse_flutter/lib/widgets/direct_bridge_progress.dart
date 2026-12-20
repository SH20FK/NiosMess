import 'package:material_ui/material_ui.dart';

import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/app_symbols.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/direct_bridge_provider.dart';
import 'package:pulse_flutter/widgets/direct_bridge_badge.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

/// Repaint-isolated Direct Bridge transfer progress strip (#05).
///
/// Uses `AppLoadingIndicator(value: ...)` exclusively (zero direct
/// `LinearProgressIndicator`/`CircularProgressIndicator`) and `Clip.none`
/// to avoid save-layers inside scrolling chat lists.
class DirectBridgeProgress extends StatelessWidget {
  const DirectBridgeProgress({
    required this.transfer,
    required this.onCancel,
    this.isWeb = false,
    super.key,
  });

  final BridgeTransferState transfer;
  final VoidCallback onCancel;
  final bool isWeb;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: <Widget>[
            DirectBridgeBadge(
              route: transfer.route,
              speedBps: transfer.speedBps,
              isWeb: isWeb,
              fallbackReason: transfer.fallbackReason,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    transfer.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: scheme.onSurface,
                        ),
                  ),
                  const SizedBox(height: 4),
                  AppLoadingIndicator(
                    value: transfer.progress,
                    minHeight: 4,
                    color: scheme.primary,
                    semanticsLabel: transfer.fileName,
                  ),
                ],
              ),
            ),
            if (transfer.isActive)
              IconButton(
                tooltip: l10n.directBridgeCancel,
                icon: Icon(
                  AppSymbols.close,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
                onPressed: () {
                  HapticService.tap();
                  onCancel();
                },
              ),
          ],
        ),
      ),
    );
  }
}
