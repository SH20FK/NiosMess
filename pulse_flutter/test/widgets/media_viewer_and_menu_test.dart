import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/nios_dismissible.dart';
import 'package:pulse_flutter/core/network/ws_media_fetcher.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/screens/media_viewer_screen.dart';
import 'package:pulse_flutter/widgets/message_context_menu_sheet.dart';

// 1x1 transparent PNG
final Uint8List _kSamplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

void main() {
  group('MediaViewerScreen & NiosDismissible', () {
    testWidgets(
      'album viewer renders counter, filmstrip, and bottom dock without overflow at 1.8x text',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        WsMediaFetcher.putMemoryCachedBytes(
          filePath: '/test/photo_1.png',
          bytes: _kSamplePng,
        );
        WsMediaFetcher.putMemoryCachedBytes(
          filePath: '/test/photo_2.png',
          bytes: _kSamplePng,
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              locale: const Locale('ru'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (BuildContext context, Widget? child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.8)),
                child: child!,
              ),
              home: const MediaViewerScreen(
                url: '/test/photo_1.png',
                mediaType: MediaType.image,
                playlist: <MediaViewerItem>[
                  MediaViewerItem(
                    url: '/test/photo_1.png',
                    mediaType: MediaType.image,
                    mediaName: 'photo_1.png',
                  ),
                  MediaViewerItem(
                    url: '/test/photo_2.png',
                    mediaType: MediaType.image,
                    mediaName: 'photo_2.png',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('1 / 2'), findsOneWidget);
        expect(find.text('Сохранить'), findsOneWidget);
        expect(find.text('Повернуть'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'NiosDismissible ignores vertical drag when enabled is false (zoomed photo)',
      (WidgetTester tester) async {
        bool dismissed = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NiosDismissible(
                enabled: false,
                onDismissed: () => dismissed = true,
                child: const SizedBox.expand(child: Text('Zoomed Photo')),
              ),
            ),
          ),
        );
        await tester.drag(find.text('Zoomed Photo'), const Offset(0, 420));
        await tester.pumpAndSettle();
        expect(dismissed, isFalse);
      },
    );
  });

  group('MessageContextMenuSheet Bento M3E', () {
    testWidgets(
      'renders Bento quick action strip without overflow at 1.8x text',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ApiMessage message = ApiMessage.fromJson(<String, dynamic>{
          'id': 10,
          'chat_id': 1,
          'sender_id': 2,
          'content': 'Привет, погнали тестить новый плеер!',
          'sent_at': '2026-12-06T12:00:00Z',
        });

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              locale: const Locale('ru'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (BuildContext context, Widget? child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.8)),
                child: child!,
              ),
              home: Scaffold(
                body: MessageContextMenuSheet(
                  message: message,
                  isMine: true,
                  isChannel: false,
                  amAdminOrOwner: false,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final AppLocalizations l10n = AppLocalizations.of(
          tester.element(find.byType(MessageContextMenuSheet)),
        )!;
        expect(find.text(l10n.chatReply), findsOneWidget);
        expect(find.text(l10n.chatCopyText), findsOneWidget);
        expect(find.text(l10n.chatResendTo), findsOneWidget);
        expect(find.text(l10n.chatEdit), findsOneWidget);
        expect(find.text(l10n.chatDelete), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
