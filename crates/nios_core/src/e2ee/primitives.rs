use aes_gcm::aead::generic_array::GenericArray;
use aes_gcm::aead::{Aead, KeyInit, Payload};
use aes_gcm::{Aes256Gcm, Nonce};
use ed25519_dalek::{Signature, Signer, SigningKey, Verifier, VerifyingKey};
use hkdf::Hkdf;
use sha2::{Digest, Sha256};
use subtle::ConstantTimeEq;
use x25519_dalek::{PublicKey as X25519PublicKey, StaticSecret};
use zeroize::Zeroizing;

use crate::crypto::{E2EE_KEY_BYTES, E2EE_MAC_BYTES, E2EE_NONCE_BYTES};
use crate::hal;

use super::E2eeError;

pub fn random_32() -> Result<Zeroizing<[u8; 32]>, E2eeError> {
    let mut out = Zeroizing::new([0u8; 32]);
    hal::fill_random(out.as_mut()).map_err(E2eeError::Crypto)?;
    Ok(out)
}

pub fn x25519_public_from_seed(seed: &[u8; 32]) -> [u8; 32] {
    let secret = StaticSecret::from(*seed);
    let public = X25519PublicKey::from(&secret);
    *public.as_bytes()
}

pub fn x25519_generate_keypair() -> Result<(Zeroizing<[u8; 32]>, [u8; 32]), E2eeError> {
    let seed = random_32()?;
    let pub_key = x25519_public_from_seed(&seed);
    Ok((seed, pub_key))
}

pub fn x25519_shared_secret(
    seed: &[u8; 32],
    peer_public: &[u8; 32],
) -> Result<Zeroizing<[u8; 32]>, E2eeError> {
    let secret = StaticSecret::from(*seed);
    let peer = X25519PublicKey::from(*peer_public);
    let shared = Zeroizing::new(*secret.diffie_hellman(&peer).as_bytes());
    if bool::from(shared.as_ref().ct_eq(&[0u8; 32])) {
        return Err(E2eeError::InvalidFormat("Invalid DH point".to_owned()));
    }
    Ok(shared)
}

pub fn ed25519_public_from_seed(seed: &[u8; 32]) -> [u8; 32] {
    let signing = SigningKey::from_bytes(seed);
    signing.verifying_key().to_bytes()
}

pub fn ed25519_sign(seed: &[u8; 32], message: &[u8]) -> [u8; 64] {
    let signing = SigningKey::from_bytes(seed);
    signing.sign(message).to_bytes()
}

pub fn ed25519_verify(public: &[u8; 32], message: &[u8], signature: &[u8; 64]) -> bool {
    let Ok(vk) = VerifyingKey::from_bytes(public) else {
        return false;
    };
    let sig = Signature::from_bytes(signature);
    vk.verify(message, &sig).is_ok()
}

pub fn hkdf_sha256(
    ikm: &[u8],
    salt: &[u8],
    info: &[u8],
    output_len: usize,
) -> Result<Zeroizing<Vec<u8>>, E2eeError> {
    let hk = Hkdf::<Sha256>::new(Some(salt), ikm);
    let mut okm = Zeroizing::new(vec![0u8; output_len]);
    hk.expand(info, &mut okm)
        .map_err(|e| E2eeError::Crypto(format!("HKDF expand failed: {e}")))?;
    Ok(okm)
}

pub fn sha256_raw(data: &[u8]) -> [u8; 32] {
    let mut hasher = Sha256::new();
    hasher.update(data);
    hasher.finalize().into()
}

/// Seals `plaintext` into wire envelope `[nonce12][ciphertext][tag16]` using AES-256-GCM with AAD.
pub fn aes_gcm_seal_aad(
    key: &[u8; E2EE_KEY_BYTES],
    plaintext: &[u8],
    aad: &[u8],
) -> Result<Vec<u8>, E2eeError> {
    let mut nonce_bytes = [0u8; E2EE_NONCE_BYTES];
    hal::fill_random(&mut nonce_bytes).map_err(E2eeError::Crypto)?;

    let cipher = Aes256Gcm::new(GenericArray::from_slice(key));
    let nonce = Nonce::from_slice(&nonce_bytes);
    let ct_and_tag = cipher
        .encrypt(nonce, Payload { msg: plaintext, aad })
        .map_err(|_| E2eeError::Crypto("AES-256-GCM seal failed".to_owned()))?;

    let mut out = Vec::with_capacity(E2EE_NONCE_BYTES + ct_and_tag.len());
    out.extend_from_slice(&nonce_bytes);
    out.extend_from_slice(&ct_and_tag);
    Ok(out)
}

/// Opens `[nonce12][ciphertext][tag16]` using AES-256-GCM with AAD.
pub fn aes_gcm_open_aad(
    key: &[u8; E2EE_KEY_BYTES],
    envelope: &[u8],
    aad: &[u8],
) -> Result<Zeroizing<Vec<u8>>, E2eeError> {
    if envelope.len() < E2EE_NONCE_BYTES + E2EE_MAC_BYTES {
        return Err(E2eeError::InvalidFormat("Truncated E2E packet".to_owned()));
    }
    let (nonce_bytes, ct_and_tag) = envelope.split_at(E2EE_NONCE_BYTES);
    let cipher = Aes256Gcm::new(GenericArray::from_slice(key));
    let nonce = Nonce::from_slice(nonce_bytes);
    let plain = cipher
        .decrypt(nonce, Payload { msg: ct_and_tag, aad })
        .map_err(|_| E2eeError::AuthenticationFailed)?;
    Ok(Zeroizing::new(plain))
}
