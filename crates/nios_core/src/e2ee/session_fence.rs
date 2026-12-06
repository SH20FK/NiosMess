use std::collections::HashMap;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};

use zeroize::Zeroizing;

use super::ordinary::{
    decode_b64_32, decrypt_ordinary_batch, decrypt_ordinary_preview_for_recipient,
    encrypt_ordinary_message, open_draft, seal_draft, OrdinaryBatchOutcome, OrdinaryDecryptJob,
    OrdinaryPublicIdentity, OrdinarySecretKeys,
};
use super::double_ratchet::{dr_decrypt_metadata, dr_encrypt, DrDecryptOutcome, DrEncryptOutcome};
use super::E2eeError;

static NEXT_SESSION_HANDLE: AtomicU64 = AtomicU64::new(1);

struct RegisteredAccountSession {
    user_id: i64,
    account_epoch: u64,
    active_epoch_b64_secret: Option<OrdinarySecretKeys>,
    // Sensitive 32-byte key material held strictly in Zeroizing buffers for deterministic scrub on logout.
    // Boundary note: Rust-side `Zeroizing<[u8; 32]>` and `OrdinarySecretKeys::drop` scrub Rust RAM
    // deterministically upon `revoke_account`; transient JSON strings crossing the Dart/FFI boundary
    // remain governed by the Dart GC.
    keyring_raw: HashMap<String, (Zeroizing<[u8; 32]>, Zeroizing<[u8; 32]>)>,
    keyring_meta: HashMap<String, OrdinarySecretKeys>,
    secret_static_seed: Option<Zeroizing<[u8; 32]>>,
    secret_identity_seed: Option<Zeroizing<[u8; 32]>>,
}

struct AccountRegistry {
    current_epochs: HashMap<i64, u64>,
    sessions: HashMap<u64, RegisteredAccountSession>,
}

fn registry() -> &'static Mutex<AccountRegistry> {
    static REG: OnceLock<Mutex<AccountRegistry>> = OnceLock::new();
    REG.get_or_init(|| {
        Mutex::new(AccountRegistry {
            current_epochs: HashMap::new(),
            sessions: HashMap::new(),
        })
    })
}

#[derive(Debug, Clone)]
pub struct OpenedAccountSession {
    pub session_handle: u64,
    pub account_epoch: u64,
}

/// Registers an active account session in Rust and returns an opaque handle + monotonic epoch.
/// Any previous session handles for the same `user_id` remain valid only until revoked via logout
/// or superseded; calling `revoke_account(user_id)` synchronously fences all older handles and
/// zeroizes every key buffer in memory.
pub fn open_account_session(
    user_id: i64,
    ordinary_keyring: Vec<OrdinarySecretKeys>,
    active_epoch: Option<String>,
    secret_static_seed: Option<[u8; 32]>,
    secret_identity_seed: Option<[u8; 32]>,
) -> Result<OpenedAccountSession, E2eeError> {
    let mut keyring_raw = HashMap::with_capacity(ordinary_keyring.len());
    let mut keyring_meta = HashMap::with_capacity(ordinary_keyring.len());
    for entry in ordinary_keyring {
        if entry.user_id != user_id {
            return Err(E2eeError::InvalidKey("Keyring user_id mismatch".to_owned()));
        }
        let dh = decode_b64_32(&entry.dh_seed)?;
        let ed = decode_b64_32(&entry.ed_seed)?;
        keyring_raw.insert(entry.epoch.clone(), (dh, ed));
        keyring_meta.insert(entry.epoch.clone(), entry);
    }
    let active_secret = active_epoch
        .as_deref()
        .and_then(|e| keyring_meta.get(e).cloned());

    let mut guard = registry()
        .lock()
        .map_err(|_| E2eeError::Crypto("Session registry poisoned".to_owned()))?;
    // Multiple subsystems of the same logged-in account (e.g. OrdinaryE2eeService
    // and SecretChatCoordinator) share the current account_epoch until revoke_account
    // bumps the epoch and zeroizes every handle for this user_id.
    let epoch = *guard.current_epochs.entry(user_id).or_insert(1);

    let handle = NEXT_SESSION_HANDLE.fetch_add(1, Ordering::Relaxed);
    guard.sessions.insert(
        handle,
        RegisteredAccountSession {
            user_id,
            account_epoch: epoch,
            active_epoch_b64_secret: active_secret,
            keyring_raw,
            keyring_meta,
            secret_static_seed: secret_static_seed.map(Zeroizing::new),
            secret_identity_seed: secret_identity_seed.map(Zeroizing::new),
        },
    );

    Ok(OpenedAccountSession {
        session_handle: handle,
        account_epoch: epoch,
    })
}

