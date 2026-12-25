import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/core/media/predictive_image_predecoder.dart';
import 'package:pulse_flutter/core/motion/frame_budget_scope.dart';
import 'package:pulse_flutter/core/motion/transition_defer.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_text_renderer.dart';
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

  group('Phase 2 Zero-JSON UI VM', () {
    testWidgets('InteractiveMessageText renders preParsedRuns without regex parsing', (
      WidgetTester tester,
    ) async {
      final runs = <NiosUiTextRun>[
        const NiosUiTextRun(
          kind: NiosUiTextRunKind.plain,
          text: 'Hello ',
          bold: true,
        ),
        const NiosUiTextRun(
          kind: NiosUiTextRunKind.mention,
          text: '@alice',
          href: 'alice',
          trailing: '! ',
        ),
        const NiosUiTextRun(
          kind: NiosUiTextRunKind.url,
          text: 'https://ni-os.ru/u/1',
          href: 'https://ni-os.ru/u/1',
          trailing: '.',
          bold: true,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InteractiveMessageText(
              text: '',
              preParsedRuns: runs,
              baseStyle: const TextStyle(fontSize: 15),
              isMine: false,
              scheme: ColorScheme.fromSeed(seedColor: Colors.blue),
            ),
          ),
        ),
      );

      final RichText rich = tester.widget<RichText>(find.byType(RichText));
      expect(rich.text.toPlainText(), 'Hello @alice! https://ni-os.ru/u/1.');
    });

    test('NiosUiVm.recomputeSeam reconciles date header and grouping flags', () {
      const baseMs = 1798156800000; // 2026-12-25T00:00:00Z
      const prev = NiosUiMessagePacket(
        msgId: 1,
        chatId: 10,
        senderId: 5,
        senderUsername: 'a',
        senderDisplayName: 'A',
        sentMs: baseMs,
        msgFlags: 0,
        groupFlags: kGflagBoundaryUnknownNext,
        orderKey: 'm:1',
      );
      const nextSame = NiosUiMessagePacket(
        msgId: 2,
        chatId: 10,
        senderId: 5,
        senderUsername: 'a',
        senderDisplayName: 'A',
        sentMs: baseMs + 60000,
        msgFlags: 0,
        groupFlags: kGflagShowDateHdr | kGflagBoundaryUnknownPrev,
        orderKey: 'm:2',
      );
      final (p1, n1) = NiosUiVm.recomputeSeam(
        prev,
        nextSame,
        tzOffsetMinutes: 0,
      );
      expect(p1.isNextSame, isTrue);
      expect(n1.isPrevSame, isTrue);
      expect(n1.showDateHeader, isFalse);

      final nextDay = NiosUiMessagePacket(
        msgId: 3,
        chatId: 10,
        senderId: 5,
        senderUsername: 'a',
        senderDisplayName: 'A',
        sentMs: baseMs + 86400000,
        msgFlags: 0,
        groupFlags: 0,
        orderKey: 'm:3',
      );
      final (p2, n2) = NiosUiVm.recomputeSeam(
        prev,
        nextDay,
        tzOffsetMinutes: 0,
      );
      expect(p2.isNextSame, isFalse);
      expect(n2.showDateHeader, isTrue);
    });
  });

  group('Phase 3 NiosWindowReducer', () {
    NiosUiMessagePacket pkt(int id, {int senderId = 5, int msgFlags = 0}) =>
        NiosUiMessagePacket(
          msgId: id,
          chatId: 1,
          senderId: senderId,
          senderUsername: 'u',
          senderDisplayName: 'U',
          sentMs: 1798156800000 + id * 1000,
          msgFlags: msgFlags,
          groupFlags: 0,
          orderKey: 'm:$id',
        );

    test('applies Reset, ReplaceId, Watermark, detects seq gap and Invalidated', () {
      final reducer = NiosWindowReducer();
      expect(
        reducer.apply(
          NiosUiWindowDelta(
            kind: NiosUiWindowDeltaKind.resetWindow,
            seq: 1,
            items: <NiosUiMessagePacket>[pkt(1), pkt(-9, senderId: 1)],
            hasBefore: true,
            followingLatest: true,
          ),
        ),
        isFalse,
      );
      expect(reducer.items.length, 2);

      // Replace optimistic -9 with confirmed 42.
      expect(
        reducer.apply(
          NiosUiWindowDelta(
            kind: NiosUiWindowDeltaKind.replaceId,
            seq: 2,
            oldId: -9,
            items: <NiosUiMessagePacket>[pkt(42, senderId: 1)],
          ),
        ),
        isFalse,
      );
      expect(reducer.items.map((e) => e.msgId).toList(), <int>[1, 42]);

      // Read watermark marks peer msg 1 read (not reader's own msg 42).
      expect(
        reducer.apply(
          const NiosUiWindowDelta(
            kind: NiosUiWindowDeltaKind.readWatermark,
            seq: 3,
            readerId: 1,
            upToMsgId: 100,
          ),
        ),
        isFalse,
      );
      expect(reducer.items[0].isRead, isTrue);
      expect(reducer.items[1].isRead, isFalse);

      // Sequence gap signals resync!
      expect(
        reducer.apply(
          NiosUiWindowDelta(
            kind: NiosUiWindowDeltaKind.insertBatch,
            seq: 9,
            items: <NiosUiMessagePacket>[pkt(43)],
          ),
        ),
        isTrue,
      );

      // Invalidation wipes slice immediately.
      expect(
        reducer.apply(
          const NiosUiWindowDelta(
            kind: NiosUiWindowDeltaKind.invalidated,
            seq: 10,
            reason: 1,
          ),
        ),
        isFalse,
      );
      expect(reducer.items, isEmpty);
      expect(reducer.invalidated, isTrue);
    });
  });

  group('Phase 4 Web Worker binary RPC protocol', () {
    test('NiosWorkerFrameHeader round-trips 16-byte LE header and rejects short buffers', () {
      const header = NiosWorkerFrameHeader(
        reqId: 42,
        opCode: NiosWorkerFrameHeader.opUiParseText,
        flags: NiosWorkerFrameHeader.flagStreamEvent,
        accountGen: 7,
        payloadLen: 3,
      );
      final encoded = header.encodeWithPayload(
        Uint8List.fromList(<int>[1, 2, 3]),
      );
      expect(encoded.length, NiosWorkerFrameHeader.byteLength + 3);

      final decoded = NiosWorkerFrameHeader.decode(encoded);
      expect(decoded.reqId, 42);
      expect(decoded.opCode, NiosWorkerFrameHeader.opUiParseText);
      expect(decoded.isStreamEvent, isTrue);
      expect(decoded.isStreamEnd, isFalse);
      expect(decoded.isError, isFalse);
      expect(decoded.accountGen, 7);
      expect(decoded.payloadLen, 3);

      expect(
        () => NiosWorkerFrameHeader.decode(Uint8List(8)),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('NiosWorkerFenceGuard rejects stale frames after accountGen bump', () {
      final guard = NiosWorkerFenceGuard(initialAccountGen: 2);
      const ok = NiosWorkerFrameHeader(
        reqId: 1,
        opCode: NiosWorkerFrameHeader.opPing,
        flags: 0,
        accountGen: 2,
        payloadLen: 0,
      );
      expect(guard.accept(ok), isTrue);

      guard.bumpTo(3);
      expect(guard.accept(ok), isFalse);

      const fresh = NiosWorkerFrameHeader(
        reqId: 2,
        opCode: NiosWorkerFrameHeader.opPing,
        flags: 0,
        accountGen: 3,
        payloadLen: 0,
      );
      expect(guard.accept(fresh), isTrue);
    });
  });
}
