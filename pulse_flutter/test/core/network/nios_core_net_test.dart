import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/core/network/api_exception.dart';
import 'package:pulse_flutter/core/network/web_socket_client.dart';
import 'package:pulse_flutter/core/network/ws_media_fetcher.dart';
import 'package:universal_io/io.dart';

class _RealHttp extends HttpOverrides {}

void main() {
  setUpAll(() async {
    final ready = await NiosCore.init(requireNative: true);
    expect(ready, isTrue);
  });

  test('NiosNet envelope sealing/opening matches Dart AesGcm wire layout', () async {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 5));
    final payload = jsonEncode({'action': 'send_message', 'text': 'Привет Rust WS'});
    final sealedJson = NiosNet.sealEnvelope(key, payload);
    final outer = jsonDecode(sealedJson) as Map<String, dynamic>;
    expect(outer['encrypted'], isTrue);
    final data = outer['data'] as Map<String, dynamic>;

    // Decrypt using Dart's AesGcm to prove byte-exact wire compatibility.
    final clearBytes = await AesGcm.with256bits().decrypt(
      SecretBox(
        base64Decode(data['ciphertext'] as String),
        nonce: base64Decode(data['iv'] as String),
        mac: Mac(base64Decode(data['tag'] as String)),
      ),
      secretKey: SecretKey(key),
    );
    final decoded = jsonDecode(utf8.decode(base64Decode(utf8.decode(clearBytes))));
    expect(decoded, {'action': 'send_message', 'text': 'Привет Rust WS'});

    final openedByRust = jsonDecode(NiosNet.openEnvelope(key, sealedJson));
    expect(openedByRust, decoded);
  });

  test(
    'WebSocketClient Rust actor preserves server payloads, onConnected, unauthorized token guard, and 429 cap',
    () => HttpOverrides.runWithHttpOverrides(() async {
      final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 19));
      final rawFrames = <String>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      server.listen((req) async {
        final ws = await WebSocketTransformer.upgrade(req);
        ws.add(jsonEncode({'action': 'key_exchange', 'key': base64Encode(key)}));
        ws.listen((raw) {
          final text = raw as String;
          final outer = jsonDecode(text) as Map<String, dynamic>;
          if (outer['action'] == 'custom_raw') {
            rawFrames.add(text);
            return;
          }
          if (outer['encrypted'] != true) return;
          final inner =
              jsonDecode(NiosNet.openEnvelope(key, text)) as Map<String, dynamic>;
          final action = inner['action'] as String?;
          final rid = inner['request_id'];
          if (action == 'fail_with_payload') {
            ws.add(
              NiosNet.sealEnvelope(
                key,
                jsonEncode({
                  'action': action,
                  'request_id': rid,
                  'error': 'Validation error',
                  'payload': {'field': 'title'},
                }),
              ),
            );
          } else if (action == 'protected_op' || action == 'login') {
            ws.add(
              NiosNet.sealEnvelope(
                key,
                jsonEncode({
                  'action': action,
                  'request_id': rid,
                  'error': 'Unauthorized',
                }),
              ),
            );
          }
        });
      });

      var currentToken = 'tok_live';
      var unauthorizedCount = 0;
      final client = WebSocketClient(
        baseUrl: 'http://127.0.0.1:${server.port}',
        readToken: () => currentToken,
        onUnauthorized: () => unauthorizedCount++,
      );
      addTearDown(client.close);

      final connectedEvents = <void>[];
      final sub = client.onConnected.listen(connectedEvents.add);
      addTearDown(sub.cancel);

      await client.connect();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(connectedEvents.length, 1);

      client.sendRaw(jsonEncode({'action': 'custom_raw', 'v': 1}));

      await expectLater(
        client.request('fail_with_payload'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.payload, 'payload', {'field': 'title'}),
        ),
      );

      // Auth action ("login") must NOT trigger onUnauthorized.
      await expectLater(
        client.request('login'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 400)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(unauthorizedCount, 0);

      // Non-auth action with matching currentToken triggers onUnauthorized once.
      await expectLater(
        client.request('protected_op'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 400)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(unauthorizedCount, 1);
      expect(rawFrames.length, 1);

      // 100 pending cap returns 429 cleanly without touching server after 100th.
      final pending = <Future<dynamic>>[];
      for (var i = 0; i < 100; i++) {
        pending.add(
          client
              .request('never_replied', timeout: const Duration(milliseconds: 120))
              .catchError((Object _) => null),
        );
      }
      await expectLater(
        client.request('overflow', timeout: const Duration(milliseconds: 120)),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 429)),
      );
      await Future.wait(pending);

      // Pause/disconnect before first connect() still propagates cleanly to Rust actor.
      final prePaused = WebSocketClient(
        baseUrl: 'http://127.0.0.1:${server.port}',
        readToken: () => currentToken,
      );
      addTearDown(prePaused.close);
      prePaused.disconnect();
      prePaused.pauseForBackground();
      expect(prePaused.isBackgroundPaused, isTrue);
      await prePaused.connect();
      expect(prePaused.isBackgroundPaused, isTrue);
      prePaused.resumeFromBackground();
      expect(prePaused.isBackgroundPaused, isFalse);
    }, _RealHttp()),
  );

  test(
    'NiosNet.downloadMedia streams HTTP 200 to file and reports 404 consistently with WsMediaFetcher',
    () => HttpOverrides.runWithHttpOverrides(() async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final bytes = Uint8List.fromList(List<int>.generate(2048, (i) => (i * 7) & 0xff));

      server.listen((req) async {
        final body = jsonDecode(await utf8.decoder.bind(req).join()) as Map<String, dynamic>;
        if (req.uri.path == '/api/files/download' &&
            req.headers.value('authorization') == 'Bearer media_secret' &&
            body['file_path'] == 'uploads/rust_media.bin') {
          req.response.statusCode = 200;
          req.response.add(bytes);
          await req.response.close();
          return;
        }
        req.response.statusCode = 404;
        await req.response.close();
      });

      final tempDir = await Directory.systemTemp.createTemp('pulse_nios_net_dl_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final partial = File('${tempDir.path}/download.partial');
      final ok = await NiosNet.downloadMedia(
        origin: 'http://127.0.0.1:${server.port}',
        token: 'media_secret',
        filePath: 'uploads/rust_media.bin',
        destPartialPath: partial.path,
      );
      expect(ok.statusCode, 200);
      expect(partial.readAsBytesSync(), bytes);

      final missing = await NiosNet.downloadMedia(
        origin: 'http://127.0.0.1:${server.port}',
        token: 'media_secret',
        filePath: 'uploads/missing.bin',
      );
      expect(missing.statusCode, 404);
      expect(
        WsMediaFetcher.isUnavailableHttpError(
          StateError('MEDIA_HTTP_${missing.statusCode}'),
        ),
        isTrue,
      );
    }, _RealHttp()),
  );
}
