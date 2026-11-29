import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/core/services/foreground_state_reporter.dart';
import 'package:pulse_flutter/core/network/web_socket_client.dart';

class _FakeClient implements WebSocketClient {
  final StreamController<void> connected = StreamController<void>.broadcast();
  final List<Map<String, dynamic>> requests = <Map<String, dynamic>>[];
  bool isOpen = true;

  @override
  Stream<void> get onConnected => connected.stream;

  @override
  bool get isConnected => isOpen;

  @override
  Future<dynamic> request(
    String action, {
    Map<String, dynamic>? payload,
    Duration timeout = const Duration(seconds: 15),
    int maxRetries = 2,
  }) async {
    requests.add(<String, dynamic>{'action': action, 'payload': payload});
    return <String, dynamic>{'state': payload?['state']};
  }

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('only a foreground visible chat claims push suppression', () async {
    final _FakeClient client = _FakeClient();
    final ForegroundStateReporter reporter = ForegroundStateReporter(
      client,
      enabled: true,
    );
    reporter.attach(accountId: 7);

    reporter.onAppLifecycle(true);
    reporter.onChat(null);
    await Future<void>.delayed(Duration.zero);
    expect(client.requests.last['payload'], <String, dynamic>{
      'state': 'background',
    });

    reporter.onChat(42);
    await Future<void>.delayed(Duration.zero);
    expect(client.requests.last['payload'], <String, dynamic>{
      'state': 'foreground',
      'chat_id': 42,
      'ttl_seconds': 60,
    });

    reporter.onAppLifecycle(false);
    await Future<void>.delayed(Duration.zero);
    expect(client.requests.last['payload'], <String, dynamic>{
      'state': 'background',
    });
    reporter.dispose();
    await client.connected.close();
  });

  test('reporter disabled outside the canary does not send signals', () async {
    final _FakeClient client = _FakeClient();
    final ForegroundStateReporter reporter = ForegroundStateReporter(
      client,
      enabled: false,
    );
    reporter.attach(accountId: 7);
    reporter.onAppLifecycle(true);
    reporter.onChat(42);
    await Future<void>.delayed(Duration.zero);

    expect(client.requests, isEmpty);
    reporter.dispose();
    await client.connected.close();
  });
}
