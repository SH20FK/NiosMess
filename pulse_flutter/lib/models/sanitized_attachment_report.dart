/// Immutable report summarizing sensitive metadata found/stripped from an attachment.
class SanitizedAttachmentReport {
  const SanitizedAttachmentReport({
    required this.mediaKind,
    this.removedGps = false,
    this.removedCamera = false,
    this.removedTimestamp = false,
    this.removedXmpIptc = false,
    this.removedPdfInfo = false,
    this.preservedOrientation,
    this.preservedIccProfile = false,
    this.isSignedPdf = false,
    this.originalBytes = 0,
    this.sanitizedBytes = 0,
    this.modified = false,
    this.keepOriginal = false,
    this.isLoading = false,
  });

  const SanitizedAttachmentReport.loading({this.mediaKind = 'unknown'})
      : removedGps = false,
        removedCamera = false,
        removedTimestamp = false,
        removedXmpIptc = false,
        removedPdfInfo = false,
        preservedOrientation = null,
        preservedIccProfile = false,
        isSignedPdf = false,
        originalBytes = 0,
        sanitizedBytes = 0,
        modified = false,
        keepOriginal = false,
        isLoading = true;

  final String mediaKind;
  final bool removedGps;
  final bool removedCamera;
  final bool removedTimestamp;
  final bool removedXmpIptc;
  final bool removedPdfInfo;
  final int? preservedOrientation;
  final bool preservedIccProfile;
  final bool isSignedPdf;
  final int originalBytes;
  final int sanitizedBytes;
  final bool modified;

  /// One-shot per-file opt-out: sends original metadata for this single attachment only.
  final bool keepOriginal;
  final bool isLoading;

  bool get hasSensitiveMetadata =>
      removedGps ||
      removedCamera ||
      removedTimestamp ||
      removedXmpIptc ||
      removedPdfInfo;

  int get bytesSaved {
    final int diff = originalBytes - sanitizedBytes;
    return diff > 0 ? diff : 0;
  }

  /// Whether stripping should be skipped when sending this attachment.
  bool get shouldPreserveOriginal => isSignedPdf || keepOriginal;

  SanitizedAttachmentReport copyWith({
    String? mediaKind,
    bool? removedGps,
    bool? removedCamera,
    bool? removedTimestamp,
    bool? removedXmpIptc,
    bool? removedPdfInfo,
    int? preservedOrientation,
    bool? preservedIccProfile,
    bool? isSignedPdf,
    int? originalBytes,
    int? sanitizedBytes,
    bool? modified,
    bool? keepOriginal,
    bool? isLoading,
  }) {
    return SanitizedAttachmentReport(
      mediaKind: mediaKind ?? this.mediaKind,
      removedGps: removedGps ?? this.removedGps,
      removedCamera: removedCamera ?? this.removedCamera,
      removedTimestamp: removedTimestamp ?? this.removedTimestamp,
      removedXmpIptc: removedXmpIptc ?? this.removedXmpIptc,
      removedPdfInfo: removedPdfInfo ?? this.removedPdfInfo,
      preservedOrientation: preservedOrientation ?? this.preservedOrientation,
      preservedIccProfile: preservedIccProfile ?? this.preservedIccProfile,
      isSignedPdf: isSignedPdf ?? this.isSignedPdf,
      originalBytes: originalBytes ?? this.originalBytes,
      sanitizedBytes: sanitizedBytes ?? this.sanitizedBytes,
      modified: modified ?? this.modified,
      keepOriginal: keepOriginal ?? this.keepOriginal,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SanitizedAttachmentReport &&
        other.mediaKind == mediaKind &&
        other.removedGps == removedGps &&
        other.removedCamera == removedCamera &&
        other.removedTimestamp == removedTimestamp &&
        other.removedXmpIptc == removedXmpIptc &&
        other.removedPdfInfo == removedPdfInfo &&
        other.preservedOrientation == preservedOrientation &&
        other.preservedIccProfile == preservedIccProfile &&
        other.isSignedPdf == isSignedPdf &&
        other.originalBytes == originalBytes &&
        other.sanitizedBytes == sanitizedBytes &&
        other.modified == modified &&
        other.keepOriginal == keepOriginal &&
        other.isLoading == isLoading;
  }

  @override
  int get hashCode => Object.hash(
        mediaKind,
        removedGps,
        removedCamera,
        removedTimestamp,
        removedXmpIptc,
        removedPdfInfo,
        preservedOrientation,
        preservedIccProfile,
        isSignedPdf,
        originalBytes,
        sanitizedBytes,
        modified,
        keepOriginal,
        isLoading,
      );
}