pub fn update_session_keyring(
    session_handle: u64,
    account_epoch: u64,
    ordinary_keyring: Vec<OrdinarySecretKeys>,
    active_epoch: Option<String>,
) -> Result<(), E2eeError> {
    let mut guard = registry()
        .lock()
        .map_err(|_| E2eeError::Crypto("Session registry poisoned".to_owned()))?;
    let user_id = guard
        .sessions
        .get(&session_handle)
        .map(|s| s.user_id)
        .ok_or(E2eeError::SessionRevoked)?;
    if guard.current_epochs.get(&user_id).copied() != Some(account_epoch) {
        return Err(E2eeError::SessionRevoked);
    }

    let mut keyring_raw = HashMap::with_capacity(ordinary_keyring.len());
    let mut keyring_meta = HashMap::with_capacity(ordinary_keyring.len());
    for entry in ordinary_keyring {
        if entry.user_id != user_id {
            return Err(E2eeError::InvalidKey("Keyring user_id mismatch".to_owned()));
        }
        let dh = decode_b64_32(&entry.dh_seed)?;
        let ed = decode_b64_32(&entry.ed_seed)?;
        keyring_raw.insert(entry.epoch.clone(), (dh, ed));
        keyring_meta.insert(entry.epoch.clone(), entry);
    }
    let active_secret = active_epoch
        .as_deref()
        .and_then(|e| keyring_meta.get(e).cloned());

    let session = guard
        .sessions
        .get_mut(&session_handle)
        .ok_or(E2eeError::SessionRevoked)?;
    session.keyring_raw = keyring_raw;
    session.keyring_meta = keyring_meta;
    session.active_epoch_b64_secret = active_secret;
    Ok(())
}

/// Immediately fences all active handles for `user_id` by bumping the account epoch
/// and dropping + zeroizing all held keys/seeds in RAM. Returns how many sessions were purged.
pub fn revoke_account(user_id: i64) -> usize {
    let Ok(mut guard) = registry().lock() else {
        return 0;
    };
    let next = guard
        .current_epochs
        .get(&user_id)
        .copied()
        .unwrap_or(0)
        .saturating_add(1);
    guard.current_epochs.insert(user_id, next);
    let before = guard.sessions.len();
    guard.sessions.retain(|_, s| s.user_id != user_id);
    before.saturating_sub(guard.sessions.len())
}

pub fn revoke_session_handle(session_handle: u64) -> bool {
    let Ok(mut guard) = registry().lock() else {
        return false;
    };
    guard.sessions.remove(&session_handle).is_some()
}

pub fn is_session_active(session_handle: u64, account_epoch: u64) -> bool {
    let Ok(guard) = registry().lock() else {
        return false;
    };
    let Some(session) = guard.sessions.get(&session_handle) else {
        return false;
    };
    session.account_epoch == account_epoch
        && guard.current_epochs.get(&session.user_id).copied() == Some(account_epoch)
}

fn verify_and_clone_active_ordinary(
    session_handle: u64,
    account_epoch: u64,
) -> Result<(i64, OrdinarySecretKeys), E2eeError> {
    let guard = registry()
        .lock()
        .map_err(|_| E2eeError::Crypto("Session registry poisoned".to_owned()))?;
    let session = guard
        .sessions
        .get(&session_handle)
        .ok_or(E2eeError::SessionRevoked)?;
    if session.account_epoch != account_epoch
        || guard.current_epochs.get(&session.user_id).copied() != Some(account_epoch)
    {
        return Err(E2eeError::SessionRevoked);
    }
    let active = session
        .active_epoch_b64_secret
        .clone()
        .ok_or(E2eeError::KeyUnavailable)?;
    Ok((session.user_id, active))
}

