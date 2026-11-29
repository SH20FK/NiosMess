// Regression tests for N-32: opening a chat clears that chat's system
// notification locally and at once, instead of waiting for the read receipt.
//
// `ChatScreenLifecycle.attach()` claims the chat through
// `PushNotificationService.setCurrentChat`, so these two drive the real
// open-chat edge. Before the fix the only cancel came back from the server
// (`mark_read` → `chat_read`), which left the notification of an already
// opened conversation on the lock screen whenever the request was slow,
// retried or offline.
//
// The local-notifications platform channel is mocked the same way
// `notification_reliability_test.dart` does it, and the lifecycle is moved
// through `SystemChannels.lifecycle`, which is what
// `PushNotificationService.isForeground` reads.

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart'
    show ByteData, MethodCall, MethodChannel, SystemChannels;
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show AndroidFlutterLocalNotificationsPlugin;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pulse_flutter/core/services/push_notification_service.dart';

const int _account = 87001;
const int _openedChat = 42;
const int _otherChat = 43;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  late List<MethodCall> calls;

  /// Registers the Android implementation and records every channel call.
  void harness() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'notifications.active_account': _account,
      'ui.notifications': true,
    });
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          // initialize() coerces the result to a non-null bool.
          return call.method == 'initialize' ? true : null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    addTearDown(() => PushNotificationService.setCurrentChat(null));
  }

  Iterable<MethodCall> cancels() => calls.where((c) => c.method == 'cancel');

  Future<void> postFor(int chatId) =>
      PushNotificationService.showLocalNotification(<String, dynamic>{
        'event_id': 'message:$chatId:1',
        'account_id': _account,
        'chat_id': chatId,
        'title': 'Fixture',
        'body': 'one',
      });

  test(
    'clears that chat\'s notification without waiting for chat_read',
    () async {
      harness();
      await postFor(_openedChat);
      await postFor(_otherChat);
      expect(cancels(), isEmpty, reason: 'nothing cancels before the open');

      PushNotificationService.setCurrentChat(_openedChat);
      await _flushLocalNotifications();

      expect(cancels(), hasLength(1));
      expect(
        (cancels().single.arguments as Map)['id'],
        PushNotificationService.chatNotificationId(_openedChat),
        reason:
            'The cancel must hit the id show() posted, at the moment the '
            'screen attaches — no server round trip in between.',
      );
      expect(
        (cancels().single.arguments as Map)['id'],
        isNot(PushNotificationService.chatNotificationId(_otherChat)),
        reason: 'the chat that was not opened keeps its notification',
      );
    },
  );

  test(
    'but a screen attached in the background keeps the notification',
    () async {
      harness();
      await postFor(_openedChat);
      addTearDown(() async {
        await _setAppLifecycle(AppLifecycleState.resumed);
      });

      // A route can be built without the user looking at it; read receipts use
      // the same rule, so the notification has to survive until they do.
      await _setAppLifecycle(AppLifecycleState.paused);
      PushNotificationService.setCurrentChat(_openedChat);
      await _flushLocalNotifications();
      expect(cancels(), isEmpty);

      // Coming back to the same chat is a real open again.
      await _setAppLifecycle(AppLifecycleState.resumed);
      PushNotificationService.setCurrentChat(_openedChat);
      await _flushLocalNotifications();
      expect(cancels(), hasLength(1));
      expect(
        (cancels().single.arguments as Map)['id'],
        PushNotificationService.chatNotificationId(_openedChat),
      );
    },
  );
}

/// Drains the mocked local-notifications channel: `setCurrentChat` fires the
/// cancel without awaiting it, so the test waits for the queue instead of
/// guessing how many microtasks a channel reply needs.
Future<void> _flushLocalNotifications() async {
  for (int i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Delivers an app-lifecycle event the way the engine does, which is also what
/// updates `WidgetsBinding.instance.lifecycleState` that `isForeground` reads.
Future<void> _setAppLifecycle(AppLifecycleState state) async {
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        SystemChannels.lifecycle.name,
        SystemChannels.lifecycle.codec.encodeMessage(state.toString()),
        (ByteData? _) {},
      );
}
