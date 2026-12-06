use aes_gcm::aead::generic_array::GenericArray;
use aes_gcm::aead::{Aead, KeyInit};
use aes_gcm::{Aes256Gcm, Nonce};
use base64::engine::general_purpose::STANDARD as BASE64;
use base64::Engine;
use serde_json::{json, Value};
use thiserror::Error;

use crate::crypto::{E2EE_KEY_BYTES, E2EE_MAC_BYTES, E2EE_NONCE_BYTES};
use crate::hal;

#[derive(Debug, Error, Clone)]
pub enum NetError {
    #[error("WebSocket client closed")]
    Closed,
    #[error("Encrypted connection unavailable")]
    NotConnected,
    #[error("Server response timed out")]
    Timeout,
    #[error("Too many pending requests")]
    TooManyPending,
    #[error("Invalid network input: {0}")]
    InvalidInput(String),
    #[error("Crypto envelope error: {0}")]
    Crypto(String),
    #[error("Server returned error ({status_code}): {message}")]
    Server {
        status_code: u16,
        message: String,
        payload_json: Option<String>,
    },
    #[error("Transport error: {0}")]
    Transport(String),
}

impl NetError {
    pub fn status_code(&self) -> u16 {
        match self {
            NetError::TooManyPending => 429,
            NetError::Server { status_code, .. } => *status_code,
            _ => 0,
        }
    }
}

/// Rewrites an HTTP/HTTPS/WS/WSS base URL into `<ws|wss>://<host>[:port]/ws`.
pub fn build_ws_url(base_url: &str) -> Result<String, NetError> {
    let trimmed = base_url.trim().trim_end_matches('/');
    if trimmed.is_empty() {
        return Err(NetError::InvalidInput("Empty baseUrl".to_owned()));
    }
    let parsed = reqwest_or_url_parse(trimmed)?;
    Ok(parsed)
}

fn reqwest_or_url_parse(input: &str) -> Result<String, NetError> {
    let (scheme, rest) = input
        .split_once("://")
        .ok_or_else(|| NetError::InvalidInput(format!("Invalid URL scheme in '{input}'")))?;
    let ws_scheme = match scheme.to_ascii_lowercase().as_str() {
        "https" | "wss" => "wss",
        "http" | "ws" => "ws",
        other => {
            return Err(NetError::InvalidInput(format!(
                "Unsupported URL scheme '{other}'"
            )));
        }
    };
    let authority = rest
        .split(['/', '?', '#'])
        .next()
        .unwrap_or("")
        .rsplit('@')
        .next()
        .unwrap_or("");
    if authority.is_empty() {
        return Err(NetError::InvalidInput(format!("Missing host in '{input}'")));
    }
    Ok(format!("{ws_scheme}://{authority}/ws"))
}

/// Encrypts a JSON string into NiosMess wire envelope:
/// `{"encrypted": true, "data": {"ciphertext": b64(ct), "iv": b64(12B), "tag": b64(16B)}}`.
/// Plaintext inside GCM is `base64(utf8(plain_json))` matching Dart `WebSocketClient`.
pub fn seal_ws_envelope(key: &[u8; E2EE_KEY_BYTES], plain_json: &str) -> Result<String, NetError> {
    let inner_b64 = BASE64.encode(plain_json.as_bytes());
    let mut nonce_bytes = [0u8; E2EE_NONCE_BYTES];
    hal::fill_random(&mut nonce_bytes).map_err(NetError::Crypto)?;

    let cipher = Aes256Gcm::new(GenericArray::from_slice(key));
    let nonce = Nonce::from_slice(&nonce_bytes);
    let ct_and_tag = cipher
        .encrypt(nonce, inner_b64.as_bytes())
        .map_err(|_| NetError::Crypto("AES-256-GCM encryption failed".to_owned()))?;
    if ct_and_tag.len() < E2EE_MAC_BYTES {
        return Err(NetError::Crypto("Ciphertext missing MAC tag".to_owned()));
    }
    let (ct, tag) = ct_and_tag.split_at(ct_and_tag.len() - E2EE_MAC_BYTES);

    let envelope = json!({
        "encrypted": true,
        "data": {
            "ciphertext": BASE64.encode(ct),
            "iv": BASE64.encode(nonce_bytes),
            "tag": BASE64.encode(tag),
        }
    });
    Ok(envelope.to_string())
}

/// Parses raw text frame as JSON object or legacy `base64(json)`.
pub fn parse_incoming_outer_json(raw_text: &str) -> Option<Value> {
    if let Ok(Value::Object(map)) = serde_json::from_str::<Value>(raw_text) {
        return Some(Value::Object(map));
    }
    let decoded = BASE64.decode(raw_text.trim().as_bytes()).ok()?;
    match serde_json::from_slice::<Value>(&decoded).ok()? {
        Value::Object(map) => Some(Value::Object(map)),
        _ => None,
    }
}

