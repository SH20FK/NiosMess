//! Streaming 16 KiB BLAKE3 hashing and resumable offset verification (peak RAM <= 64 KiB).

use super::ticket::DirectBridgeError;

/// Aligned with `iroh-blobs` bao-tree 16 KiB chunk groups.
pub const CHUNK_GROUP_BYTES: usize = 16 * 1024;
/// Hard UTF-8 byte ceiling for cross-device clipboard pull/push.
pub const MAX_CLIPBOARD_BYTES: usize = 256 * 1024;

/// Validates a clipboard UTF-8 payload against [`MAX_CLIPBOARD_BYTES`] and returns its BLAKE3 hash.
pub fn validate_clipboard_payload(text: &str) -> Result<[u8; 32], DirectBridgeError> {
    let bytes = text.as_bytes();
    if bytes.len() > MAX_CLIPBOARD_BYTES {
        return Err(DirectBridgeError::ClipboardTooLarge { size: bytes.len() });
    }
    Ok(*blake3::hash(bytes).as_bytes())
}

/// Computes the exact 16 KiB-aligned verified byte offset where transfer can resume cleanly.
/// Returns `0` if `expected_prefix_bytes` is shorter or does not match `partial_bytes`.
pub fn verify_resume_offset_bytes(partial_bytes: &[u8], expected_hashes_16k: &[[u8; 32]]) -> u64 {
    let mut offset = 0usize;
    let mut chunk_idx = 0usize;
    while offset + CHUNK_GROUP_BYTES <= partial_bytes.len() && chunk_idx < expected_hashes_16k.len() {
        let slice = &partial_bytes[offset..offset + CHUNK_GROUP_BYTES];
        let digest = blake3::hash(slice);
        if digest.as_bytes() != &expected_hashes_16k[chunk_idx] {
            break;
        }
        offset += CHUNK_GROUP_BYTES;
        chunk_idx += 1;
    }
    offset as u64
}

/// Computes per-16-KiB-group BLAKE3 hashes for a byte slice (used by tests and small payloads).
pub fn chunk_hashes_16k(data: &[u8]) -> Vec<[u8; 32]> {
    data.chunks(CHUNK_GROUP_BYTES)
        .map(|chunk| *blake3::hash(chunk).as_bytes())
        .collect()
}

/// Streams a native file in 16 KiB chunks to compute its BLAKE3 digest and byte length
/// without buffering the file in RAM.
#[cfg(not(target_arch = "wasm32"))]
pub fn hash_file_streaming(path: &str) -> Result<([u8; 32], u64), DirectBridgeError> {
    use std::fs::File;
    use std::io::Read;

    let mut file = File::open(path).map_err(|e| DirectBridgeError::Io(e.to_string()))?;
    let mut hasher = blake3::Hasher::new();
    let mut buf = [0u8; CHUNK_GROUP_BYTES];
    let mut total = 0u64;

    loop {
        let read = file
            .read(&mut buf)
            .map_err(|e| DirectBridgeError::Io(e.to_string()))?;
        if read == 0 {
            break;
        }
        hasher.update(&buf[..read]);
        total += read as u64;
    }

    Ok((*hasher.finalize().as_bytes(), total))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn resume_offset_aligns_to_16k_boundary() {
        let data = vec![42u8; CHUNK_GROUP_BYTES * 3 + 500];
        let hashes = chunk_hashes_16k(&data);
        // Simulate partial download containing 2 full chunks + half of chunk 3.
        let partial = &data[..CHUNK_GROUP_BYTES * 2 + 4096];
        assert_eq!(
            verify_resume_offset_bytes(partial, &hashes),
            (CHUNK_GROUP_BYTES * 2) as u64
        );

        // Corrupt chunk 2 -> resumes right after chunk 1.
        let mut corrupted = partial.to_vec();
        corrupted[CHUNK_GROUP_BYTES + 10] ^= 0xFF;
        assert_eq!(
            verify_resume_offset_bytes(&corrupted, &hashes),
            CHUNK_GROUP_BYTES as u64
        );
    }

    #[test]
    fn clipboard_limit_enforced() {
        assert!(validate_clipboard_payload("hello").is_ok());
        let huge = "a".repeat(MAX_CLIPBOARD_BYTES + 1);
        assert!(validate_clipboard_payload(&huge).is_err());
    }
}
