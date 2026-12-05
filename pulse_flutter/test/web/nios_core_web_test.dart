@TestOn('browser')
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/core/utils/e2ee_file_crypto.dart';
import 'package:pulse_flutter/core/utils/message_preview_text.dart';

void main() {
  test('nios_core Web-2 WASM engine loads and executes in Chrome', () async {
    final ready = await NiosCore.init(requireNative: true);
    expect(ready, isTrue);
    expect(NiosCore.runtimeInfo?.target, 'wasm32');

    expect(
      messagePreviewText('**Web-2** [Nios](https://nios.chat) ~~old~~'),
      'Web-2 Nios old',
    );
    expect(
      NiosCore.sha256HexSync(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );

    final key = E2eeFileCrypto.generateFileKey();
    final plain = Uint8List.fromList(utf8.encode('wasm32 aes-gcm check'));
    final blob = await E2eeFileCrypto.encrypt(plain, key);
    expect(await E2eeFileCrypto.decrypt(blob, key), plain);
  });
}
