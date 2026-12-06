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
}
