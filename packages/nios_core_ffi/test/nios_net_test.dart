@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(() async {
    final ok = await NiosCore.init(requireNative: true);
    expect(ok, isTrue);
  });

  test('WS actor connects, handshakes, correlates requests, emits pushes, and reports unauthorized', () async {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 11));
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((req) async {
      if (req.uri.path == '/ws') {
        final ws = await WebSocketTransformer.upgrade(req);
        ws.add(jsonEncode({
          'action': 'key_exchange',
          'key': base64Encode(key),
        }));
        ws.listen((raw) {
          final outer = jsonDecode(raw as String) as Map<String, dynamic>;
          if (outer['encrypted'] == true) {
            final inner = jsonDecode(
              NiosNet.openEnvelope(key, raw),
            ) as Map<String, dynamic>;
            final action = inner['action'] as String?;
            final reqId = inner['request_id'];
            if (action == 'get_profile') {
              ws.add(NiosNet.sealEnvelope(
                key,
                jsonEncode({
                  'request_id': reqId,
                  'payload': {'id': 77, 'name': 'RustActor'},
                }),
              ));
              ws.add(NiosNet.sealEnvelope(
                key,
                jsonEncode({
                  'action': 'new_message',
                  'payload': {'id': 9001},
                }),
              ));
            } else if (action == 'secret_call') {
              ws.add(NiosNet.sealEnvelope(
                key,
                jsonEncode({
                  'action': action,
                  'request_id': reqId,
                  'error': 'Invalid token',
                }),
              ));
            }
          }
        });
      }
    });

    final client = NiosNet.createWsClient(
      NiosWsClientConfig(
        baseUrl: 'http://127.0.0.1:${server.port}',
        clientHelloJson: '{"app":"niosmess","platform":"vm_test"}',
      ),
    );
    addTearDown(client.close);

    final events = <NiosWsEvent>[];
    final sub = client.attachEventStream().listen(events.add);
    addTearDown(sub.cancel);

    await client.connect();
    expect(client.isConnected, isTrue);

    final reply = await client.sendRequest(
      action: 'get_profile',
      payloadJson: '{}',
      token: 'tok_abc',
      timeout: const Duration(seconds: 5),
    );
    expect(jsonDecode(reply), {'id': 77, 'name': 'RustActor'});

    await expectLater(
      client.sendRequest(
        action: 'secret_call',
        payloadJson: '{}',
        token: 'tok_abc',
        timeout: const Duration(seconds: 5),
      ),
      throwsA(
        isA<NiosNetException>().having(
          (e) => e.message,
          'message',
          'Invalid token',
        ),
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(
      events.any(
        (e) =>
            e.kind == NiosWsEventKind.push &&
            e.action == 'new_message' &&
            e.payloadJson != null &&
            e.payloadJson!.contains('9001'),
      ),
      isTrue,
    );
    expect(
      events.any(
        (e) =>
            e.kind == NiosWsEventKind.unauthorized &&
            e.sentToken == 'tok_abc',
      ),
      isTrue,
    );
  });

  test('streams authenticated HTTP media download directly to partial file', () async {
    final payloadBytes = Uint8List.fromList(List<int>.generate(4096, (i) => i & 0xff));
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((req) async {
      if (req.uri.path == '/api/files/download') {
        final bodyStr = await utf8.decoder.bind(req).join();
        final body = jsonDecode(bodyStr) as Map<String, dynamic>;
        if (req.headers.value('authorization') != 'Bearer media_tok' ||
            body['file_path'] != 'uploads/demo.bin') {
          req.response.statusCode = 404;
          await req.response.close();
          return;
        }
        req.response.statusCode = 200;
        req.response.add(payloadBytes);
        await req.response.close();
      } else {
        req.response.statusCode = 404;
        await req.response.close();
      }
    });

    final tmpDir = await Directory.systemTemp.createTemp('nios_media_dl_');
    addTearDown(() async {
      if (tmpDir.existsSync()) {
        await tmpDir.delete(recursive: true);
      }
    });
    final partialPath = '${tmpDir.path}/item.partial';
    final outcome = await NiosNet.downloadMedia(
      origin: 'http://127.0.0.1:${server.port}',
      token: 'media_tok',
      filePath: 'uploads/demo.bin',
      destPartialPath: partialPath,
    );
    expect(outcome.statusCode, 200);
    expect(File(partialPath).readAsBytesSync(), payloadBytes);

    final errOutcome = await NiosNet.downloadMedia(
      origin: 'http://127.0.0.1:${server.port}',
      token: 'media_tok',
      filePath: 'missing.bin',
    );
    expect(errOutcome.statusCode, 404);
  });
}
