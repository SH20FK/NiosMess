import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/l10n/app_localizations.dart';
import 'package:pulse_flutter/models/sanitized_attachment_report.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:pulse_flutter/widgets/sanitized_meta_chip.dart';

Widget _wrap(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('SanitizedMetaChip renders loading, sanitized, signedPdf, and keepOriginal',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrap(const SanitizedMetaChip(report: SanitizedAttachmentReport.loading())),
    );
    expect(find.byType(AppLoadingIndicator), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        const SanitizedMetaChip(
          report: SanitizedAttachmentReport(
            mediaKind: 'jpeg',
            removedGps: true,
            removedCamera: true,
          ),
        ),
        locale: const Locale('ru'),
      ),
    );
    expect(find.text('Без GPS и камеры'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        const SanitizedMetaChip(
          report: SanitizedAttachmentReport(
            mediaKind: 'pdf',
            isSignedPdf: true,
          ),
        ),
      ),
    );
    expect(find.text('Signature preserved, metadata untouched'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        const SanitizedMetaChip(
          report: SanitizedAttachmentReport(
            mediaKind: 'jpeg',
            removedGps: true,
            keepOriginal: true,
          ),
        ),
      ),
    );
    expect(find.text('Sending original metadata'), findsOneWidget);
  });
}
