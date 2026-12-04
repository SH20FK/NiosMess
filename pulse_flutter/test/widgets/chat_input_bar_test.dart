import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/l10n/app_localizations.dart';
import 'package:pulse_flutter/models/api/sticker_model.dart';
import 'package:pulse_flutter/providers/sticker_provider.dart';
import 'package:pulse_flutter/features/chats/presentation/widgets/chat_input/chat_input_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeStickerSetsNotifier extends StickerSetsNotifier {
  _FakeStickerSetsNotifier(this._sets);
  final List<ApiStickerSet> _sets;

  @override
  Future<List<ApiStickerSet>> build() async => _sets;
}

Widget _wrapWidget({
  required Widget child,
  List<dynamic> overrides = const [],
}) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        useMaterial3: true,
        splashFactory: InkRipple.splashFactory,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6750A4)),
      ),
      home: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Align(
          alignment: Alignment.bottomCenter,
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  late TextEditingController controller;
  late FocusNode focusNode;

  setUp(() {
    controller = TextEditingController();
    focusNode = FocusNode();
  });

  tearDown(() {
    controller.dispose();
    focusNode.dispose();
  });

  group('ChatInputBar Widget & Motion Tests', () {
    testWidgets('reply context expands without replacing the composer', (tester) async {
      Widget input(int? reply) => _wrapWidget(
        child: ChatInputBar(
          inputController: controller,
          inputFocusNode: focusNode,
          isAiProcessing: false,
          uploadingMedia: false,
          editingMessageId: null,
          editingOriginalText: null,
          replyToMessageId: reply,
          replyPreviewText: 'Original',
          onSend: () {},
          onCommitEdit: () {},
          onCancelEdit: () {},
          onClearReply: () {},
          onAttachMedia: () {},
          onAiPressed: () {},
          onVoiceSend: (_) {},
          hapticsEnabled: false,
        ),
      );
      controller.text = 'Draft';
      await tester.pumpWidget(input(null));
      final panel = find.byKey(const ValueKey('reply-context-transition'));
      expect(tester.getSize(panel).height, 0);
      await tester.pumpWidget(input(42));
      await tester.pump(const Duration(milliseconds: 100));
      final midway = tester.getSize(panel).height;
      await tester.pumpAndSettle();
      final finished = tester.getSize(panel).height;
      expect(midway, greaterThan(0));
      expect(midway, lessThan(finished));
      expect(controller.text, 'Draft');
      expect(find.text('Original'), findsOneWidget);
    });
    testWidgets('renders input pill and action buttons in initial empty state', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWidget(
          child: ChatInputBar(
            inputController: controller,
            inputFocusNode: focusNode,
            isAiProcessing: false,
            uploadingMedia: false,
            editingMessageId: null,
            editingOriginalText: null,
            replyToMessageId: null,
            replyPreviewText: null,
            onSend: () {},
            onCommitEdit: () {},
            onCancelEdit: () {},
            onClearReply: () {},
            onAttachMedia: () {},
            onAiPressed: () {},
            onVoiceSend: (_) {},
            hapticsEnabled: false,
          ),
        ),
      );
      await tester.pump();

      // Text input field is present
      expect(find.byType(TextField), findsOneWidget);

      // Record button is shown when empty
      expect(find.byKey(const ValueKey<String>('record_action')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('send_action')), findsNothing);

      // Action icons
      expect(find.byIcon(Icons.emoji_emotions_outlined), findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    });

    testWidgets('typing text morphs record button into send button', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWidget(
          child: ChatInputBar(
            inputController: controller,
            inputFocusNode: focusNode,
            isAiProcessing: false,
            uploadingMedia: false,
            editingMessageId: null,
            editingOriginalText: null,
            replyToMessageId: null,
            replyPreviewText: null,
            onSend: () {},
            onCommitEdit: () {},
            onCancelEdit: () {},
            onClearReply: () {},
            onAttachMedia: () {},
            onAiPressed: () {},
            onVoiceSend: (_) {},
            hapticsEnabled: false,
          ),
        ),
      );
      await tester.pump();

      // Type text
      controller.text = 'Привет мир!';
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Record button disappears, send button appears
      expect(find.byKey(const ValueKey<String>('send_action')), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('record_action')), findsNothing);
    });

    testWidgets('emoji toggle button opens M3 segmented hub and backspace works', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWidget(
          overrides: [
            stickerSetsProvider.overrideWith(
              () => _FakeStickerSetsNotifier(const <ApiStickerSet>[]),
            ),
          ],
          child: ChatInputBar(
            inputController: controller,
            inputFocusNode: focusNode,
            isAiProcessing: false,
            uploadingMedia: false,
            editingMessageId: null,
            editingOriginalText: null,
            replyToMessageId: null,
            replyPreviewText: null,
            onSend: () {},
            onCommitEdit: () {},
            onCancelEdit: () {},
            onClearReply: () {},
            onAttachMedia: () {},
            onAiPressed: () {},
            onVoiceSend: (_) {},
            hapticsEnabled: false,
          ),
        ),
      );
      await tester.pump();

      // Tap emoji toggle button
      final emojiBtn = find.byIcon(Icons.emoji_emotions_outlined);
      expect(emojiBtn, findsOneWidget);
      await tester.tap(emojiBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Hub opens with tabs
      expect(find.text('Эмодзи'), findsOneWidget);
      expect(find.text('Стикеры'), findsOneWidget);
      expect(find.byIcon(Icons.backspace_outlined), findsOneWidget);

      // Icon changes to keyboard
      expect(find.byIcon(Icons.keyboard_rounded), findsOneWidget);

      // Test emoji backspace button
      controller.text = 'Привет😊';
      controller.selection = const TextSelection.collapsed(offset: 7);
      await tester.pump();

      final backspaceBtn = find.byIcon(Icons.backspace_outlined);
      await tester.tap(backspaceBtn);
      await tester.pump();

      expect(controller.text, 'Привет');

      // Tap Stickers tab
      final stickersTab = find.text('Стикеры');
      await tester.tap(stickersTab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // Stickers view is now active (showing empty state from fake provider)
      expect(find.text('Здесь пока нет стикеров'), findsOneWidget);
    });
  });

  group('Circle video entry', () {
    const MethodChannel cameraChannel = MethodChannel(
      'plugins.flutter.io/camera',
    );

    void installCameraMock(WidgetTester tester, {required String videoPath}) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        cameraChannel,
        (MethodCall call) async {
          switch (call.method) {
            case 'availableCameras':
              return <Map<String, Object?>>[
                <String, Object?>{
                  'name': 'fixture',
                  'lensFacing': 'front',
                  'sensorOrientation': 90,
                },
              ];
            case 'create':
              return <String, Object?>{'cameraId': 7};
            case 'initialize':
              scheduleMicrotask(() {
                tester.binding.defaultBinaryMessenger.handlePlatformMessage(
                  'flutter.io/cameraPlugin/camera7',
                  const StandardMethodCodec().encodeMethodCall(
                    const MethodCall('initialized', <String, Object?>{
                      'previewWidth': 640.0,
                      'previewHeight': 480.0,
                      'exposureMode': 'auto',
                      'exposurePointSupported': false,
                      'focusMode': 'auto',
                      'focusPointSupported': false,
                    }),
                  ),
                  (_) {},
                );
              });
              return <String, Object?>{};
            case 'stopVideoRecording':
              return videoPath;
            default:
              return null;
          }
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          cameraChannel,
          null,
        ),
      );
    }

    Widget compose({
      required void Function(String) onVoiceSend,
      void Function(String)? onCircleSend,
    }) {
      return _wrapWidget(
        child: ChatInputBar(
          inputController: controller,
          inputFocusNode: focusNode,
          isAiProcessing: false,
          uploadingMedia: false,
          editingMessageId: null,
          editingOriginalText: null,
          replyToMessageId: null,
          replyPreviewText: null,
          onSend: () {},
          onCommitEdit: () {},
          onCancelEdit: () {},
          onClearReply: () {},
          onAttachMedia: () {},
          onAiPressed: () {},
          onVoiceSend: onVoiceSend,
          onCircleSend: onCircleSend,
          hapticsEnabled: false,
        ),
      );
    }

    testWidgets('recorded circle goes to onCircleSend, never to the voice path', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      installCameraMock(tester, videoPath: '/tmp/circle.mp4');

      String? voicePath;
      String? circleResult;
      await tester.pumpWidget(
        compose(
          onVoiceSend: (String path) => voicePath = path,
          onCircleSend: (String path) => circleResult = path,
        ),
      );
      await tester.pump();

      // Desktop attach menu → circle recorder.
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Записать видеокружок'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      // Auto-start is on, so the recorder is already capturing.
      await tester.tap(find.byTooltip('Остановить запись'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(circleResult, '/tmp/circle.mp4');
      expect(voicePath, isNull);
    });
    testWidgets('circle entry is hidden when no onCircleSend handler exists', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await tester.pumpWidget(compose(onVoiceSend: (_) {}));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Записать видеокружок'), findsNothing);
      expect(find.byTooltip('Переключить на видеокружок'), findsNothing);
    });
  });
}
