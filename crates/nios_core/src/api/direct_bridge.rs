//! FRB API bindings for Direct Bridge (#05): compact tickets, one-shot route cascade,
//! streaming BLAKE3 file prep with cancellation, and 16 KiB resume verification.

use crate::api::core::{NiosCoreError, NiosCoreErrorCode};
use crate::direct_bridge::blob_stream;
use crate::direct_bridge::router;
#[cfg(not(target_arch = "wasm32"))]
use crate::direct_bridge::router::{BridgeFallbackReason, BridgeRoute};
use crate::direct_bridge::ticket::{self, BridgeTicketKind, DirectBridgeTicket};
use crate::direct_bridge::{self, BridgeProgressEvent};
use crate::frb_generated::StreamSink;
#[cfg(not(target_arch = "wasm32"))]
use crate::hal;

#[derive(Debug, Clone)]
pub struct ApiBridgeTicket {
    pub version: u8,
    pub kind: u8,
    pub blake3_hash: Vec<u8>,
    pub size_bytes: u64,
    pub sender_endpoint_id: Vec<u8>,
    pub relay_url: Option<String>,
    pub file_name: Option<String>,
    pub mime_type: Option<String>,
    pub expires_at_ms: u64,
}

#[derive(Debug, Clone)]
pub struct ApiBridgeRouteDecision {
    pub route: String,
    pub fallback_reason: String,
    pub elapsed_ms: u64,
}

#[derive(Debug, Clone)]
pub struct ApiBridgeProgressEvent {
    pub transfer_id: String,
    pub route: String,
    pub bytes_done: u64,
    pub bytes_total: u64,
    pub speed_bps: u64,
    pub completed: bool,
    pub cancelled: bool,
    pub fallback_reason: String,
    pub ticket_bytes: Option<Vec<u8>>,
}

impl From<BridgeProgressEvent> for ApiBridgeProgressEvent {
    fn from(e: BridgeProgressEvent) -> Self {
        Self {
            transfer_id: e.transfer_id,
            route: e.route.as_str().to_owned(),
            bytes_done: e.bytes_done,
            bytes_total: e.bytes_total,
            speed_bps: e.speed_bps,
            completed: e.completed,
            cancelled: e.cancelled,
            fallback_reason: e.fallback_reason.as_str().to_owned(),
            ticket_bytes: e.ticket_bytes,
        }
    }
}

fn map_bridge_err(err: ticket::DirectBridgeError) -> NiosCoreError {
    let code = match err {
        ticket::DirectBridgeError::InvalidTicket(_)
        | ticket::DirectBridgeError::ClipboardTooLarge { .. }
        | ticket::DirectBridgeError::Cancelled => NiosCoreErrorCode::InvalidInput,
        ticket::DirectBridgeError::Io(_) => NiosCoreErrorCode::IoError,
        ticket::DirectBridgeError::UnsupportedPlatform => NiosCoreErrorCode::UnsupportedPlatform,
    };
    NiosCoreError::new(code, err.to_string())
}

#[flutter_rust_bridge::frb(sync)]
pub fn bridge_encode_ticket(input: ApiBridgeTicket) -> Result<Vec<u8>, NiosCoreError> {
    if input.blake3_hash.len() != 32 || input.sender_endpoint_id.len() != 32 {
        return Err(NiosCoreError::new(
            NiosCoreErrorCode::InvalidInput,
            "blake3_hash and sender_endpoint_id must be exactly 32 bytes",
        ));
    }
    let mut blake3_hash = [0u8; 32];
    blake3_hash.copy_from_slice(&input.blake3_hash);
    let mut sender_endpoint_id = [0u8; 32];
    sender_endpoint_id.copy_from_slice(&input.sender_endpoint_id);
    let kind = BridgeTicketKind::from_u8(input.kind).map_err(map_bridge_err)?;
    let t = DirectBridgeTicket {
        version: input.version,
        kind,
        blake3_hash,
        size_bytes: input.size_bytes,
        sender_endpoint_id,
        relay_url: input.relay_url,
        file_name: input.file_name,
        mime_type: input.mime_type,
        expires_at_ms: input.expires_at_ms,
    };
    ticket::encode_ticket(&t).map_err(map_bridge_err)
}

