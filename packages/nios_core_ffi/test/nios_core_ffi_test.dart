import 'dart:convert';
import 'dart:typed_data';

import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(() async {
    final ok = await NiosCore.init(requireNative: true);
    expect(ok, isTrue);
  });

  test('reports version and platform target', () {
    final info = NiosCore.runtimeInfo;
    expect(info, isNotNull);
    expect(info!.crateVersion, '0.1.0');
    expect(info.target, isNotEmpty);
  });

  test('renders markdown previews and hashes via native bridge', () {
    expect(
      NiosCore.messagePreviewText('**слово** и *курсив* ~~нет~~'),
      'слово и курсив нет',
    );
    expect(
      NiosCore.messagePreviewText('[Сайт](https://example.com) и `код`'),
      'Сайт и код',
    );
    expect(NiosCore.messagePreviewText('2 * 3 = 6'), '2 * 3 = 6');
    expect(
      NiosCore.sha256HexSync(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
    expect(
      NiosCore.blake3HexSync(const <int>[]),
      'af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262',
    );
  });

  test('encrypts and decrypts AES-256-GCM blobs deterministically', () async {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));
    final nonce = Uint8List.fromList(List<int>.generate(12, (i) => i + 10));
    final plain = Uint8List.fromList(utf8.encode('nios_core FFI crypto'));

    final blob = await NiosCore.encryptE2eeBlobWithNonce(plain, key, nonce);
    expect(blob.length, 12 + plain.length + 16);
    expect(blob.sublist(0, 12), nonce);

    final out = await NiosCore.decryptE2eeBlob(blob, key);
    expect(out, plain);

    final outDetached = await NiosCore.decryptE2eeBlob(
      Uint8List.sublistView(blob, 12),
      key,
      iv: nonce,
    );
    expect(outDetached, plain);
  });
}
