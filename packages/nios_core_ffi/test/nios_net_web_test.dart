@TestOn('browser')
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(() async {
    final ok = await NiosCore.init(requireNative: true);
    expect(ok, isTrue);
  });

  test('seals and opens WS transport envelopes on Web-2 without COOP/COEP', () {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => 255 - i));
    final plain = jsonEncode({'action': 'ping', 'seq': 42});
    final sealed = NiosNet.sealEnvelope(key, plain);
    final opened = jsonDecode(NiosNet.openEnvelope(key, sealed)) as Map<String, dynamic>;
    expect(opened['action'], 'ping');
    expect(opened['seq'], 42);
    expect(NiosNet.isSafeToRetry('get_history'), isTrue);
    expect(NiosNet.isSafeToRetry('send_message'), isFalse);
  });

  test('creates and disposes Web-2 WS client handle cleanly', () async {
    final client = NiosNet.createWsClient(
      const NiosWsClientConfig(
        baseUrl: 'https://example.invalid',
        clientHelloJson: '{"app":"niosmess","platform":"web"}',
      ),
    );
    expect(client.isConnected, isFalse);
    expect(client.isBackgroundPaused, isFalse);
    client.pauseForBackground();
    client.resumeFromBackground();
    client.close();
    expect(client.isClosed, isTrue);
  });
}
