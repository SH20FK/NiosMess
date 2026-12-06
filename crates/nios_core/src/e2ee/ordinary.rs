use std::collections::HashMap;

use base64::engine::general_purpose::{STANDARD as BASE64, URL_SAFE_NO_PAD};
use base64::Engine;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use zeroize::{Zeroize, Zeroizing};

use crate::crypto::E2EE_KEY_BYTES;
use crate::hal;

use super::primitives::{
    aes_gcm_open_aad, aes_gcm_seal_aad, ed25519_public_from_seed, ed25519_sign, ed25519_verify,
    hkdf_sha256, random_32, sha256_raw, x25519_generate_keypair, x25519_public_from_seed,
    x25519_shared_secret,
};
use super::E2eeError;

const MAX_B64_PACKET_CHARS: usize = 2_097_152;
const MAX_DRAFT_BYTES: usize = 32_000;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct OrdinaryPublicIdentity {
    pub user_id: i64,
    pub epoch: String,
    pub dh: String,
    pub ed: String,
}

#[derive(Clone, Serialize, Deserialize)]
pub struct OrdinarySecretKeys {
    pub user_id: i64,
    pub epoch: String,
    pub dh_seed: String,
    pub ed_seed: String,
}

impl Drop for OrdinarySecretKeys {
    fn drop(&mut self) {
        self.dh_seed.zeroize();
        self.ed_seed.zeroize();
    }
}

#[derive(Clone)]
pub struct OrdinaryDecryptJob {
    pub own: OrdinarySecretKeys,
    pub sender: OrdinaryPublicIdentity,
    pub packet: String,
    pub chat: i64,
    pub from: i64,
    pub reply: Option<i64>,
    pub edit: Option<i64>,
    pub skip_ed_verify: bool,
}

#[derive(Debug, Clone)]
pub struct OrdinaryBatchOutcome {
    pub ok: bool,
    pub body_json: Option<String>,
    pub error: Option<String>,
}

pub fn decode_b64(encoded: &str, expected_len: Option<usize>) -> Result<Vec<u8>, E2eeError> {
    if encoded.len() > MAX_B64_PACKET_CHARS {
        return Err(E2eeError::InvalidFormat("Invalid E2E packet".to_owned()));
    }
    let bytes = BASE64
        .decode(encoded.as_bytes())
        .map_err(|_| E2eeError::InvalidFormat("Invalid E2E packet".to_owned()))?;
    if let Some(size) = expected_len {
        if bytes.len() != size {
            return Err(E2eeError::InvalidKey("Invalid E2E key".to_owned()));
        }
    }
    Ok(bytes)
}

pub fn decode_b64_32(encoded: &str) -> Result<Zeroizing<[u8; 32]>, E2eeError> {
    let raw = decode_b64(encoded, Some(32))?;
    let mut arr = Zeroizing::new([0u8; 32]);
    arr.copy_from_slice(&raw);
    Ok(arr)
}

pub fn decode_b64_64(encoded: &str) -> Result<[u8; 64], E2eeError> {
    let raw = decode_b64(encoded, Some(64))?;
    let mut arr = [0u8; 64];
    arr.copy_from_slice(&raw);
    Ok(arr)
}

pub fn recovery_code(key: &[u8]) -> Result<String, E2eeError> {
    if key.len() != 32 {
        return Err(E2eeError::InvalidKey("Expected 32-byte recovery key".to_owned()));
    }
    Ok(URL_SAFE_NO_PAD.encode(key))
}

pub fn recovery_bytes(code: &str) -> Result<Zeroizing<[u8; 32]>, E2eeError> {
    let normalized = code.trim().trim_end_matches('=');
    let raw = URL_SAFE_NO_PAD
        .decode(normalized.as_bytes())
        .map_err(|_| E2eeError::InvalidKey("Неверный ключ восстановления".to_owned()))?;
    if raw.len() != 32 {
        return Err(E2eeError::InvalidKey("Неверный ключ восстановления".to_owned()));
    }
    let mut arr = Zeroizing::new([0u8; 32]);
    arr.copy_from_slice(&raw);
    Ok(arr)
}

