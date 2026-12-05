import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';

/// Opens the report-reason picker and resolves with the chosen reason code
/// (`spam`, `scam`, …), or `null` when the sheet is dismissed.
Future<String?> showReportMessageSheet(BuildContext context) =>
    AppModal.showSheet<String>(
      context: context,
      builder: (BuildContext ctx) => const ReportMessageSheet(),
    );

class ReportMessageSheet extends StatelessWidget {
  const ReportMessageSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<(String code, IconData icon, String label)> reasons =
        <(String, IconData, String)>[
          ('spam', Icons.report_gmailerrorred_rounded, context.l10n.reportReasonSpam),
          ('scam', Icons.report_problem_rounded, context.l10n.reportReasonScam),
          ('illegal', Icons.gavel_rounded, context.l10n.reportReasonIllegal),
          ('copyright', Icons.copyright_rounded, 'Нарушение авторских прав (copyright)'),
          ('doxing', Icons.privacy_tip_rounded, 'Доксинг (личные данные)'),
          ('swatting', Icons.warning_amber_rounded, 'Сваттинг / угрозы безопасности'),
        ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              context.l10n.reportSelectReason,
              style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Выбранное сообщение и его текст будут переданы модераторам вместе с жалобой.',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            for (int i = 0; i < reasons.length; i++) ...<Widget>[
              Material(
                color: scheme.surfaceContainerHigh,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(i == 0 ? 22 : 6),
                    bottom: Radius.circular(i == reasons.length - 1 ? 22 : 6),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 2,
                  ),
                  leading: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.errorContainer,
                      shape: AppRadii.superellipse(12),
                    ),
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child: Icon(
                        reasons[i].$2,
                        color: scheme.onErrorContainer,
                        size: 19,
                      ),
                    ),
                  ),
                  title: Text(
                    reasons[i].$3,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                  onTap: () {
                    HapticService.tap();
                    Navigator.of(context).pop(reasons[i].$1);
                  },
                ),
              ),
              if (i < reasons.length - 1) const SizedBox(height: 2),
            ],
          ],
        ),
      ),
    );
  }
}
