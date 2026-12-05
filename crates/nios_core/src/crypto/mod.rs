use aes_gcm::aead::generic_array::GenericArray;
use aes_gcm::aead::{Aead, KeyInit};
use aes_gcm::{Aes256Gcm, Nonce};
use sha2::{Digest as Sha2Digest, Sha256};
use thiserror::Error;
use zeroize::Zeroizing;

use crate::hal;

pub const E2EE_KEY_BYTES: usize = 32;
pub const E2EE_NONCE_BYTES: usize = 12;
pub const E2EE_MAC_BYTES: usize = 16;

#[derive(Debug, Error)]
pub enum CryptoError {
    #[error("Invalid E2EE file key length: expected {E2EE_KEY_BYTES} bytes, got {0}")]
    InvalidKeyLength(usize),
    #[error("Invalid E2EE nonce length: expected {E2EE_NONCE_BYTES} bytes, got {0}")]
    InvalidNonceLength(usize),
    #[error("E2EE file blob too short ({0} bytes)")]
    BlobTooShort(usize),
    #[error("AES-256-GCM authentication failed")]
    AuthenticationFailed,
    #[error("Crypto internal error: {0}")]
    Internal(String),
}

fn load_key(key: &[u8]) -> Result<Zeroizing<[u8; E2EE_KEY_BYTES]>, CryptoError> {
    if key.len() != E2EE_KEY_BYTES {
        return Err(CryptoError::InvalidKeyLength(key.len()));
    }
    let mut owned = Zeroizing::new([0u8; E2EE_KEY_BYTES]);
    owned.copy_from_slice(key);
    Ok(owned)
}

/// Encrypts [plain] using AES-256-GCM into `[nonce 12B][ciphertext|tag 16B]`.
/// Matches `E2eeFileCrypto.encrypt` wire layout identically.
pub fn encrypt_e2ee_blob(
    plain: &[u8],
    key: &[u8],
    explicit_nonce: Option<&[u8]>,
) -> Result<Vec<u8>, CryptoError> {
    let key_buf = load_key(key)?;
    let mut nonce_buf = [0u8; E2EE_NONCE_BYTES];
    match explicit_nonce {
        Some(iv) => {
            if iv.len() != E2EE_NONCE_BYTES {
                return Err(CryptoError::InvalidNonceLength(iv.len()));
            }
            nonce_buf.copy_from_slice(iv);
        }
        None => hal::fill_random(&mut nonce_buf).map_err(CryptoError::Internal)?,
    }

    let cipher = Aes256Gcm::new(GenericArray::from_slice(&*key_buf));
    let nonce = Nonce::from_slice(&nonce_buf);
    let ciphertext = cipher
        .encrypt(nonce, plain)
        .map_err(|_| CryptoError::Internal("AES-GCM encryption failure".to_owned()))?;

    let mut out = Vec::with_capacity(E2EE_NONCE_BYTES + ciphertext.len());
    out.extend_from_slice(&nonce_buf);
    out.extend_from_slice(&ciphertext);
    Ok(out)
}

/// Decrypts either `[nonce 12B][ciphertext|tag]` (`explicit_iv == None`)
/// or detached `[ciphertext|tag]` (`explicit_iv == Some(12B)`).
pub fn decrypt_e2ee_blob(
    blob: &[u8],
    key: &[u8],
    explicit_iv: Option<&[u8]>,
) -> Result<Vec<u8>, CryptoError> {
    let key_buf = load_key(key)?;
    let cipher = Aes256Gcm::new(GenericArray::from_slice(&*key_buf));

    if let Some(iv) = explicit_iv {
        if iv.len() == E2EE_NONCE_BYTES {
            if blob.len() < E2EE_MAC_BYTES {
                return Err(CryptoError::BlobTooShort(blob.len()));
            }
            let nonce = Nonce::from_slice(iv);
            return cipher
                .decrypt(nonce, blob)
                .map_err(|_| CryptoError::AuthenticationFailed);
        }
    }

    if blob.len() < E2EE_NONCE_BYTES + E2EE_MAC_BYTES {
        return Err(CryptoError::BlobTooShort(blob.len()));
    }
    let (nonce_bytes, ct_with_tag) = blob.split_at(E2EE_NONCE_BYTES);
    let nonce = Nonce::from_slice(nonce_bytes);
    cipher
        .decrypt(nonce, ct_with_tag)
        .map_err(|_| CryptoError::AuthenticationFailed)
}