pub fn derive_public_identity(secret: &OrdinarySecretKeys) -> Result<OrdinaryPublicIdentity, E2eeError> {
    let dh_seed = decode_b64_32(&secret.dh_seed)?;
    let ed_seed = decode_b64_32(&secret.ed_seed)?;
    let dh_pub = x25519_public_from_seed(&dh_seed);
    let ed_pub = ed25519_public_from_seed(&ed_seed);
    Ok(OrdinaryPublicIdentity {
        user_id: secret.user_id,
        epoch: secret.epoch.clone(),
        dh: BASE64.encode(dh_pub),
        ed: BASE64.encode(ed_pub),
    })
}

pub fn sign_text(ed_seed_b64: &str, text: &str) -> Result<String, E2eeError> {
    let ed_seed = decode_b64_32(ed_seed_b64)?;
    let sig = ed25519_sign(&ed_seed, text.as_bytes());
    Ok(BASE64.encode(sig))
}

pub fn verify_text(text: &str, signature_b64: &str, public_ed_b64: &str) -> bool {
    let Ok(sig) = decode_b64_64(signature_b64) else {
        return false;
    };
    let Ok(pub_bytes) = decode_b64_32(public_ed_b64) else {
        return false;
    };
    ed25519_verify(&pub_bytes, text.as_bytes(), &sig)
}

pub fn seal_raw(clear: &[u8], key: &[u8; 32], aad: &str) -> Result<String, E2eeError> {
    let out = aes_gcm_seal_aad(key, clear, aad.as_bytes())?;
    Ok(BASE64.encode(out))
}

pub fn open_raw(encoded: &str, key: &[u8; 32], aad: &str) -> Result<Zeroizing<Vec<u8>>, E2eeError> {
    let raw = decode_b64(encoded, None)?;
    aes_gcm_open_aad(key, &raw, aad.as_bytes())
}

fn draft_key(keys: &OrdinarySecretKeys) -> Result<Zeroizing<[u8; 32]>, E2eeError> {
    let dh_seed = decode_b64_32(&keys.dh_seed)?;
    let salt = format!("niosmess-draft-v1:{}", keys.epoch);
    let info = format!("account:{}", keys.user_id);
    let derived = hkdf_sha256(&*dh_seed, salt.as_bytes(), info.as_bytes(), 32)?;
    let mut out = Zeroizing::new([0u8; 32]);
    out.copy_from_slice(&derived);
    Ok(out)
}

pub fn seal_draft(keys: &OrdinarySecretKeys, chat_id: i64, text: &str) -> Result<String, E2eeError> {
    if chat_id <= 0 || text.len() > MAX_DRAFT_BYTES {
        return Err(E2eeError::InvalidFormat("Invalid draft".to_owned()));
    }
    let key = draft_key(keys)?;
    let aad = format!("niosmess-draft-v1:{}:{chat_id}:{}", keys.user_id, keys.epoch);
    seal_raw(text.as_bytes(), &key, &aad)
}

pub fn open_draft(keys: &OrdinarySecretKeys, chat_id: i64, packet: &str) -> Result<String, E2eeError> {
    if chat_id <= 0 {
        return Err(E2eeError::InvalidFormat("Invalid draft".to_owned()));
    }
    let key = draft_key(keys)?;
    let aad = format!("niosmess-draft-v1:{}:{chat_id}:{}", keys.user_id, keys.epoch);
    let plain = open_raw(packet, &key, &aad)?;
    String::from_utf8(plain.to_vec())
        .map_err(|_| E2eeError::InvalidFormat("Invalid UTF-8 draft".to_owned()))
}

pub fn backup_keys(keys: &OrdinarySecretKeys, secret: &[u8]) -> Result<String, E2eeError> {
    if secret.len() != 32 {
        return Err(E2eeError::InvalidKey("Expected 32-byte backup key".to_owned()));
    }
    let mut key = Zeroizing::new([0u8; 32]);
    key.copy_from_slice(secret);
    let pub_id = derive_public_identity(keys)?;
    let canonical_json =
        serde_json::to_string(&pub_id).map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
    let secret_json = Zeroizing::new(
        serde_json::to_string(keys).map_err(|e| E2eeError::InvalidFormat(e.to_string()))?,
    );
    let aad = format!("niosmess-backup-v1:{canonical_json}");
    seal_raw(secret_json.as_bytes(), &key, &aad)
}

