//! Privacy Hygiene facade: lossless metadata inspection & stripping for JPEG/PNG/WebP/PDF.

use thiserror::Error;

use super::{sanitize_image, sanitize_pdf};

/// Anti-DoS upper bound for image inputs (50 MiB).
pub const MAX_IMAGE_BYTES: usize = 50 * 1024 * 1024;
/// Anti-DoS upper bound for PDF inputs (25 MiB).
pub const MAX_PDF_BYTES: usize = 25 * 1024 * 1024;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MediaKind {
    Jpeg,
    Png,
    WebP,
    Pdf,
    Unsupported,
}

impl MediaKind {
    pub const fn as_str(self) -> &'static str {
        match self {
            Self::Jpeg => "jpeg",
            Self::Png => "png",
            Self::WebP => "webp",
            Self::Pdf => "pdf",
            Self::Unsupported => "unsupported",
        }
    }
}

#[derive(Debug, Error)]
pub enum SanitizeError {
    #[error("Empty media payload")]
    EmptyInput,
    #[error("Media payload exceeds safety limit ({size} > {limit} bytes)")]
    TooLarge { size: usize, limit: usize },
    #[error("Unsupported media format for metadata sanitization")]
    UnsupportedFormat,
    #[error("Image container parse error: {0}")]
    ImageParse(String),
    #[error("PDF parse error: {0}")]
    PdfParse(String),
}

/// Summary of sensitive metadata detected or removed during sanitization.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SanitizedReport {
    pub media_kind: MediaKind,
    pub removed_gps: bool,
    pub removed_camera: bool,
    pub removed_timestamp: bool,
    pub removed_xmp_iptc: bool,
    pub removed_pdf_info: bool,
    pub preserved_orientation: Option<u16>,
    pub preserved_icc_profile: bool,
    pub pdf_signed_preserved: bool,
    pub original_bytes: u64,
    pub sanitized_bytes: u64,
    pub modified: bool,
}

impl SanitizedReport {
    pub fn empty(media_kind: MediaKind, original_bytes: usize) -> Self {
        Self {
            media_kind,
            removed_gps: false,
            removed_camera: false,
            removed_timestamp: false,
            removed_xmp_iptc: false,
            removed_pdf_info: false,
            preserved_orientation: None,
            preserved_icc_profile: false,
            pdf_signed_preserved: false,
            original_bytes: original_bytes as u64,
            sanitized_bytes: original_bytes as u64,
            modified: false,
        }
    }

    pub fn has_sensitive_metadata(&self) -> bool {
        self.removed_gps
            || self.removed_camera
            || self.removed_timestamp
            || self.removed_xmp_iptc
            || self.removed_pdf_info
    }
}

/// Result of [`strip_metadata`].
#[derive(Debug, Clone)]
pub struct SanitizedOutput {
    pub bytes: Vec<u8>,
    pub report: SanitizedReport,
}

/// Detects container format strictly from magic bytes.
pub fn detect_media_kind(bytes: &[u8]) -> MediaKind {
    if bytes.len() >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF {
        MediaKind::Jpeg
    } else if bytes.len() >= 8
        && bytes[..8] == [0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]
    {
        MediaKind::Png
    } else if bytes.len() >= 12 && &bytes[..4] == b"RIFF" && &bytes[8..12] == b"WEBP" {
        MediaKind::WebP
    } else if bytes.len() >= 5 && &bytes[..5] == b"%PDF-" {
        MediaKind::Pdf
    } else {
        MediaKind::Unsupported
    }
}

fn check_size_limit(kind: MediaKind, len: usize) -> Result<(), SanitizeError> {
    let limit = match kind {
        MediaKind::Jpeg | MediaKind::Png | MediaKind::WebP => MAX_IMAGE_BYTES,
        MediaKind::Pdf => MAX_PDF_BYTES,
        MediaKind::Unsupported => return Err(SanitizeError::UnsupportedFormat),
    };
    if len > limit {
        return Err(SanitizeError::TooLarge { size: len, limit });
    }
    Ok(())
}

/// Inspects metadata without rewriting container bytes.
pub fn inspect_metadata(bytes: &[u8]) -> Result<SanitizedReport, SanitizeError> {
    if bytes.is_empty() {
        return Err(SanitizeError::EmptyInput);
    }
    let kind = detect_media_kind(bytes);
    check_size_limit(kind, bytes.len())?;

    match kind {
        MediaKind::Jpeg => sanitize_image::inspect_jpeg(bytes),
        MediaKind::Png => sanitize_image::inspect_png(bytes),
        MediaKind::WebP => sanitize_image::inspect_webp(bytes),
        MediaKind::Pdf => sanitize_pdf::inspect_pdf(bytes),
        MediaKind::Unsupported => Err(SanitizeError::UnsupportedFormat),
    }
}

/// Strips sensitive metadata losslessly while preserving Orientation (1..=8),
/// ICC color profiles, and cryptographically signed PDFs byte-for-byte.
pub fn strip_metadata(bytes: &[u8]) -> Result<SanitizedOutput, SanitizeError> {
    if bytes.is_empty() {
        return Err(SanitizeError::EmptyInput);
    }
    let kind = detect_media_kind(bytes);
    check_size_limit(kind, bytes.len())?;

    match kind {
        MediaKind::Jpeg => sanitize_image::strip_jpeg(bytes),
        MediaKind::Png => sanitize_image::strip_png(bytes),
        MediaKind::WebP => sanitize_image::strip_webp(bytes),
        MediaKind::Pdf => sanitize_pdf::strip_pdf(bytes),
        MediaKind::Unsupported => Err(SanitizeError::UnsupportedFormat),
    }
}
