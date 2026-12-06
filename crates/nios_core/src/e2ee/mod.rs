//! Unified Native + Web-2 WASM E2EE protocol engine (`Ordinary E2EE`, `Double Ratchet`,
//! and account-isolated session fence with deterministic `zeroize` on logout).

pub mod double_ratchet;
pub mod ordinary;
pub mod primitives;
pub mod session_fence;

use thiserror::Error;

#[derive(Debug, Error, Clone, PartialEq, Eq)]
pub enum E2eeError {
    #[error("Invalid E2E packet or encoding: {0}")]
    InvalidFormat(String),
    #[error("Invalid key size or cryptographic parameter: {0}")]
    InvalidKey(String),
    #[error("E2E authentication failed")]
    AuthenticationFailed,
    #[error("Invalid recipients")]
    InvalidRecipients,
    #[error("Key unavailable")]
    KeyUnavailable,
    #[error("Too many skipped messages")]
    TooManySkippedMessages,
    #[error("E2E session revoked or closed")]
    SessionRevoked,
    #[error("Cryptographic operation failed: {0}")]
    Crypto(String),
}