fn ensure_fence_alive(session_handle: u64, account_epoch: u64) -> Result<(), E2eeError> {
    if !is_session_active(session_handle, account_epoch) {
        return Err(E2eeError::SessionRevoked);
    }
    Ok(())
}

pub fn fenced_ordinary_encrypt(
    session_handle: u64,
    account_epoch: u64,
    peer: &OrdinaryPublicIdentity,
    chat: i64,
    content_json: &str,
    reply: Option<i64>,
    edit: Option<i64>,
) -> Result<String, E2eeError> {
    let (_uid, active) = verify_and_clone_active_ordinary(session_handle, account_epoch)?;
    // Re-check fence right before returning ciphertext in case logout raced mid-operation.
    let encrypted = encrypt_ordinary_message(&active, peer, chat, content_json, None, reply, edit)?;
    ensure_fence_alive(session_handle, account_epoch)?;
    Ok(encrypted)
}

pub fn fenced_ordinary_seal_draft(
    session_handle: u64,
    account_epoch: u64,
    chat_id: i64,
    text: &str,
) -> Result<String, E2eeError> {
    let (_uid, active) = verify_and_clone_active_ordinary(session_handle, account_epoch)?;
    let sealed = seal_draft(&active, chat_id, text)?;
    ensure_fence_alive(session_handle, account_epoch)?;
    Ok(sealed)
}

pub fn fenced_ordinary_open_draft(
    session_handle: u64,
    account_epoch: u64,
    epoch: &str,
    chat_id: i64,
    packet: &str,
) -> Result<String, E2eeError> {
    let keys = {
        let guard = registry()
            .lock()
            .map_err(|_| E2eeError::Crypto("Session registry poisoned".to_owned()))?;
        let session = guard
            .sessions
            .get(&session_handle)
            .ok_or(E2eeError::SessionRevoked)?;
        if session.account_epoch != account_epoch
            || guard.current_epochs.get(&session.user_id).copied() != Some(account_epoch)
        {
            return Err(E2eeError::SessionRevoked);
        }
        let _ = &session.keyring_raw;
        session
            .keyring_meta
            .get(epoch)
            .cloned()
            .ok_or(E2eeError::KeyUnavailable)?
    };
    let text = open_draft(&keys, chat_id, packet)?;
    ensure_fence_alive(session_handle, account_epoch)?;
    Ok(text)
}

pub async fn fenced_ordinary_decrypt_batch(
    session_handle: u64,
    account_epoch: u64,
    items: Vec<(String, OrdinaryPublicIdentity, String, i64, i64, Option<i64>, Option<i64>, bool)>,
) -> Result<Vec<OrdinaryBatchOutcome>, E2eeError> {
    let jobs: Vec<Result<OrdinaryDecryptJob, E2eeError>> = {
        let guard = registry()
            .lock()
            .map_err(|_| E2eeError::Crypto("Session registry poisoned".to_owned()))?;
        let session = guard
            .sessions
            .get(&session_handle)
            .ok_or(E2eeError::SessionRevoked)?;
        if session.account_epoch != account_epoch
            || guard.current_epochs.get(&session.user_id).copied() != Some(account_epoch)
        {
            return Err(E2eeError::SessionRevoked);
        }
        items
            .into_iter()
            .map(|(own_epoch, sender, packet, chat, from, reply, edit, skip_ed_verify)| {
                let own = session
                    .keyring_meta
                    .get(&own_epoch)
                    .cloned()
                    .ok_or(E2eeError::KeyUnavailable)?;
                Ok(OrdinaryDecryptJob {
                    own,
                    sender,
                    packet,
                    chat,
                    from,
                    reply,
                    edit,
                    skip_ed_verify,
                })
            })
            .collect()
    };

    let mut ready_jobs = Vec::new();
    let mut ready_positions = Vec::new();
    let mut outcomes: Vec<Option<OrdinaryBatchOutcome>> = vec![None; jobs.len()];
    for (idx, item) in jobs.into_iter().enumerate() {
        match item {
            Ok(j) => {
                ready_jobs.push(j);
                ready_positions.push(idx);
            }
            Err(e) => {
                outcomes[idx] = Some(OrdinaryBatchOutcome {
                    ok: false,
                    body_json: None,
                    error: Some(e.to_string()),
                });
            }
        }
    }

    let decrypted = decrypt_ordinary_batch(ready_jobs).await;
    ensure_fence_alive(session_handle, account_epoch)?;
    for (pos, res) in ready_positions.into_iter().zip(decrypted.into_iter()) {
        outcomes[pos] = Some(res);
    }
    Ok(outcomes
        .into_iter()
        .map(|o| {
            o.unwrap_or(OrdinaryBatchOutcome {
                ok: false,
                body_json: None,
                error: Some("Missing batch outcome".to_owned()),
            })
        })
        .collect())
}