pub fn restore_keys(
    identity: &OrdinaryPublicIdentity,
    encrypted: &str,
    code: &str,
) -> Result<OrdinarySecretKeys, E2eeError> {
    let key = recovery_bytes(code)?;
    let canonical_json =
        serde_json::to_string(identity).map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
    let aad = format!("niosmess-backup-v1:{canonical_json}");
    let raw = open_raw(encrypted, &key, &aad)?;
    let keys: OrdinarySecretKeys = serde_json::from_slice(&raw)
        .map_err(|_| E2eeError::InvalidFormat("Invalid backup payload".to_owned()))?;
    let derived_pub = derive_public_identity(&keys)?;
    if derived_pub != *identity {
        return Err(E2eeError::InvalidFormat("Recovery identity mismatch".to_owned()));
    }
    Ok(keys)
}

fn wrap_ecdh_key(
    private_seed: &[u8; 32],
    remote_pub_b64: &str,
    aad: &str,
    pairing_secret: Option<&[u8]>,
) -> Result<Zeroizing<[u8; E2EE_KEY_BYTES]>, E2eeError> {
    let remote_pub = decode_b64_32(remote_pub_b64)?;
    let shared = x25519_shared_secret(private_seed, &remote_pub)?;
    let salt = pairing_secret.unwrap_or(b"niosmess-ordinary-v1");
    let okm = hkdf_sha256(&*shared, salt, aad.as_bytes(), E2EE_KEY_BYTES)?;
    let mut out = Zeroizing::new([0u8; E2EE_KEY_BYTES]);
    out.copy_from_slice(&okm);
    Ok(out)
}

fn message_aad(
    chat: i64,
    sender: i64,
    epoch: &str,
    id: &str,
    reply: Option<i64>,
    edit: Option<i64>,
    ephemeral: &str,
) -> Result<String, E2eeError> {
    serde_json::to_string(&json!([
        "niosmess-message-v1",
        chat,
        sender,
        epoch,
        id,
        reply,
        edit,
        ephemeral
    ]))
    .map_err(|e| E2eeError::InvalidFormat(e.to_string()))
}

pub fn encrypt_ordinary_message(
    sender: &OrdinarySecretKeys,
    peer: &OrdinaryPublicIdentity,
    chat: i64,
    content_json: &str,
    message_id_override: Option<String>,
    reply: Option<i64>,
    edit: Option<i64>,
) -> Result<String, E2eeError> {
    let content_val: Value = serde_json::from_str(content_json)
        .map_err(|e| E2eeError::InvalidFormat(format!("Invalid content JSON: {e}")))?;
    let (eph_seed, eph_pub) = x25519_generate_keypair()?;
    let eph_b64 = BASE64.encode(eph_pub);
    let msg_id = message_id_override.unwrap_or_else(|| uuid::Uuid::new_v4().to_string());
    let aad = message_aad(
        chat,
        sender.user_id,
        &sender.epoch,
        &msg_id,
        reply,
        edit,
        &eph_b64,
    )?;

    let content_key = random_32()?;
    let sender_pub = derive_public_identity(sender)?;
    let mut boxes = serde_json::Map::new();
    for recipient in [&sender_pub, peer] {
        let binding = format!("{aad}:{}:{}", recipient.user_id, recipient.epoch);
        let wrap_key = wrap_ecdh_key(&eph_seed, &recipient.dh, &binding, None)?;
        let boxed = seal_raw(&*content_key, &wrap_key, &binding)?;
        boxes.insert(
            recipient.user_id.to_string(),
            json!({
                "epoch": recipient.epoch,
                "box": boxed,
            }),
        );
    }

    let content_bytes = serde_json::to_vec(&content_val)
        .map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
    let cipher_b64 = seal_raw(&content_bytes, &content_key, &aad)?;

    let body_val = json!({
        "v": 1,
        "chat": chat,
        "sender": sender.user_id,
        "epoch": sender.epoch,
        "id": msg_id,
        "reply": reply,
        "edit": edit,
        "ephemeral": eph_b64,
        "boxes": Value::Object(boxes),
        "cipher": cipher_b64,
    });
    let body_str =
        serde_json::to_string(&body_val).map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
    let sig = sign_text(&sender.ed_seed, &body_str)?;
    let envelope = json!({
        "body": body_str,
        "signature": sig,
    });
    let envelope_bytes =
        serde_json::to_vec(&envelope).map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
    Ok(BASE64.encode(envelope_bytes))
}

