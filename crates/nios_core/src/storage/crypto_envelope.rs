use aes_gcm::aead::generic_array::GenericArray;
use aes_gcm::aead::{Aead, KeyInit, Payload};
use aes_gcm::{Aes256Gcm, Nonce};
use zeroize::Zeroizing;

use crate::crypto::{E2EE_KEY_BYTES, E2EE_MAC_BYTES, E2EE_NONCE_BYTES};
use crate::hal;

use super::StorageError;

pub const STORAGE_KEY_CHECK_AAD: &str = "NiosMess/storage/v1:meta:key_check";
pub const STORAGE_KEY_CHECK_PLAINTEXT: &[u8] = b"NiosMess/storage-key-ok/v1";

/// Holds the active 256-bit master storage key and derived blind-index key inside `Zeroizing` buffers.
#[derive(Clone)]
pub struct StorageKeys {
    master: Zeroizing<[u8; E2EE_KEY_BYTES]>,
    search: Zeroizing<[u8; E2EE_KEY_BYTES]>,
}

impl StorageKeys {
    pub fn from_slice(raw: &[u8]) -> Result<Self, StorageError> {
        if raw.len() != E2EE_KEY_BYTES {
            return Err(StorageError::InvalidInput(format!(
                "Invalid storage key length: expected {E2EE_KEY_BYTES} bytes, got {}",
                raw.len()
            )));
        }
        let mut master = Zeroizing::new([0u8; E2EE_KEY_BYTES]);
        master.copy_from_slice(raw);
        let search_raw = blake3::derive_key("NiosMess/storage/search-index/v1", &*master);
        let search = Zeroizing::new(search_raw);
        Ok(Self { master, search })
    }

    pub fn search_key(&self) -> &[u8; E2EE_KEY_BYTES] {
        &self.search
    }

    /// Seals [plaintext] as `[12B nonce][ciphertext|16B tag]` authenticated with [aad].
    pub fn seal(&self, plaintext: &[u8], aad: &[u8]) -> Result<Vec<u8>, StorageError> {
        let mut nonce_bytes = [0u8; E2EE_NONCE_BYTES];
        hal::fill_random(&mut nonce_bytes).map_err(StorageError::Crypto)?;

        let cipher = Aes256Gcm::new(GenericArray::from_slice(&*self.master));
        let nonce = Nonce::from_slice(&nonce_bytes);
        let ct = cipher
            .encrypt(nonce, Payload { msg: plaintext, aad })
            .map_err(|_| StorageError::Crypto("AES-GCM seal failed".to_owned()))?;

        let mut out = Vec::with_capacity(E2EE_NONCE_BYTES + ct.len());
        out.extend_from_slice(&nonce_bytes);
        out.extend_from_slice(&ct);
        Ok(out)
    }

    /// Authenticates and decrypts a sealed envelope produced by [`Self::seal`].
    pub fn open(&self, blob: &[u8], aad: &[u8]) -> Result<Vec<u8>, StorageError> {
        if blob.len() < E2EE_NONCE_BYTES + E2EE_MAC_BYTES {
            return Err(StorageError::AuthenticationFailed(
                "Corrupt or truncated encrypted storage envelope".to_owned(),
            ));
        }
        let (nonce_bytes, ct_with_tag) = blob.split_at(E2EE_NONCE_BYTES);
        let cipher = Aes256Gcm::new(GenericArray::from_slice(&*self.master));
        let nonce = Nonce::from_slice(nonce_bytes);
        cipher
            .decrypt(
                nonce,
                Payload {
                    msg: ct_with_tag,
                    aad,
                },
            )
            .map_err(|_| StorageError::AuthenticationFailed("Storage authentication failed".to_owned()))
    }

    /// Seals [plaintext] after applying Padmé-style length padding to reduce traffic-analysis leakage.
    pub fn seal_padded(&self, plaintext: &[u8], aad: &[u8]) -> Result<Vec<u8>, StorageError> {
        let padded = pad_payload(plaintext);
        self.seal(&padded, aad)
    }

    /// Decrypts and removes Padmé-style padding produced by [`Self::seal_padded`].
    pub fn open_padded(&self, blob: &[u8], aad: &[u8]) -> Result<Vec<u8>, StorageError> {
        let padded = self.open(blob, aad)?;
        unpad_payload(&padded)
    }
}

/// Computes Padmé-style bucketed ciphertext length:
/// - `<= 256` bytes -> multiple of 64
/// - `<= 4096` bytes -> multiple of 256
/// - `> 4096` bytes -> Padmé rounding
pub fn pad_len(n: usize) -> usize {
    if n == 0 {
        return 64;
    }
    if n <= 256 {
        return (n + 63) & !63;
    }
    if n <= 4096 {
        return (n + 255) & !255;
    }
    let e = (usize::BITS - 1 - n.leading_zeros()) as usize;
    let s = (usize::BITS - 1 - e.leading_zeros()) as usize + 1;
    let last_bits = e.saturating_sub(s);
    if last_bits == 0 {
        return n;
    }
    let mask = (1usize << last_bits) - 1;
    (n + mask) & !mask
}

/// Prepends a 4-byte little-endian length prefix and zero-pads to [`pad_len`].
pub fn pad_payload(plain: &[u8]) -> Vec<u8> {
    let raw_len = 4usize.saturating_add(plain.len());
    let target = pad_len(raw_len);
    let mut out = vec![0u8; target];
    out[..4].copy_from_slice(&(plain.len() as u32).to_le_bytes());
    out[4..4 + plain.len()].copy_from_slice(plain);
    out
}

/// Extracts original plaintext from a buffer produced by [`pad_payload`].
pub fn unpad_payload(padded: &[u8]) -> Result<Vec<u8>, StorageError> {
    if padded.len() < 4 {
        return Err(StorageError::InvalidInput(
            "Truncated padded payload header".to_owned(),
        ));
    }
    let mut len_bytes = [0u8; 4];
    len_bytes.copy_from_slice(&padded[..4]);
    let orig_len = u32::from_le_bytes(len_bytes) as usize;
    if 4usize.saturating_add(orig_len) > padded.len() {
        return Err(StorageError::InvalidInput(
            "Invalid padded payload length".to_owned(),
        ));
    }
    Ok(padded[4..4 + orig_len].to_vec())
}

pub fn format_aad(domain: &str, account_id: i64, scope: &str) -> Vec<u8> {
    format!("NiosMess/storage/v1:{domain}:{account_id}:{scope}").into_bytes()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pad_len_buckets_and_roundtrip() {
        assert_eq!(pad_len(0), 64);
        assert_eq!(pad_len(1), 64);
        assert_eq!(pad_len(64), 64);
        assert_eq!(pad_len(65), 128);
        assert_eq!(pad_len(257), 512);
        assert_eq!(pad_len(4096), 4096);
        assert!(pad_len(5000) >= 5000);

        let keys = StorageKeys::from_slice(&[7u8; 32]).unwrap();
        let msg = b"hello padme privacy envelope";
        let aad = format_aad("pad", 1, "test");
        let sealed = keys.seal_padded(msg, &aad).unwrap();
        // 12B nonce + 64B padded + 16B tag
        assert_eq!(sealed.len(), 12 + 64 + 16);
        assert_eq!(keys.open_padded(&sealed, &aad).unwrap(), msg);
    }
}
