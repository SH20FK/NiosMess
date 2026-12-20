//! Safe PDF metadata sanitizer with a hard stop-crack for cryptographically signed PDFs.

use super::sanitize::{MediaKind, SanitizeError, SanitizedOutput, SanitizedReport};

const SIG_BYTE_MARKERS: &[&[u8]] = &[
    b"/ByteRange",
    b"/SubFilter",
    b"/Type /Sig",
    b"/Type/Sig",
    b"/SigFlags",
    b"adbe.pkcs7",
    b"ETSI.CAdES",
];

fn contains_bytes(haystack: &[u8], needle: &[u8]) -> bool {
    haystack.windows(needle.len()).any(|w| w == needle)
}

/// Fast byte-level signature marker scan that never rewrites the document.
pub fn has_pdf_signature_markers(bytes: &[u8]) -> bool {
    SIG_BYTE_MARKERS.iter().any(|m| contains_bytes(bytes, m))
}

#[cfg(not(target_arch = "wasm32"))]
fn document_is_signed(doc: &lopdf::Document) -> bool {
    if let Ok(catalog) = doc.catalog() {
        if let Ok(acro_obj) = catalog.get(b"AcroForm") {
            let acro_dict = match acro_obj {
                lopdf::Object::Dictionary(d) => Some(d),
                lopdf::Object::Reference(id) => doc.get_dictionary(*id).ok(),
                _ => None,
            };
            if let Some(acro) = acro_dict {
                if let Ok(sig_flags) = acro.get(b"SigFlags") {
                    if let Ok(flags) = sig_flags.as_i64() {
                        if flags != 0 {
                            return true;
                        }
                    }
                }
            }
        }
    }

    for obj in doc.objects.values() {
        if let Ok(dict) = obj.as_dict() {
            if dict.has(b"ByteRange") {
                return true;
            }
            if let Ok(type_obj) = dict.get(b"Type") {
                if let Ok(name) = type_obj.as_name() {
                    if name == b"Sig" {
                        return true;
                    }
                }
            }
        }
    }
    false
}

#[cfg(not(target_arch = "wasm32"))]
pub fn inspect_pdf(bytes: &[u8]) -> Result<SanitizedReport, SanitizeError> {
    let mut report = SanitizedReport::empty(MediaKind::Pdf, bytes.len());
    if has_pdf_signature_markers(bytes) {
        report.pdf_signed_preserved = true;
        return Ok(report);
    }

    let doc = lopdf::Document::load_mem(bytes)
        .map_err(|e| SanitizeError::PdfParse(e.to_string()))?;
    if document_is_signed(&doc) {
        report.pdf_signed_preserved = true;
        return Ok(report);
    }

    if doc.trailer.has(b"Info") {
        report.removed_pdf_info = true;
    }
    if let Ok(catalog) = doc.catalog() {
        if catalog.has(b"Metadata") {
            report.removed_xmp_iptc = true;
        }
    }
    Ok(report)
}

#[cfg(not(target_arch = "wasm32"))]
pub fn strip_pdf(bytes: &[u8]) -> Result<SanitizedOutput, SanitizeError> {
    let mut report = SanitizedReport::empty(MediaKind::Pdf, bytes.len());
    // Hard stop-crack: never touch cryptographically signed PDFs.
    if has_pdf_signature_markers(bytes) {
        report.pdf_signed_preserved = true;
        return Ok(SanitizedOutput {
            bytes: bytes.to_vec(),
            report,
        });
    }

    let mut doc = lopdf::Document::load_mem(bytes)
        .map_err(|e| SanitizeError::PdfParse(e.to_string()))?;
    if document_is_signed(&doc) {
        report.pdf_signed_preserved = true;
        return Ok(SanitizedOutput {
            bytes: bytes.to_vec(),
            report,
        });
    }

    let mut modified = false;
    if let Ok(info_obj) = doc.trailer.get(b"Info").cloned() {
        doc.trailer.remove(b"Info");
        if let Ok(id) = info_obj.as_reference() {
            doc.objects.remove(&id);
        }
        report.removed_pdf_info = true;
        modified = true;
    }

    if let Ok(root_id) = doc.trailer.get(b"Root").and_then(|o| o.as_reference()) {
        let mut metadata_ref = None;
        if let Ok(catalog) = doc.get_dictionary_mut(root_id) {
            if let Ok(meta_obj) = catalog.get(b"Metadata").cloned() {
                catalog.remove(b"Metadata");
                if let Ok(mid) = meta_obj.as_reference() {
                    metadata_ref = Some(mid);
                }
                report.removed_xmp_iptc = true;
                modified = true;
            }
        }
        if let Some(mid) = metadata_ref {
            doc.objects.remove(&mid);
        }
    }

    if !modified {
        return Ok(SanitizedOutput {
            bytes: bytes.to_vec(),
            report,
        });
    }

    let mut out = Vec::with_capacity(bytes.len());
    doc.save_to(&mut out)
        .map_err(|e| SanitizeError::PdfParse(e.to_string()))?;
    report.sanitized_bytes = out.len() as u64;
    report.modified = true;
    Ok(SanitizedOutput { bytes: out, report })
}