pub fn fenced_dr_encrypt(
    session_handle: u64,
    account_epoch: u64,
    dr_session_json: &str,
    plaintext: &str,
    message_type: &str,
    file_name: Option<String>,
    file_data: Option<String>,
) -> Result<DrEncryptOutcome, E2eeError> {
    ensure_fence_alive(session_handle, account_epoch)?;
    let out = dr_encrypt(dr_session_json, plaintext, message_type, file_name, file_data)?;
    ensure_fence_alive(session_handle, account_epoch)?;
    Ok(out)
}

pub fn fenced_dr_decrypt_metadata(
    session_handle: u64,
    account_epoch: u64,
    dr_session_json: &str,
    header_b64: &str,
    ciphertext: &[u8],
) -> Result<DrDecryptOutcome, E2eeError> {
    ensure_fence_alive(session_handle, account_epoch)?;
    let out = dr_decrypt_metadata(dr_session_json, header_b64, ciphertext)?;
    ensure_fence_alive(session_handle, account_epoch)?;
    Ok(out)
}

pub fn has_secret_seeds(session_handle: u64, account_epoch: u64) -> bool {
    let Ok(guard) = registry().lock() else {
        return false;
    };
    let Some(s) = guard.sessions.get(&session_handle) else {
        return false;
    };
    s.account_epoch == account_epoch
        && guard.current_epochs.get(&s.user_id).copied() == Some(account_epoch)
        && s.secret_static_seed.is_some()
        && s.secret_identity_seed.is_some()
}

/// Attempts to decrypt an Ordinary E2EE notification preview using the active
/// in-memory keyring for `user_id`. Returns `None` if no active session/key
/// exists or decryption fails. Never used for Double Ratchet secret chats.
pub fn try_decrypt_ordinary_preview_for_account(
    user_id: i64,
    packet: &str,
    chat_id: Option<i64>,
    from_user: Option<i64>,
    sender_ed: Option<&str>,
    is_ru: bool,
) -> Option<String> {
    if user_id <= 0 || packet.trim().is_empty() {
        return None;
    }
    let keyring: HashMap<String, OrdinarySecretKeys> = {
        let guard = registry().lock().ok()?;
        let current_epoch = guard.current_epochs.get(&user_id).copied()?;
        let session = guard.sessions.values().find(|s| {
            s.user_id == user_id
                && s.account_epoch == current_epoch
                && !s.keyring_meta.is_empty()
        })?;
        session.keyring_meta.clone()
    };

    let content = decrypt_ordinary_preview_for_recipient(
        &keyring,
        packet,
        chat_id,
        from_user,
        sender_ed,
    )
    .ok()?;

    let raw_text = content
        .get("text")
        .and_then(|v| v.as_str())
        .or_else(|| content.get("caption").and_then(|v| v.as_str()))
        .map(|s| s.split("\n\u{2063}nios-interactive-v1:").next().unwrap_or(s).trim())
        .filter(|s| !s.is_empty());

    if let Some(text) = raw_text {
        let chars: Vec<char> = text.chars().collect();
        if chars.len() > 160 {
            let truncated: String = chars[..160].iter().collect();
            return Some(format!("{truncated}…"));
        }
        return Some(text.to_owned());
    }

    if content.get("sticker_id").is_some() || content.get("sticker").is_some() {
        return Some(if is_ru { "Стикер" } else { "Sticker" }.to_owned());
    }
    if content.get("upload_id").is_some()
        || content.get("attachment").is_some()
        || content.get("media").is_some()
        || content.get("file_name").is_some()
    {
        return Some(
            if is_ru {
                "Отправлен медиафайл"
            } else {
                "Sent a media file"
            }
            .to_owned(),
        );
    }
    None
}