#[derive(Deserialize)]
struct EnvelopeOuter {
    body: String,
    signature: String,
}

#[derive(Deserialize)]
struct EnvelopeHeader {
    v: i64,
    chat: i64,
    sender: i64,
    epoch: String,
    id: String,
    reply: Option<i64>,
    edit: Option<i64>,
    ephemeral: String,
    boxes: HashMap<String, BoxEntry>,
    cipher: String,
}

#[derive(Deserialize)]
struct BoxEntry {
    epoch: String,
    #[serde(rename = "box")]
    sealed_box: String,
}

pub fn decrypt_ordinary_message(
    own: &OrdinarySecretKeys,
    sender: &OrdinaryPublicIdentity,
    encoded: &str,
    chat: i64,
    from: i64,
    reply: Option<i64>,
    edit: Option<i64>,
    skip_ed_verify: bool,
) -> Result<String, E2eeError> {
    let outer_bytes = decode_b64(encoded, None)?;
    let outer: EnvelopeOuter = serde_json::from_slice(&outer_bytes)
        .map_err(|_| E2eeError::InvalidFormat("Malformed envelope JSON".to_owned()))?;
    let h: EnvelopeHeader = serde_json::from_str(&outer.body)
        .map_err(|_| E2eeError::InvalidFormat("Malformed header JSON".to_owned()))?;

    if h.v != 1
        || h.chat != chat
        || h.sender != from
        || h.epoch != sender.epoch
        || sender.user_id != from
        || h.reply != reply
        || h.edit != edit
    {
        return Err(E2eeError::AuthenticationFailed);
    }

    if !skip_ed_verify && !verify_text(&outer.body, &outer.signature, &sender.ed) {
        return Err(E2eeError::AuthenticationFailed);
    }

    let from_key = from.to_string();
    let self_recipient =
        h.boxes.len() == 1 && own.user_id == from && h.boxes.contains_key(&from_key);
    if (!self_recipient && h.boxes.len() != 2) || !h.boxes.contains_key(&from_key) {
        return Err(E2eeError::InvalidRecipients);
    }

    let own_key = own.user_id.to_string();
    let box_entry = h
        .boxes
        .get(&own_key)
        .ok_or(E2eeError::InvalidRecipients)?;
    if box_entry.epoch != own.epoch {
        return Err(E2eeError::KeyUnavailable);
    }

    let aad = message_aad(h.chat, h.sender, &h.epoch, &h.id, h.reply, h.edit, &h.ephemeral)?;
    let binding = format!("{aad}:{}:{}", own.user_id, own.epoch);
    let own_dh_seed = decode_b64_32(&own.dh_seed)?;
    let wrap_key = wrap_ecdh_key(&own_dh_seed, &h.ephemeral, &binding, None)?;
    let msg_key_vec = open_raw(&box_entry.sealed_box, &wrap_key, &binding)?;
    if msg_key_vec.len() != E2EE_KEY_BYTES {
        return Err(E2eeError::InvalidKey("Invalid key size".to_owned()));
    }
    let mut msg_key = Zeroizing::new([0u8; E2EE_KEY_BYTES]);
    msg_key.copy_from_slice(&msg_key_vec);

    let plain_bytes = open_raw(&h.cipher, &msg_key, &aad)?;
    let _: Value = serde_json::from_slice(&plain_bytes)
        .map_err(|_| E2eeError::InvalidFormat("Invalid decrypted body JSON".to_owned()))?;
    String::from_utf8(plain_bytes.to_vec())
        .map_err(|_| E2eeError::InvalidFormat("Invalid UTF-8 body".to_owned()))
}

