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
}
