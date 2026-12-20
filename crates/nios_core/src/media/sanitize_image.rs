//! Lossless metadata sanitizer for JPEG, PNG, and WebP containers.
//! Preserves ICC color profiles and a minimal EXIF block containing only `Orientation` (1..=8).

use std::io::Cursor;

use exif::{In, Reader, Tag};
use img_parts::jpeg::{markers, Jpeg};
use img_parts::png::Png;
use img_parts::webp::WebP;
use img_parts::{Bytes, ImageEXIF, ImageICC};

use super::sanitize::{MediaKind, SanitizeError, SanitizedOutput, SanitizedReport};

const EXIF_HEADER: &[u8] = b"Exif\0\0";
const XMP_HEADER: &[u8] = b"http://ns.adobe.com/xap/";
const IPTC_HEADER: &[u8] = b"Photoshop 3.0";
const ICC_HEADER: &[u8] = b"ICC_PROFILE\0";

#[derive(Debug, Default)]
struct ExifFindings {
    has_gps: bool,
    has_camera: bool,
    has_timestamp: bool,
    has_other_sensitive: bool,
    orientation: Option<u16>,
}

fn inspect_exif_bytes(raw_exif: &[u8]) -> ExifFindings {
    let mut findings = ExifFindings::default();
    let tiff = if let Some(rest) = raw_exif.strip_prefix(EXIF_HEADER) {
        rest
    } else {
        raw_exif
    };
    if tiff.len() < 8 {
        return findings;
    }

    let Ok(exif) = Reader::new().read_raw(tiff.to_vec()) else {
        // Unparseable EXIF might still contain sensitive strings/bytes; strip it.
        findings.has_other_sensitive = true;
        return findings;
    };

    for field in exif.fields() {
        let tag = field.tag;
        if tag == Tag::Orientation && field.ifd_num == In::PRIMARY {
            if let Some(val) = field.value.get_uint(0) {
                if (1..=8).contains(&val) {
                    findings.orientation = Some(val as u16);
                }
            }
            continue;
        }

        let tag_num = tag.number();
        let is_gps_context = format!("{:?}", tag.context()).contains("Gps");
        if is_gps_context || (tag_num <= 0x001F && field.ifd_num == In::PRIMARY && tag == Tag::GPSInfoIFDPointer) {
            findings.has_gps = true;
        } else if matches!(
            tag,
            Tag::Make
                | Tag::Model
                | Tag::Software
                | Tag::BodySerialNumber
                | Tag::LensModel
                | Tag::LensMake
                | Tag::LensSerialNumber
                | Tag::CameraOwnerName
                | Tag::Artist
                | Tag::Copyright
                | Tag::UserComment
                | Tag::ImageUniqueID
        ) {
            findings.has_camera = true;
        } else if matches!(
            tag,
            Tag::DateTime | Tag::DateTimeOriginal | Tag::DateTimeDigitized
        ) {
            findings.has_timestamp = true;
        } else {
            findings.has_other_sensitive = true;
        }
    }

    findings
}

/// Builds a minimal valid little-endian TIFF/EXIF block containing only `Orientation` (tag `0x0112`).
/// Zero GPS, camera, timestamp, XMP, or IPTC data is included.
pub(crate) fn build_minimal_orientation_exif(orientation: u16) -> Vec<u8> {
    let clamped = orientation.clamp(1, 8);
    let mut out = Vec::with_capacity(26);
    // TIFF little-endian header: "II", magic 42, offset to IFD0 = 8
    out.extend_from_slice(b"II");
    out.extend_from_slice(&42u16.to_le_bytes());
    out.extend_from_slice(&8u32.to_le_bytes());
    // IFD0 entry count = 1
    out.extend_from_slice(&1u16.to_le_bytes());
    // Entry: Tag Orientation (0x0112), Type SHORT (3), Count 1, Value (u16 padded to u32)
    out.extend_from_slice(&0x0112u16.to_le_bytes());
    out.extend_from_slice(&3u16.to_le_bytes());
    out.extend_from_slice(&1u32.to_le_bytes());
    out.extend_from_slice(&clamped.to_le_bytes());
    out.extend_from_slice(&[0u8, 0u8]);
    // Next IFD offset = 0
    out.extend_from_slice(&0u32.to_le_bytes());
    out
}