/// Decrypts an Ordinary E2EE packet for background notification preview using
/// the recipient's active keyring. Never used for Double Ratchet secret chats.
/// When `sender_ed` is provided, verifies the Ed25519 signature strictly; when
/// absent (background push without cached peer identity), relies on X25519 +
/// AES-GCM authentication with the recipient's own key and header AAD.
pub fn decrypt_ordinary_preview_for_recipient(
    keyring: &HashMap<String, OrdinarySecretKeys>,
    packet: &str,
    expected_chat: Option<i64>,
    expected_from: Option<i64>,
    sender_ed: Option<&str>,
) -> Result<Value, E2eeError> {
    let outer_bytes = decode_b64(packet, None)?;
    let outer: EnvelopeOuter = serde_json::from_slice(&outer_bytes)
        .map_err(|_| E2eeError::InvalidFormat("Invalid E2E packet".to_owned()))?;
    let h: EnvelopeHeader = serde_json::from_str(&outer.body)
        .map_err(|_| E2eeError::InvalidFormat("Invalid E2E header".to_owned()))?;

    if h.v != 1 {
        return Err(E2eeError::AuthenticationFailed);
    }
    if let Some(chat) = expected_chat {
        if chat > 0 && h.chat != chat {
            return Err(E2eeError::AuthenticationFailed);
        }
    }
    if let Some(from) = expected_from {
        if from > 0 && h.sender != from {
            return Err(E2eeError::AuthenticationFailed);
        }
    }
    if let Some(ed) = sender_ed {
        if !ed.is_empty() && !verify_text(&outer.body, &outer.signature, ed) {
            return Err(E2eeError::AuthenticationFailed);
        }
    }

    let own = keyring
        .values()
        .find(|k| {
            let own_key = k.user_id.to_string();
            h.boxes
                .get(&own_key)
                .map(|b| b.epoch == k.epoch)
                .unwrap_or(false)
        })
        .ok_or(E2eeError::KeyUnavailable)?;

    let from_key = h.sender.to_string();
    let self_recipient =
        h.boxes.len() == 1 && own.user_id == h.sender && h.boxes.contains_key(&from_key);
    if (!self_recipient && h.boxes.len() != 2) || !h.boxes.contains_key(&from_key) {
        return Err(E2eeError::InvalidRecipients);
    }

    let own_key = own.user_id.to_string();
    let box_entry = h
        .boxes
        .get(&own_key)
        .ok_or(E2eeError::InvalidRecipients)?;

    let aad = message_aad(h.chat, h.sender, &h.epoch, &h.id, h.reply, h.edit, &h.ephemeral)?;
    let binding = format!("{aad}:{}:{}", own.user_id, own.epoch);
    let own_dh_seed = decode_b64_32(&own.dh_seed)?;
    let wrap_key = wrap_ecdh_key(&own_dh_seed, &h.ephemeral, &binding, None)?;
    let msg_key_vec = open_raw(&box_entry.sealed_box, &wrap_key, &binding)?;
    if msg_key_vec.len() != E2EE_KEY_BYTES {
        return Err(E2eeError::InvalidKey("Invalid key size".to_owned()));
    }
    let mut msg_key = Zeroizing::new([0u8; E2EE_KEY_BYTES]);
    msg_key.copy_from_slice(&msg_key_vec);

    let plain_bytes = open_raw(&h.cipher, &msg_key, &aad)?;
    serde_json::from_slice(&plain_bytes)
        .map_err(|_| E2eeError::InvalidFormat("Invalid decrypted body JSON".to_owned()))
}

pub async fn decrypt_ordinary_batch(jobs: Vec<OrdinaryDecryptJob>) -> Vec<OrdinaryBatchOutcome> {
    hal::run_blocking(move || {
        jobs.into_iter()
            .map(|job| {
                match decrypt_ordinary_message(
                    &job.own,
                    &job.sender,
                    &job.packet,
                    job.chat,
                    job.from,
                    job.reply,
                    job.edit,
                    job.skip_ed_verify,
                ) {
                    Ok(body_json) => OrdinaryBatchOutcome {
                        ok: true,
                        body_json: Some(body_json),
                        error: None,
                    },
                    Err(e) => OrdinaryBatchOutcome {
                        ok: false,
                        body_json: None,
                        error: Some(e.to_string()),
                    },
                }
            })
            .collect()
    })
    .await
}

