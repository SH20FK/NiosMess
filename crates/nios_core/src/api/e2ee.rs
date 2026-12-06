use std::fmt;

use crate::e2ee::{
    double_ratchet::{
        complete_handshake, dr_decrypt_metadata, dr_encrypt, initiate_session, respond_session,
        secret_safety_number, visual_words, DrDecryptOutcome, DrEncryptOutcome, DrSessionState,
        DrVisualWord,
    },
    ordinary::{
        backup_keys, decrypt_ordinary_batch, decrypt_ordinary_message,
        derive_public_identity, encrypt_ordinary_message, identity_fingerprint, open_draft,
        pair_keys, recovery_bytes, recovery_code, restore_keys, seal_draft, sign_text, unpair_keys,
        verify_text, OrdinaryBatchOutcome, OrdinaryDecryptJob, OrdinaryPublicIdentity,
        OrdinarySecretKeys,
    },
    primitives::random_32,
    session_fence::{
        fenced_dr_decrypt_metadata, fenced_dr_encrypt, fenced_ordinary_decrypt_batch,
        fenced_ordinary_encrypt, fenced_ordinary_open_draft, fenced_ordinary_seal_draft,
        has_secret_seeds, is_session_active, open_account_session, revoke_account,
        revoke_session_handle, update_session_keyring, OpenedAccountSession,
    },
    E2eeError,
};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ApiE2eeErrorCode {
    InvalidFormat,
    InvalidKey,
    AuthenticationFailed,
    InvalidRecipients,
    KeyUnavailable,
    TooManySkippedMessages,
    SessionRevoked,
    Crypto,
}

#[derive(Debug, Clone)]
pub struct ApiE2eeError {
    pub code: ApiE2eeErrorCode,
    pub message: String,
}

impl From<E2eeError> for ApiE2eeError {
    fn from(err: E2eeError) -> Self {
        let code = match err {
            E2eeError::InvalidFormat(_) => ApiE2eeErrorCode::InvalidFormat,
            E2eeError::InvalidKey(_) => ApiE2eeErrorCode::InvalidKey,
            E2eeError::AuthenticationFailed => ApiE2eeErrorCode::AuthenticationFailed,
            E2eeError::InvalidRecipients => ApiE2eeErrorCode::InvalidRecipients,
            E2eeError::KeyUnavailable => ApiE2eeErrorCode::KeyUnavailable,
            E2eeError::TooManySkippedMessages => ApiE2eeErrorCode::TooManySkippedMessages,
            E2eeError::SessionRevoked => ApiE2eeErrorCode::SessionRevoked,
            E2eeError::Crypto(_) => ApiE2eeErrorCode::Crypto,
        };
        Self {
            code,
            message: err.to_string(),
        }
    }
}

impl fmt::Display for ApiE2eeError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}", self.message)
    }
}

impl std::error::Error for ApiE2eeError {}

#[derive(Debug, Clone)]
pub struct ApiOrdinaryPublicIdentity {
    pub user_id: i64,
    pub epoch: String,
    pub dh: String,
    pub ed: String,
}

impl From<OrdinaryPublicIdentity> for ApiOrdinaryPublicIdentity {
    fn from(v: OrdinaryPublicIdentity) -> Self {
        Self {
            user_id: v.user_id,
            epoch: v.epoch,
            dh: v.dh,
            ed: v.ed,
        }
    }
}

