//! Unified Native (`tokio-tungstenite` + `reqwest`) and Web-2 (`web-sys` WebSocket + Fetch)
//! network actor and encrypted transport envelope engine without `COOP`/`COEP`.

pub mod envelope;
pub mod http_media;
pub mod ws_actor;

pub use envelope::{
    build_ws_url, compute_reconnect_delay_ms, is_auth_action, is_safe_to_retry,
    is_unauthorized_error, open_ws_envelope, parse_incoming_outer_json, seal_ws_envelope, NetError,
};
pub use http_media::{download_authenticated_media, HttpMediaDownloadOutcome};
pub use ws_actor::{
    ws_attach_event_stream, ws_close_client, ws_connect, ws_create_client, ws_disconnect,
    ws_is_background_paused, ws_is_connected, ws_pause_for_background, ws_pump_event_stream,
    ws_reconnect_now, ws_resume_from_background, ws_send_raw, ws_send_request, WsActorEvent,
    WsClientConfig, WsRequestReply,
};
