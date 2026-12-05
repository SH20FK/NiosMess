use std::fmt;

use crate::{crypto, hal, media, preview};

/// Error classification across the FFI / WebAssembly boundary.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum NiosCoreErrorCode {
    InvalidInput,
    BlobTooShort,
    AuthenticationFailed,
    MediaFailed,
    IoError,
    UnsupportedPlatform,
    NotInitialized,
    AccountErased,
    Cleared,
}

/// Structured error returned from `nios_core` operations without `freezed` codegen deps.
#[derive(Debug, Clone)]
pub struct NiosCoreError {
    pub code: NiosCoreErrorCode,
    pub message: String,
}

impl NiosCoreError {
    pub(crate) fn new(code: NiosCoreErrorCode, message: impl Into<String>) -> Self {
        Self {
            code,
            message: message.into(),
        }
    }
}

impl fmt::Display for NiosCoreError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}", self.message)
    }
}

impl std::error::Error for NiosCoreError {}

/// Static build and target information from `nios_core`.
#[derive(Debug, Clone)]
pub struct CoreRuntimeInfo {
    pub crate_version: String,
    pub target: String,
}

/// Verifies `nios_core` module initialization and returns runtime metadata.
#[flutter_rust_bridge::frb(sync)]
pub fn init_nios_core() -> CoreRuntimeInfo {
    CoreRuntimeInfo {
        crate_version: env!("CARGO_PKG_VERSION").to_owned(),
        target: hal::runtime_target().to_owned(),
    }
}

/// Converts a Markdown message string into a clean plain-text inbox/snippet preview.
#[flutter_rust_bridge::frb(sync)]
pub fn message_preview_text(source: String) -> String {
    preview::message_preview_text(&source)
}

/// Computes lowercase hex SHA-256 digest of [data].
#[flutter_rust_bridge::frb(sync)]
pub fn sha256_hex(data: Vec<u8>) -> String {
    crypto::sha256_hex(&data)
}

/// Computes raw 32-byte SHA-256 digest of [data].
pub async fn sha256_bytes(data: Vec<u8>) -> Vec<u8> {
    hal::run_blocking(move || crypto::sha256_bytes(&data).to_vec()).await
}

/// Computes lowercase hex BLAKE3 digest of [data].
#[flutter_rust_bridge::frb(sync)]
pub fn blake3_hex(data: Vec<u8>) -> String {
    crypto::blake3_hex(&data)
}

/// Computes raw 32-byte BLAKE3 digest of [data].
pub async fn blake3_bytes(data: Vec<u8>) -> Vec<u8> {
    hal::run_blocking(move || crypto::blake3_bytes(&data).to_vec()).await
}

/// Encrypts [plain] bytes with 256-bit [key] synchronously on the caller's thread for small payloads.
#[flutter_rust_bridge::frb(sync)]
pub fn encrypt_e2ee_blob_sync(plain: Vec<u8>, key: Vec<u8>) -> Result<Vec<u8>, NiosCoreError> {
    crypto::encrypt_e2ee_blob(&plain, &key, None).map_err(map_crypto_err)
}

/// Decrypts an AES-256-GCM blob synchronously on the caller's thread for small payloads.
#[flutter_rust_bridge::frb(sync)]
pub fn decrypt_e2ee_blob_sync(
    blob: Vec<u8>,
    key: Vec<u8>,
    iv: Option<Vec<u8>>,
) -> Result<Vec<u8>, NiosCoreError> {
    crypto::decrypt_e2ee_blob(&blob, &key, iv.as_deref()).map_err(map_crypto_err)
}

/// Encrypts [plain] bytes with 256-bit [key] into `[nonce 12B][ciphertext|tag 16B]`.
pub async fn encrypt_e2ee_blob(plain: Vec<u8>, key: Vec<u8>) -> Result<Vec<u8>, NiosCoreError> {
    hal::run_blocking(move || crypto::encrypt_e2ee_blob(&plain, &key, None).map_err(map_crypto_err))
        .await
}

/// Deterministic AES-256-GCM encryption for tests (`nonce` must be 12 bytes).
pub async fn encrypt_e2ee_blob_with_nonce(
    plain: Vec<u8>,
    key: Vec<u8>,
    nonce: Vec<u8>,
) -> Result<Vec<u8>, NiosCoreError> {
    hal::run_blocking(move || {
        crypto::encrypt_e2ee_blob(&plain, &key, Some(&nonce)).map_err(map_crypto_err)
    })
    .await
}

/// Decrypts an AES-256-GCM blob produced by `E2eeFileCrypto`.
pub async fn decrypt_e2ee_blob(
    blob: Vec<u8>,
    key: Vec<u8>,
    iv: Option<Vec<u8>>,
) -> Result<Vec<u8>, NiosCoreError> {
    hal::run_blocking(move || {
        crypto::decrypt_e2ee_blob(&blob, &key, iv.as_deref()).map_err(map_crypto_err)
    })
    .await
}

/// Resizes and compresses JPEG/PNG/WebP/GIF image bytes to fit `[max_width x max_height]`.
pub async fn compress_image_bytes(
    bytes: Vec<u8>,
    max_width: u32,
    max_height: u32,
    quality: u8,
) -> Result<Vec<u8>, NiosCoreError> {
    hal::run_blocking(move || {
        media::compress_image_bytes(&bytes, max_width, max_height, quality)
            .map_err(|err| NiosCoreError::new(NiosCoreErrorCode::MediaFailed, err.to_string()))
    })
    .await
}

/// Streams a native file in 64 KiB chunks and returns lowercase hex SHA-256.
pub async fn sha256_file(path: String) -> Result<String, NiosCoreError> {
    #[cfg(not(target_arch = "wasm32"))]
    {
        hal::run_blocking(move || {
            crypto::sha256_file(&path)
                .map_err(|err| NiosCoreError::new(NiosCoreErrorCode::IoError, err.to_string()))
        })
        .await
    }
    #[cfg(target_arch = "wasm32")]
    {
        let _ = path;
        Err(NiosCoreError::new(
            NiosCoreErrorCode::UnsupportedPlatform,
            "sha256_file is unavailable on wasm32",
        ))
    }
}

fn map_crypto_err(err: crypto::CryptoError) -> NiosCoreError {
    let code = match err {
        crypto::CryptoError::InvalidKeyLength(_)
        | crypto::CryptoError::InvalidNonceLength(_)
        | crypto::CryptoError::Internal(_) => NiosCoreErrorCode::InvalidInput,
        crypto::CryptoError::BlobTooShort(_) => NiosCoreErrorCode::BlobTooShort,
        crypto::CryptoError::AuthenticationFailed => NiosCoreErrorCode::AuthenticationFailed,
    };
    NiosCoreError::new(code, err.to_string())
}
