import 'dart:typed_data';

import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/models/sanitized_attachment_report.dart';

/// Result of sanitizing attachment bytes before encryption/upload.
class SanitizedBytesOutcome {
  const SanitizedBytesOutcome({
    required this.bytes,
    required this.report,
  });

  final Uint8List bytes;
  final SanitizedAttachmentReport report;
}

/// Result of cleaning tracking parameters from a single URL.
class CleanUrlOutcome {
  const CleanUrlOutcome({
    required this.cleaned,
    required this.removedParams,
    required this.modified,
  });

  final String cleaned;
  final List<String> removedParams;
  final bool modified;
}

/// Result of cleaning tracking parameters from embedded URLs inside message text.
class CleanTextUrlsOutcome {
  const CleanTextUrlsOutcome({
    required this.text,
    required this.removedParams,
    required this.modified,
  });

  final String text;
  final List<String> removedParams;
  final bool modified;

  int get removedCount => removedParams.length;
}

/// Client-side Privacy Hygiene service (#14).
///
/// Pure-Dart URL sanitizer and SSRF guard run synchronously (< 0.2 ms) on all
/// platforms including Web without requiring COOP/COEP. Binary metadata
/// stripping delegates to `nios_core_ffi` once regenerated bindings are active
/// and preserves signed PDFs byte-for-byte in all cases.
class PrivacyHygieneService {
  const PrivacyHygieneService._();

  static const int maxUrlBytes = 4096;

  static const Set<String> _exactTrackingParams = <String>{
    'fbclid',
    'gclid',
    'igsh',
    'igshid',
    'si',
    'ref_src',
    'yclid',
    '_openstat',
  };

  static const List<List<int>> _pdfSigMarkers = <List<int>>[
    <int>[0x2F, 0x42, 0x79, 0x74, 0x65, 0x52, 0x61, 0x6E, 0x67, 0x65], // /ByteRange
    <int>[0x2F, 0x53, 0x75, 0x62, 0x46, 0x69, 0x6C, 0x74, 0x65, 0x72], // /SubFilter
    <int>[0x2F, 0x53, 0x69, 0x67, 0x46, 0x6C, 0x61, 0x67, 0x73], // /SigFlags
    <int>[0x2F, 0x54, 0x79, 0x70, 0x65, 0x20, 0x2F, 0x53, 0x69, 0x67], // /Type /Sig
    <int>[0x2F, 0x54, 0x79, 0x70, 0x65, 0x2F, 0x53, 0x69, 0x67], // /Type/Sig
  ];

  static bool isTrackingParam(String name) {
    final String lower = name.toLowerCase();
    if (lower.startsWith('utm_')) return true;
    return _exactTrackingParams.contains(lower);
  }

  /// Strips tracking query parameters from a single HTTP/HTTPS URL.
  static CleanUrlOutcome cleanUrl(String raw) {
    if (NiosCore.isInitialized) {
      try {
        final NiosCleanUrlResult r = NiosSanitize.cleanUrl(raw);
        return CleanUrlOutcome(
          cleaned: r.cleaned,
          removedParams: r.removedParams,
          modified: r.modified,
        );
      } catch (_) {}
    }
    if (raw.isEmpty || raw.length > maxUrlBytes) {
      return CleanUrlOutcome(
        cleaned: raw,
        removedParams: const <String>[],
        modified: false,
      );
    }

    final Uri? parsed = Uri.tryParse(raw);
    if (parsed == null ||
        (parsed.scheme != 'http' && parsed.scheme != 'https') ||
        !parsed.hasQuery) {
      return CleanUrlOutcome(
        cleaned: raw,
        removedParams: const <String>[],
        modified: false,
      );
    }

    final List<String> removed = <String>[];
    final List<String> keptPairs = <String>[];
    for (final String part in parsed.query.split('&')) {
      if (part.isEmpty) continue;
      final int eq = part.indexOf('=');
      final String rawKey = eq >= 0 ? part.substring(0, eq) : part;
      final String decodedKey = Uri.decodeQueryComponent(rawKey);
      if (isTrackingParam(decodedKey)) {
        removed.add(decodedKey);
      } else {
        keptPairs.add(part);
      }
    }

    if (removed.isEmpty) {
      return CleanUrlOutcome(
        cleaned: raw,
        removedParams: const <String>[],
        modified: false,
      );
    }

    final int qIdx = raw.indexOf('?');
    final int fIdx = raw.indexOf('#');
    final String base = qIdx >= 0 ? raw.substring(0, qIdx) : raw;
    final String fragment = fIdx >= 0 ? raw.substring(fIdx) : '';
    final String newQuery = keptPairs.isEmpty ? '' : '?${keptPairs.join('&')}';
    return CleanUrlOutcome(
      cleaned: '$base$newQuery$fragment',
      removedParams: removed,
      modified: true,
    );
  }