#[cfg(target_arch = "wasm32")]
pub fn inspect_pdf(bytes: &[u8]) -> Result<SanitizedReport, SanitizeError> {
    let mut report = SanitizedReport::empty(MediaKind::Pdf, bytes.len());
    if has_pdf_signature_markers(bytes) {
        report.pdf_signed_preserved = true;
    }
    Ok(report)
}

#[cfg(target_arch = "wasm32")]
pub fn strip_pdf(bytes: &[u8]) -> Result<SanitizedOutput, SanitizeError> {
    // On wasm32 we keep lopdf excluded to respect the WASM size budget,
    // while still detecting and preserving signed PDFs cleanly.
    let report = inspect_pdf(bytes)?;
    Ok(SanitizedOutput {
        bytes: bytes.to_vec(),
        report,
    })
}

#[cfg(all(test, not(target_arch = "wasm32")))]
mod tests {
    use super::*;
    use lopdf::{dictionary, Document, Object, Stream};

    fn make_simple_pdf(with_info: bool, with_xmp: bool, signed: bool) -> Vec<u8> {
        let mut doc = Document::with_version("1.5");
        let pages_id = doc.new_object_id();
        let content_id = doc.add_object(Stream::new(dictionary! {}, b"BT ET".to_vec()));
        let page_id = doc.add_object(dictionary! {
            "Type" => "Page",
            "Parent" => pages_id,
            "Contents" => content_id,
        });
        doc.objects.insert(
            pages_id,
            Object::Dictionary(dictionary! {
                "Type" => "Pages",
                "Kids" => vec![page_id.into()],
                "Count" => 1,
            }),
        );

        let mut catalog = dictionary! {
            "Type" => "Catalog",
            "Pages" => pages_id,
        };
        if with_xmp {
            let meta_id = doc.add_object(Stream::new(
                dictionary! { "Type" => "Metadata", "Subtype" => "XML" },
                b"<x:xmpmeta>SecretAuthorXMP</x:xmpmeta>".to_vec(),
            ));
            catalog.set("Metadata", meta_id);
        }
        if signed {
            let sig_id = doc.add_object(dictionary! {
                "Type" => "Sig",
                "ByteRange" => vec![0.into(), 100.into(), 200.into(), 50.into()],
                "SubFilter" => "adbe.pkcs7.detached",
            });
            catalog.set(
                "AcroForm",
                dictionary! {
                    "SigFlags" => 3,
                    "Fields" => vec![sig_id.into()],
                },
            );
        }
        let catalog_id = doc.add_object(catalog);
        doc.trailer.set("Root", catalog_id);

        if with_info {
            let info_id = doc.add_object(dictionary! {
                "Author" => Object::string_literal("AliceSecretAuthor"),
                "Creator" => Object::string_literal("SecretTool"),
            });
            doc.trailer.set("Info", info_id);
        }

        let mut bytes = Vec::new();
        doc.save_to(&mut bytes).unwrap();
        bytes
    }

    #[test]
    fn unsigned_pdf_strips_info_and_xmp() {
        let src = make_simple_pdf(true, true, false);
        let out = strip_pdf(&src).unwrap();
        assert!(out.report.modified);
        assert!(out.report.removed_pdf_info);
        assert!(out.report.removed_xmp_iptc);
        assert!(!out.report.pdf_signed_preserved);
        assert!(!contains_bytes(&out.bytes, b"AliceSecretAuthor"));
        assert!(!contains_bytes(&out.bytes, b"SecretAuthorXMP"));
    }

    #[test]
    fn signed_pdf_is_preserved_byte_for_byte() {
        let src = make_simple_pdf(true, true, true);
        let src_hash = blake3::hash(&src);
        let out = strip_pdf(&src).unwrap();
        let out_hash = blake3::hash(&out.bytes);
        assert!(!out.report.modified);
        assert!(out.report.pdf_signed_preserved);
        assert_eq!(src_hash, out_hash);
    }
}
