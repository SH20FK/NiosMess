import 'package:material_ui/material_ui.dart';

import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/providers/direct_bridge_provider.dart';

/// Compact M3E tonal badge indicating the active Direct Bridge route (#05).
class DirectBridgeBadge extends StatelessWidget {
  const DirectBridgeBadge({
    required this.route,
    this.speedBps = 0,
    this.isWeb = false,
    this.fallbackReason,
    super.key,
  });

  final BridgeRouteKind route;
  final int speedBps;
  final bool isWeb;
  final String? fallbackReason;

  String _formatSpeed(int bps) {
    if (bps <= 0) return '';
    final double mbps = bps / (1024 * 1024);
    if (mbps >= 1.0) {
      return '${mbps.toStringAsFixed(0)} MB/s';
    }
    final double kbps = bps / 1024;
    return '${kbps.toStringAsFixed(0)} KB/s';
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;

    final (String label, Color bg, Color fg, IconData icon) = isWeb
        ? (
            l10n.directBridgeRouteWebCloud,
            scheme.surfaceContainerHigh,
            scheme.onSurfaceVariant,
            Icons.cloud_done_outlined,
          )
        : switch (route) {
            BridgeRouteKind.lan => (
                l10n.directBridgeRouteLan,
                scheme.primaryContainer,
                scheme.onPrimaryContainer,
                Icons.wifi_tethering_rounded,
              ),
            BridgeRouteKind.direct => (
                l10n.directBridgeRouteDirect,
                scheme.secondaryContainer,
                scheme.onSecondaryContainer,
                Icons.bolt_rounded,
              ),
            BridgeRouteKind.relayFallback => (
                l10n.directBridgeRouteRelay,
                scheme.surfaceContainerHigh,
                scheme.onSurfaceVariant,
                Icons.cloud_outlined,
              ),
          };

    final String speedText = _formatSpeed(speedBps);
    final String fullLabel = speedText.isEmpty ? label : '$label · $speedText';

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: bg,
        shape: AppShape.controlBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 6),
            Text(
              fullLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