/// Decrypts `{encrypted: true, data: {ciphertext, iv, tag}}` into JSON `Value`.
pub fn open_ws_envelope(key: &[u8; E2EE_KEY_BYTES], outer: &Value) -> Result<Value, NetError> {
    let data = outer
        .get("data")
        .and_then(|v| v.as_object())
        .ok_or_else(|| NetError::Crypto("Missing encrypted envelope data".to_owned()))?;
    let ct_b64 = data
        .get("ciphertext")
        .and_then(|v| v.as_str())
        .ok_or_else(|| NetError::Crypto("Missing ciphertext".to_owned()))?;
    let iv_b64 = data
        .get("iv")
        .and_then(|v| v.as_str())
        .ok_or_else(|| NetError::Crypto("Missing iv".to_owned()))?;
    let tag_b64 = data
        .get("tag")
        .and_then(|v| v.as_str())
        .ok_or_else(|| NetError::Crypto("Missing tag".to_owned()))?;

    let mut ct = BASE64
        .decode(ct_b64.as_bytes())
        .map_err(|e| NetError::Crypto(format!("Invalid ciphertext base64: {e}")))?;
    let iv = BASE64
        .decode(iv_b64.as_bytes())
        .map_err(|e| NetError::Crypto(format!("Invalid iv base64: {e}")))?;
    let tag = BASE64
        .decode(tag_b64.as_bytes())
        .map_err(|e| NetError::Crypto(format!("Invalid tag base64: {e}")))?;

    if iv.len() != E2EE_NONCE_BYTES {
        return Err(NetError::Crypto(format!("Invalid iv length: {}", iv.len())));
    }
    if tag.len() != E2EE_MAC_BYTES {
        return Err(NetError::Crypto(format!("Invalid tag length: {}", tag.len())));
    }

    ct.extend_from_slice(&tag);
    let cipher = Aes256Gcm::new(GenericArray::from_slice(key));
    let plain = cipher
        .decrypt(Nonce::from_slice(&iv), ct.as_slice())
        .map_err(|_| NetError::Crypto("AES-256-GCM decrypt authentication failed".to_owned()))?;

    let plain_str = std::str::from_utf8(&plain)
        .map_err(|e| NetError::Crypto(format!("Invalid UTF-8 plaintext: {e}")))?;
    if let Ok(val) = serde_json::from_str::<Value>(plain_str) {
        return Ok(val);
    }
    let decoded = BASE64
        .decode(plain_str.trim().as_bytes())
        .map_err(|e| NetError::Crypto(format!("Invalid inner base64 JSON: {e}")))?;
    serde_json::from_slice::<Value>(&decoded)
        .map_err(|e| NetError::Crypto(format!("Invalid decrypted JSON payload: {e}")))
}

pub fn is_safe_to_retry(action: &str) -> bool {
    action.starts_with("get_")
        || action.starts_with("list_")
        || action.starts_with("search_")
        || matches!(
            action,
            "history" | "search" | "message_replies" | "mark_read" | "ping" | "heartbeat"
        )
}

pub fn is_auth_action(action: &str) -> bool {
    matches!(
        action,
        "login" | "login_nios_id" | "verify_2fa" | "register"
    )
}

pub fn is_unauthorized_error(error: &str) -> bool {
    let lower = error.to_ascii_lowercase();
    lower.contains("unauthorized")
        || lower.contains("invalid token")
        || lower.contains("could not validate")
}

pub fn compute_reconnect_delay_ms(attempt: u32, jitter_byte: u8) -> u64 {
    let exp = attempt.saturating_sub(1).min(8) as i32;
    let backoff = (600.0 * 1.7_f64.powi(exp)) as u64;
    let jitter = ((u64::from(jitter_byte) * 250) >> 8).min(249);
    backoff.saturating_add(jitter).min(25_000)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn builds_ws_url_for_http_https_and_ports() {
        assert_eq!(
            build_ws_url("http://user:pass@localhost:8080/api").unwrap(),
            "ws://localhost:8080/ws"
        );
        assert_eq!(
            build_ws_url("https://ni-os.ru").unwrap(),
            "wss://ni-os.ru/ws"
        );
        assert_eq!(
            build_ws_url("http://127.0.0.1:4242/").unwrap(),
            "ws://127.0.0.1:4242/ws"
        );
        assert_eq!(
            build_ws_url("wss://example.com:8443/sub").unwrap(),
            "wss://example.com:8443/ws"
        );
    }

    #[test]
    fn roundtrips_ws_envelope_and_rejects_tamper() {
        let key = [0x5Au8; 32];
        let input = json!({
            "action": "send_message",
            "request_id": 7,
            "payload": {"chat_id": 10, "content": "Привет, Rust!"}
        });
        let sealed = seal_ws_envelope(&key, &input.to_string()).unwrap();
        let outer = parse_incoming_outer_json(&sealed).unwrap();
        assert_eq!(outer.get("encrypted").and_then(|v| v.as_bool()), Some(true));

        let opened = open_ws_envelope(&key, &outer).unwrap();
        assert_eq!(opened, input);

        // Wrong key must fail authentication.
        let wrong = [0x11u8; 32];
        assert!(open_ws_envelope(&wrong, &outer).is_err());

        // Legacy outer base64(json) wrapper also parses cleanly.
        let legacy = BASE64.encode(sealed.as_bytes());
        assert_eq!(parse_incoming_outer_json(&legacy).unwrap(), outer);
    }

    #[test]
    fn backoff_and_retry_classification_match_dart() {
        assert!(is_safe_to_retry("get_chats"));
        assert!(is_safe_to_retry("history"));
        assert!(!is_safe_to_retry("send_message"));
        assert_eq!(compute_reconnect_delay_ms(1, 0), 600);
        assert_eq!(compute_reconnect_delay_ms(1, 255), 849);
        assert!(compute_reconnect_delay_ms(20, 200) <= 25_000);
    }
}