  /// Cleans all HTTP/HTTPS URLs embedded inside [text] while keeping
  /// surrounding text and trailing punctuation untouched.
  static CleanTextUrlsOutcome cleanUrlsInText(String text) {
    if (NiosCore.isInitialized) {
      try {
        final NiosCleanTextUrlsResult r = NiosSanitize.cleanUrlsInText(text);
        return CleanTextUrlsOutcome(
          text: r.text,
          removedParams: r.removedParams,
          modified: r.modified,
        );
      } catch (_) {}
    }
    if (!text.contains('http://') && !text.contains('https://')) {
      return CleanTextUrlsOutcome(
        text: text,
        removedParams: const <String>[],
        modified: false,
      );
    }

    final StringBuffer out = StringBuffer();
    final List<String> removed = <String>[];
    int cursor = 0;

    while (cursor < text.length) {
      final int nextHttp = text.indexOf('http://', cursor);
      final int nextHttps = text.indexOf('https://', cursor);
      int start;
      if (nextHttp >= 0 && nextHttps >= 0) {
        start = nextHttp < nextHttps ? nextHttp : nextHttps;
      } else if (nextHttp >= 0) {
        start = nextHttp;
      } else if (nextHttps >= 0) {
        start = nextHttps;
      } else {
        out.write(text.substring(cursor));
        break;
      }

      out.write(text.substring(cursor, start));

      int end = start;
      while (end < text.length) {
        final String ch = text[end];
        if (ch == ' ' ||
            ch == '\n' ||
            ch == '\r' ||
            ch == '\t' ||
            ch == '"' ||
            ch == '\'' ||
            ch == '<' ||
            ch == '>' ||
            ch == '`') {
          break;
        }
        end++;
      }

      int urlEnd = end;
      while (urlEnd > start) {
        final String last = text[urlEnd - 1];
        if (last == '.' ||
            last == ',' ||
            last == '!' ||
            last == '?' ||
            last == ';' ||
            last == ':' ||
            last == ')') {
          urlEnd--;
        } else {
          break;
        }
      }

      final String candidate = text.substring(start, urlEnd);
      final CleanUrlOutcome res = cleanUrl(candidate);
      if (res.modified) {
        out.write(res.cleaned);
        removed.addAll(res.removedParams);
      } else {
        out.write(candidate);
      }
      out.write(text.substring(urlEnd, end));
      cursor = end;
    }

    return CleanTextUrlsOutcome(
      text: out.toString(),
      removedParams: removed,
      modified: removed.isNotEmpty,
    );
  }

  /// Static SSRF guard for v2 sender-side link previews.
  static bool isSsrfSafeUrl(String raw) {
    if (NiosCore.isInitialized) {
      try {
        return NiosSanitize.checkSsrfUrl(raw);
      } catch (_) {}
    }
    if (raw.isEmpty || raw.length > maxUrlBytes) return false;
    final Uri? uri = Uri.tryParse(raw);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    final String host = uri.host.toLowerCase();
    if (host.isEmpty ||
        host == 'localhost' ||
        host.endsWith('.localhost') ||
        host.endsWith('.local') ||
        host.endsWith('.internal')) {
      return false;
    }
    if (host == '::1' ||
        host == '0.0.0.0' ||
        host.startsWith('127.') ||
        host.startsWith('10.') ||
        host.startsWith('192.168.') ||
        host.startsWith('169.254.') ||
        host.startsWith('fe80:') ||
        host.startsWith('fc') ||
        host.startsWith('fd')) {
      return false;
    }
    if (host.startsWith('172.')) {
      final List<String> parts = host.split('.');
      if (parts.length == 4) {
        final int? second = int.tryParse(parts[1]);
        if (second != null && second >= 16 && second <= 31) return false;
      }
    }
    if (host.startsWith('100.')) {
      final List<String> parts = host.split('.');
      if (parts.length == 4) {
        final int? second = int.tryParse(parts[1]);
        if (second != null && second >= 64 && second <= 127) return false;
      }
    }
    return true;
  }

