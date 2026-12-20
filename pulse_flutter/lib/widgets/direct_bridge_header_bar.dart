import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/services/direct_bridge_platform.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/direct_bridge_provider.dart';
import 'package:pulse_flutter/widgets/direct_bridge_badge.dart';
import 'package:pulse_flutter/widgets/direct_bridge_progress.dart';

/// Compact Direct Bridge bar mounted inside Saved Messages (`isSaved == true`).
///
/// On Web renders a calm non-clickable `E2EE · Cloud` status badge with zero
/// dead buttons.
class DirectBridgeHeaderBar extends ConsumerWidget {
  const DirectBridgeHeaderBar({
    this.onPasteFromDevice,
    super.key,
  });

  final VoidCallback? onPasteFromDevice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DirectBridgeState state = ref.watch(directBridgeProvider);
    final BridgeTransferState? active = state.latestActive;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final bool isWeb = kIsWeb || !DirectBridgePlatform.isP2pSupported;

    return ColoredBox(
      color: scheme.surfaceContainerLow,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: <Widget>[
                DirectBridgeBadge(
                  route: state.activeRoute,
                  isWeb: isWeb,
                ),
                const Spacer(),
                if (!isWeb && onPasteFromDevice != null)
                  TextButton.icon(
                    onPressed: () {
                      HapticService.tap();
                      onPasteFromDevice!();
                    },
                    icon: const Icon(Icons.content_paste_go_rounded, size: 16),
                    label: Text(l10n.directBridgePasteFromDevice),
                  ),
              ],
            ),
          ),
          if (active != null)
            DirectBridgeProgress(
              transfer: active,
              isWeb: isWeb,
              onCancel: () => ref
                  .read(directBridgeProvider.notifier)
                  .cancel(active.transferId),
            ),
        ],
      ),
    );
  }
}
