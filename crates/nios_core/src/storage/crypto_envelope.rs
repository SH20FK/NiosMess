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
}

pub fn format_aad(domain: &str, account_id: i64, scope: &str) -> Vec<u8> {
    format!("NiosMess/storage/v1:{domain}:{account_id}:{scope}").into_bytes()
}
