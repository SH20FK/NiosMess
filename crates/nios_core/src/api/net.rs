use std::fmt;

use crate::crypto::E2EE_KEY_BYTES;
use crate::frb_generated::StreamSink;
use crate::net::{
    self, NetError, WsActorEvent, WsClientConfig,
};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ApiNetErrorCode {
    Closed,
    NotConnected,
    Timeout,
    TooManyPending,
    InvalidInput,
    Crypto,
    ServerError,
    Transport,
}

#[derive(Debug, Clone)]
pub struct ApiNetError {
    pub code: ApiNetErrorCode,
    pub status_code: u16,
    pub message: String,
    pub payload_json: Option<String>,
}

impl From<NetError> for ApiNetError {
    fn from(err: NetError) -> Self {
        match err {
            NetError::Closed => Self {
                code: ApiNetErrorCode::Closed,
                status_code: 0,
                message: "WebSocket client closed".to_owned(),
                payload_json: None,
            },
            NetError::NotConnected => Self {
                code: ApiNetErrorCode::NotConnected,
                status_code: 0,
                message: "Encrypted connection unavailable".to_owned(),
                payload_json: None,
            },
            NetError::Timeout => Self {
                code: ApiNetErrorCode::Timeout,
                status_code: 0,
                message: "Server response timed out".to_owned(),
                payload_json: None,
            },
            NetError::TooManyPending => Self {
                code: ApiNetErrorCode::TooManyPending,
                status_code: 429,
                message: "Too many pending requests".to_owned(),
                payload_json: None,
            },
            NetError::InvalidInput(message) => Self {
                code: ApiNetErrorCode::InvalidInput,
                status_code: 0,
                message,
                payload_json: None,
            },
            NetError::Crypto(message) => Self {
                code: ApiNetErrorCode::Crypto,
                status_code: 0,
                message,
                payload_json: None,
            },
            NetError::Server {
                status_code,
                message,
                payload_json,
            } => Self {
                code: ApiNetErrorCode::ServerError,
                status_code,
                message,
                payload_json,
            },
            NetError::Transport(message) => Self {
                code: ApiNetErrorCode::Transport,
                status_code: 0,
                message,
                payload_json: None,
            },
        }
    }
}

impl fmt::Display for ApiNetError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}", self.message)
    }
}

impl std::error::Error for ApiNetError {}

#[derive(Debug, Clone)]
pub struct ApiWsClientConfig {
    pub base_url: String,
    pub connect_timeout_ms: u32,
    pub handshake_timeout_ms: u32,
    pub heartbeat_interval_ms: u32,
    pub heartbeat_timeout_ms: u32,
    pub probe_timeout_ms: u32,
    pub client_hello_json: String,
}

