import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:universal_io/io.dart';

/// Unified platform capability facade for Direct Bridge (#05).
///
/// Uses `universal_io` and `kIsWeb` so Web builds cleanly with
/// `isP2pSupported == false` and zero dead buttons.
class DirectBridgePlatform {
  const DirectBridgePlatform._();

  static const MethodChannel _channel = MethodChannel('niosmess/direct_bridge');

  static bool get isP2pSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isWindows);

  static bool get supportsClipboardPull => isP2pSupported;

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  static bool get isWindows => !kIsWeb && Platform.isWindows;

  /// Returns `true` if Android `NEARBY_WIFI_DEVICES` is granted (or not needed).
  static Future<bool> hasNearbyWifiPermission() async {
    if (!isAndroid) return isP2pSupported;
    try {
      final bool? granted =
          await _channel.invokeMethod<bool>('hasNearbyWifiPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestNearbyWifiPermission() async {
    if (!isAndroid) return isP2pSupported;
    try {
      final bool? granted =
          await _channel.invokeMethod<bool>('requestNearbyWifiPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> acquireMulticastLock() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('acquireMulticastLock');
    } catch (_) {}
  }

  static Future<void> releaseMulticastLock() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('releaseMulticastLock');
    } catch (_) {}
  }

  static Future<void> startTransferService({
    required String transferId,
    required String title,
    required String text,
    int progress = -1,
  }) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('startTransferService', <String, Object>{
        'transferId': transferId,
        'title': title,
        'text': text,
        'progress': progress,
      });
    } catch (_) {}
  }

  static Future<void> updateTransferProgress({
    required String transferId,
    required String title,
    required String text,
    required int progress,
  }) async {
    if (!isAndroid) return;
    try {
      await _channel
          .invokeMethod<bool>('updateTransferProgress', <String, Object>{
        'transferId': transferId,
        'title': title,
        'text': text,
        'progress': progress,
      });
    } catch (_) {}
  }

  static Future<void> stopTransferService() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('stopTransferService');
    } catch (_) {}
  }

  /// Registers a callback invoked when the user taps Cancel on the Android FGS notification.
  static void setCancelListener(void Function(String transferId)? onCancel) {
    if (!isAndroid) return;
    if (onCancel == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onTransferCancelled') {
        final Map<Object?, Object?>? args =
            call.arguments as Map<Object?, Object?>?;
        final String id = (args?['transferId'] as String?) ?? '';
        onCancel(id);
      }
    });
  }

  /// Default download directory hint on Windows (`Downloads/NiosMess`).
  static String? get windowsDownloadsPath {
    if (!isWindows) return null;
    final String? profile = Platform.environment['USERPROFILE'];
    if (profile == null || profile.isEmpty) return null;
    return '$profile\\Downloads\\NiosMess';
  }
}
