import 'dart:typed_data';

import 'package:pulse_flutter/models/sanitized_attachment_report.dart';
import 'package:pulse_flutter/services/privacy_hygiene_service.dart';
import 'package:test/test.dart';

void main() {
  group('SanitizedAttachmentReport (#14)', () {
    test('signed PDF is never silently mutated', () async {
      final signedPdf = Uint8List.fromList(
        '%PDF-1.5\n1 0 obj << /Type /Sig /ByteRange [0 10 20 5] >> endobj\n'
            .codeUnits,
      );
      final outcome = await PrivacyHygieneService.stripBytes(signedPdf);
      expect(outcome.report.isSignedPdf, isTrue);
      expect(outcome.report.shouldPreserveOriginal, isTrue);
      expect(outcome.report.modified, isFalse);
      expect(outcome.bytes, equals(signedPdf));
    });

    test('keepOriginal preserves bytes for a single attachment', () async {
      final jpeg = Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);
      final outcome = await PrivacyHygieneService.stripBytes(
        jpeg,
        keepOriginal: true,
      );
      expect(outcome.report.keepOriginal, isTrue);
      expect(outcome.report.shouldPreserveOriginal, isTrue);
      expect(outcome.report.modified, isFalse);
      expect(outcome.bytes, equals(jpeg));
    });

    test('bytesSaved clamps at zero', () {
      const report = SanitizedAttachmentReport(
        mediaKind: 'jpeg',
        originalBytes: 100,
        sanitizedBytes: 120,
      );
      expect(report.bytesSaved, 0);
    });
  });
}
