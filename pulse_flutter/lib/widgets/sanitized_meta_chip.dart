import 'package:material_ui/material_ui.dart';

import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/theme/app_symbols.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/models/sanitized_attachment_report.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

/// Compact M3E tonal chip displaying attachment Privacy Hygiene status (#14).
///
/// Uses `surfaceContainerHigh` + `RoundedSuperellipseBorder` (zero `BoxShadow`),
/// shows `AppLoadingIndicator` while inspecting large files, preserves signed
/// PDFs unconditionally, and allows a single-file `keepOriginal` opt-out via
/// `AppModal.showSheet`.
class SanitizedMetaChip extends StatelessWidget {
  const SanitizedMetaChip({
    required this.report,
    this.onToggleKeepOriginal,
    super.key,
  });

  final SanitizedAttachmentReport report;
  final VoidCallback? onToggleKeepOriginal;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;

    final String label;
    final Color bg;
    final Color fg;
    if (report.isLoading) {
      label = l10n.sanitizedSheetTitle;
      bg = scheme.surfaceContainerHigh;
      fg = scheme.onSurfaceVariant;
    } else if (report.isSignedPdf) {
      label = l10n.sanitizedPdfSignedBadge;
      bg = scheme.secondaryContainer;
      fg = scheme.onSecondaryContainer;
    } else if (report.keepOriginal) {
      label = l10n.sanitizedKeepOriginalActive;
      bg = scheme.surfaceContainerHighest;
      fg = scheme.onSurfaceVariant;
    } else if (report.hasSensitiveMetadata || report.modified) {
      label = l10n.sanitizedBadgeShort;
      bg = scheme.surfaceContainerHigh;
      fg = scheme.primary;
    } else {
      label = l10n.sanitizedBadgeClean;
      bg = scheme.surfaceContainerHigh;
      fg = scheme.onSurfaceVariant;
    }

    return Material(
      color: bg,
      shape: AppShape.controlBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: report.isLoading ? null : () => _openDetailsSheet(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (report.isLoading)
                SizedBox.square(
                  dimension: 14,
                  child: AppLoadingIndicator(size: 14, color: fg),
                )
              else
                Icon(
                  report.isSignedPdf ? AppSymbols.security : AppSymbols.shield,
                  size: 16,
                  color: fg,
                ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openDetailsSheet(BuildContext context) {
    final l10n = context.l10n;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<String> tags = <String>[
      if (report.removedGps) l10n.sanitizedTagGps,
      if (report.removedCamera) l10n.sanitizedTagCamera,
      if (report.removedTimestamp) l10n.sanitizedTagTimestamp,
      if (report.removedXmpIptc) l10n.sanitizedTagXmp,
      if (report.removedPdfInfo) l10n.sanitizedTagPdfInfo,
    ];

    return AppModal.showSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.sanitizedSheetTitle,
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                if (report.isSignedPdf) ...<Widget>[
                  Text(
                    l10n.sanitizedSheetSignedDesc,
                    style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonal(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      child: Text(l10n.sanitizedSheetKeepSignature),
                    ),
                  ),
                ] else ...<Widget>[
                  if (tags.isNotEmpty) ...<Widget>[
                    Text(
                      l10n.sanitizedSheetRemovedLabel,
                      style: Theme.of(sheetContext)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: tags
                          .map(
                            (String tag) => Chip(
                              label: Text(tag),
                              side: BorderSide.none,
                              backgroundColor: scheme.surfaceContainerHigh,
                            ),
                          )
                          .toList(growable: false),
                    ),
                    const SizedBox(height: 12),
                  ] else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        l10n.sanitizedBadgeClean,
                        style: Theme.of(sheetContext)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  if (onToggleKeepOriginal != null)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.sanitizedKeepOriginal),
                      value: report.keepOriginal,
                      onChanged: (_) {
                        final bool wasKept = report.keepOriginal;
                        onToggleKeepOriginal!();
                        Navigator.of(sheetContext).pop();
                        AppToast.showSuccess(
                          context,
                          wasKept
                              ? l10n.sanitizedRestoredToast
                              : l10n.sanitizedKeptOriginalToast,
                        );
                      },
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
