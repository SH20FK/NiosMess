import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

@immutable
class DisplayRefreshInfo {
  const DisplayRefreshInfo({
    required this.activeHz,
    required this.maxHz,
    required this.modeId,
    required this.supportedRates,
  });

  final double activeHz;
  final double maxHz;
  final int modeId;
  final List<double> supportedRates;

  factory DisplayRefreshInfo.fromMap(Map<Object?, Object?> raw) {
    final active = (raw['activeHz'] as num?)?.toDouble() ?? 60.0;
    final max = (raw['maxHz'] as num?)?.toDouble() ?? active;
    final modeId = (raw['modeId'] as num?)?.toInt() ?? 0;
    final rawRates = raw['supportedRates'];
    final rates = rawRates is List
        ? rawRates
              .whereType<num>()
              .map((n) => n.toDouble())
              .where((r) => r > 24.0)
              .toList(growable: false)
        : <double>[active];
    return DisplayRefreshInfo(
      activeHz: active,
      maxHz: max,
      modeId: modeId,
      supportedRates: rates.isEmpty ? <double>[active] : rates,
    );
  }
}

class SystemUtils {
  SystemUtils._();

  static const MethodChannel _channel = MethodChannel('app.niosmess/system');
  static final StreamController<DateTime> _screenshotController =
      StreamController<DateTime>.broadcast();
  static bool _nativeCallbacksBound = false;

  /// Emits whenever Android 14+ (`Activity.ScreenCaptureCallback`) detects a
  /// screenshot while NiosMess is visible.
  static Stream<DateTime> get onScreenshotDetected {
    if (!_nativeCallbacksBound &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      _nativeCallbacksBound = true;
      _channel.setMethodCallHandler((MethodCall call) async {
        if (call.method == 'onScreenshotDetected') {
          final raw = call.arguments;
          final ts = raw is Map ? (raw['timestamp'] as num?)?.toInt() : null;
          _screenshotController.add(
            ts != null
                ? DateTime.fromMillisecondsSinceEpoch(ts)
                : DateTime.now(),
          );
        }
      });
    }
    return _screenshotController.stream;
  }

  static Future<void> minimizeApp() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('minimizeApp');
    } on MissingPluginException {
      debugPrint('[SystemUtils] minimizeApp not supported on this platform');
    } catch (e) {
      debugPrint('[SystemUtils] minimizeApp error: $e');
    }
  }

  static Future<void> requestIgnoreBatteryOptimizations() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('requestIgnoreBatteryOptimizations');
    } on MissingPluginException {
      debugPrint(
        '[SystemUtils] requestIgnoreBatteryOptimizations not supported',
      );
    } catch (e) {
      debugPrint('[SystemUtils] requestIgnoreBatteryOptimizations error: $e');
    }
  }

  /// Requests the highest supported display refresh mode (90/120/144/165Hz+)
  /// at the current physical resolution on Android.
  static Future<DisplayRefreshInfo?> enableHighRefreshRate() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'enableHighRefreshRate',
      );
      if (raw == null) return null;
      return DisplayRefreshInfo.fromMap(raw);
    } on MissingPluginException {
      return null;
    } catch (e) {
      debugPrint('[SystemUtils] enableHighRefreshRate error: $e');
      return null;
    }
  }

  /// Reads the active and maximum supported display refresh rates on Android.
  static Future<DisplayRefreshInfo?> getDisplayRefreshInfo() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'getDisplayRefreshInfo',
      );
      if (raw == null) return null;
      return DisplayRefreshInfo.fromMap(raw);
    } on MissingPluginException {
      return null;
    } catch (e) {
      debugPrint('[SystemUtils] getDisplayRefreshInfo error: $e');
      return null;
    }
  }

  /// Publishes up to 4 recent non-secret chats as Android Dynamic Shortcuts &
  /// Direct Share targets.
  static Future<void> updateChatShortcuts(
    List<Map<String, Object?>> chats,
  ) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('updateChatShortcuts', {
        'chats': chats,
      });
    } on MissingPluginException {
      return;
    } catch (e) {
      debugPrint('[SystemUtils] updateChatShortcuts error: $e');
    }
  }

  /// Removes all dynamic chat shortcuts (must be called on logout).
  static Future<void> clearChatShortcuts() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('clearChatShortcuts');
    } on MissingPluginException {
      return;
    } catch (e) {
      debugPrint('[SystemUtils] clearChatShortcuts error: $e');
    }
  }

  /// Synchronizes the Android 13+ Per-App Language (`LocaleManager`) with the
  /// user's in-app locale preference (`null` resets to system default).
  static Future<void> setAppLocale(String? localeCode) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('setAppLocale', {
        'localeCode': localeCode,
      });
    } on MissingPluginException {
      return;
    } catch (e) {
      debugPrint('[SystemUtils] setAppLocale error: $e');
    }
  }

  /// Reads the Android 13+ Per-App Language override (`null` if following system).
  static Future<String?> getAppLocale() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await _channel.invokeMethod<String>('getAppLocale');
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Hides the app's preview in Android Recents without blocking in-app
  /// screenshots (uses `setRecentsScreenshotEnabled(false)` on Android 13+).
  static Future<void> setRecentsPrivacyBlur(bool enabled) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('setRecentsPrivacyBlur', {
        'enabled': enabled,
      });
    } on MissingPluginException {
      return;
    } catch (e) {
      debugPrint('[SystemUtils] setRecentsPrivacyBlur error: $e');
    }
  }

  /// Updates both Material You Home Screen widgets (Recent Chats 4x2 & Quick
  /// Contacts 4x1). Uses system Material You colors when [useSystemColors] is
  /// true, or applies [customAccentArgb] when the user customized theme colors.
  static Future<void> updateHomeWidgets({
    required List<Map<String, Object?>> chats,
    required int totalUnread,
    bool useSystemColors = true,
    int? customAccentArgb,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('updateHomeWidgets', <String, Object?>{
        'chats': chats,
        'totalUnread': totalUnread,
        'useSystemColors': useSystemColors,
        'customAccentArgb': ?customAccentArgb,
      });
    } on MissingPluginException {
      return;
    } catch (e) {
      debugPrint('[SystemUtils] updateHomeWidgets error: $e');
    }
  }

  /// Clears both Home Screen widgets immediately on logout.
  static Future<void> clearHomeWidgets() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('clearHomeWidgets');
    } on MissingPluginException {
      return;
    } catch (e) {
      debugPrint('[SystemUtils] clearHomeWidgets error: $e');
    }
  }

  static Future<void> reportTelecomIncomingCall({
    required String roomId,
    required String callerName,
    required bool isVideo,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('telecomIncomingCall', {
        'roomId': roomId,
        'callerName': callerName,
        'isVideo': isVideo,
      });
    } catch (_) {}
  }

  static Future<void> reportTelecomOutgoingCall({
    required String roomId,
    required String calleeName,
    required bool isVideo,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('telecomOutgoingCall', {
        'roomId': roomId,
        'calleeName': calleeName,
        'isVideo': isVideo,
      });
    } catch (_) {}
  }

  static Future<void> reportTelecomCallActive(String roomId) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('telecomCallActive', {
        'roomId': roomId,
      });
    } catch (_) {}
  }

  static Future<void> reportTelecomEndCall([String? roomId]) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('telecomEndCall', {
        'roomId': roomId ?? '',
      });
    } catch (_) {}
  }
}
