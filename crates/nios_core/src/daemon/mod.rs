//! Process-wide native background daemon singleton for `nios_core`.
//!
//! On Android, `NiosBackgroundDaemonService` (`dataSync`) and
//! `NiosFirebaseMessagingService` load ONLY `libnios_core.so` via JNI (zero
//! Dart VM boot in background, keeping RSS minimal). When the user opens the
//! Flutter UI, `MainActivity` / `BackgroundService` attaches to this exact same
//! in-process singleton via FRB (`daemon_attach_ui`) and drains queued push /
//! sync events without a cold re-bootstrap.

#[cfg(target_os = "android")]
#[allow(unsafe_code)]
pub mod android_jni;

use std::collections::{HashSet, VecDeque};
use std::sync::{Mutex, OnceLock};

use serde::{Deserialize, Serialize};
use serde_json::Value;
use thiserror::Error;

const MAX_PENDING_EVENTS: usize = 256;
const MAX_SEEN_DEDUP_KEYS: usize = 512;

#[derive(Debug, Error, Clone, PartialEq, Eq)]
pub enum DaemonError {
    #[error("Invalid daemon payload: {0}")]
    InvalidPayload(String),
    #[error("Daemon state lock poisoned")]
    LockPoisoned,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct DaemonPushEvent {
    pub event_type: String,
    pub chat_id: Option<i64>,
    pub message_id: Option<i64>,
    pub room_id: Option<String>,
    pub is_secret: bool,
    pub payload_json: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct DaemonNotificationDecision {
    pub show: bool,
    pub channel_id: String,
    pub notification_id: i32,
    pub title: String,
    pub body: String,
    pub route: String,
    pub is_call: bool,
    pub is_secret: bool,
    pub suppressed_reason: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct DaemonStatus {
    pub running: bool,
    pub authenticated: bool,
    pub user_id: i64,
    pub account_epoch: u64,
    pub wake_lock: bool,
    pub ui_attached: bool,
    pub pending_events_count: u32,
    pub locale: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct DaemonSyncSnapshot {
    pub status: DaemonStatus,
    pub pending_events: Vec<DaemonPushEvent>,
}

struct DaemonState {
    running: bool,
    authenticated: bool,
    user_id: i64,
    account_epoch: u64,
    wake_lock: bool,
    ui_attached: bool,
    locale: String,
    pending_events: VecDeque<DaemonPushEvent>,
    seen_order: VecDeque<String>,
    seen_set: HashSet<String>,
}

impl Default for DaemonState {
    fn default() -> Self {
        Self {
            running: false,
            authenticated: false,
            user_id: 0,
            account_epoch: 0,
            wake_lock: false,
            ui_attached: false,
            locale: "ru".to_owned(),
            pending_events: VecDeque::new(),
            seen_order: VecDeque::new(),
            seen_set: HashSet::new(),
        }
    }
}

impl DaemonState {
    fn snapshot_status(&self) -> DaemonStatus {
        DaemonStatus {
            running: self.running,
            authenticated: self.authenticated,
            user_id: self.user_id,
            account_epoch: self.account_epoch,
            wake_lock: self.wake_lock,
            ui_attached: self.ui_attached,
            pending_events_count: self.pending_events.len().min(u32::MAX as usize) as u32,
            locale: self.locale.clone(),
        }
    }

    fn clear_session_data(&mut self) {
        self.pending_events.clear();
        self.seen_order.clear();
        self.seen_set.clear();
    }

    fn record_seen(&mut self, key: String) -> bool {
        if !self.seen_set.insert(key.clone()) {
            return false;
        }
        self.seen_order.push_back(key);
        while self.seen_order.len() > MAX_SEEN_DEDUP_KEYS {
            if let Some(evicted) = self.seen_order.pop_front() {
                self.seen_set.remove(&evicted);
            }
        }
        true
    }

    fn enqueue_event(&mut self, ev: DaemonPushEvent) {
        while self.pending_events.len() >= MAX_PENDING_EVENTS {
            self.pending_events.pop_front();
        }
        self.pending_events.push_back(ev);
    }
}

fn daemon_lock() -> &'static Mutex<DaemonState> {
    static STATE: OnceLock<Mutex<DaemonState>> = OnceLock::new();
    STATE.get_or_init(|| Mutex::new(DaemonState::default()))
}

pub fn daemon_configure_account(
    user_id: i64,
    authenticated: bool,
    locale: Option<String>,
) -> Result<DaemonStatus, DaemonError> {
    let mut guard = daemon_lock().lock().map_err(|_| DaemonError::LockPoisoned)?;
    if let Some(loc) = locale {
        let trimmed = loc.trim();
        if !trimmed.is_empty() {
            guard.locale = if trimmed.to_ascii_lowercase().starts_with("ru") {
                "ru".to_owned()
            } else {
                "en".to_owned()
            };
        }
    }

    let prev_user = guard.user_id;
    if !authenticated || user_id <= 0 {
        guard.authenticated = false;
        guard.running = false;
        guard.wake_lock = false;
        guard.user_id = 0;
        guard.account_epoch = guard.account_epoch.saturating_add(1);
        guard.clear_session_data();
        let status = guard.snapshot_status();
        drop(guard);
        if prev_user > 0 {
            let _ = crate::e2ee::session_fence::revoke_account(prev_user);
        }
        return Ok(status);
    }

    if prev_user != user_id {
        guard.account_epoch = guard.account_epoch.saturating_add(1);
        guard.clear_session_data();
        if prev_user > 0 {
            let _ = crate::e2ee::session_fence::revoke_account(prev_user);
        }
    }
    guard.user_id = user_id;
    guard.authenticated = true;
    Ok(guard.snapshot_status())
}

pub fn daemon_start(wake_lock: bool) -> Result<DaemonStatus, DaemonError> {
    let mut guard = daemon_lock().lock().map_err(|_| DaemonError::LockPoisoned)?;
    guard.running = true;
    guard.wake_lock = wake_lock;
    Ok(guard.snapshot_status())
}

pub fn daemon_update(wake_lock: bool) -> Result<DaemonStatus, DaemonError> {
    let mut guard = daemon_lock().lock().map_err(|_| DaemonError::LockPoisoned)?;
    if guard.running {
        guard.wake_lock = wake_lock;
    }
    Ok(guard.snapshot_status())
}

pub fn daemon_stop() -> Result<DaemonStatus, DaemonError> {
    let mut guard = daemon_lock().lock().map_err(|_| DaemonError::LockPoisoned)?;
    guard.running = false;
    guard.wake_lock = false;
    Ok(guard.snapshot_status())
}

pub fn daemon_is_running() -> bool {
    daemon_lock()
        .lock()
        .map(|g| g.running)
        .unwrap_or(false)
}

pub fn daemon_status() -> Result<DaemonStatus, DaemonError> {
    let guard = daemon_lock().lock().map_err(|_| DaemonError::LockPoisoned)?;
    Ok(guard.snapshot_status())
}

pub fn daemon_attach_ui() -> Result<DaemonSyncSnapshot, DaemonError> {
    let mut guard = daemon_lock().lock().map_err(|_| DaemonError::LockPoisoned)?;
    guard.ui_attached = true;
    let pending_events: Vec<DaemonPushEvent> = guard.pending_events.drain(..).collect();
    let status = guard.snapshot_status();
    Ok(DaemonSyncSnapshot {
        status,
        pending_events,
    })
}

pub fn daemon_detach_ui() -> Result<DaemonStatus, DaemonError> {
    let mut guard = daemon_lock().lock().map_err(|_| DaemonError::LockPoisoned)?;
    guard.ui_attached = false;
    Ok(guard.snapshot_status())
}

fn stable_chat_notification_id(chat_id: i64) -> i32 {
    (0x4000_0000_i64 | (chat_id & 0x3FFF_FFFF_i64)) as i32
}

fn stable_call_notification_id(room_id: &str) -> i32 {
    let hash = blake3::hash(format!("call:{room_id}").as_bytes());
    let b = hash.as_bytes();
    let raw = u32::from_be_bytes([b[0], b[1], b[2], b[3]]) & 0x3FFF_FFFF;
    (0x2000_0000_u32 | raw) as i32
}

fn json_i64(map: &serde_json::Map<String, Value>, keys: &[&str]) -> Option<i64> {
    for k in keys {
        if let Some(v) = map.get(*k) {
            if let Some(n) = v.as_i64() {
                return Some(n);
            }
            if let Some(s) = v.as_str() {
                if let Ok(n) = s.trim().parse::<i64>() {
                    return Some(n);
                }
            }
        }
    }
    None
}

fn json_str<'a>(map: &'a serde_json::Map<String, Value>, keys: &[&str]) -> Option<&'a str> {
    for k in keys {
        if let Some(s) = map.get(*k).and_then(Value::as_str) {
            let t = s.trim();
            if !t.is_empty() {
                return Some(t);
            }
        }
    }
    None
}

fn json_bool(map: &serde_json::Map<String, Value>, keys: &[&str]) -> bool {
    for k in keys {
        if let Some(v) = map.get(*k) {
            if let Some(b) = v.as_bool() {
                return b;
            }
            if let Some(s) = v.as_str() {
                let lower = s.trim().to_ascii_lowercase();
                if lower == "true" || lower == "1" {
                    return true;
                }
            }
        }
    }
    false
}

fn suppressed(reason: &str) -> DaemonNotificationDecision {
    suppressed_with_id(reason, 0)
}

fn suppressed_with_id(reason: &str, notification_id: i32) -> DaemonNotificationDecision {
    DaemonNotificationDecision {
        show: false,
        channel_id: String::new(),
        notification_id,
        title: String::new(),
        body: String::new(),
        route: String::new(),
        is_call: false,
        is_secret: false,
        suppressed_reason: Some(reason.to_owned()),
    }
}

/// Processes a data-only FCM push directly inside `libnios_core.so` without
/// booting the Dart VM. Enforces account fencing, deduplication, secret-chat
/// redaction, and queues the event for Flutter UI catch-up on next attach.
pub fn daemon_ingest_fcm_push(payload_json: &str) -> Result<DaemonNotificationDecision, DaemonError> {
    let val: Value = serde_json::from_str(payload_json)
        .map_err(|e| DaemonError::InvalidPayload(format!("Malformed FCM JSON: {e}")))?;
    let map = val
        .as_object()
        .ok_or_else(|| DaemonError::InvalidPayload("FCM payload must be JSON object".to_owned()))?;

    let mut guard = daemon_lock().lock().map_err(|_| DaemonError::LockPoisoned)?;

    // Account fence: if an authenticated user is configured and the push names
    // a different recipient account, drop it silently.
    if let Some(target_uid) = json_i64(map, &["target_user_id", "recipient_id", "account_id"]) {
        if guard.authenticated && guard.user_id > 0 && target_uid != guard.user_id {
            return Ok(suppressed("account_mismatch"));
        }
    }

    let event_type = json_str(map, &["type", "event_type", "action"])
        .unwrap_or("message")
        .to_ascii_lowercase();
    let chat_id = json_i64(map, &["chat_id", "chatId"]);
    let message_id = json_i64(map, &["message_id", "messageId", "event_id", "id"]);
    let room_id = json_str(map, &["room_id", "roomId", "call_id"]).map(ToOwned::to_owned);
    let is_call = event_type.contains("call") || room_id.is_some();
    let is_secret = event_type.contains("secret")
        || json_bool(map, &["is_secret", "isSecret", "secret"]);

    // Deduplicate repeated FCM deliveries.
    let dedup_key = if let Some(mid) = message_id {
        format!("{event_type}:m:{mid}")
    } else if let Some(ref rid) = room_id {
        format!("{event_type}:r:{rid}")
    } else if let Some(cid) = chat_id {
        format!("{event_type}:c:{cid}:{}", blake3::hash(payload_json.as_bytes()).to_hex())
    } else {
        format!("{event_type}:h:{}", blake3::hash(payload_json.as_bytes()).to_hex())
    };
    if !guard.record_seen(dedup_key) {
        return Ok(suppressed("duplicate"));
    }

    // Always queue for Flutter UI catch-up when UI is not attached.
    if !guard.ui_attached {
        guard.enqueue_event(DaemonPushEvent {
            event_type: event_type.clone(),
            chat_id,
            message_id,
            room_id: room_id.clone(),
            is_secret,
            payload_json: payload_json.to_owned(),
        });
    } else {
        return Ok(suppressed("ui_attached"));
    }

    // Call end / cancel or silent read receipts do not show a notification.
    if event_type == "read" || event_type == "chat_read" {
        let nid = chat_id
            .filter(|&cid| cid > 0)
            .map(stable_chat_notification_id)
            .unwrap_or(0);
        return Ok(suppressed_with_id("silent_control", nid));
    }
    if event_type == "call_ended" || event_type == "call_cancelled" {
        let nid = room_id
            .as_deref()
            .map(stable_call_notification_id)
            .unwrap_or(0);
        return Ok(suppressed_with_id("silent_control", nid));
    }

    let is_ru = guard.locale.starts_with("ru");
    let title = json_str(map, &["title", "sender_name", "senderName", "chat_name"])
        .map(ToOwned::to_owned)
        .unwrap_or_else(|| "NiosMess".to_owned());

    let (channel_id, notification_id, body, route) = if is_call {
        let rid = room_id.as_deref().unwrap_or("incoming");
        let call_body = json_str(map, &["body"]).map(ToOwned::to_owned).unwrap_or_else(|| {
            if is_ru {
                "Входящий звонок".to_owned()
            } else {
                "Incoming call".to_owned()
            }
        });
        (
            "niosmess_calls".to_owned(),
            stable_call_notification_id(rid),
            call_body,
            format!("/call?room_id={rid}"),
        )
    } else {
        let cid = chat_id.unwrap_or(0);
        let nid = if cid > 0 {
            stable_chat_notification_id(cid)
        } else {
            stable_call_notification_id(payload_json)
        };
        let msg_body = if is_secret {
            if is_ru {
                "Новое секретное сообщение".to_owned()
            } else {
                "New secret message".to_owned()
            }
        } else {
            let sender_id = json_i64(map, &["sender_id", "senderId", "from_user_id"]);
            let sender_ed = json_str(map, &["sender_ed", "senderEd"]);
            let e2ee_packet = json_str(map, &["e2ee_content", "e2eeContent", "packet"]);

            let decrypted_preview = if guard.authenticated && guard.user_id > 0 {
                e2ee_packet.and_then(|pkt| {
                    crate::e2ee::session_fence::try_decrypt_ordinary_preview_for_account(
                        guard.user_id,
                        pkt,
                        chat_id,
                        sender_id,
                        sender_ed,
                        is_ru,
                    )
                })
            } else {
                None
            };

            if let Some(preview) = decrypted_preview {
                preview
            } else {
                let raw_body = json_str(map, &["body", "preview", "text"]).unwrap_or("");
                let lower = raw_body.to_ascii_lowercase();
                if raw_body.is_empty()
                    || lower == "new secret message"
                    || lower == "encrypted message"
                    || lower == "new message"
                    || raw_body == "Зашифрованное сообщение"
                {
                    if is_ru {
                        "Новое сообщение".to_owned()
                    } else {
                        "New message".to_owned()
                    }
                } else if lower == "sent a media file" {
                    if is_ru {
                        "Отправлен медиафайл".to_owned()
                    } else {
                        "Sent a media file".to_owned()
                    }
                } else {
                    raw_body.to_owned()
                }
            }
        };
        let route = if cid > 0 {
            format!("/chat/{cid}")
        } else {
            "/main/chats".to_owned()
        };
        ("niosmess_messages".to_owned(), nid, msg_body, route)
    };

    Ok(DaemonNotificationDecision {
        show: true,
        channel_id,
        notification_id,
        title,
        body,
        route,
        is_call,
        is_secret,
        suppressed_reason: None,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn test_guard() -> std::sync::MutexGuard<'static, ()> {
        static TEST_LOCK: OnceLock<Mutex<()>> = OnceLock::new();
        TEST_LOCK
            .get_or_init(|| Mutex::new(()))
            .lock()
            .unwrap_or_else(|e| e.into_inner())
    }

    #[test]
    fn daemon_lifecycle_fcm_dedup_account_fence_and_ui_sync_work() {
        let _serial = test_guard();
        let _ = daemon_configure_account(0, false, Some("ru".to_owned())).unwrap();
        let st = daemon_configure_account(42, true, Some("ru".to_owned())).unwrap();
        assert!(st.authenticated);
        assert_eq!(st.user_id, 42);

        let st = daemon_start(true).unwrap();
        assert!(st.running);
        assert!(st.wake_lock);
        assert!(daemon_is_running());

        let _ = daemon_detach_ui().unwrap();

        // Account mismatch is rejected cleanly
        let wrong = daemon_ingest_fcm_push(
            r#"{"type":"message","target_user_id":999,"chat_id":10,"message_id":1,"title":"Bob","body":"hi"}"#,
        )
        .unwrap();
        assert!(!wrong.show);
        assert_eq!(wrong.suppressed_reason.as_deref(), Some("account_mismatch"));

        // Secret chat push redacts plaintext & queues for UI attach
        let secret = daemon_ingest_fcm_push(
            r#"{"type":"secret_message","target_user_id":42,"chat_id":77,"message_id":500,"title":"Alice","body":"SHOULD_NOT_SHOW"}"#,
        )
        .unwrap();
        assert!(secret.show);
        assert!(secret.is_secret);
        assert_eq!(secret.channel_id, "niosmess_messages");
        assert_eq!(secret.notification_id, stable_chat_notification_id(77));
        assert_eq!(secret.body, "Новое секретное сообщение");

        // Duplicate delivery is suppressed
        let dup = daemon_ingest_fcm_push(
            r#"{"type":"secret_message","target_user_id":42,"chat_id":77,"message_id":500,"title":"Alice","body":"SHOULD_NOT_SHOW"}"#,
        )
        .unwrap();
        assert!(!dup.show);
        assert_eq!(dup.suppressed_reason.as_deref(), Some("duplicate"));

        // Call push routes to niosmess_calls channel
        let call = daemon_ingest_fcm_push(
            r#"{"type":"incoming_call","target_user_id":42,"room_id":"room-abc","title":"Alice"}"#,
        )
        .unwrap();
        assert!(call.show);
        assert!(call.is_call);
        assert_eq!(call.channel_id, "niosmess_calls");
        assert_eq!(call.route, "/call?room_id=room-abc");

        // Attaching Flutter UI drains both queued events atomically
        let sync = daemon_attach_ui().unwrap();
        assert!(sync.status.ui_attached);
        assert_eq!(sync.pending_events.len(), 2);
        assert_eq!(sync.status.pending_events_count, 0);

        // While UI is attached, native FCM notification is suppressed
        let fg = daemon_ingest_fcm_push(
            r#"{"type":"message","target_user_id":42,"chat_id":77,"message_id":501,"title":"Alice","body":"hello"}"#,
        )
        .unwrap();
        assert!(!fg.show);
        assert_eq!(fg.suppressed_reason.as_deref(), Some("ui_attached"));

        // Logout stops daemon and clears session
        let after_logout = daemon_configure_account(0, false, None).unwrap();
        assert!(!after_logout.authenticated);
        assert!(!after_logout.running);
        assert!(!daemon_is_running());
    }

    #[test]
    fn ordinary_e2ee_notification_decrypts_while_secret_chat_stays_redacted() {
        let _serial = test_guard();
        use base64::engine::general_purpose::STANDARD as BASE64;
        use base64::Engine;
        use crate::e2ee::ordinary::{
            derive_public_identity, encrypt_ordinary_message, OrdinarySecretKeys,
        };
        use crate::e2ee::session_fence::{open_account_session, revoke_account};

        let sender_id = 701;
        let recipient_id = 702;
        let _ = revoke_account(recipient_id);
        let _ = daemon_configure_account(recipient_id, true, Some("ru".to_owned())).unwrap();
        let _ = daemon_detach_ui().unwrap();

        let sender_keys = OrdinarySecretKeys {
            user_id: sender_id,
            epoch: "ep-sender".to_owned(),
            dh_seed: BASE64.encode([0x41u8; 32]),
            ed_seed: BASE64.encode([0x42u8; 32]),
        };
        let recipient_keys = OrdinarySecretKeys {
            user_id: recipient_id,
            epoch: "ep-recip".to_owned(),
            dh_seed: BASE64.encode([0x51u8; 32]),
            ed_seed: BASE64.encode([0x52u8; 32]),
        };
        let recipient_pub = derive_public_identity(&recipient_keys).unwrap();
        let _opened = open_account_session(
            recipient_id,
            vec![recipient_keys],
            Some("ep-recip".to_owned()),
            None,
            None,
        )
        .unwrap();

        let packet = encrypt_ordinary_message(
            &sender_keys,
            &recipient_pub,
            88,
            r#"{"text":"Привет из обычного E2EE чата!"}"#,
            None,
            None,
            None,
        )
        .unwrap();

        // 1. Ordinary E2EE push (is_secret = false) decrypts to real text
        let ordinary_payload = serde_json::json!({
            "type": "new_message",
            "target_user_id": recipient_id,
            "chat_id": 88,
            "message_id": 9001,
            "sender_id": sender_id,
            "is_secret": "false",
            "title": "Алиса",
            "body": "New secret message",
            "e2ee_content": packet,
        })
        .to_string();
        let ordinary_decision = daemon_ingest_fcm_push(&ordinary_payload).unwrap();
        assert!(ordinary_decision.show);
        assert!(!ordinary_decision.is_secret);
        assert_eq!(ordinary_decision.body, "Привет из обычного E2EE чата!");

        // 2. True Double Ratchet secret chat (is_secret = true) NEVER exposes plaintext
        let secret_payload = serde_json::json!({
            "type": "new_message",
            "target_user_id": recipient_id,
            "chat_id": 89,
            "message_id": 9002,
            "sender_id": sender_id,
            "is_secret": "true",
            "title": "Алиса",
            "body": "New secret message",
            "e2ee_content": packet,
        })
        .to_string();
        let secret_decision = daemon_ingest_fcm_push(&secret_payload).unwrap();
        assert!(secret_decision.show);
        assert!(secret_decision.is_secret);
        assert_eq!(secret_decision.body, "Новое секретное сообщение");

        let _ = daemon_configure_account(0, false, None).unwrap();
    }

    #[test]
    fn chat_read_and_call_ended_are_silent_control_with_target_notification_id() {
        let _serial = test_guard();
        let _ = daemon_configure_account(702, true, Some("ru".to_owned())).unwrap();
        let _ = daemon_detach_ui().unwrap();

        let read_decision = daemon_ingest_fcm_push(
            r#"{"type":"chat_read","target_user_id":702,"chat_id":"42"}"#,
        )
        .unwrap();
        assert!(!read_decision.show);
        assert_eq!(read_decision.suppressed_reason.as_deref(), Some("silent_control"));
        assert_eq!(read_decision.notification_id, stable_chat_notification_id(42));

        let ended_decision = daemon_ingest_fcm_push(
            r#"{"type":"call_ended","target_user_id":702,"room_id":"room-9"}"#,
        )
        .unwrap();
        assert!(!ended_decision.show);
        assert_eq!(ended_decision.suppressed_reason.as_deref(), Some("silent_control"));
        assert_eq!(ended_decision.notification_id, stable_call_notification_id("room-9"));

        let _ = daemon_configure_account(0, false, None).unwrap();
    }
}
