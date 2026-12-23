import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/theme/avatar_shape.dart';
import 'package:pulse_flutter/providers/upload_queue_provider.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_text_renderer.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji.dart';
import 'package:pulse_flutter/widgets/motion/m3_morphing_icon.dart';
import 'package:pulse_flutter/widgets/motion/m3_staggered_list.dart';

class _FakeUploadQueueNotifier extends UploadQueueNotifier {
  _FakeUploadQueueNotifier(this._initial);

  final Map<String, UploadTask> _initial;

  @override
  Map<String, UploadTask> build() => _initial;

  void setQueue(Map<String, UploadTask> next) => state = next;
}

UploadTask _task({
  required String id,
  required int chatId,
  double progress = 0.0,
  UploadStatus status = UploadStatus.uploading,
  UploadStage stage = UploadStage.uploading,
}) {
  return UploadTask(
    localId: id,
    chatId: chatId,
    filePath: '/tmp/$id.bin',
    filename: '$id.bin',
    mediaSubtype: 'file',
    fileSize: 1024,
    progress: progress,
    status: status,
    stage: stage,
  );
}

void main() {
  group('spec_01 & spec_02: customEmojiSpans & InteractiveMessageText', () {
    test('empty string returns empty span list', () {
      final spans = customEmojiSpans('', const TextStyle(fontSize: 14));
      expect(spans, isEmpty);
    });

    test('text without colon takes fast path and keeps style', () {
      const style = TextStyle(fontSize: 16);
      final spans = customEmojiSpans('Привет мир', style);
      expect(spans.length, 1);
      final span = spans.single as TextSpan;
      expect(span.text, 'Привет мир');
      expect(span.style, same(style));
    });

    testWidgets('escaped markers, bold and escaped emoji colon parse cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: InteractiveMessageText(
                text: r'Обычный \*текст\* и **жирный** и \\ слэш',
                baseStyle: const TextStyle(fontSize: 14),
                isMine: false,
                scheme: ColorScheme.fromSeed(seedColor: Colors.blue),
              ),
            ),
          ),
        ),
      );
      final richText = tester.widget<RichText>(find.byType(RichText));
      final plain = richText.text.toPlainText();
      expect(plain, r'Обычный *текст* и жирный и \ слэш');
    });
  });

  group('spec_05: AvatarShape.squircle uses ClipRSuperellipse', () {
    testWidgets('renders ClipRSuperellipse without throwing', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AvatarShape.squircle.clip(
              const SizedBox(width: 48, height: 48),
              48,
            ),
          ),
        ),
      );
      expect(find.byType(ClipRSuperellipse), findsOneWidget);
      expect(find.byType(ClipPath), findsNothing);
    });
  });

  group('spec_06: M3StaggeredItem & M3MorphingIcon use FadeTransition', () {
    testWidgets('M3StaggeredItem animates and disposes cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: M3StaggeredItem(
              index: 0,
              child: Text('Row 0'),
            ),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(M3StaggeredItem),
          matching: find.byType(FadeTransition),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(M3StaggeredItem),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('M3MorphingIcon animates icon switch and prop updates cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: M3MorphingIcon(icon: Icons.favorite_border_rounded),
          ),
        ),
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: M3MorphingIcon(icon: Icons.favorite_rounded),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        find.descendant(
          of: find.byType(M3MorphingIcon),
          matching: find.byType(FadeTransition),
        ),
        findsNWidgets(2),
      );
      expect(
        find.descendant(
          of: find.byType(M3MorphingIcon),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: M3MorphingIcon(
              icon: Icons.favorite_rounded,
              color: Colors.red,
              size: 28,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('spec_07: uploadQueueProvider isolation & topology key', () {
    test(
      'activeChatUploadsProvider preserves identical list for unrelated chat',
      () {
        final t1 = _task(id: 'a', chatId: 1, progress: 0.1);
        final t2 = _task(id: 'b', chatId: 2, progress: 0.2);
        final container = ProviderContainer(
          overrides: [
            uploadQueueProvider.overrideWith(
              () => _FakeUploadQueueNotifier({'a': t1, 'b': t2}),
            ),
          ],
        );
        addTearDown(container.dispose);

        final firstChat1 = container.read(activeChatUploadsProvider(1));
        final firstChat2 = container.read(activeChatUploadsProvider(2));
        expect(() => firstChat1.add(t2), throwsUnsupportedError);

        final notifier =
            container.read(uploadQueueProvider.notifier)
                as _FakeUploadQueueNotifier;
        notifier.setQueue({
          'a': t1.copyWith(progress: 0.5),
          'b': t2,
        });

        final nextChat1 = container.read(activeChatUploadsProvider(1));
        final nextChat2 = container.read(activeChatUploadsProvider(2));
        expect(identical(nextChat2, firstChat2), isTrue);
        expect(nextChat1.single.progress, 0.5);

        // Logout / clear empties cached list cleanly.
        notifier.setQueue(const <String, UploadTask>{});
        expect(container.read(activeChatUploadsProvider(1)), isEmpty);
        expect(container.read(activeChatUploadsProvider(2)), isEmpty);
      },
    );

    test('uploadQueueTopologyKeyProvider resets to empty string', () {
      final t1 = _task(
        id: 'p1',
        chatId: 1,
        status: UploadStatus.pending,
        stage: UploadStage.queued,
      );
      final container = ProviderContainer(
        overrides: [
          uploadQueueProvider.overrideWith(
            () => _FakeUploadQueueNotifier({'p1': t1}),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(uploadQueueTopologyKeyProvider), 'p1,');

      final notifier =
          container.read(uploadQueueProvider.notifier)
              as _FakeUploadQueueNotifier;
      notifier.setQueue({
        'p1': t1.copyWith(
          status: UploadStatus.uploading,
          stage: UploadStage.uploading,
        ),
      });
      expect(container.read(uploadQueueTopologyKeyProvider), '');
    });
  });
}
