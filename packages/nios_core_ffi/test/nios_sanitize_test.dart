@TestOn('vm')
library;

import 'dart:typed_data';

import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(() async {
    await NiosCore.init();
  });

  group('NiosSanitize (#14)', () {
    test('cleanUrl strips tracking parameters and keeps functional ones', () {
      final res = NiosSanitize.cleanUrl(
        'https://youtube.com/watch?v=abc123&t=42&utm_source=tg&fbclid=xyz&si=999',
      );
      expect(res.modified, isTrue);
      expect(res.cleaned, 'https://youtube.com/watch?v=abc123&t=42');
      expect(res.removedParams, containsAll(<String>['utm_source', 'fbclid', 'si']));
    });

    test('cleanUrlsInText preserves text and trailing punctuation', () {
      final res = NiosSanitize.cleanUrlsInText(
        'Check https://example.com/?a=1&utm_campaign=x, thanks!',
      );
      expect(res.modified, isTrue);
      expect(res.removedCount, 1);
      expect(res.text, 'Check https://example.com/?a=1, thanks!');
    });

    test('checkSsrfUrl blocks private/local addresses and non-http schemes', () {
      expect(NiosSanitize.checkSsrfUrl('http://127.0.0.1/secret'), isFalse);
      expect(NiosSanitize.checkSsrfUrl('http://192.168.0.1/'), isFalse);
      expect(NiosSanitize.checkSsrfUrl('http://169.254.169.254/'), isFalse);
      expect(NiosSanitize.checkSsrfUrl('file:///etc/passwd'), isFalse);
      expect(NiosSanitize.checkSsrfUrl('https://example.com/ok'), isTrue);
    });

    test('stripBytes preserves signed PDF byte-for-byte', () async {
      final signedPdf = Uint8List.fromList(
        '%PDF-1.5\n1 0 obj << /Type /Sig /ByteRange [0 1 2 3] >> endobj\n'.codeUnits,
      );
      final out = await NiosSanitize.stripBytes(signedPdf);
      expect(out.report.pdfSignedPreserved, isTrue);
      expect(out.report.modified, isFalse);
      expect(out.bytes, equals(signedPdf));
    });
  });
}
