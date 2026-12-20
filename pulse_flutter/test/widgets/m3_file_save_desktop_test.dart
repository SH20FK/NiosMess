import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/network/web_socket_client.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/widgets/m3_file_preview_bottom_sheet.dart';
import 'package:universal_io/io.dart';

class _SilentUiSettingsNotifier extends UiSettingsNotifier {
  @override
  UiSettingsState build() => const UiSettingsState.defaults().copyWith(
    soundEffects: false,
    haptics: false,
  );
}

void main() {
  group('M3FilePreviewBottomSheet desktop save', () {
    test(
      'sanitizeSaveFileName handles traversal, control chars, DOS names and UTF-8 byte caps',
      () {
        expect(
          sanitizeSaveFileName('../../secret/report:2026?.pdf'),
          'report_2026_.pdf',
        );
        expect(sanitizeSaveFileName('   '), 'download');
        expect(sanitizeSaveFileName('..'), 'download');
        expect(sanitizeSaveFileName('///'), 'download');
        expect(sanitizeSaveFileName(r'\\'), 'download');
        expect(sanitizeSaveFileName('...'), 'download');
        expect(sanitizeSaveFileName('..\x00'), 'download');
        expect(sanitizeSaveFileName('a\x00b\nc\x7fd.txt'), 'a_b_c_d.txt');
        expect(sanitizeSaveFileName('report. '), 'report');
        expect(sanitizeSaveFileName('C:secret.txt'), 'secret.txt');
        expect(
          sanitizeSaveFileName(r'C:\Users\name\photo.png'),
          'photo.png',
        );
        expect(sanitizeSaveFileName('CON.txt'), '_CON.txt');
        expect(sanitizeSaveFileName('nul'), '_nul');
        expect(sanitizeSaveFileName('lpt1.tar.gz'), '_lpt1.tar.gz');

        final String longCyrillic = '${'Б' * 160}.pdf';
        final String truncated = sanitizeSaveFileName(longCyrillic);
        expect(truncated.endsWith('.pdf'), isTrue);
        expect(utf8.encode(truncated).length, lessThanOrEqualTo(200));
      },
    );

    testWidgets(
      'saveM3File creates missing desktop directory, avoids directory collisions and shows toast',
      (tester) async {
        final Directory rootTemp = Directory.systemTemp.createTempSync(
          'niosmess-desktop-save-',
        );
        final Directory missingDir = Directory('${rootTemp.path}/nested/sub');
        final Directory collisionDir = Directory('${rootTemp.path}/collision');
        collisionDir.createSync(recursive: true);
        Directory('${collisionDir.path}/doc_1.bin').createSync();
        addTearDown(() {
          if (rootTemp.existsSync()) {
            rootTemp.deleteSync(recursive: true);
          }
        });

        late BuildContext capturedContext;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              uiSettingsProvider.overrideWith(_SilentUiSettingsNotifier.new),
            ],
            child: MaterialApp(
              locale: const Locale('ru'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    capturedContext = context;
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        );

        final Uint8List firstBytes = Uint8List.fromList(<int>[1, 2, 3, 4]);
        final Uint8List secondBytes = Uint8List.fromList(<int>[5, 6, 7, 8]);

        expect(missingDir.existsSync(), isFalse);
        await tester.runAsync(() async {
          await saveM3File(
            context: capturedContext,
            fileName: '../nested/doc:1.bin',
            fileSize: firstBytes.length,
            fileBytes: firstBytes,
            desktopSaveDir: () async => missingDir,
          );
        });
        await tester.pump();

        final File createdFile = File('${missingDir.path}/doc_1.bin');
        expect(createdFile.existsSync(), isTrue);
        expect(createdFile.readAsBytesSync(), firstBytes);
        expect(find.text('Файл сохранён'), findsOneWidget);

        await tester.runAsync(() async {
          await saveM3File(
            context: capturedContext,
            fileName: '../nested/doc:1.bin',
            fileSize: secondBytes.length,
            fileBytes: secondBytes,
            desktopSaveDir: () async => collisionDir,
          );
        });
        await tester.pump();

        final File deduplicatedFile = File('${collisionDir.path}/doc_1 (1).bin');
        expect(deduplicatedFile.existsSync(), isTrue);
        expect(deduplicatedFile.readAsBytesSync(), secondBytes);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tapping Save in showM3FilePreview pops sheet and still shows success toast',
      (tester) async {
        final Directory tempDir = Directory.systemTemp.createTempSync(
          'niosmess-sheet-save-',
        );
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        final Uint8List payload = Uint8List.fromList(<int>[9, 8, 7, 6]);
        final WebSocketClient wsClient = WebSocketClient(
          baseUrl: 'https://example.invalid',
          readToken: () => null,
        );
        addTearDown(wsClient.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              uiSettingsProvider.overrideWith(_SilentUiSettingsNotifier.new),
              webSocketClientProvider.overrideWithValue(wsClient),
            ],
            child: MaterialApp(
              locale: const Locale('ru'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: FilledButton(
                      onPressed: () => showM3FilePreview(
                        context: context,
                        fileName: 'archive.zip',
                        fileSize: payload.length,
                        fileBytes: payload,
                        desktopSaveDir: () async => tempDir,
                      ),
                      child: const Text('Open preview'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open preview'));
        await tester.pumpAndSettle();

        expect(find.text('Сохранить'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byIcon(Icons.save_alt_rounded));
        await tester.pump();
        expect(tester.takeException(), isNull);
        final File saved = File(p.join(tempDir.path, 'archive.zip'));
        for (int i = 0;
            i < 50 && find.text('Файл сохранён').evaluate().isEmpty;
            i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.text('Сохранить'),
          findsNothing,
          reason: 'Sheet should pop when Save is tapped',
        );
        expect(saved.existsSync(), isTrue);
        expect(saved.readAsBytesSync(), payload);
        expect(find.text('Файл сохранён'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