fn merge_exif_findings(report: &mut SanitizedReport, findings: &ExifFindings) {
    report.removed_gps |= findings.has_gps;
    report.removed_camera |= findings.has_camera;
    report.removed_timestamp |= findings.has_timestamp;
    if findings.has_other_sensitive {
        report.removed_xmp_iptc = true;
    }
    if findings.orientation.is_some() {
        report.preserved_orientation = findings.orientation;
    }
}

pub fn inspect_jpeg(bytes: &[u8]) -> Result<SanitizedReport, SanitizeError> {
    let jpeg = Jpeg::from_bytes(Bytes::copy_from_slice(bytes))
        .map_err(|e| SanitizeError::ImageParse(e.to_string()))?;
    let mut report = SanitizedReport::empty(MediaKind::Jpeg, bytes.len());
    report.preserved_icc_profile = jpeg.icc_profile().is_some();

    if let Some(exif) = jpeg.exif() {
        let findings = inspect_exif_bytes(&exif);
        merge_exif_findings(&mut report, &findings);
    }

    for seg in jpeg.segments() {
        let marker = seg.marker();
        let contents = seg.contents();
        if marker == markers::APP1 {
            if contents.starts_with(XMP_HEADER) {
                report.removed_xmp_iptc = true;
            }
        } else if marker == markers::APP13 {
            if contents.starts_with(IPTC_HEADER) || !contents.is_empty() {
                report.removed_xmp_iptc = true;
            }
        } else if marker == markers::COM && !contents.is_empty() {
            report.removed_xmp_iptc = true;
        } else if marker == markers::APP2 && !contents.starts_with(ICC_HEADER) && !contents.is_empty() {
            report.removed_xmp_iptc = true;
        }
    }

    Ok(report)
}

pub fn strip_jpeg(bytes: &[u8]) -> Result<SanitizedOutput, SanitizeError> {
    let mut jpeg = Jpeg::from_bytes(Bytes::copy_from_slice(bytes))
        .map_err(|e| SanitizeError::ImageParse(e.to_string()))?;
    let mut report = SanitizedReport::empty(MediaKind::Jpeg, bytes.len());
    let icc = jpeg.icc_profile();
    report.preserved_icc_profile = icc.is_some();

    let mut preserved_orientation: Option<u16> = None;
    let mut stripped_any = false;

    if let Some(exif) = jpeg.exif() {
        let findings = inspect_exif_bytes(&exif);
        merge_exif_findings(&mut report, &findings);
        preserved_orientation = findings.orientation;
        if findings.has_gps
            || findings.has_camera
            || findings.has_timestamp
            || findings.has_other_sensitive
        {
            stripped_any = true;
        }
    }

    jpeg.segments_mut().retain(|seg| {
        let marker = seg.marker();
        let contents = seg.contents();
        if marker == markers::APP1 {
            if contents.starts_with(XMP_HEADER) {
                report.removed_xmp_iptc = true;
            }
            stripped_any = true;
            false
        } else if marker == markers::APP13 {
            if contents.starts_with(IPTC_HEADER) || !contents.is_empty() {
                report.removed_xmp_iptc = true;
            }
            stripped_any = true;
            false
        } else if marker == markers::COM {
            if !contents.is_empty() {
                report.removed_xmp_iptc = true;
            }
            stripped_any = true;
            false
        } else if marker == markers::APP2 && !contents.starts_with(ICC_HEADER) {
            report.removed_xmp_iptc = true;
            stripped_any = true;
            false
        } else {
            true
        }
    });

    if !stripped_any && !report.has_sensitive_metadata() {
        return Ok(SanitizedOutput {
            bytes: bytes.to_vec(),
            report,
        });
    }

    if let Some(orientation) = preserved_orientation {
        let minimal_tiff = build_minimal_orientation_exif(orientation);
        jpeg.set_exif(Some(Bytes::from(minimal_tiff)));
        report.preserved_orientation = Some(orientation);
    }

    if let Some(icc_bytes) = icc {
        if jpeg.icc_profile().is_none() {
            jpeg.set_icc_profile(Some(icc_bytes));
        }
        report.preserved_icc_profile = true;
    }

    let mut out = Vec::with_capacity(bytes.len());
    jpeg.encoder()
        .write_to(&mut Cursor::new(&mut out))
        .map_err(|e| SanitizeError::ImageParse(e.to_string()))?;

    report.sanitized_bytes = out.len() as u64;
    report.modified = true;
    Ok(SanitizedOutput { bytes: out, report })
}

