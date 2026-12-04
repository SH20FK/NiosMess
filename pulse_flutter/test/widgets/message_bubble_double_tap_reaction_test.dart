import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/l10n/app_localizations.dart';
import 'package:pulse_flutter/models/api/sticker_model.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/features/chats/presentation/widgets/message_bubble/message_bubble.dart';

/// UI settings with a fixed double-tap reaction emoji and every feedback
/// channel off, so the test observes nothing but the callback.
class _Settings extends UiSettingsNotifier {
  _Settings(this.doubleTapReactionEmoji);

  final String doubleTapReactionEmoji;

  @override
  UiSettingsState build() => const UiSettingsState.defaults().copyWith(
    doubleTapReactionEmoji: doubleTapReactionEmoji,
    haptics: false,
    soundEffects: false,
  );
}

void main() {
  // A sticker without a media URL renders its emoji placeholder, which keeps
  // the harness free of network images and video players.
  Widget buildStickerBubble({
    required String doubleTapReactionEmoji,
    required ValueChanged<String> onReactionTap,
  }) {
    return ProviderScope(
      overrides: [
        uiSettingsProvider.overrideWith(
          () => _Settings(doubleTapReactionEmoji),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6750A4)),
        ),
        home: Scaffold(
          body: MessageBubble(
            text: '',
            formattedTime: '12:00',
            isMine: false,
            chatId: 101,
            isSticker: true,
            sticker: const ApiSticker(id: 7, url: '', emoji: '🐱'),
            // Keeps the single-tap path (sticker set sheet) out of the test.
            onStickerTap: () {},
            onReactionTap: onReactionTap,
          ),
        ),
      ),
    );
  }

  /// The sticker's own ink surface: the placeholder emoji is inside it.
  Finder stickerSurface() =>
      find.ancestor(of: find.text('🐱'), matching: find.byType(InkWell)).first;

  Future<void> doubleTapSticker(WidgetTester tester) async {
    final Finder surface = stickerSurface();
    await tester.tap(surface);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(surface);
    // Past kDoubleTapTimeout: a rejected double tap would fire onTap here.
    await tester.pump(const Duration(milliseconds: 400));
  }

  group('MessageBubble sticker double-tap reaction', () {
    testWidgets('double tap sends the configured emoji', (
      WidgetTester tester,
    ) async {
      final List<String> reactions = <String>[];
      await tester.pumpWidget(
        buildStickerBubble(
          doubleTapReactionEmoji: '🔥',
          onReactionTap: reactions.add,
        ),
      );
      await tester.pump();
      expect(stickerSurface(), findsOneWidget);

      await doubleTapSticker(tester);

      expect(reactions, <String>['🔥']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('double tap sends the emoji trimmed of surrounding spaces', (
      WidgetTester tester,
    ) async {
      final List<String> reactions = <String>[];
      await tester.pumpWidget(
        buildStickerBubble(
          doubleTapReactionEmoji: '  🔥 ',
          onReactionTap: reactions.add,
        ),
      );
      await tester.pump();

      await doubleTapSticker(tester);

      expect(reactions, <String>['🔥']);
      expect(tester.takeException(), isNull);
    });

    for (final (String label, String emoji) in <(String, String)>[
      ('empty', ''),
      ('whitespace only', '   '),
    ]) {
      testWidgets('double tap with a blank setting ($label) sends nothing', (
        WidgetTester tester,
      ) async {
        final List<String> reactions = <String>[];
        await tester.pumpWidget(
          buildStickerBubble(
            doubleTapReactionEmoji: emoji,
            onReactionTap: reactions.add,
          ),
        );
        await tester.pump();

        await doubleTapSticker(tester);

        expect(reactions, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
