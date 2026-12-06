import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

import 'nios_core.dart';
import 'rust/api/daemon.dart' as rust_daemon;

PlatformInt64 _i64(int value) => PlatformInt64Util.from(value);

class NiosDaemonException implements Exception {
  final String message;

  const NiosDaemonException(this.message);

  @override
  String toString() => 'NiosDaemonException: $message';
}

void _requireSupported() {
  if (!NiosDaemon.isSupported) {
    throw StateError(
      'nios_core daemon is not initialized; call NiosCore.init() first.',
    );
  }
}

T _wrap<T>(T Function() fn) {
  _requireSupported();
  try {
    return fn();
  } on rust_daemon.ApiDaemonError catch (e) {
    throw NiosDaemonException(e.message);
  }
}

class NiosDaemonPushEvent {
  final String eventType;
  final int? chatId;
  final int? messageId;
  final String? roomId;
  final bool isSecret;
  final String payloadJson;

  const NiosDaemonPushEvent({
    required this.eventType,
    this.chatId,
    this.messageId,
    this.roomId,
    required this.isSecret,
    required this.payloadJson,
  });

  factory NiosDaemonPushEvent._fromApi(rust_daemon.ApiDaemonPushEvent a) =>
      NiosDaemonPushEvent(
        eventType: a.eventType,
        chatId: a.chatId?.toInt(),
        messageId: a.messageId?.toInt(),
        roomId: a.roomId,
        isSecret: a.isSecret,
        payloadJson: a.payloadJson,
      );
}

class NiosDaemonNotificationDecision {
  final bool show;
  final String channelId;
  final int notificationId;
  final String title;
  final String body;
  final String route;
  final bool isCall;
  final bool isSecret;
  final String? suppressedReason;

  const NiosDaemonNotificationDecision({
    required this.show,
    required this.channelId,
    required this.notificationId,
    required this.title,
    required this.body,
    required this.route,
    required this.isCall,
    required this.isSecret,
    this.suppressedReason,
  });

  factory NiosDaemonNotificationDecision._fromApi(
    rust_daemon.ApiDaemonNotificationDecision a,
  ) =>
      NiosDaemonNotificationDecision(
        show: a.show_,
        channelId: a.channelId,
        notificationId: a.notificationId,
        title: a.title,
        body: a.body,
        route: a.route,
        isCall: a.isCall,
        isSecret: a.isSecret,
        suppressedReason: a.suppressedReason,
      );
}

class NiosDaemonStatus {
  final bool running;
  final bool authenticated;
  final int userId;
  final BigInt accountEpoch;
  final bool wakeLock;
  final bool uiAttached;
  final int pendingEventsCount;
  final String locale;

  const NiosDaemonStatus({
    required this.running,
    required this.authenticated,
    required this.userId,
    required this.accountEpoch,
    required this.wakeLock,
    required this.uiAttached,
    required this.pendingEventsCount,
    required this.locale,
  });

  factory NiosDaemonStatus._fromApi(rust_daemon.ApiDaemonStatus a) =>
      NiosDaemonStatus(
        running: a.running,
        authenticated: a.authenticated,
        userId: a.userId.toInt(),
        accountEpoch: a.accountEpoch,
        wakeLock: a.wakeLock,
        uiAttached: a.uiAttached,
        pendingEventsCount: a.pendingEventsCount,
        locale: a.locale,
      );
}

class NiosDaemonSyncSnapshot {
  final NiosDaemonStatus status;
  final List<NiosDaemonPushEvent> pendingEvents;

  const NiosDaemonSyncSnapshot({
    required this.status,
    required this.pendingEvents,
  });

  factory NiosDaemonSyncSnapshot._fromApi(
    rust_daemon.ApiDaemonSyncSnapshot a,
  ) =>
      NiosDaemonSyncSnapshot(
        status: NiosDaemonStatus._fromApi(a.status),
        pendingEvents: a.pendingEvents
            .map(NiosDaemonPushEvent._fromApi)
            .toList(growable: false),
      );
}

/// Process-wide native background daemon singleton shared between Android JNI
/// services (zero Dart VM in background) and Flutter UI via FRB.
abstract final class NiosDaemon {
  static bool get isSupported => NiosCore.isInitialized;

  static NiosDaemonStatus configureAccount({
    required int userId,
    required bool authenticated,
    String? locale,
  }) =>
      _wrap(
        () => NiosDaemonStatus._fromApi(
          rust_daemon.daemonConfigureAccount(
            userId: _i64(userId),
            authenticated: authenticated,
            locale: locale,
          ),
        ),
      );

  static NiosDaemonStatus start({bool wakeLock = false}) => _wrap(
        () => NiosDaemonStatus._fromApi(
          rust_daemon.daemonStart(wakeLock: wakeLock),
        ),
      );

  static NiosDaemonStatus update({bool wakeLock = false}) => _wrap(
        () => NiosDaemonStatus._fromApi(
          rust_daemon.daemonUpdate(wakeLock: wakeLock),
        ),
      );

  static NiosDaemonStatus stop() =>
      _wrap(() => NiosDaemonStatus._fromApi(rust_daemon.daemonStop()));

  static bool get isRunning {
    if (!isSupported) return false;
    return _wrap(rust_daemon.daemonIsRunning);
  }

  static NiosDaemonStatus status() =>
      _wrap(() => NiosDaemonStatus._fromApi(rust_daemon.daemonStatus()));

  static NiosDaemonSyncSnapshot attachUi() =>
      _wrap(() => NiosDaemonSyncSnapshot._fromApi(rust_daemon.daemonAttachUi()));

  static NiosDaemonStatus detachUi() =>
      _wrap(() => NiosDaemonStatus._fromApi(rust_daemon.daemonDetachUi()));

  static NiosDaemonNotificationDecision ingestFcmPush(String payloadJson) =>
      _wrap(
        () => NiosDaemonNotificationDecision._fromApi(
          rust_daemon.daemonIngestFcmPush(payloadJson: payloadJson),
        ),
      );
}
