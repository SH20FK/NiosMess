@TestOn('vm')
library;

import 'dart:convert';

import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(() async {
    final ok = await NiosCore.init(requireNative: true);
    expect(ok, isTrue);
    expect(NiosDaemon.isSupported, isTrue);
  });

  test('NiosDaemon singleton handles background FCM, dedup, fencing and UI attach',
      () {
    NiosDaemon.configureAccount(userId: 0, authenticated: false, locale: 'ru');
    final configured = NiosDaemon.configureAccount(
      userId: 77,
      authenticated: true,
      locale: 'ru',
    );
    expect(configured.authenticated, isTrue);
    expect(configured.userId, 77);

    final started = NiosDaemon.start(wakeLock: true);
    expect(started.running, isTrue);
    expect(started.wakeLock, isTrue);
    expect(NiosDaemon.isRunning, isTrue);

    NiosDaemon.detachUi();

    final wrongAccount = NiosDaemon.ingestFcmPush(
      jsonEncode({
        'type': 'message',
        'target_user_id': 999,
        'chat_id': 12,
        'message_id': 100,
        'title': 'Other',
        'body': 'nope',
      }),
    );
    expect(wrongAccount.show, isFalse);
    expect(wrongAccount.suppressedReason, 'account_mismatch');

    final secret = NiosDaemon.ingestFcmPush(
      jsonEncode({
        'type': 'secret_message',
        'target_user_id': 77,
        'chat_id': 55,
        'message_id': 101,
        'title': 'Alice',
        'body': 'plaintext-must-be-redacted',
      }),
    );
    expect(secret.show, isTrue);
    expect(secret.isSecret, isTrue);
    expect(secret.body, 'Новое секретное сообщение');
    expect(secret.channelId, 'niosmess_messages');

    final dup = NiosDaemon.ingestFcmPush(
      jsonEncode({
        'type': 'secret_message',
        'target_user_id': 77,
        'chat_id': 55,
        'message_id': 101,
      }),
    );
    expect(dup.show, isFalse);
    expect(dup.suppressedReason, 'duplicate');

    final snapshot = NiosDaemon.attachUi();
    expect(snapshot.status.uiAttached, isTrue);
    expect(snapshot.pendingEvents.length, 1);
    expect(snapshot.pendingEvents.single.chatId, 55);
    expect(snapshot.pendingEvents.single.isSecret, isTrue);
    expect(snapshot.status.pendingEventsCount, 0);

    final afterLogout = NiosDaemon.configureAccount(
      userId: 0,
      authenticated: false,
    );
    expect(afterLogout.authenticated, isFalse);
    expect(afterLogout.running, isFalse);
    expect(NiosDaemon.isRunning, isFalse);
  });
}
