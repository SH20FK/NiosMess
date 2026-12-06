@TestOn('browser')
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

  test('NiosDaemon singleton works on Web-2 WASM without COOP/COEP', () {
    NiosDaemon.configureAccount(userId: 505, authenticated: true, locale: 'en');
    NiosDaemon.detachUi();
    final decision = NiosDaemon.ingestFcmPush(
      jsonEncode({
        'type': 'incoming_call',
        'target_user_id': 505,
        'room_id': 'web-room-1',
        'title': 'Bob',
      }),
    );
    expect(decision.show, isTrue);
    expect(decision.isCall, isTrue);
    expect(decision.channelId, 'niosmess_calls');

    final snap = NiosDaemon.attachUi();
    expect(snap.pendingEvents.length, 1);
    expect(snap.pendingEvents.single.roomId, 'web-room-1');

    NiosDaemon.configureAccount(userId: 0, authenticated: false);
  });
}
