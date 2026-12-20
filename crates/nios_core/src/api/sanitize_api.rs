//! FRB API bindings for Privacy Hygiene (#14): lossless metadata stripping & URL cleaning.

use crate::api::core::{NiosCoreError, NiosCoreErrorCode};
use crate::hal;
use crate::media::sanitize::{self, MediaKind, SanitizedReport};
use crate::preview::url_cleaner;

#[derive(Debug, Clone)]
pub struct ApiSanitizedReport {
    pub media_kind: String,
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

impl From<SanitizedReport> for ApiSanitizedReport {
    fn from(r: SanitizedReport) -> Self {
        Self {
            media_kind: r.media_kind.as_str().to_owned(),
            removed_gps: r.removed_gps,
            removed_camera: r.removed_camera,
            removed_timestamp: r.removed_timestamp,
            removed_xmp_iptc: r.removed_xmp_iptc,
            removed_pdf_info: r.removed_pdf_info,
            preserved_orientation: r.preserved_orientation,
            preserved_icc_profile: r.preserved_icc_profile,
            pdf_signed_preserved: r.pdf_signed_preserved,
            original_bytes: r.original_bytes,
            sanitized_bytes: r.sanitized_bytes,
            modified: r.modified,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiSanitizedOutput {
    pub bytes: Vec<u8>,
    pub report: ApiSanitizedReport,
}

#[derive(Debug, Clone)]
pub struct ApiCleanUrlResult {
    pub cleaned: String,
    pub removed_params: Vec<String>,
    pub modified: bool,
}

#[derive(Debug, Clone)]
pub struct ApiCleanTextUrlsResult {
    pub text: String,
    pub removed_count: u32,
    pub removed_params: Vec<String>,
    pub modified: bool,
}

fn map_sanitize_err(err: sanitize::SanitizeError) -> NiosCoreError {
    let code = match err {
        sanitize::SanitizeError::EmptyInput
        | sanitize::SanitizeError::TooLarge { .. }
        | sanitize::SanitizeError::UnsupportedFormat => NiosCoreErrorCode::InvalidInput,
        sanitize::SanitizeError::ImageParse(_) | sanitize::SanitizeError::PdfParse(_) => {
            NiosCoreErrorCode::MediaFailed
        }
    };
    let _ = MediaKind::Unsupported;
    NiosCoreError::new(code, err.to_string())
}

/// Inspects metadata inside JPEG/PNG/WebP/PDF bytes without modifying them.
pub async fn sanitize_inspect_bytes(bytes: Vec<u8>) -> Result<ApiSanitizedReport, NiosCoreError> {
    hal::run_blocking(move || {
        sanitize::inspect_metadata(&bytes)
            .map(Into::into)
            .map_err(map_sanitize_err)
    })
    .await
}

/// Strips sensitive metadata losslessly while preserving Orientation, ICC profile, and signed PDFs.
pub async fn sanitize_strip_bytes(bytes: Vec<u8>) -> Result<ApiSanitizedOutput, NiosCoreError> {
    hal::run_blocking(move || {
        sanitize::strip_metadata(&bytes)
            .map(|out| ApiSanitizedOutput {
                bytes: out.bytes,
                report: out.report.into(),
            })
            .map_err(map_sanitize_err)
    })
    .await
}

/// Deterministically strips tracking query parameters from a single URL.
#[flutter_rust_bridge::frb(sync)]
pub fn sanitize_clean_url(raw: String) -> ApiCleanUrlResult {
    let res = url_cleaner::clean_url(&raw);
    ApiCleanUrlResult {
        cleaned: res.cleaned,
        removed_params: res.removed_params,
        modified: res.modified,
    }
}

/// Deterministically cleans all HTTP/HTTPS URLs embedded inside message text.
#[flutter_rust_bridge::frb(sync)]
pub fn sanitize_clean_urls_in_text(text: String) -> ApiCleanTextUrlsResult {
    let res = url_cleaner::clean_urls_in_text(&text);
    ApiCleanTextUrlsResult {
        text: res.text,
        removed_count: res.removed_count,
        removed_params: res.removed_params,
        modified: res.modified,
    }
}

/// Static SSRF guard for v2 sender-side link previews.
#[flutter_rust_bridge::frb(sync)]
pub fn sanitize_check_ssrf_url(raw: String) -> bool {
    url_cleaner::is_ssrf_safe_url(&raw)
}