#[flutter_rust_bridge::frb(sync)]
pub fn bridge_decode_ticket(bytes: Vec<u8>) -> Result<ApiBridgeTicket, NiosCoreError> {
    let t = ticket::decode_ticket(&bytes).map_err(map_bridge_err)?;
    Ok(ApiBridgeTicket {
        version: t.version,
        kind: t.kind as u8,
        blake3_hash: t.blake3_hash.to_vec(),
        size_bytes: t.size_bytes,
        sender_endpoint_id: t.sender_endpoint_id.to_vec(),
        relay_url: t.relay_url,
        file_name: t.file_name,
        mime_type: t.mime_type,
        expires_at_ms: t.expires_at_ms,
    })
}

pub async fn bridge_select_route(
    lan_probe_addr: Option<String>,
    direct_probe_addr: Option<String>,
    nearby_wifi_granted: bool,
    peer_online: bool,
) -> ApiBridgeRouteDecision {
    let d = router::select_route(
        lan_probe_addr,
        direct_probe_addr,
        nearby_wifi_granted,
        peer_online,
    )
    .await;
    ApiBridgeRouteDecision {
        route: d.route.as_str().to_owned(),
        fallback_reason: d.fallback_reason.as_str().to_owned(),
        elapsed_ms: d.elapsed_ms,
    }
}

pub async fn bridge_send_file(
    transfer_id: String,
    path: String,
    sender_endpoint_id: Vec<u8>,
    relay_url: Option<String>,
    mime_type: Option<String>,
    expires_at_ms: u64,
    lan_probe_addr: Option<String>,
    direct_probe_addr: Option<String>,
    nearby_wifi_granted: bool,
    peer_online: bool,
    sink: StreamSink<ApiBridgeProgressEvent>,
) -> Result<(), NiosCoreError> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (
            transfer_id,
            path,
            sender_endpoint_id,
            relay_url,
            mime_type,
            expires_at_ms,
            lan_probe_addr,
            direct_probe_addr,
            nearby_wifi_granted,
            peer_online,
            sink,
        );
        Err(NiosCoreError::new(
            NiosCoreErrorCode::UnsupportedPlatform,
            "bridge_send_file is unavailable on wasm32",
        ))
    }

    #[cfg(not(target_arch = "wasm32"))]
    {
        if sender_endpoint_id.len() != 32 {
            return Err(NiosCoreError::new(
                NiosCoreErrorCode::InvalidInput,
                "sender_endpoint_id must be 32 bytes",
            ));
        }
        let decision = router::select_route(
            lan_probe_addr,
            direct_probe_addr,
            nearby_wifi_granted,
            peer_online,
        )
        .await;
        let mut ep = [0u8; 32];
        ep.copy_from_slice(&sender_endpoint_id);
        let route: BridgeRoute = decision.route;
        let reason: BridgeFallbackReason = decision.fallback_reason;

        hal::run_blocking(move || {
            direct_bridge::prepare_file_transfer(
                &transfer_id,
                &path,
                route,
                reason,
                ep,
                relay_url,
                mime_type,
                expires_at_ms,
                |evt| {
                    let _ = sink.add(evt.into());
                },
            )
            .map(|_| ())
            .map_err(map_bridge_err)
        })
        .await
    }
}

#[flutter_rust_bridge::frb(sync)]
pub fn bridge_cancel(transfer_id: String) -> bool {
    direct_bridge::cancel_transfer(&transfer_id)
}

#[flutter_rust_bridge::frb(sync)]
pub fn bridge_validate_clipboard(text: String) -> Result<Vec<u8>, NiosCoreError> {
    blob_stream::validate_clipboard_payload(&text)
        .map(|h| h.to_vec())
        .map_err(map_bridge_err)
}

#[flutter_rust_bridge::frb(sync)]
pub fn bridge_verify_chunk_resume(
    partial_bytes: Vec<u8>,
    expected_hashes_concat: Vec<u8>,
) -> Result<u64, NiosCoreError> {
    if expected_hashes_concat.len() % 32 != 0 {
        return Err(NiosCoreError::new(
            NiosCoreErrorCode::InvalidInput,
            "expected_hashes_concat length must be a multiple of 32 bytes",
        ));
    }
    let mut hashes = Vec::with_capacity(expected_hashes_concat.len() / 32);
    for chunk in expected_hashes_concat.chunks_exact(32) {
        let mut arr = [0u8; 32];
        arr.copy_from_slice(chunk);
        hashes.push(arr);
    }
    Ok(blob_stream::verify_resume_offset_bytes(&partial_bytes, &hashes))
}