pub fn inspect_png(bytes: &[u8]) -> Result<SanitizedReport, SanitizeError> {
    let png = Png::from_bytes(Bytes::copy_from_slice(bytes))
        .map_err(|e| SanitizeError::ImageParse(e.to_string()))?;
    let mut report = SanitizedReport::empty(MediaKind::Png, bytes.len());
    report.preserved_icc_profile = png.icc_profile().is_some();

    if let Some(exif) = png.exif() {
        let findings = inspect_exif_bytes(&exif);
        merge_exif_findings(&mut report, &findings);
    }

    for chunk in png.chunks() {
        let kind = chunk.kind();
        if &kind == b"tEXt" || &kind == b"zTXt" || &kind == b"iTXt" {
            report.removed_xmp_iptc = true;
        } else if &kind == b"tIME" {
            report.removed_timestamp = true;
        }
    }

    Ok(report)
}

pub fn strip_png(bytes: &[u8]) -> Result<SanitizedOutput, SanitizeError> {
    let mut png = Png::from_bytes(Bytes::copy_from_slice(bytes))
        .map_err(|e| SanitizeError::ImageParse(e.to_string()))?;
    let mut report = SanitizedReport::empty(MediaKind::Png, bytes.len());
    let icc = png.icc_profile();
    report.preserved_icc_profile = icc.is_some();

    let mut preserved_orientation: Option<u16> = None;
    let mut stripped_any = false;

    if let Some(exif) = png.exif() {
        let findings = inspect_exif_bytes(&exif);
        merge_exif_findings(&mut report, &findings);
        preserved_orientation = findings.orientation;
        if findings.has_gps
            || findings.has_camera
            || findings.has_timestamp
            || findings.has_other_sensitive
        {
            stripped_any = true;
        }
    }

    png.chunks_mut().retain(|chunk| {
        let kind = chunk.kind();
        if &kind == b"eXIf" {
            stripped_any = true;
            false
        } else if &kind == b"tEXt" || &kind == b"zTXt" || &kind == b"iTXt" {
            report.removed_xmp_iptc = true;
            stripped_any = true;
            false
        } else if &kind == b"tIME" {
            report.removed_timestamp = true;
            stripped_any = true;
            false
        } else {
            true
        }
    });

    if !stripped_any && !report.has_sensitive_metadata() {
        return Ok(SanitizedOutput {
            bytes: bytes.to_vec(),
            report,
        });
    }

    if let Some(orientation) = preserved_orientation {
        let minimal_tiff = build_minimal_orientation_exif(orientation);
        png.set_exif(Some(Bytes::from(minimal_tiff)));
        report.preserved_orientation = Some(orientation);
    }

    if let Some(icc_bytes) = icc {
        if png.icc_profile().is_none() {
            png.set_icc_profile(Some(icc_bytes));
        }
        report.preserved_icc_profile = true;
    }

    let mut out = Vec::with_capacity(bytes.len());
    png.encoder()
        .write_to(&mut Cursor::new(&mut out))
        .map_err(|e| SanitizeError::ImageParse(e.to_string()))?;

    report.sanitized_bytes = out.len() as u64;
    report.modified = true;
    Ok(SanitizedOutput { bytes: out, report })
}

pub fn inspect_webp(bytes: &[u8]) -> Result<SanitizedReport, SanitizeError> {
    let webp = WebP::from_bytes(Bytes::copy_from_slice(bytes))
        .map_err(|e| SanitizeError::ImageParse(e.to_string()))?;
    let mut report = SanitizedReport::empty(MediaKind::WebP, bytes.len());
    report.preserved_icc_profile = webp.icc_profile().is_some();

    if let Some(exif) = webp.exif() {
        let findings = inspect_exif_bytes(&exif);
        merge_exif_findings(&mut report, &findings);
    }

    if webp.chunk_by_id(*b"XMP ").is_some() {
        report.removed_xmp_iptc = true;
    }

    Ok(report)
}

