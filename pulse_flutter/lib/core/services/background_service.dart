import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/services/account_background_policy.dart';
import 'package:pulse_flutter/core/utils/system_utils.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BackgroundService {
  BackgroundService._();

  static const MethodChannel _daemonChannel = MethodChannel(
    'app.niosmess/daemon',
  );

  static final Set<Object> _work = {};
  static final ValueNotifier<int> _workCount = ValueNotifier(0);
  static ValueListenable<int> get workCount => _workCount;
  static Future<void>? _policyChain;
  static bool _authenticated = false;
  static bool get accountAuthenticated => _authenticated;
  static bool _wantService = false;
  static bool _wantWakeLock = false;
  static int _activeUserId = 0;

  /// Holds CPU only for an actual transfer; release is safe to call twice.
  static VoidCallback retainWork() {
    final token = Object();
    _work.add(token);
    _workCount.value = _work.length;
    return () {
      if (_work.remove(token)) _workCount.value = _work.length;
    };
  }

  /// Only an auth transition may enable service requests. A stale widget or
  /// transfer callback cannot revive a logged-out account through applyPolicy.
  static Future<void> setAuthenticated(
    bool authenticated, {
    int? userId,
    String? locale,
  }) {
    final wasAuthenticated = _authenticated;
    _authenticated = authenticated;
    if (authenticated && userId != null && userId > 0) {
      _activeUserId = userId;
    } else if (!authenticated) {
      _activeUserId = 0;
    }
    if (NiosDaemon.isSupported) {
      try {
        NiosDaemon.configureAccount(
          userId: authenticated ? _activeUserId : 0,
          authenticated: authenticated,
          locale: locale,
        );
      } catch (e) {
        debugPrint('[BackgroundService] NiosDaemon.configureAccount failed: $e');
      }
    }
    if (authenticated) {
      // Authorization alone requests no native work; the account policy will
      // decide whether an actual service is needed.
      return Future<void>.value();
    }
    final hadServiceRequest = _wantService || _policyChain != null;
    if (!authenticated) {
      _wantService = false;
      _wantWakeLock = false;
    }
    if (!wasAuthenticated && !hadServiceRequest) {
      return Future<void>.value();
    }
    return _enqueuePolicy();
  }

  /// Attaches Flutter UI to the already-running in-process `nios_core` daemon
  /// singleton and drains any push events received while the Activity was gone.
  static List<NiosDaemonPushEvent> attachUi() {
    if (!NiosDaemon.isSupported) return const <NiosDaemonPushEvent>[];
    try {
      return NiosDaemon.attachUi().pendingEvents;
    } catch (e) {
      debugPrint('[BackgroundService] NiosDaemon.attachUi failed: $e');
      return const <NiosDaemonPushEvent>[];
    }
  }

  /// Marks Flutter UI as detached so background FCM pushes are handled
  /// natively by `libnios_core.so` via JNI without waking the Dart VM.
  static void detachUi() {
    if (!NiosDaemon.isSupported) return;
    try {
      NiosDaemon.detachUi();
    } catch (e) {
      debugPrint('[BackgroundService] NiosDaemon.detachUi failed: $e');
    }
  }

  /// Consumes any pending notification action tapped while the UI was closed
  /// (e.g., `'stop'` when the user tapped the Economy button on Android).
  static Future<String?> consumePendingAction() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await _daemonChannel.invokeMethod<String>('consumePendingAction');
    } catch (_) {
      return null;
    }
  }

  /// Consumes a local deep-link route (`/chat/{id}` or `/call?...`) tapped on
  /// a native notification posted by `NiosFirebaseMessagingService`.
  static Future<String?> consumePendingRoute() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final route = await _daemonChannel.invokeMethod<String>(
        'consumePendingRoute',
      );
      if (route == null || !route.startsWith('/')) return null;
      return route;
    } catch (_) {
      return null;
    }
  }

  /// Consumes queued inline-reply and mark-as-read actions received by
  /// `NiosNotificationActionReceiver` while the UI was backgrounded.
  static Future<List<Map<String, dynamic>>>
  consumePendingNotificationActions() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const <Map<String, dynamic>>[];
    }
    try {
      final raw = await _daemonChannel.invokeMethod<List<Object?>>(
        'consumePendingNotificationActions',
      );
      if (raw == null || raw.isEmpty) return const <Map<String, dynamic>>[];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(
            (m) => m.map(
              (k, v) => MapEntry(k?.toString() ?? '', v),
            ),
          )
          .toList(growable: false);
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
  }

  static Future<void> applyPolicy(AccountBackgroundPolicy policy) {
    _wantService = _authenticated && policy.keepService;
    _wantWakeLock = _authenticated && policy.keepCpuAwake;
    return _enqueuePolicy();
  }

  static Future<void> _enqueuePolicy() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return Future<void>.value();
    }
    final previous = _policyChain;
    final job = previous == null
        ? _applyNativePolicy()
        : previous.catchError((Object _) {}).then((_) => _applyNativePolicy());
    late final Future<void> tail;
    tail = job.whenComplete(() {
      if (identical(_policyChain, tail)) {
        _policyChain = null;
      }
    });
    _policyChain = tail;
    return tail;
  }

  static Future<bool> _isNativeRunning() async {
    final running = await _daemonChannel.invokeMethod<bool>('isRunningService');
    return running == true;
  }

  static Future<void> _applyNativePolicy() async {
    try {
      final running = await _isNativeRunning();
      if (!_authenticated || !_wantService) {
        if (running) {
          await _daemonChannel.invokeMethod<void>('stopService');
        }
        if (NiosDaemon.isSupported) {
          NiosDaemon.stop();
        }
        return;
      }
      if (running) {
        await _daemonChannel.invokeMethod<void>('updateService', {
          'allowWakeLock': _wantWakeLock,
        });
        if (NiosDaemon.isSupported) {
          NiosDaemon.update(wakeLock: _wantWakeLock);
        }
      } else {
        await _startReliable();
      }
      // Logout may have happened while the native start/update was pending.
      // Stop in this same serialized operation before any caller can finish.
      if (!_authenticated || !_wantService) {
        if (await _isNativeRunning()) {
          await _daemonChannel.invokeMethod<void>('stopService');
        }
        if (NiosDaemon.isSupported) {
          NiosDaemon.stop();
        }
      }
    } catch (_) {
      debugPrint('[BackgroundService] Policy update unavailable');
    }
  }

  /// No-op on Phase 5+: the native Kotlin `NiosBackgroundDaemonService` creates
  /// its notification channel directly on service start without Dart VM setup.
  static void init({bool allowWakeLock = false}) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (NiosDaemon.isSupported) {
      try {
        NiosDaemon.status();
      } catch (_) {}
    }
  }

  static Future<void> _startReliable() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      String? locale;
      try {
        final prefs =
            UiSettingsNotifier.cachedPrefs ??
            await SharedPreferences.getInstance();
        locale = prefs.getString('ui.localeCode');
      } catch (_) {
        locale = null;
      }
      locale ??=
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      final strings = lookupAppLocalizations(
        Locale(locale.startsWith('ru') ? 'ru' : 'en'),
      );
      await _daemonChannel.invokeMethod<void>('startService', {
        'allowWakeLock': _wantWakeLock,
        'notificationTitle': 'NiosMess',
        'notificationText': strings.noticeBackground,
        'economyLabel': strings.noticeEconomy,
      });
      if (NiosDaemon.isSupported) {
        NiosDaemon.start(wakeLock: _wantWakeLock);
      }
    } catch (e) {
      debugPrint('[BackgroundService] startReliable error: $e');
    }
  }

  /// A hard shutdown revokes authorization synchronously and shares the same
  /// chain as starts/updates. Re-enabling requires a later auth transition.
  static Future<void> stop() {
    _authenticated = false;
    _activeUserId = 0;
    _wantService = false;
    _wantWakeLock = false;
    if (NiosDaemon.isSupported) {
      try {
        NiosDaemon.configureAccount(userId: 0, authenticated: false);
      } catch (_) {}
    }
    return _enqueuePolicy();
  }

  /// Prompts the user to exclude NiosMess from Android battery optimization / Doze mode
  /// to ensure timely push notifications and uninterrupted WebSocket delivery.
  static Future<void> requestDisableBatteryOptimization() async {
    if (kIsWeb) return;
    try {
      await SystemUtils.requestIgnoreBatteryOptimizations();
    } catch (e) {
      debugPrint(
        '[BackgroundService] requestDisableBatteryOptimization error: $e',
      );
    }
  }

  static void handleBackgroundServiceAction(
    String action,
    BackgroundMode currentMode,
    void Function(BackgroundMode) onSwitchToEconomy,
  ) {
    if (action == 'stop') {
      onSwitchToEconomy(BackgroundMode.economy);
    }
  }
}
