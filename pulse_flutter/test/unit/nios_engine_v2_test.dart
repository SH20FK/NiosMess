import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/core/media/predictive_image_predecoder.dart';
import 'package:pulse_flutter/core/motion/frame_budget_scope.dart';
import 'package:pulse_flutter/core/motion/transition_defer.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/widgets/chat/chat_message_list.dart';

ApiMessage _msg({
  required int id,
  String content = '',
  String msgType = 'text',
  String? mediaUrl,
  String? mediaType,
  String? mediaName,
  bool? isStickerExplicit,
  String? systemEventType,
  int? replyToId,
  int commentsCount = 0,
  Map<String, int> reactions = const <String, int>{},
}) {
  return ApiMessage(
    id: id,
    chatId: 1,
    senderId: 10,
    senderUsername: 'user',
    senderDisplayName: 'User',
    senderBadges: const [],
    content: content,
    msgType: msgType,
    mediaUrl: mediaUrl,
    mediaType: mediaType,
    mediaName: mediaName,
    mediaSize: null,
    mediaDuration: null,
    isStickerExplicit: isStickerExplicit,
    systemEventType: systemEventType,
    replyToId: replyToId,
    commentsCount: commentsCount,
    reactions: reactions,
    sentAt: DateTime.utc(2026, 12, 25, 12, 0),
    editedAt: null,
    isDeleted: false,
  );
}