pub fn strip_webp(bytes: &[u8]) -> Result<SanitizedOutput, SanitizeError> {
    let mut webp = WebP::from_bytes(Bytes::copy_from_slice(bytes))
        .map_err(|e| SanitizeError::ImageParse(e.to_string()))?;
    let mut report = SanitizedReport::empty(MediaKind::WebP, bytes.len());
    let icc = webp.icc_profile();
    report.preserved_icc_profile = icc.is_some();

    let mut preserved_orientation: Option<u16> = None;
    let mut stripped_any = false;

    if let Some(exif) = webp.exif() {
        let findings = inspect_exif_bytes(&exif);
        merge_exif_findings(&mut report, &findings);
        preserved_orientation = findings.orientation;
        if findings.has_gps
            || findings.has_camera
            || findings.has_timestamp
            || findings.has_other_sensitive
        {
            stripped_any = true;
        }
    }

    if webp.chunk_by_id(*b"XMP ").is_some() {
        report.removed_xmp_iptc = true;
        stripped_any = true;
    }

    if !stripped_any && !report.has_sensitive_metadata() {
        return Ok(SanitizedOutput {
            bytes: bytes.to_vec(),
            report,
        });
    }

    webp.chunks_mut().retain(|chunk| {
        let id = chunk.id();
        id != *b"EXIF" && id != *b"XMP "
    });

    if let Some(orientation) = preserved_orientation {
        let minimal_tiff = build_minimal_orientation_exif(orientation);
        webp.set_exif(Some(Bytes::from(minimal_tiff)));
        report.preserved_orientation = Some(orientation);
    }

    if let Some(icc_bytes) = icc {
        if webp.icc_profile().is_none() {
            webp.set_icc_profile(Some(icc_bytes));
        }
        report.preserved_icc_profile = true;
    }

    let mut out = Vec::with_capacity(bytes.len());
    webp.encoder()
        .write_to(&mut Cursor::new(&mut out))
        .map_err(|e| SanitizeError::ImageParse(e.to_string()))?;

    report.sanitized_bytes = out.len() as u64;
    report.modified = true;
    Ok(SanitizedOutput { bytes: out, report })
}

#[cfg(test)]
mod tests {
    use super::*;
    use image::{ImageFormat, Rgb, RgbImage};

    fn make_jpeg_with_exif_and_icc() -> Vec<u8> {
        let img = RgbImage::from_fn(16, 16, |x, y| Rgb([(x * 16) as u8, (y * 16) as u8, 80]));
        let mut raw = Vec::new();
        img.write_to(&mut Cursor::new(&mut raw), ImageFormat::Jpeg)
            .unwrap();

        let mut jpeg = Jpeg::from_bytes(Bytes::from(raw)).unwrap();

        // Build a minimal TIFF/EXIF payload with Orientation=6, Make="TestCam", GPSInfo pointer.
        let mut tiff = Vec::new();
        tiff.extend_from_slice(b"II");
        tiff.extend_from_slice(&42u16.to_le_bytes());
        tiff.extend_from_slice(&8u32.to_le_bytes());
        // 3 IFD0 entries: Make (0x010F), Orientation (0x0112), DateTime (0x0132)
        tiff.extend_from_slice(&3u16.to_le_bytes());
        // Offset to string data: 8 (hdr) + 2 (count) + 3*12 (entries) + 4 (next IFD) = 50
        let make = b"TestCam\0";
        let dt = b"2026:12:20 12:00:00\0";
        let make_off = 50u32;
        let dt_off = make_off + make.len() as u32;

        // Entry 1: Make (ASCII=2)
        tiff.extend_from_slice(&0x010Fu16.to_le_bytes());
        tiff.extend_from_slice(&2u16.to_le_bytes());
        tiff.extend_from_slice(&(make.len() as u32).to_le_bytes());
        tiff.extend_from_slice(&make_off.to_le_bytes());
        // Entry 2: Orientation (SHORT=3) = 6
        tiff.extend_from_slice(&0x0112u16.to_le_bytes());
        tiff.extend_from_slice(&3u16.to_le_bytes());
        tiff.extend_from_slice(&1u32.to_le_bytes());
        tiff.extend_from_slice(&6u16.to_le_bytes());
        tiff.extend_from_slice(&[0u8, 0u8]);
        // Entry 3: DateTime (ASCII=2)
        tiff.extend_from_slice(&0x0132u16.to_le_bytes());
        tiff.extend_from_slice(&2u16.to_le_bytes());
        tiff.extend_from_slice(&(dt.len() as u32).to_le_bytes());
        tiff.extend_from_slice(&dt_off.to_le_bytes());
        // Next IFD = 0
        tiff.extend_from_slice(&0u32.to_le_bytes());
        tiff.extend_from_slice(make);
        tiff.extend_from_slice(dt);

        jpeg.set_exif(Some(Bytes::from(tiff)));

        // Fake ICC profile (non-empty Display P3 placeholder).
        let fake_icc = b"DisplayP3TestProfileBytes".to_vec();
        jpeg.set_icc_profile(Some(Bytes::from(fake_icc)));

        // Inject XMP APP1 segment.
        let xmp = b"http://ns.adobe.com/xap/1.0/\0<x:xmpmeta>secret</x:xmpmeta>".to_vec();
        jpeg.segments_mut()
            .insert(1, img_parts::jpeg::JpegSegment::new_with_contents(markers::APP1, Bytes::from(xmp)));

        let mut out = Vec::new();
        jpeg.encoder().write_to(&mut Cursor::new(&mut out)).unwrap();
        out
    }

