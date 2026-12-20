import 'package:material_ui/material_ui.dart';

import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/app_symbols.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/chat_facets_provider.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

/// M3E in-chat search & deterministic facet chip bar (#07).
///
/// Renders `Links`, `Amounts`, and `Dates` `FilterChip`s with live counts,
/// automatically hiding any chip whose count is zero so small chats stay calm.
class ChatSearchFacetsBar extends StatelessWidget {
  const ChatSearchFacetsBar({
    required this.state,
    required this.onQueryChanged,
    required this.onToggleFacet,
    required this.onSelectResult,
    required this.onClose,
    super.key,
  });

  final ChatFacetsState state;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<int> onToggleFacet;
  final ValueChanged<int> onSelectResult;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final ChatFacetCounts counts = state.counts;
    final bool hasChips = !counts.isEmpty;
    final bool showResults =
        state.activeMask != 0 || state.query.trim().isNotEmpty;

    return Material(
      type: MaterialType.canvas,
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    autofocus: true,
                    onChanged: onQueryChanged,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: l10n.searchFacetHint,
                      prefixIcon: Icon(
                        AppSymbols.search,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: scheme.surfaceContainerHigh,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: l10n.directBridgeCancel,
                  icon: Icon(AppSymbols.close, color: scheme.onSurfaceVariant),
                  onPressed: onClose,
                ),
              ],
            ),
            if (hasChips) ...<Widget>[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    if (counts.linkCount > 0)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          selected: state.isFacetSelected(ChatFacetMask.link),
                          label: Text(
                              '${l10n.searchFacetLinks} ${counts.linkCount}'),
                          avatar: const Icon(AppSymbols.link, size: 16),
                          side: BorderSide.none,
                          backgroundColor: scheme.surfaceContainerHigh,
                          selectedColor: scheme.secondaryContainer,
                          onSelected: (_) {
                            HapticService.tap();
                            onToggleFacet(ChatFacetMask.link);
                          },
                        ),
                      ),
                    if (counts.amountCount > 0)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          selected: state.isFacetSelected(ChatFacetMask.amount),
                          label: Text(
                              '${l10n.searchFacetAmounts} ${counts.amountCount}'),
                          avatar: const Icon(Icons.payments_outlined, size: 16),
                          side: BorderSide.none,
                          backgroundColor: scheme.surfaceContainerHigh,
                          selectedColor: scheme.secondaryContainer,
                          onSelected: (_) {
                            HapticService.tap();
                            onToggleFacet(ChatFacetMask.amount);
                          },
                        ),
                      ),
                    if (counts.dateCount > 0)
                      FilterChip(
                        selected: state.isFacetSelected(ChatFacetMask.date),
                        label: Text(
                            '${l10n.searchFacetDates} ${counts.dateCount}'),
                        avatar: const Icon(AppSymbols.schedule, size: 16),
                        side: BorderSide.none,
                        backgroundColor: scheme.surfaceContainerHigh,
                        selectedColor: scheme.secondaryContainer,
                        onSelected: (_) {
                          HapticService.tap();
                          onToggleFacet(ChatFacetMask.date);
                        },
                      ),
                  ],
                ),
              ),
            ],
            if (state.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: AppLoadingIndicator(size: 24),
              )
            else if (showResults && state.results.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  l10n.searchFacetEmpty,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              )
            else if (showResults && state.results.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: state.results.length,
                  itemBuilder: (BuildContext context, int index) {
                    final ChatFacetResultItem item = state.results[index];
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: Text(
                        item.normDisplay.isNotEmpty
                            ? item.normDisplay
                            : item.snippet,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: item.normDisplay.isNotEmpty
                          ? Text(
                              item.snippet,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : null,
                      onTap: () {
                        HapticService.tap();
                        onSelectResult(item.msgId);
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