impl From<ApiOrdinaryPublicIdentity> for OrdinaryPublicIdentity {
    fn from(v: ApiOrdinaryPublicIdentity) -> Self {
        Self {
            user_id: v.user_id,
            epoch: v.epoch,
            dh: v.dh,
            ed: v.ed,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiOrdinarySecretKeys {
    pub user_id: i64,
    pub epoch: String,
    pub dh_seed: String,
    pub ed_seed: String,
}

impl From<OrdinarySecretKeys> for ApiOrdinarySecretKeys {
    fn from(v: OrdinarySecretKeys) -> Self {
        Self {
            user_id: v.user_id,
            epoch: v.epoch.clone(),
            dh_seed: v.dh_seed.clone(),
            ed_seed: v.ed_seed.clone(),
        }
    }
}

impl From<ApiOrdinarySecretKeys> for OrdinarySecretKeys {
    fn from(v: ApiOrdinarySecretKeys) -> Self {
        Self {
            user_id: v.user_id,
            epoch: v.epoch,
            dh_seed: v.dh_seed,
            ed_seed: v.ed_seed,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiOrdinaryDecryptJob {
    pub own: ApiOrdinarySecretKeys,
    pub sender: ApiOrdinaryPublicIdentity,
    pub packet: String,
    pub chat: i64,
    pub from_user: i64,
    pub reply: Option<i64>,
    pub edit: Option<i64>,
    pub skip_ed_verify: bool,
}

#[derive(Debug, Clone)]
pub struct ApiFencedOrdinaryDecryptItem {
    pub own_epoch: String,
    pub sender: ApiOrdinaryPublicIdentity,
    pub packet: String,
    pub chat: i64,
    pub from_user: i64,
    pub reply: Option<i64>,
    pub edit: Option<i64>,
    pub skip_ed_verify: bool,
}

#[derive(Debug, Clone)]
pub struct ApiOrdinaryBatchOutcome {
    pub ok: bool,
    pub body_json: Option<String>,
    pub error: Option<String>,
}

impl From<OrdinaryBatchOutcome> for ApiOrdinaryBatchOutcome {
    fn from(v: OrdinaryBatchOutcome) -> Self {
        Self {
            ok: v.ok,
            body_json: v.body_json,
            error: v.error,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiDrEncryptOutcome {
    pub session_json: String,
    pub header_b64: String,
    pub ciphertext: Vec<u8>,
}

impl From<DrEncryptOutcome> for ApiDrEncryptOutcome {
    fn from(v: DrEncryptOutcome) -> Self {
        Self {
            session_json: v.session_json,
            header_b64: v.header_b64,
            ciphertext: v.ciphertext,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiDrDecryptOutcome {
    pub found: bool,
    pub session_json: String,
    pub msg_type: Option<String>,
    pub content: Option<String>,
    pub file_name: Option<String>,
    pub file_data: Option<String>,
}

impl From<DrDecryptOutcome> for ApiDrDecryptOutcome {
    fn from(v: DrDecryptOutcome) -> Self {
        Self {
            found: v.found,
            session_json: v.session_json,
            msg_type: v.msg_type,
            content: v.content,
            file_name: v.file_name,
            file_data: v.file_data,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiDrVisualWord {
    pub word: String,
    pub color: String,
}

impl From<DrVisualWord> for ApiDrVisualWord {
    fn from(v: DrVisualWord) -> Self {
        Self {
            word: v.word,
            color: v.color,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiOpenedAccountSession {
    pub session_handle: u64,
    pub account_epoch: u64,
}

impl From<OpenedAccountSession> for ApiOpenedAccountSession {
    fn from(v: OpenedAccountSession) -> Self {
        Self {
            session_handle: v.session_handle,
            account_epoch: v.account_epoch,
        }
    }
}

fn to_arr32(bytes: &[u8], label: &str) -> Result<[u8; 32], ApiE2eeError> {
    if bytes.len() != 32 {
        return Err(ApiE2eeError {
            code: ApiE2eeErrorCode::InvalidKey,
            message: format!("{label} must be 32 bytes (got {})", bytes.len()),
        });
    }
    let mut out = [0u8; 32];
    out.copy_from_slice(bytes);
    Ok(out)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_random_32() -> Result<Vec<u8>, ApiE2eeError> {
    let raw = random_32().map_err(ApiE2eeError::from)?;
    Ok(raw.to_vec())
}

// ---------------------------------------------------------------------------
// Account Session Fence API
// ---------------------------------------------------------------------------

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_open_session(
    user_id: i64,
    ordinary_keyring: Vec<ApiOrdinarySecretKeys>,
    active_epoch: Option<String>,
    secret_static_seed: Option<Vec<u8>>,
    secret_identity_seed: Option<Vec<u8>>,
) -> Result<ApiOpenedAccountSession, ApiE2eeError> {
    let keyring: Vec<OrdinarySecretKeys> = ordinary_keyring.into_iter().map(Into::into).collect();
    let static_arr = secret_static_seed
        .as_deref()
        .map(|b| to_arr32(b, "secret_static_seed"))
        .transpose()?;
    let id_arr = secret_identity_seed
        .as_deref()
        .map(|b| to_arr32(b, "secret_identity_seed"))
        .transpose()?;
    open_account_session(user_id, keyring, active_epoch, static_arr, id_arr)
        .map(Into::into)
        .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_update_session_keyring(
    session_handle: u64,
    account_epoch: u64,
    ordinary_keyring: Vec<ApiOrdinarySecretKeys>,
    active_epoch: Option<String>,
) -> Result<(), ApiE2eeError> {
    let keyring: Vec<OrdinarySecretKeys> = ordinary_keyring.into_iter().map(Into::into).collect();
    update_session_keyring(session_handle, account_epoch, keyring, active_epoch)
        .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_revoke_account(user_id: i64) -> u32 {
    revoke_account(user_id).min(u32::MAX as usize) as u32
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_revoke_session_handle(session_handle: u64) -> bool {
    revoke_session_handle(session_handle)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_is_session_active(session_handle: u64, account_epoch: u64) -> bool {
    is_session_active(session_handle, account_epoch)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_has_secret_seeds(session_handle: u64, account_epoch: u64) -> bool {
    has_secret_seeds(session_handle, account_epoch)
}

// ---------------------------------------------------------------------------
// Ordinary E2EE Stateless API
// ---------------------------------------------------------------------------

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_public_keys(
    secret: ApiOrdinarySecretKeys,
) -> Result<ApiOrdinaryPublicIdentity, ApiE2eeError> {
    let secret: OrdinarySecretKeys = secret.into();
    derive_public_identity(&secret)
        .map(Into::into)
        .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_sign(ed_seed_b64: String, text: String) -> Result<String, ApiE2eeError> {
    sign_text(&ed_seed_b64, &text).map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_verify(
    text: String,
    signature_b64: String,
    public_ed_b64: String,
) -> bool {
    verify_text(&text, &signature_b64, &public_ed_b64)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_recovery_code(key: Vec<u8>) -> Result<String, ApiE2eeError> {
    recovery_code(&key).map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_recovery_bytes(code: String) -> Result<Vec<u8>, ApiE2eeError> {
    recovery_bytes(&code)
        .map(|z| z.to_vec())
        .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_seal_draft(
    keys: ApiOrdinarySecretKeys,
    chat_id: i64,
    text: String,
) -> Result<String, ApiE2eeError> {
    let keys: OrdinarySecretKeys = keys.into();
    seal_draft(&keys, chat_id, &text).map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_open_draft(
    keys: ApiOrdinarySecretKeys,
    chat_id: i64,
    packet: String,
) -> Result<String, ApiE2eeError> {
    let keys: OrdinarySecretKeys = keys.into();
    open_draft(&keys, chat_id, &packet).map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_backup(
    keys: ApiOrdinarySecretKeys,
    secret: Vec<u8>,
) -> Result<String, ApiE2eeError> {
    let keys: OrdinarySecretKeys = keys.into();
    backup_keys(&keys, &secret).map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_restore(
    identity: ApiOrdinaryPublicIdentity,
    encrypted: String,
    code: String,
) -> Result<ApiOrdinarySecretKeys, ApiE2eeError> {
    let identity: OrdinaryPublicIdentity = identity.into();
    restore_keys(&identity, &encrypted, &code)
        .map(Into::into)
        .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_encrypt(
    sender: ApiOrdinarySecretKeys,
    peer: ApiOrdinaryPublicIdentity,
    chat: i64,
    content_json: String,
    message_id_override: Option<String>,
    reply: Option<i64>,
    edit: Option<i64>,
) -> Result<String, ApiE2eeError> {
    let sender: OrdinarySecretKeys = sender.into();
    let peer: OrdinaryPublicIdentity = peer.into();
    encrypt_ordinary_message(
        &sender,
        &peer,
        chat,
        &content_json,
        message_id_override,
        reply,
        edit,
    )
    .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_decrypt(
    own: ApiOrdinarySecretKeys,
    sender: ApiOrdinaryPublicIdentity,
    packet: String,
    chat: i64,
    from_user: i64,
    reply: Option<i64>,
    edit: Option<i64>,
    skip_ed_verify: bool,
) -> Result<String, ApiE2eeError> {
    let own: OrdinarySecretKeys = own.into();
    let sender: OrdinaryPublicIdentity = sender.into();
    decrypt_ordinary_message(
        &own,
        &sender,
        &packet,
        chat,
        from_user,
        reply,
        edit,
        skip_ed_verify,
    )
    .map_err(ApiE2eeError::from)
}

pub async fn e2ee_ordinary_decrypt_batch(
    jobs: Vec<ApiOrdinaryDecryptJob>,
) -> Vec<ApiOrdinaryBatchOutcome> {
    let rust_jobs: Vec<OrdinaryDecryptJob> = jobs
        .into_iter()
        .map(|j| OrdinaryDecryptJob {
            own: j.own.into(),
            sender: j.sender.into(),
            packet: j.packet,
            chat: j.chat,
            from: j.from_user,
            reply: j.reply,
            edit: j.edit,
            skip_ed_verify: j.skip_ed_verify,
        })
        .collect();
    decrypt_ordinary_batch(rust_jobs)
        .await
        .into_iter()
        .map(Into::into)
        .collect()
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_pair(
    own: ApiOrdinarySecretKeys,
    recovery_key: Vec<u8>,
    target_pub_b64: String,
    request_id: String,
    pairing_secret: Vec<u8>,
    domain: String,
    old_keys_json: Option<String>,
) -> Result<String, ApiE2eeError> {
    let own: OrdinarySecretKeys = own.into();
    pair_keys(
        &own,
        &recovery_key,
        &target_pub_b64,
        &request_id,
        &pairing_secret,
        &domain,
        old_keys_json.as_deref(),
    )
    .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_unpair(
    device_dh_seed: Vec<u8>,
    user_id: i64,
    request_id: String,
    encoded: String,
    pairing_secret: Vec<u8>,
    domain: String,
) -> Result<String, ApiE2eeError> {
    let seed = to_arr32(&device_dh_seed, "device_dh_seed")?;
    unpair_keys(
        &seed,
        user_id,
        &request_id,
        &encoded,
        &pairing_secret,
        &domain,
    )
    .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_ordinary_fingerprint(
    identity: ApiOrdinaryPublicIdentity,
) -> Result<String, ApiE2eeError> {
    let identity: OrdinaryPublicIdentity = identity.into();
    identity_fingerprint(&identity).map_err(ApiE2eeError::from)
}

// ---------------------------------------------------------------------------
// Ordinary E2EE Fenced API
// ---------------------------------------------------------------------------

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_fenced_ordinary_encrypt(
    session_handle: u64,
    account_epoch: u64,
    peer: ApiOrdinaryPublicIdentity,
    chat: i64,
    content_json: String,
    reply: Option<i64>,
    edit: Option<i64>,
) -> Result<String, ApiE2eeError> {
    let peer: OrdinaryPublicIdentity = peer.into();
    fenced_ordinary_encrypt(
        session_handle,
        account_epoch,
        &peer,
        chat,
        &content_json,
        reply,
        edit,
    )
    .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_fenced_ordinary_seal_draft(
    session_handle: u64,
    account_epoch: u64,
    chat_id: i64,
    text: String,
) -> Result<String, ApiE2eeError> {
    fenced_ordinary_seal_draft(session_handle, account_epoch, chat_id, &text)
        .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_fenced_ordinary_open_draft(
    session_handle: u64,
    account_epoch: u64,
    epoch: String,
    chat_id: i64,
    packet: String,
) -> Result<String, ApiE2eeError> {
    fenced_ordinary_open_draft(session_handle, account_epoch, &epoch, chat_id, &packet)
        .map_err(ApiE2eeError::from)
}

pub async fn e2ee_fenced_ordinary_decrypt_batch(
    session_handle: u64,
    account_epoch: u64,
    items: Vec<ApiFencedOrdinaryDecryptItem>,
) -> Result<Vec<ApiOrdinaryBatchOutcome>, ApiE2eeError> {
    let mapped = items
        .into_iter()
        .map(|i| {
            (
                i.own_epoch,
                i.sender.into(),
                i.packet,
                i.chat,
                i.from_user,
                i.reply,
                i.edit,
                i.skip_ed_verify,
            )
        })
        .collect();
    fenced_ordinary_decrypt_batch(session_handle, account_epoch, mapped)
        .await
        .map(|list| list.into_iter().map(Into::into).collect())
        .map_err(ApiE2eeError::from)
}

// ---------------------------------------------------------------------------
// Double Ratchet & Secret Chat API
// ---------------------------------------------------------------------------

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_dr_initiate_session(
    our_static_seed: Vec<u8>,
    their_static_public: Vec<u8>,
    peer_static_ed_b64: String,
) -> Result<String, ApiE2eeError> {
    let our = to_arr32(&our_static_seed, "our_static_seed")?;
    let their = to_arr32(&their_static_public, "their_static_public")?;
    let state = initiate_session(&our, &their, &peer_static_ed_b64).map_err(ApiE2eeError::from)?;
    serde_json::to_string(&state).map_err(|e| ApiE2eeError {
        code: ApiE2eeErrorCode::InvalidFormat,
        message: e.to_string(),
    })
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_dr_respond_session(
    our_static_seed: Vec<u8>,
    their_static_public: Vec<u8>,
    their_ephemeral_public: Vec<u8>,
    peer_static_ed_b64: String,
) -> Result<String, ApiE2eeError> {
    let our = to_arr32(&our_static_seed, "our_static_seed")?;
    let their_s = to_arr32(&their_static_public, "their_static_public")?;
    let their_e = to_arr32(&their_ephemeral_public, "their_ephemeral_public")?;
    let state =
        respond_session(&our, &their_s, &their_e, &peer_static_ed_b64).map_err(ApiE2eeError::from)?;
    serde_json::to_string(&state).map_err(|e| ApiE2eeError {
        code: ApiE2eeErrorCode::InvalidFormat,
        message: e.to_string(),
    })
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_dr_complete_handshake(
    pending_session_json: String,
    their_ephemeral_public: Vec<u8>,
    peer_static_ed_b64: String,
) -> Result<String, ApiE2eeError> {
    let pending: DrSessionState =
        serde_json::from_str(&pending_session_json).map_err(|e| ApiE2eeError {
            code: ApiE2eeErrorCode::InvalidFormat,
            message: format!("Invalid DR pending session JSON: {e}"),
        })?;
    let their_e = to_arr32(&their_ephemeral_public, "their_ephemeral_public")?;
    let state =
        complete_handshake(&pending, &their_e, &peer_static_ed_b64).map_err(ApiE2eeError::from)?;
    serde_json::to_string(&state).map_err(|e| ApiE2eeError {
        code: ApiE2eeErrorCode::InvalidFormat,
        message: e.to_string(),
    })
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_dr_encrypt(
    session_json: String,
    plaintext: String,
    message_type: String,
    file_name: Option<String>,
    file_data: Option<String>,
) -> Result<ApiDrEncryptOutcome, ApiE2eeError> {
    dr_encrypt(
        &session_json,
        &plaintext,
        &message_type,
        file_name,
        file_data,
    )
    .map(Into::into)
    .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_dr_decrypt_metadata(
    session_json: String,
    header_b64: String,
    ciphertext: Vec<u8>,
) -> Result<ApiDrDecryptOutcome, ApiE2eeError> {
    dr_decrypt_metadata(&session_json, &header_b64, &ciphertext)
        .map(Into::into)
        .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_fenced_dr_encrypt(
    session_handle: u64,
    account_epoch: u64,
    session_json: String,
    plaintext: String,
    message_type: String,
    file_name: Option<String>,
    file_data: Option<String>,
) -> Result<ApiDrEncryptOutcome, ApiE2eeError> {
    fenced_dr_encrypt(
        session_handle,
        account_epoch,
        &session_json,
        &plaintext,
        &message_type,
        file_name,
        file_data,
    )
    .map(Into::into)
    .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_fenced_dr_decrypt_metadata(
    session_handle: u64,
    account_epoch: u64,
    session_json: String,
    header_b64: String,
    ciphertext: Vec<u8>,
) -> Result<ApiDrDecryptOutcome, ApiE2eeError> {
    fenced_dr_decrypt_metadata(
        session_handle,
        account_epoch,
        &session_json,
        &header_b64,
        &ciphertext,
    )
    .map(Into::into)
    .map_err(ApiE2eeError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_dr_visual_words(key_val: Vec<u8>) -> Vec<ApiDrVisualWord> {
    visual_words(&key_val).into_iter().map(Into::into).collect()
}

#[flutter_rust_bridge::frb(sync)]
pub fn e2ee_secret_safety_number(
    own_dh_pub_b64: String,
    own_ed_pub_b64: String,
    peer_dh_pub_b64: String,
    peer_ed_pub_b64: String,
) -> String {
    secret_safety_number(
        &own_dh_pub_b64,
        &own_ed_pub_b64,
        &peer_dh_pub_b64,
        &peer_ed_pub_b64,
    )
}
