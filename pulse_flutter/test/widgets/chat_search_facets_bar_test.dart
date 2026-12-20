import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/l10n/app_localizations.dart';
import 'package:pulse_flutter/providers/chat_facets_provider.dart';
import 'package:pulse_flutter/widgets/chat/chat_search_facets_bar.dart';

Widget _wrap(Widget child, {Locale locale = const Locale('ru')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('ChatSearchFacetsBar hides empty facet chips and selects result',
      (WidgetTester tester) async {
    int? selectedMsgId;
    int? toggledMask;

    await tester.pumpWidget(
      _wrap(
        ChatSearchFacetsBar(
          state: const ChatFacetsState(
            counts: ChatFacetCounts(linkCount: 3, amountCount: 0, dateCount: 2),
            activeMask: ChatFacetMask.link,
            results: <ChatFacetResultItem>[
              ChatFacetResultItem(
                msgId: 42,
                normDisplay: 'ni-os.ru',
                snippet: 'https://ni-os.ru/docs',
              ),
            ],
          ),
          onQueryChanged: (_) {},
          onToggleFacet: (int mask) => toggledMask = mask,
          onSelectResult: (int id) => selectedMsgId = id,
          onClose: () {},
        ),
      ),
    );

    expect(find.text('Ссылки 3'), findsOneWidget);
    expect(find.text('Даты 2'), findsOneWidget);
    expect(find.textContaining('Суммы'), findsNothing);

    await tester.tap(find.text('Даты 2'));
    expect(toggledMask, ChatFacetMask.date);

    await tester.tap(find.text('ni-os.ru'));
    expect(selectedMsgId, 42);
  });
}
