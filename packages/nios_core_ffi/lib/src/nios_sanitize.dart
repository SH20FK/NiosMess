import 'dart:typed_data';

import 'rust/api/sanitize_api.dart' as rust_sanitize;

/// High-level report returned by [NiosSanitize.inspectBytes] / [NiosSanitize.stripBytes].
final class NiosSanitizeReport {
  const NiosSanitizeReport({
    required this.mediaKind,
    required this.removedGps,
    required this.removedCamera,
    required this.removedTimestamp,
    required this.removedXmpIptc,
    required this.removedPdfInfo,
    required this.preservedOrientation,
    required this.preservedIccProfile,
    required this.pdfSignedPreserved,
    required this.originalBytes,
    required this.sanitizedBytes,
    required this.modified,
  });

  factory NiosSanitizeReport._fromApi(rust_sanitize.ApiSanitizedReport api) {
    return NiosSanitizeReport(
      mediaKind: api.mediaKind,
      removedGps: api.removedGps,
      removedCamera: api.removedCamera,
      removedTimestamp: api.removedTimestamp,
      removedXmpIptc: api.removedXmpIptc,
      removedPdfInfo: api.removedPdfInfo,
      preservedOrientation: api.preservedOrientation,
      preservedIccProfile: api.preservedIccProfile,
      pdfSignedPreserved: api.pdfSignedPreserved,
      originalBytes: api.originalBytes.toInt(),
      sanitizedBytes: api.sanitizedBytes.toInt(),
      modified: api.modified,
    );
  }

  final String mediaKind;
  final bool removedGps;
  final bool removedCamera;
  final bool removedTimestamp;
  final bool removedXmpIptc;
  final bool removedPdfInfo;
  final int? preservedOrientation;
  final bool preservedIccProfile;
  final bool pdfSignedPreserved;
  final int originalBytes;
  final int sanitizedBytes;
  final bool modified;
}

final class NiosSanitizeResult {
  const NiosSanitizeResult({required this.bytes, required this.report});

  final Uint8List bytes;
  final NiosSanitizeReport report;
}

final class NiosCleanUrlResult {
  const NiosCleanUrlResult({
    required this.cleaned,
    required this.removedParams,
    required this.modified,
  });

  final String cleaned;
  final List<String> removedParams;
  final bool modified;
}

final class NiosCleanTextUrlsResult {
  const NiosCleanTextUrlsResult({
    required this.text,
    required this.removedCount,
    required this.removedParams,
    required this.modified,
  });

  final String text;
  final int removedCount;
  final List<String> removedParams;
  final bool modified;
}

/// Unified Privacy Hygiene facade (#14) backed by `crates/nios_core`.
abstract final class NiosSanitize {
  static Future<NiosSanitizeReport> inspectBytes(Uint8List bytes) async {
    final api = await rust_sanitize.sanitizeInspectBytes(bytes: bytes);
    return NiosSanitizeReport._fromApi(api);
  }

  static Future<NiosSanitizeResult> stripBytes(Uint8List bytes) async {
    final api = await rust_sanitize.sanitizeStripBytes(bytes: bytes);
    return NiosSanitizeResult(
      bytes: api.bytes,
      report: NiosSanitizeReport._fromApi(api.report),
    );
  }

  static NiosCleanUrlResult cleanUrl(String raw) {
    final api = rust_sanitize.sanitizeCleanUrl(raw: raw);
    return NiosCleanUrlResult(
      cleaned: api.cleaned,
      removedParams: api.removedParams,
      modified: api.modified,
    );
  }

  static NiosCleanTextUrlsResult cleanUrlsInText(String text) {
    final api = rust_sanitize.sanitizeCleanUrlsInText(text: text);
    return NiosCleanTextUrlsResult(
      text: api.text,
      removedCount: api.removedCount,
      removedParams: api.removedParams,
      modified: api.modified,
    );
  }

  static bool checkSsrfUrl(String raw) =>
      rust_sanitize.sanitizeCheckSsrfUrl(raw: raw);
}