/// Computes raw SHA-256 digest of [data].
pub fn sha256_bytes(data: &[u8]) -> [u8; 32] {
    let mut hasher = Sha256::new();
    hasher.update(data);
    hasher.finalize().into()
}

/// Computes lowercase hexadecimal SHA-256 digest of [data].
pub fn sha256_hex(data: &[u8]) -> String {
    encode_hex(&sha256_bytes(data))
}

/// Computes raw BLAKE3 digest of [data].
pub fn blake3_bytes(data: &[u8]) -> [u8; 32] {
    *blake3::hash(data).as_bytes()
}

/// Computes lowercase hexadecimal BLAKE3 digest of [data].
pub fn blake3_hex(data: &[u8]) -> String {
    encode_hex(&blake3_bytes(data))
}

/// Computes lowercase hexadecimal SHA-256 of a native file using a bounded 64 KiB read buffer.
#[cfg(not(target_arch = "wasm32"))]
pub fn sha256_file(path: &str) -> Result<String, std::io::Error> {
    use std::fs::File;
    use std::io::Read;

    let mut file = File::open(path)?;
    let mut hasher = Sha256::new();
    let mut buf = [0u8; 64 * 1024];
    loop {
        let read = file.read(&mut buf)?;
        if read == 0 {
            break;
        }
        hasher.update(&buf[..read]);
    }
    let digest: [u8; 32] = hasher.finalize().into();
    Ok(encode_hex(&digest))
}

fn encode_hex(bytes: &[u8]) -> String {
    const HEX: &[u8; 16] = b"0123456789abcdef";
    let mut out = String::with_capacity(bytes.len() * 2);
    for &b in bytes {
        out.push(HEX[(b >> 4) as usize] as char);
        out.push(HEX[(b & 0x0F) as usize] as char);
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn roundtrip_and_detached_iv_match_wire_layout() {
        let key = [0x42u8; 32];
        let nonce = [0x11u8; 12];
        let plain = b"hello nios_core aes-gcm payload";

        let blob = encrypt_e2ee_blob(plain, &key, Some(&nonce)).unwrap();
        assert_eq!(blob.len(), E2EE_NONCE_BYTES + plain.len() + E2EE_MAC_BYTES);
        assert_eq!(&blob[..E2EE_NONCE_BYTES], &nonce);

        let dec_inline = decrypt_e2ee_blob(&blob, &key, None).unwrap();
        assert_eq!(dec_inline, plain);

        let dec_detached = decrypt_e2ee_blob(&blob[E2EE_NONCE_BYTES..], &key, Some(&nonce)).unwrap();
        assert_eq!(dec_detached, plain);
    }

    #[test]
    fn tamper_and_short_blob_fail_strictly() {
        let key = [0x24u8; 32];
        let mut blob = encrypt_e2ee_blob(&[7u8; 128], &key, None).unwrap();
        blob[20] ^= 0xFF;

        assert!(matches!(
            decrypt_e2ee_blob(&blob, &key, None),
            Err(CryptoError::AuthenticationFailed)
        ));
        assert!(matches!(
            decrypt_e2ee_blob(&[0u8; 10], &key, None),
            Err(CryptoError::BlobTooShort(10))
        ));
    }

    #[test]
    fn digests_match_standard_vectors() {
        assert_eq!(
            sha256_hex(b"abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
        assert_eq!(
            blake3_hex(b""),
            "af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262"
        );
    }
}
