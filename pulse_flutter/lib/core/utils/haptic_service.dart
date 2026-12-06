import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:universal_io/io.dart';

/// Tactile feedback wrapper using Android 11-15 native HD `HapticFeedbackConstants`
/// (`CONFIRM`, `REJECT`, `GESTURE_START`, `GESTURE_THRESHOLD_ACTIVATE`,
/// `SEGMENT_FREQUENT_TICK`, `CLOCK_TICK`) via `app.niosmess/system`, with clean
/// fallback to Flutter's `HapticFeedback` on iOS and in unit tests.
class HapticService {
  HapticService._();

  static const MethodChannel _channel = MethodChannel('app.niosmess/system');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get _supported =>
      !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  static void _triggerAndroid(String type, Future<void> Function() fallback) {
    if (_isAndroid) {
      unawaited(
        _channel
            .invokeMethod<void>('performHaptic', <String, String>{'type': type})
            .catchError((Object _) {
              fallback();
            }),
      );
      return;
    }
    if (_supported) {
      unawaited(fallback());
    }
  }

  static void tap() => _triggerAndroid('tap', HapticFeedback.selectionClick);

  static void selection() =>
      _triggerAndroid('selection', HapticFeedback.selectionClick);

  static void confirm() =>
      _triggerAndroid('confirm', HapticFeedback.mediumImpact);

  static void reject() =>
      _triggerAndroid('reject', HapticFeedback.heavyImpact);

  static void destructive() =>
      _triggerAndroid('destructive', HapticFeedback.heavyImpact);

  static void danger() => destructive();

  static void reaction() =>
      _triggerAndroid('reaction', HapticFeedback.lightImpact);

  static void lightImpact() =>
      _triggerAndroid('light', HapticFeedback.lightImpact);

  static void notification() =>
      _triggerAndroid('notification', HapticFeedback.mediumImpact);

  static void mediumImpact() =>
      _triggerAndroid('medium', HapticFeedback.mediumImpact);

  static void gestureStart() =>
      _triggerAndroid('gestureStart', HapticFeedback.selectionClick);

  static void gestureThreshold() =>
      _triggerAndroid('gestureThreshold', HapticFeedback.lightImpact);

  static void segmentTick() =>
      _triggerAndroid('segmentTick', HapticFeedback.selectionClick);
}