#[cfg(test)]
mod tests {
    use base64::engine::general_purpose::STANDARD as BASE64;
    use base64::Engine;

    use super::*;
    use crate::e2ee::ordinary::derive_public_identity;

    #[test]
    fn logout_fence_isolates_concurrent_operations_across_accounts() {
        let uid_a = 900_001;
        let uid_b = 900_002;
        let _ = revoke_account(uid_a);
        let _ = revoke_account(uid_b);

        let keys_a = OrdinarySecretKeys {
            user_id: uid_a,
            epoch: "ep-a".to_owned(),
            dh_seed: BASE64.encode([0x21u8; 32]),
            ed_seed: BASE64.encode([0x22u8; 32]),
        };
        let keys_b = OrdinarySecretKeys {
            user_id: uid_b,
            epoch: "ep-b".to_owned(),
            dh_seed: BASE64.encode([0x31u8; 32]),
            ed_seed: BASE64.encode([0x32u8; 32]),
        };
        let pub_b = derive_public_identity(&keys_b).unwrap();

        let opened_a = open_account_session(
            uid_a,
            vec![keys_a.clone()],
            Some("ep-a".to_owned()),
            Some([0x41u8; 32]),
            Some([0x42u8; 32]),
        )
        .unwrap();
        let opened_b = open_account_session(
            uid_b,
            vec![keys_b.clone()],
            Some("ep-b".to_owned()),
            Some([0x51u8; 32]),
            Some([0x52u8; 32]),
        )
        .unwrap();

        assert!(is_session_active(opened_a.session_handle, opened_a.account_epoch));
        assert!(has_secret_seeds(opened_a.session_handle, opened_a.account_epoch));

        // Concurrent threads hammer encrypt under session A while account A logs out cleanly,
        // without affecting account B!
        let handle_a = opened_a.session_handle;
        let epoch_a = opened_a.account_epoch;
        let peer_clone = pub_b.clone();
        let worker = std::thread::spawn(move || {
            let mut ok_count = 0usize;
            let mut revoked_count = 0usize;
            for _ in 0..40 {
                match fenced_ordinary_encrypt(
                    handle_a,
                    epoch_a,
                    &peer_clone,
                    11,
                    r#"{"text":"hi"}"#,
                    None,
                    None,
                ) {
                    Ok(_) => ok_count += 1,
                    Err(E2eeError::SessionRevoked) => revoked_count += 1,
                    Err(other) => panic!("Unexpected error: {other}"),
                }
            }
            (ok_count, revoked_count)
        });

        std::thread::yield_now();
        let purged = revoke_account(uid_a);
        assert_eq!(purged, 1);

        let (_ok_count, _revoked_count) = worker.join().unwrap();
        assert!(!is_session_active(handle_a, epoch_a));
        assert!(!has_secret_seeds(handle_a, epoch_a));
        assert_eq!(
            fenced_ordinary_encrypt(
                handle_a,
                epoch_a,
                &pub_b,
                11,
                r#"{"text":"late"}"#,
                None,
                None,
            ),
            Err(E2eeError::SessionRevoked)
        );

        // Account B stays completely untouched and operational!
        assert!(is_session_active(opened_b.session_handle, opened_b.account_epoch));
        assert!(fenced_ordinary_seal_draft(opened_b.session_handle, opened_b.account_epoch, 7, "ok").is_ok());

        // Re-opening A gets strictly greater epoch and old epoch stays rejected forever.
        let reopened_a = open_account_session(
            uid_a,
            vec![keys_a],
            Some("ep-a".to_owned()),
            None,
            None,
        )
        .unwrap();
        assert!(reopened_a.account_epoch > opened_a.account_epoch);
        assert!(!is_session_active(opened_a.session_handle, opened_a.account_epoch));
        let _ = revoke_account(uid_a);
        let _ = revoke_account(uid_b);
    }
}
