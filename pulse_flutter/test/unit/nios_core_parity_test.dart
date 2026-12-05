import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/core/utils/e2ee_file_crypto.dart';
import 'package:pulse_flutter/core/utils/image_compressor.dart';
import 'package:pulse_flutter/core/utils/message_preview_text.dart';
import 'package:universal_io/io.dart';

Uint8List _buildLargePngFixture({required int width, required int height}) {
  final rawScanlines = BytesBuilder(copy: false);
  for (var y = 0; y < height; y++) {
    rawScanlines.addByte(0); // filter type 0
    for (var x = 0; x < width; x++) {
      rawScanlines.addByte((x * 3 + y * 5) & 0xFF);
      rawScanlines.addByte((x * 7 + y * 11) & 0xFF);
      rawScanlines.addByte((x * 13 + y * 17) & 0xFF);
      rawScanlines.addByte(255);
    }
  }
  final compressed = zlib.encode(rawScanlines.toBytes());

  int crc32(List<int> data) {
    var crc = 0xFFFFFFFF;
    for (final b in data) {
      crc ^= b;
      for (var bit = 0; bit < 8; bit++) {
        crc = (crc & 1) != 0 ? (crc >>> 1) ^ 0xEDB88320 : (crc >>> 1);
      }
    }
    return crc ^ 0xFFFFFFFF;
  }

  void writeChunk(BytesBuilder out, String type, List<int> data) {
    final len = ByteData(4)..setUint32(0, data.length);
    final typeBytes = ascii.encode(type);
    final crcInput = Uint8List(4 + data.length)
      ..setRange(0, 4, typeBytes)
      ..setRange(4, 4 + data.length, data);
    final crcBytes = ByteData(4)..setUint32(0, crc32(crcInput));
    out
      ..add(len.buffer.asUint8List())
      ..add(typeBytes)
      ..add(data)
      ..add(crcBytes.buffer.asUint8List());
  }

  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 6) // RGBA
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);

  final png = BytesBuilder(copy: false)
    ..add(const <int>[137, 80, 78, 71, 13, 10, 26, 10]);
  writeChunk(png, 'IHDR', ihdr.buffer.asUint8List());
  writeChunk(png, 'IDAT', compressed);
  writeChunk(png, 'IEND', const <int>[]);
  return png.toBytes();
}

void main() {
  group('nios_core native parity', () {
    setUpAll(() async {
      final ready = await NiosCore.init(requireNative: true);
      expect(ready, isTrue);
    });

    test('runtime info reports initialized native target', () {
      expect(NiosCore.isInitialized, isTrue);
      expect(NiosCore.runtimeInfo?.crateVersion, '0.1.0');
      expect(NiosCore.runtimeInfo?.target, isNotEmpty);
    });

    test('messagePreviewText matches markdown GFM rules identically', () {
      const cases = <String, String>{
        '': '',
        '   Привет   👋  ': 'Привет 👋',
        '**слово** и *курсив* ~~нет~~': 'слово и курсив нет',
        '[Сайт](https://example.com) и `код`': 'Сайт и код',
        '# Заголовок\n\n- Первый\n- Второй': 'Заголовок Первый Второй',
        '![Фото](photo.png)': 'Фото',
        '2 * 3 = 6': '2 * 3 = 6',
        '[test]: https://example.com': '',
        '[test]': '[test]',
      };
      for (final entry in cases.entries) {
        expect(
          messagePreviewText(entry.key),
          entry.value,
          reason: 'source=${entry.key}',
        );
      }
    });

    test('E2eeFileCrypto roundtrips & interoperates with pure-Dart AesGcm', () async {
      final key = Uint8List.fromList(List<int>.generate(32, (i) => i ^ 0x5A));
      final nonce = Uint8List.fromList(List<int>.generate(12, (i) => i + 3));
      final plain = Uint8List.fromList(
        List<int>.generate(4096, (i) => (i * 19) & 0xFF),
      );

      final blob = await NiosCore.encryptE2eeBlobWithNonce(plain, key, nonce);
      expect(blob.length, 12 + plain.length + 16);

      // Decrypt Rust-encrypted ciphertext using pure-Dart package:cryptography.
      final dartSecretBox = SecretBox(
        blob.sublist(12, blob.length - 16),
        nonce: blob.sublist(0, 12),
        mac: Mac(blob.sublist(blob.length - 16)),
      );
      final dartClear = await AesGcm.with256bits().decrypt(
        dartSecretBox,
        secretKey: SecretKey(key),
      );
      expect(Uint8List.fromList(dartClear), plain);

      // Encrypt with pure-Dart package:cryptography and decrypt via E2eeFileCrypto (Rust).
      final dartEncrypted = await AesGcm.with256bits().encrypt(
        plain,
        secretKey: SecretKey(key),
      );
      final wire = Uint8List.fromList(<int>[
        ...dartEncrypted.nonce,
        ...dartEncrypted.cipherText,
        ...dartEncrypted.mac.bytes,
      ]);
      expect(await E2eeFileCrypto.decrypt(wire, key), plain);
      expect(
        () => E2eeFileCrypto.decrypt(Uint8List(10), key),
        throwsA(isA<FormatException>()),
      );

      final tampered = Uint8List.fromList(blob)..[24] ^= 0xFF;
      expect(
        () => E2eeFileCrypto.decrypt(tampered, key),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );
    });

    test('ImageCompressor compresses large PNG via nios_core fast_image_resize', () async {
      final largePng = _buildLargePngFixture(width: 640, height: 640);
      expect(largePng.length, greaterThan(100 * 1024));

      final compressed = await ImageCompressor.compressImageBytes(
        bytes: largePng,
        fileName: 'photo.png',
        maxWidth: 320,
        maxHeight: 320,
        quality: 80,
      );
      expect(compressed, isNotNull);
      expect(compressed!.length, lessThan(largePng.length));
      // JPEG SOI magic bytes (FF D8 FF)
      expect(compressed[0], 0xFF);
      expect(compressed[1], 0xD8);
      expect(compressed[2], 0xFF);
    });
  });
}
