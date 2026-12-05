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

  test('reports wasm32 Web-2 runtime in Chrome', () {
    expect(NiosCore.runtimeInfo?.crateVersion, '0.1.0');
    expect(NiosCore.runtimeInfo?.target, 'wasm32');
  });

  test('executes markdown preview, digests, and AES-256-GCM in Chrome WASM', () async {
    expect(
      NiosCore.messagePreviewText('**Web-2** [Nios](https://nios.chat) ~~off~~'),
      'Web-2 Nios off',
    );
    expect(
      NiosCore.sha256HexSync(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );

    final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 7));
    final plain = Uint8List.fromList(utf8.encode('chrome wasm crypto check'));
    final blob = await NiosCore.encryptE2eeBlob(plain, key);
    expect(await NiosCore.decryptE2eeBlob(blob, key), plain);
  });
}