pub fn pair_keys(
    own: &OrdinarySecretKeys,
    recovery_key: &[u8],
    target_pub_b64: &str,
    request_id: &str,
    pairing_secret: &[u8],
    domain: &str,
    old_keys_json: Option<&str>,
) -> Result<String, E2eeError> {
    let rec_code = recovery_code(recovery_key)?;
    let (eph_seed, eph_pub) = x25519_generate_keypair()?;
    let aad = format!("{domain}:{}:{request_id}:{target_pub_b64}", own.user_id);
    let wrap_key = wrap_ecdh_key(&eph_seed, target_pub_b64, &aad, Some(pairing_secret))?;

    let mut payload = json!({
        "keys": own,
        "recovery": rec_code,
    });
    if let Some(old_raw) = old_keys_json {
        if let Ok(Value::Array(arr)) = serde_json::from_str::<Value>(old_raw) {
            if !arr.is_empty() {
                payload["old"] = Value::Array(arr);
            }
        }
    }
    let payload_bytes =
        serde_json::to_vec(&payload).map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
    let cipher = seal_raw(&payload_bytes, &wrap_key, &aad)?;
    let packet = json!({
        "ephemeral": BASE64.encode(eph_pub),
        "cipher": cipher,
    });
    let packet_bytes =
        serde_json::to_vec(&packet).map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
    Ok(BASE64.encode(packet_bytes))
}

#[derive(Deserialize)]
struct PairPacket {
    ephemeral: String,
    cipher: String,
}

pub fn unpair_keys(
    device_dh_seed: &[u8; 32],
    user_id: i64,
    request_id: &str,
    encoded: &str,
    pairing_secret: &[u8],
    domain: &str,
) -> Result<String, E2eeError> {
    let target = BASE64.encode(x25519_public_from_seed(device_dh_seed));
    let outer_bytes = decode_b64(encoded, None)?;
    let pair_packet: PairPacket = serde_json::from_slice(&outer_bytes)
        .map_err(|_| E2eeError::InvalidFormat("Malformed pair packet".to_owned()))?;
    let aad = format!("{domain}:{user_id}:{request_id}:{target}");
    let wrap_key = wrap_ecdh_key(
        device_dh_seed,
        &pair_packet.ephemeral,
        &aad,
        Some(pairing_secret),
    )?;
    let plain = open_raw(&pair_packet.cipher, &wrap_key, &aad)?;
    let _: Value = serde_json::from_slice(&plain)
        .map_err(|_| E2eeError::InvalidFormat("Invalid unpair JSON".to_owned()))?;
    String::from_utf8(plain.to_vec())
        .map_err(|_| E2eeError::InvalidFormat("Invalid UTF-8 unpair payload".to_owned()))
}

