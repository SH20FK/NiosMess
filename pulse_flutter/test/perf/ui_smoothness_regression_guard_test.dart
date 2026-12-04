import 'package:flutter_test/flutter_test.dart';
import 'package:universal_io/io.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/performance/frame_timing_monitor.dart';

void main() {
  group('Phase 8: UI Smoothness Regression Guards', () {
    test(
      'SpringCurve satisfies mathematical continuity without terminal step clamps',
      () {
        final curves = [
          M3SpringCurves.spatialFast,
          M3SpringCurves.spatialDefault,
          M3SpringCurves.spatialSlow,
          M3SpringCurves.effectsFast,
          M3SpringCurves.effectsDefault,
          M3SpringCurves.effectsSlow,
        ];

        for (final curve in curves) {
          expect(curve.transform(0.0), 0.0);
          expect(curve.transform(1.0), 1.0);
          expect(curve.transform(-0.5), 0.0);
          expect(curve.transform(1.5), 1.0);

          // Verify continuity at boundary (no discontinuous jump)
          final valNearEnd = curve.transform(0.999);
          final valEnd = curve.transform(1.0);
          expect(
            (valEnd - valNearEnd).abs(),
            lessThan(0.015),
            reason: 'Curve $curve must not have a terminal step jump at t=1.0',
          );
        }
      },
    );

    test(
      'FrameTimingMonitor correctly evaluates percentiles and jank ratios',
      () {
        final monitor = FrameTimingMonitor();
        const budgetMs = 16.67;

        // Feed 20 frames with varying durations
        for (int i = 1; i <= 20; i++) {
          monitor.recordMetric(
            FrameMetric(
              buildDurationMs: i * 1.0,
              rasterDurationMs: i * 0.8,
              totalSpanMs: i * 1.8,
            ),
            budgetMs,
          );
        }

        expect(monitor.sampleCount, 20);
        expect(monitor.p50BuildMs, closeTo(10.5, 0.5));
        expect(monitor.p90BuildMs, closeTo(18.1, 0.5));
        expect(monitor.p99BuildMs, closeTo(19.8, 0.5));
        expect(monitor.p50RasterMs, closeTo(8.4, 0.5));
        expect(monitor.getUiJankFrames(budgetMs), greaterThan(0));
      },
    );

    test(
      'Anti-pattern guard: Chat message list must NOT perform O(n) indexWhere in findChildIndexCallback',
      () {
        final file = File('lib/widgets/chat/chat_message_list.dart');
        expect(file.existsSync(), isTrue);
        final content = file.readAsStringSync();

        // Concrete map identity/index correctness is exercised by the real
        // MessageLayoutStore and centered-sliver widget regressions. This guard
        // catches linear lookup regressions without requiring an old field name.
        expect(
          RegExp(
            r'\b(?:messages|_messages|_store\.messages)\.index(?:Where|Of)\s*\(',
          ).hasMatch(content),
          isFalse,
          reason:
              'Chat layout index resolution must not scan message collections',
        );
      },
    );

    test(
      'Anti-pattern guard: Chat list screen must NOT perform O(n) indexWhere in findChildIndexCallback',
      () {
        final file = File('lib/features/chats/presentation/chat_list_screen.dart');
        expect(file.existsSync(), isTrue);
        final content = file.readAsStringSync();

        expect(
          content.contains('rows.slotOf(key.value)'),
          isTrue,
          reason:
              'ChatListScreen must resolve the row slot through the O(1) '
              'InboxRows map in findChildIndexCallback',
        );
        expect(
          content.contains('searched.indexWhere((c) => c.id == id)'),
          isFalse,
          reason:
              'ChatListScreen must not use O(n) indexWhere in findChildIndexCallback',
        );
      },
    );

    test('ChatTile avatar Hero shares its tag with the chat header avatar', () {
      final tile = File('lib/features/chats/presentation/widgets/chat_tile/chat_tile.dart').readAsStringSync();
      final header = File(
        'lib/widgets/chat/chat_detail_app_bar.dart',
      ).readAsStringSync();

      expect(
        "tag: 'chat_avatar_".allMatches(tile).length,
        1,
        reason: 'ChatTile must create exactly one Hero, on the avatar',
      );
      expect(
        header.contains("tag: 'chat_avatar_"),
        isTrue,
        reason: 'The chat header avatar is the landing point of the Hero',
      );
    });

    test(
      'Anti-pattern guard: AppMotion.spring must NOT use legacy Material 2 Curves.easeOutBack',
      () {
        final file = File('lib/core/theme/expressive_tokens.dart');
        expect(file.existsSync(), isTrue);
        final content = file.readAsStringSync();

        expect(
          content.contains('Curves.easeOutBack'),
          isFalse,
          reason:
              'AppMotion.spring must use M3SpringCurves, not legacy Curves.easeOutBack',
        );
      },
    );

    test(
      'Anti-pattern guard: MainShellScreen tab transition must NOT wrap IndexedStack in ScaleTransition',
      () {
        final file = File('lib/screens/main_shell_screen.dart');
        expect(file.existsSync(), isTrue);
        final content = file.readAsStringSync();

        expect(
          content.contains('_tabScaleAnimation'),
          isFalse,
          reason:
              'MainShellScreen must not scale the entire IndexedStack on tab switch',
        );
      },
    );
  });
}
