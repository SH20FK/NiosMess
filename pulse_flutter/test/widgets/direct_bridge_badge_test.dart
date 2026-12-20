import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/l10n/app_localizations.dart';
import 'package:pulse_flutter/providers/direct_bridge_provider.dart';
import 'package:pulse_flutter/widgets/direct_bridge_badge.dart';
import 'package:pulse_flutter/widgets/direct_bridge_progress.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('DirectBridgeBadge renders LAN, Direct, Relay, and Web labels',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrap(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DirectBridgeBadge(route: BridgeRouteKind.lan, speedBps: 42 * 1024 * 1024),
            DirectBridgeBadge(route: BridgeRouteKind.direct),
            DirectBridgeBadge(route: BridgeRouteKind.relayFallback),
            DirectBridgeBadge(route: BridgeRouteKind.relayFallback, isWeb: true),
          ],
        ),
      ),
    );
    expect(find.text('LAN · 42 MB/s'), findsOneWidget);
    expect(find.text('Direct'), findsOneWidget);
    expect(find.text('Relay'), findsOneWidget);
    expect(find.text('E2EE · Cloud'), findsOneWidget);
  });

  testWidgets('DirectBridgeProgress uses AppLoadingIndicator and fires cancel',
      (WidgetTester tester) async {
    bool cancelled = false;
    await tester.pumpWidget(
      _wrap(
        DirectBridgeProgress(
          transfer: const BridgeTransferState(
            transferId: 't1',
            fileName: 'video.mp4',
            route: BridgeRouteKind.lan,
            bytesDone: 50,
            bytesTotal: 100,
          ),
          onCancel: () => cancelled = true,
        ),
      ),
    );
    expect(find.byType(AppLoadingIndicator), findsOneWidget);
    await tester.tap(find.byType(IconButton));
    expect(cancelled, isTrue);
  });
}
