import 'package:pulse_flutter/services/privacy_hygiene_service.dart';
import 'package:test/test.dart';

void main() {
  group('PrivacyHygieneService URL sanitization (#14)', () {
    test('strips tracking query params while preserving functional ones', () {
      final res = PrivacyHygieneService.cleanUrl(
        'https://youtube.com/watch?v=dQw4w9WgXcQ&t=42&si=abc123&utm_source=tg&utm_medium=chat&fbclid=xyz&gclid=111&igsh=222&igshid=333&ref_src=tw&yclid=444&_openstat=555',
      );
      expect(res.modified, isTrue);
      expect(res.cleaned, 'https://youtube.com/watch?v=dQw4w9WgXcQ&t=42');
      expect(res.removedParams.length, 10);
    });

    test('removes question mark when all params are trackers and keeps fragment', () {
      final res = PrivacyHygieneService.cleanUrl(
        'https://example.com/post/?utm_campaign=launch#comments',
      );
      expect(res.modified, isTrue);
      expect(res.cleaned, 'https://example.com/post/#comments');
    });

    test('returns oversized or malformed URLs untouched', () {
      final huge = 'https://example.com/?utm_source=${'a' * 5000}';
      final resHuge = PrivacyHygieneService.cleanUrl(huge);
      expect(resHuge.modified, isFalse);
      expect(resHuge.cleaned, huge);

      final resBad = PrivacyHygieneService.cleanUrl('not a url');
      expect(resBad.modified, isFalse);
    });

    test('cleanUrlsInText preserves surrounding text and trailing punctuation', () {
      final res = PrivacyHygieneService.cleanUrlsInText(
        'Check https://example.com/a?id=7&utm_source=x, and https://youtu.be/z?si=9!',
      );
      expect(res.modified, isTrue);
      expect(res.removedCount, 2);
      expect(res.text, 'Check https://example.com/a?id=7, and https://youtu.be/z!');
    });

    test('SSRF guard blocks local, private, metadata, and non-http URLs', () {
      expect(PrivacyHygieneService.isSsrfSafeUrl('http://127.0.0.1:8080/'), isFalse);
      expect(PrivacyHygieneService.isSsrfSafeUrl('http://192.168.1.1/'), isFalse);
      expect(PrivacyHygieneService.isSsrfSafeUrl('http://10.0.0.1/'), isFalse);
      expect(PrivacyHygieneService.isSsrfSafeUrl('http://172.16.0.1/'), isFalse);
      expect(PrivacyHygieneService.isSsrfSafeUrl('http://169.254.169.254/'), isFalse);
      expect(PrivacyHygieneService.isSsrfSafeUrl('http://localhost/api'), isFalse);
      expect(PrivacyHygieneService.isSsrfSafeUrl('file:///etc/passwd'), isFalse);
      expect(PrivacyHygieneService.isSsrfSafeUrl('https://example.com/page'), isTrue);
    });
  });
}
