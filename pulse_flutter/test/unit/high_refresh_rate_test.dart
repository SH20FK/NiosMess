import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/core/performance/adaptive_performance_provider.dart';
import 'package:pulse_flutter/core/performance/frame_timing_monitor.dart';
import 'package:pulse_flutter/core/utils/system_utils.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('app.niosmess/system');

  group('High refresh rate (120Hz/144Hz+) support', () {
    TargetPlatform? previousPlatform;

    setUp(() {
      previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
    });

    tearDown(() {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = previousPlatform;
    });

    test('SystemUtils.enableHighRefreshRate parses 120Hz/144Hz DisplayRefreshInfo',
        () async {
      var calls = 0;
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        MethodCall call,
      ) async {
        if (call.method == 'enableHighRefreshRate') {
          calls++;
          return <String, Object>{
            'activeHz': 120.0,
            'maxHz': 144.0,
            'modeId': 3,
            'supportedRates': <double>[60.0, 90.0, 120.0, 144.0],
          };
        }
        return null;
      });

      final info = await SystemUtils.enableHighRefreshRate();
      expect(calls, 1);
      expect(info, isNotNull);
      expect(info!.activeHz, 120.0);
      expect(info.maxHz, 144.0);
      expect(info.modeId, 3);
      expect(info.supportedRates, [60.0, 90.0, 120.0, 144.0]);
    });

    test('FrameTimingMonitor supports 120Hz, 144Hz and 165Hz frame budgets', () {
      expect(FrameTimingMonitor.computeTargetFps(120.0), 120.0);
      expect(FrameTimingMonitor.computeBudgetMs(120.0), closeTo(8.333, 0.01));
      expect(FrameTimingMonitor.computeTargetFps(144.0), 144.0);
      expect(FrameTimingMonitor.computeBudgetMs(144.0), closeTo(6.944, 0.01));
      expect(FrameTimingMonitor.computeTargetFps(165.0), 165.0);
      expect(FrameTimingMonitor.computeBudgetMs(165.0), closeTo(6.060, 0.01));
    });

    test('AdaptivePerformanceNotifier upgrades budget and tier on 120Hz+ switch',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(adaptivePerformanceProvider.notifier);
      notifier.refreshDisplayRate(refreshRate: 144.0);

      final state = container.read(adaptivePerformanceProvider);
      expect(state.targetFps, 144.0);
      expect(state.targetFrameBudgetMs, closeTo(6.944, 0.01));
      expect(state.mode, PerformanceMode.flagship);
    });
  });
}