  /// Detects container format by magic bytes.
  static String detectMediaKind(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'jpeg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'webp';
    }
    if (bytes.length >= 5 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2D) {
      return 'pdf';
    }
    return 'unsupported';
  }

  static bool _containsBytes(Uint8List haystack, List<int> needle) {
    if (needle.isEmpty || haystack.length < needle.length) return false;
    final int limit = haystack.length - needle.length;
    for (int i = 0; i <= limit; i++) {
      bool match = true;
      for (int j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          match = false;
          break;
        }
      }
      if (match) return true;
    }
    return false;
  }

  /// Fast pure-Dart PDF signature check matching `crates/nios_core`.
  static bool isSignedPdfBytes(Uint8List bytes) {
    if (detectMediaKind(bytes) != 'pdf') return false;
    for (final List<int> marker in _pdfSigMarkers) {
      if (_containsBytes(bytes, marker)) return true;
    }
    return false;
  }

  /// Inspects bytes safely without modifying them.
  static SanitizedAttachmentReport inspectBytesSync(Uint8List bytes) {
    final String kind = detectMediaKind(bytes);
    if (kind == 'pdf') {
      final bool signed = isSignedPdfBytes(bytes);
      return SanitizedAttachmentReport(
        mediaKind: kind,
        isSignedPdf: signed,
        removedPdfInfo: !signed && _containsBytes(bytes, '/Info'.codeUnits),
        originalBytes: bytes.length,
        sanitizedBytes: bytes.length,
      );
    }
    final bool hasExif =
        kind == 'jpeg' && _containsBytes(bytes, 'Exif'.codeUnits);
    final bool hasXmp = _containsBytes(bytes, 'xmpmeta'.codeUnits) ||
        _containsBytes(bytes, 'http://ns.adobe.com/xap/'.codeUnits);
    return SanitizedAttachmentReport(
      mediaKind: kind,
      removedCamera: hasExif,
      removedXmpIptc: hasXmp,
      originalBytes: bytes.length,
      sanitizedBytes: bytes.length,
    );
  }

  /// Inspects bytes via `nios_core_ffi` when initialized, falling back cleanly
  /// to pure-Dart magic-byte/marker inspection.
  static Future<SanitizedAttachmentReport> inspectBytes(Uint8List bytes) async {
    if (NiosCore.isInitialized) {
      try {
        final NiosSanitizeReport r = await NiosSanitize.inspectBytes(bytes);
        return SanitizedAttachmentReport(
          mediaKind: r.mediaKind,
          removedGps: r.removedGps,
          removedCamera: r.removedCamera,
          removedTimestamp: r.removedTimestamp,
          removedXmpIptc: r.removedXmpIptc,
          removedPdfInfo: r.removedPdfInfo,
          preservedOrientation: r.preservedOrientation,
          preservedIccProfile: r.preservedIccProfile,
          isSignedPdf: r.pdfSignedPreserved,
          originalBytes: r.originalBytes,
          sanitizedBytes: r.sanitizedBytes,
          modified: r.modified,
        );
      } catch (_) {}
    }
    return inspectBytesSync(bytes);
  }

  /// Applies the single-file `keepOriginal` and signed-PDF safety rules before sending.
  static Future<SanitizedBytesOutcome> stripBytes(
    Uint8List bytes, {
    bool keepOriginal = false,
  }) async {
    if (keepOriginal) {
      final SanitizedAttachmentReport inspected = await inspectBytes(bytes);
      return SanitizedBytesOutcome(
        bytes: bytes,
        report: inspected.copyWith(keepOriginal: true, modified: false),
      );
    }
    if (NiosCore.isInitialized) {
      try {
        final NiosSanitizeResult res = await NiosSanitize.stripBytes(bytes);
        final NiosSanitizeReport r = res.report;
        return SanitizedBytesOutcome(
          bytes: res.bytes,
          report: SanitizedAttachmentReport(
            mediaKind: r.mediaKind,
            removedGps: r.removedGps,
            removedCamera: r.removedCamera,
            removedTimestamp: r.removedTimestamp,
            removedXmpIptc: r.removedXmpIptc,
            removedPdfInfo: r.removedPdfInfo,
            preservedOrientation: r.preservedOrientation,
            preservedIccProfile: r.preservedIccProfile,
            isSignedPdf: r.pdfSignedPreserved,
            originalBytes: r.originalBytes,
            sanitizedBytes: r.sanitizedBytes,
            modified: r.modified,
          ),
        );
      } catch (_) {}
    }
    final SanitizedAttachmentReport inspected = inspectBytesSync(bytes);
    if (inspected.isSignedPdf) {
      // Hard stop-crack: never mutate cryptographically signed PDFs.
      return SanitizedBytesOutcome(
        bytes: bytes,
        report: inspected.copyWith(modified: false),
      );
    }
    return SanitizedBytesOutcome(
      bytes: bytes,
      report: inspected,
    );
  }
}