impl From<ApiWsClientConfig> for WsClientConfig {
    fn from(c: ApiWsClientConfig) -> Self {
        Self {
            base_url: c.base_url,
            connect_timeout_ms: c.connect_timeout_ms as u64,
            handshake_timeout_ms: c.handshake_timeout_ms as u64,
            heartbeat_interval_ms: c.heartbeat_interval_ms as u64,
            heartbeat_timeout_ms: c.heartbeat_timeout_ms as u64,
            probe_timeout_ms: c.probe_timeout_ms as u64,
            client_hello_json: c.client_hello_json,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ApiWsEventKind {
    Connected,
    Push,
    Unauthorized,
    Closed,
}

#[derive(Debug, Clone)]
pub struct ApiWsEvent {
    pub kind: ApiWsEventKind,
    pub action: Option<String>,
    pub payload_json: Option<String>,
    pub sent_token: Option<String>,
    pub error: Option<String>,
}

impl From<WsActorEvent> for ApiWsEvent {
    fn from(ev: WsActorEvent) -> Self {
        match ev {
            WsActorEvent::Connected => Self {
                kind: ApiWsEventKind::Connected,
                action: None,
                payload_json: None,
                sent_token: None,
                error: None,
            },
            WsActorEvent::Push {
                action,
                payload_json,
            } => Self {
                kind: ApiWsEventKind::Push,
                action: Some(action),
                payload_json: Some(payload_json),
                sent_token: None,
                error: None,
            },
            WsActorEvent::Unauthorized {
                sent_token,
                action,
                error,
            } => Self {
                kind: ApiWsEventKind::Unauthorized,
                action,
                payload_json: None,
                sent_token,
                error: Some(error),
            },
            WsActorEvent::Closed => Self {
                kind: ApiWsEventKind::Closed,
                action: None,
                payload_json: None,
                sent_token: None,
                error: None,
            },
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiWsRequestReply {
    pub payload_json: String,
}

#[derive(Debug, Clone)]
pub struct ApiHttpMediaOutcome {
    pub status_code: u16,
    pub bytes: Option<Vec<u8>>,
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_create_client(config: ApiWsClientConfig) -> Result<u64, ApiNetError> {
    net::ws_create_client(config.into()).map_err(ApiNetError::from)
}

pub fn net_ws_attach_event_stream(
    client_id: u64,
    sink: StreamSink<ApiWsEvent>,
) -> Result<(), ApiNetError> {
    net::ws_pump_event_stream(client_id, move |ev| {
        let is_closed = matches!(ev, WsActorEvent::Closed);
        let ok = sink.add(ApiWsEvent::from(ev)).is_ok();
        ok && !is_closed
    })
    .map_err(ApiNetError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_is_connected(client_id: u64) -> bool {
    net::ws_is_connected(client_id)
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_is_background_paused(client_id: u64) -> bool {
    net::ws_is_background_paused(client_id)
}

pub async fn net_ws_connect(client_id: u64) -> Result<(), ApiNetError> {
    net::ws_connect(client_id)
        .await
        .map_err(ApiNetError::from)
}

pub async fn net_ws_send_request(
    client_id: u64,
    action: String,
    payload_json: String,
    token: Option<String>,
    timeout_ms: u32,
) -> Result<ApiWsRequestReply, ApiNetError> {
    let reply = net::ws_send_request(client_id, action, payload_json, token, timeout_ms as u64)
        .await
        .map_err(ApiNetError::from)?;
    Ok(ApiWsRequestReply {
        payload_json: reply.payload_json,
    })
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_send_raw(client_id: u64, data: String) -> Result<(), ApiNetError> {
    net::ws_send_raw(client_id, data).map_err(ApiNetError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_reconnect_now(client_id: u64) {
    net::ws_reconnect_now(client_id);
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_pause_for_background(client_id: u64) {
    net::ws_pause_for_background(client_id);
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_resume_from_background(client_id: u64) {
    net::ws_resume_from_background(client_id);
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_disconnect(client_id: u64) {
    net::ws_disconnect(client_id);
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_close_client(client_id: u64) {
    net::ws_close_client(client_id);
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_is_safe_to_retry(action: String) -> bool {
    net::is_safe_to_retry(&action)
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_seal_envelope(key: Vec<u8>, plain_json: String) -> Result<String, ApiNetError> {
    let key_arr: [u8; E2EE_KEY_BYTES] = key.try_into().map_err(|v: Vec<u8>| ApiNetError {
        code: ApiNetErrorCode::Crypto,
        status_code: 0,
        message: format!("Expected 32-byte key, got {}", v.len()),
        payload_json: None,
    })?;
    net::seal_ws_envelope(&key_arr, &plain_json).map_err(ApiNetError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn net_ws_open_envelope(key: Vec<u8>, envelope_json: String) -> Result<String, ApiNetError> {
    let key_arr: [u8; E2EE_KEY_BYTES] = key.try_into().map_err(|v: Vec<u8>| ApiNetError {
        code: ApiNetErrorCode::Crypto,
        status_code: 0,
        message: format!("Expected 32-byte key, got {}", v.len()),
        payload_json: None,
    })?;
    let outer = net::parse_incoming_outer_json(&envelope_json).ok_or_else(|| ApiNetError {
        code: ApiNetErrorCode::Crypto,
        status_code: 0,
        message: "Malformed envelope JSON".to_owned(),
        payload_json: None,
    })?;
    let val = net::open_ws_envelope(&key_arr, &outer).map_err(ApiNetError::from)?;
    Ok(val.to_string())
}

pub async fn net_http_download_media(
    origin: String,
    token: String,
    file_path: String,
    dest_partial_path: Option<String>,
) -> Result<ApiHttpMediaOutcome, ApiNetError> {
    let out = net::download_authenticated_media(origin, token, file_path, dest_partial_path)
        .await
        .map_err(ApiNetError::from)?;
    Ok(ApiHttpMediaOutcome {
        status_code: out.status_code,
        bytes: out.bytes,
    })
}