    #[test]
    fn jpeg_strips_camera_date_xmp_preserves_orientation_and_icc() {
        let src = make_jpeg_with_exif_and_icc();
        let out = strip_jpeg(&src).unwrap();

        assert!(out.report.modified);
        assert!(out.report.removed_camera);
        assert!(out.report.removed_timestamp);
        assert!(out.report.removed_xmp_iptc);
        assert_eq!(out.report.preserved_orientation, Some(6));
        assert!(out.report.preserved_icc_profile);

        // Verify zero leaked strings in output bytes.
        assert!(!out.bytes.windows(7).any(|w| w == b"TestCam"));
        assert!(!out.bytes.windows(10).any(|w| w == b"2026:12:20"));
        assert!(!out.bytes.windows(9).any(|w| w == b"x:xmpmeta"));

        // Verify Orientation=6 and ICC profile are still present.
        let after = inspect_jpeg(&out.bytes).unwrap();
        assert_eq!(after.preserved_orientation, Some(6));
        assert!(after.preserved_icc_profile);
        assert!(!after.removed_camera);
        assert!(!after.removed_timestamp);
        assert!(!after.removed_xmp_iptc);
    }

    #[test]
    fn png_strips_text_and_time_preserves_icc() {
        let img = RgbImage::from_fn(8, 8, |x, y| Rgb([x as u8, y as u8, 128]));
        let mut raw = Vec::new();
        img.write_to(&mut Cursor::new(&mut raw), ImageFormat::Png)
            .unwrap();

        let mut png = Png::from_bytes(Bytes::from(raw)).unwrap();
        png.set_icc_profile(Some(Bytes::from_static(b"ICC-P3")));
        png.chunks_mut().insert(
            1,
            img_parts::png::PngChunk::new(*b"tEXt", Bytes::from_static(b"Author\0SecretName")),
        );
        png.chunks_mut().insert(
            1,
            img_parts::png::PngChunk::new(*b"tIME", Bytes::from_static(&[0x07, 0xEA, 12, 20, 12, 0, 0])),
        );
        let mut src = Vec::new();
        png.encoder().write_to(&mut Cursor::new(&mut src)).unwrap();

        let out = strip_png(&src).unwrap();
        assert!(out.report.modified);
        assert!(out.report.removed_xmp_iptc);
        assert!(out.report.removed_timestamp);
        assert!(out.report.preserved_icc_profile);
        assert!(!out.bytes.windows(10).any(|w| w == b"SecretName"));
    }

    #[test]
    fn webp_strips_exif_and_xmp_preserves_orientation() {
        let img = RgbImage::from_fn(8, 8, |x, y| Rgb([x as u8, y as u8, 200]));
        let mut raw = Vec::new();
        img.write_to(&mut Cursor::new(&mut raw), ImageFormat::WebP)
            .unwrap();

        let mut webp = WebP::from_bytes(Bytes::from(raw)).unwrap();
        let minimal_orient_8 = build_minimal_orientation_exif(8);
        webp.set_exif(Some(Bytes::from(minimal_orient_8)));
        webp.chunks_mut().push(img_parts::riff::RiffChunk::new(
            *b"XMP ",
            img_parts::riff::RiffContent::Data(Bytes::from_static(b"<xmp>leak</xmp>")),
        ));
        let mut src = Vec::new();
        webp.encoder().write_to(&mut Cursor::new(&mut src)).unwrap();

        let out = strip_webp(&src).unwrap();
        assert!(out.report.modified);
        assert!(out.report.removed_xmp_iptc);
        assert_eq!(out.report.preserved_orientation, Some(8));
        assert!(!out.bytes.windows(4).any(|w| w == b"leak"));
    }
}