pub fn identity_fingerprint(identity: &OrdinaryPublicIdentity) -> Result<String, E2eeError> {
    let canonical =
        serde_json::to_vec(identity).map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
    let digest = sha256_raw(&canonical);
    let hex_upper: String = digest.iter().map(|b| format!("{b:02X}")).collect();
    let groups: Vec<&str> = (0..hex_upper.len())
        .step_by(4)
        .map(|i| &hex_upper[i..(i + 4).min(hex_upper.len())])
        .collect();
    Ok(groups.join(" "))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn matches_python_ordinary_e2ee_known_answer_vectors() {
        let raw_fixture =
            include_str!("../../../../pulse_flutter/test/fixtures/ordinary_e2ee_vectors.json");
        let fixture: Value = serde_json::from_str(raw_fixture).expect("fixture json");
        let identities = fixture["identities"].as_array().expect("identities");

        let alice_rec = &identities[0];
        let bob_rec = &identities[1];

        let alice_secret: OrdinarySecretKeys =
            serde_json::from_value(alice_rec["secret"].clone()).expect("alice secret");
        let alice_public_expected: OrdinaryPublicIdentity =
            serde_json::from_value(alice_rec["public"].clone()).expect("alice public");
        assert_eq!(
            derive_public_identity(&alice_secret).unwrap(),
            alice_public_expected
        );

        let bob_secret: OrdinarySecretKeys =
            serde_json::from_value(bob_rec["secret"].clone()).expect("bob secret");
        let bob_public_expected: OrdinaryPublicIdentity =
            serde_json::from_value(bob_rec["public"].clone()).expect("bob public");
        assert_eq!(
            derive_public_identity(&bob_secret).unwrap(),
            bob_public_expected
        );

        // Verify backup restore against Python-generated backup ciphertext + recovery code.
        let restored = restore_keys(
            &alice_public_expected,
            alice_rec["backup"].as_str().unwrap(),
            alice_rec["recovery"].as_str().unwrap(),
        )
        .expect("restore backup");
        assert_eq!(restored.dh_seed, alice_secret.dh_seed);
        assert_eq!(restored.ed_seed, alice_secret.ed_seed);

        // Verify register signature generated by Python/Ed25519
        let register_text = format!(
            "niosmess-register-v1:{}:{}:{}:{}:{}",
            alice_public_expected.user_id,
            alice_public_expected.epoch,
            alice_public_expected.dh,
            alice_public_expected.ed,
            alice_rec["backup"].as_str().unwrap(),
        );
        assert!(verify_text(
            &register_text,
            alice_rec["register_signature"].as_str().unwrap(),
            &alice_public_expected.ed,
        ));

        // Decrypt Python-generated packet for BOTH Bob and Alice!
        let packet = fixture["packet"].as_str().unwrap();
        let opened_bob: Value = serde_json::from_str(
            &decrypt_ordinary_message(
                &bob_secret,
                &alice_public_expected,
                packet,
                11,
                alice_secret.user_id,
                None,
                None,
                false,
            )
            .expect("decrypt as bob"),
        )
        .unwrap();
        let opened_alice: Value = serde_json::from_str(
            &decrypt_ordinary_message(
                &alice_secret,
                &alice_public_expected,
                packet,
                11,
                alice_secret.user_id,
                None,
                None,
                false,
            )
            .expect("decrypt as alice"),
        )
        .unwrap();
        assert_eq!(opened_bob, opened_alice);
        assert!(!opened_bob["text"].as_str().unwrap().is_empty());

        // Encrypt by Rust and decrypt back by Rust
        let rust_packet = encrypt_ordinary_message(
            &alice_secret,
            &bob_public_expected,
            11,
            r#"{"text":"Rust Ordinary E2EE"}"#,
            None,
            Some(42),
            None,
        )
        .expect("rust encrypt");
        let rust_opened: Value = serde_json::from_str(
            &decrypt_ordinary_message(
                &bob_secret,
                &alice_public_expected,
                &rust_packet,
                11,
                alice_secret.user_id,
                Some(42),
                None,
                false,
            )
            .expect("rust decrypt"),
        )
        .unwrap();
        assert_eq!(rust_opened["text"], "Rust Ordinary E2EE");

        // Wrong chat or missing reply fails closed
        assert!(decrypt_ordinary_message(
            &bob_secret,
            &alice_public_expected,
            &rust_packet,
            999,
            alice_secret.user_id,
            Some(42),
            None,
            false,
        )
        .is_err());

        // Draft + Pair roundtrips
        let sealed_draft = seal_draft(&alice_secret, 11, "черновик").expect("seal draft");
        assert_eq!(open_draft(&alice_secret, 11, &sealed_draft).unwrap(), "черновик");
        assert!(open_draft(&alice_secret, 12, &sealed_draft).is_err());

        let (dev_seed, dev_pub) = x25519_generate_keypair().unwrap();
        let rec_raw = recovery_bytes(alice_rec["recovery"].as_str().unwrap()).unwrap();
        let pair_pkt = pair_keys(
            &alice_secret,
            &*rec_raw,
            &BASE64.encode(dev_pub),
            "req_1",
            b"secret_pairing_material",
            "niosmess-pair-v1",
            None,
        )
        .unwrap();
        let unpaired: Value = serde_json::from_str(
            &unpair_keys(
                &dev_seed,
                alice_secret.user_id,
                "req_1",
                &pair_pkt,
                b"secret_pairing_material",
                "niosmess-pair-v1",
            )
            .unwrap(),
        )
        .unwrap();
        assert_eq!(unpaired["keys"]["epoch"], alice_secret.epoch);
    }
}