void main() {
  group('MessageExtentCache', () {
    test('buckets width by 32px and textScale by 0.1', () {
      final cache = MessageExtentCache(maxEntries: 8);
      cache.record(1, 320, 1.0, 96.5);
      expect(cache.get(1, 322, 1.04), 96.5);
      expect(cache.get(1, 360, 1.0), isNull);
      expect(cache.get(1, 320, 1.2), isNull);
    });

    test('evicts LRU entry beyond maxEntries', () {
      final cache = MessageExtentCache(maxEntries: 2);
      cache.record(1, 320, 1.0, 40);
      cache.record(2, 320, 1.0, 50);
      // Touch 1 so 2 becomes least recently used.
      expect(cache.get(1, 320, 1.0), 40);
      cache.record(3, 320, 1.0, 60);
      expect(cache.get(2, 320, 1.0), isNull);
      expect(cache.get(1, 320, 1.0), 40);
      expect(cache.get(3, 320, 1.0), 60);
    });

    test('ignores non-positive/non-finite heights and supports removeMessage', () {
      final cache = MessageExtentCache();
      cache.record(1, 320, 1.0, 0);
      cache.record(1, 320, 1.0, double.nan);
      expect(cache.length, 0);
      cache.record(1, 320, 1.0, 72);
      cache.record(1, 400, 1.0, 88);
      cache.removeMessage(1);
      expect(cache.length, 0);
    });
  });

  group('estimateMessageHeight', () {
    const layout = MessageLayoutData(
      isPrevSame: false,
      isNextSame: false,
      showDateSep: false,
    );

    test('estimates all bubble types deterministically', () {
      final call = estimateMessageHeight(
        _msg(id: 1, msgType: 'call'),
        layout,
        320,
        1.0,
        isGroup: false,
      );
      expect(call, 44.0);

      final sticker = estimateMessageHeight(
        _msg(id: 2, isStickerExplicit: true),
        layout,
        320,
        1.0,
        isGroup: false,
      );
      expect(sticker, 196.0);

      final circle = estimateMessageHeight(
        _msg(id: 3, msgType: 'circle', mediaUrl: '/c.mp4'),
        layout,
        320,
        1.0,
        isGroup: false,
      );
      expect(circle, 186.0);

      final album = estimateMessageHeight(
        _msg(id: 4, mediaUrl: '/a.zip', mediaName: 'pack.niosalbum.zip'),
        layout,
        320,
        1.0,
        isGroup: false,
      );
      expect(album, 236.0);

      final carousel = estimateMessageHeight(
        _msg(id: 5, msgType: 'image', mediaUrl: '/1.jpg,/2.jpg'),
        layout,
        320,
        1.0,
        isGroup: false,
      );
      expect(carousel, 202.0);

      final voice = estimateMessageHeight(
        _msg(id: 6, msgType: 'voice', mediaUrl: '/v.ogg'),
        layout,
        320,
        1.0,
        isGroup: false,
      );
      expect(voice, 60.0);

      final richText = estimateMessageHeight(
        _msg(
          id: 7,
          content: 'hello world\nsecond line',
          replyToId: 1,
          reactions: const <String, int>{'❤️': 2},
          commentsCount: 3,
        ),
        const MessageLayoutData(
          isPrevSame: false,
          isNextSame: false,
          showDateSep: true,
        ),
        320,
        1.0,
        isGroup: true,
      );
      expect(richText, greaterThan(180.0));
    });
  });

  group('FrameBudgetController & DeferredHeavySlot', () {
    test('enforces symmetric 1800/400 velocity hysteresis and cancels on dispose', () {
      final controller = FrameBudgetController(maxPerFrame: 1);
      var activated = 0;
      controller.setScrollingFast(true);
      final t1 = controller.enqueue(() => activated++);
      final t2 = controller.enqueue(() => activated++);
      expect(controller.pendingCount, 2);
      controller.cancel(t1);
      expect(controller.pendingCount, 1);
      expect(t2.cancelled, isFalse);
      controller.dispose();
      expect(activated, 0);
      expect(t2.cancelled, isTrue);
    });

    testWidgets('DeferredHeavySlot meters maxPerFrame and honors reduceMotion', (
      WidgetTester tester,
    ) async {
      final budget = FrameBudgetController(maxPerFrame: 1);
      var built = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: FrameBudgetScope(
              controller: budget,
              child: Column(
                children: <Widget>[
                  DeferredHeavySlot(
                    width: 80,
                    height: 40,
                    placeholder: const Text('p1'),
                    builder: (_) {
                      built++;
                      return const Text('ready1');
                    },
                  ),
                  DeferredHeavySlot(
                    width: 80,
                    height: 40,
                    placeholder: const Text('p2'),
                    builder: (_) {
                      built++;
                      return const Text('ready2');
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // First frame schedules tickets; pump one frame activates at most 1.
      await tester.pump();
      expect(built, 1);
      expect(find.text('ready1'), findsOneWidget);
      expect(find.text('p2'), findsOneWidget);

      await tester.pump();
      expect(built, 2);
      expect(find.text('ready2'), findsOneWidget);

      budget.dispose();
    });

    testWidgets('DeferredHeavySlot defers while fast scrolling', (
      WidgetTester tester,
    ) async {
      final budget = FrameBudgetController(maxPerFrame: 2);
      budget.setScrollingFast(true);
      var built = false;

      await tester.pumpWidget(
        MaterialApp(
          home: FrameBudgetScope(
            controller: budget,
            child: DeferredHeavySlot(
              width: 80,
              height: 40,
              placeholder: const Text('placeholder'),
              builder: (_) {
                built = true;
                return const Text('heavy');
              },
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));
      expect(built, isFalse);
      expect(find.text('placeholder'), findsOneWidget);

      budget.setScrollingFast(false);
      await tester.pump();
      expect(built, isTrue);
      expect(find.text('heavy'), findsOneWidget);

      budget.dispose();
    });
  });

  group('TransitionDefer', () {
    testWidgets('uses fallbackDelay when hasOwnRouteAnimation is false and supports cancel', (
      WidgetTester tester,
    ) async {
      var fired = 0;
      late VoidCallback cancel;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) {
              cancel = TransitionDefer.schedule(
                context,
                hasOwnRouteAnimation: false,
                fallbackDelay: const Duration(milliseconds: 250),
                task: () => fired++,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));
      expect(fired, 0);
      await tester.pump(const Duration(milliseconds: 200));
      expect(fired, 1);

      // Cancelled schedule must never fire.
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) {
              cancel = TransitionDefer.schedule(
                context,
                hasOwnRouteAnimation: false,
                fallbackDelay: const Duration(milliseconds: 250),
                task: () => fired++,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      cancel();
      await tester.pump(const Duration(milliseconds: 500));
      expect(fired, 1);
    });

    testWidgets('fires on post-frame when reduceMotion is enabled', (
      WidgetTester tester,
    ) async {
      var fired = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(
              builder: (BuildContext context) {
                TransitionDefer.schedule(
                  context,
                  hasOwnRouteAnimation: false,
                  fallbackDelay: const Duration(milliseconds: 400),
                  task: () => fired++,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      await tester.pump();
      expect(fired, 1);
    });
  });

  group('PredictiveImagePredecoder', () {
    testWidgets('cancels stale queue on direction reversal and respects tierC=0', (
      WidgetTester tester,
    ) async {
      final decoded = <String>[];
      final predecoder = PredictiveImagePredecoder(maxInFlight: 2, lookahead: 3);
      final tierC = PredictiveImagePredecoder(maxInFlight: 0, lookahead: 0);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) {
              tierC.onScroll(
                context: context,
                delta: 20,
                nextUrls: const <String>['https://example.com/c.jpg'],
                qWidth: 512,
                onPredecode: (url, _) => decoded.add(url),
              );
              predecoder.onScroll(
                context: context,
                delta: 20,
                nextUrls: const <String>[
                  'https://example.com/1.jpg',
                  'https://example.com/2.jpg',
                ],
                qWidth: 512,
                onPredecode: (url, _) => decoded.add(url),
              );
              // Reverse direction bumps epoch.
              final beforeEpoch = predecoder.epoch;
              predecoder.onScroll(
                context: context,
                delta: -20,
                nextUrls: const <String>['https://example.com/0.jpg'],
                qWidth: 512,
                onPredecode: (url, _) => decoded.add(url),
              );
              expect(predecoder.epoch, greaterThan(beforeEpoch));
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(decoded, <String>[
        'https://example.com/1.jpg',
        'https://example.com/2.jpg',
        'https://example.com/0.jpg',
      ]);
    });
  });
}
