//! Direct Bridge (#05): P2P/LAN transfer orchestration between user's own devices.
//!
//! Strictly `#![deny(unsafe_code)]`. QUIC handover is intentionally omitted in v1 per `audit_05.md`:
//! route selection happens once at transfer start (`LAN 800 ms -> Direct 2 500 ms -> Relay`).

pub mod blob_stream;
pub mod router;
pub mod ticket;

use std::collections::HashMap;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, OnceLock};

use self::router::{BridgeFallbackReason, BridgeRoute};
use self::ticket::DirectBridgeError;

#[derive(Debug, Clone)]
pub struct BridgeProgressEvent {
    pub transfer_id: String,
    pub route: BridgeRoute,
    pub bytes_done: u64,
    pub bytes_total: u64,
    pub speed_bps: u64,
    pub completed: bool,
    pub cancelled: bool,
    pub fallback_reason: BridgeFallbackReason,
    pub ticket_bytes: Option<Vec<u8>>,
}

static CANCELLATIONS: OnceLock<Mutex<HashMap<String, Arc<AtomicBool>>>> = OnceLock::new();

fn cancellations() -> &'static Mutex<HashMap<String, Arc<AtomicBool>>> {
    CANCELLATIONS.get_or_init(|| Mutex::new(HashMap::new()))
}

pub fn register_transfer(transfer_id: &str) -> Arc<AtomicBool> {
    let flag = Arc::new(AtomicBool::new(false));
    if let Ok(mut guard) = cancellations().lock() {
        guard.insert(transfer_id.to_owned(), Arc::clone(&flag));
    }
    flag
}

pub fn finish_transfer(transfer_id: &str) {
    if let Ok(mut guard) = cancellations().lock() {
        guard.remove(transfer_id);
    }
}

/// Signals an active transfer to cancel cleanly. Returns `true` if a live transfer was matched.
pub fn cancel_transfer(transfer_id: &str) -> bool {
    if let Ok(guard) = cancellations().lock() {
        if let Some(flag) = guard.get(transfer_id) {
            flag.store(true, Ordering::SeqCst);
            return true;
        }
    }
    false
}

/// Streams a native file in 16 KiB chunks, computes its BLAKE3 hash, emits throttled
/// progress events, and returns a compact binary [`ticket::DirectBridgeTicket`].
#[cfg(not(target_arch = "wasm32"))]
pub fn prepare_file_transfer<F>(
    transfer_id: &str,
    path: &str,
    route: BridgeRoute,
    fallback_reason: BridgeFallbackReason,
    sender_endpoint_id: [u8; 32],
    relay_url: Option<String>,
    mime_type: Option<String>,
    expires_at_ms: u64,
    mut on_progress: F,
) -> Result<BridgeProgressEvent, DirectBridgeError>
where
    F: FnMut(BridgeProgressEvent),
{
    use std::fs::File;
    use std::io::Read;
    use std::path::Path;
    use std::time::{Duration, Instant};

    let cancel_flag = register_transfer(transfer_id);
    let result = (|| {
        let mut file = File::open(path).map_err(|e| DirectBridgeError::Io(e.to_string()))?;
        let total = file
            .metadata()
            .map_err(|e| DirectBridgeError::Io(e.to_string()))?
            .len();
        let file_name = Path::new(path)
            .file_name()
            .and_then(|n| n.to_str())
            .map(|s| s.to_owned());

        let mut hasher = blake3::Hasher::new();
        let mut buf = [0u8; blob_stream::CHUNK_GROUP_BYTES];
        let mut done = 0u64;
        let started = Instant::now();
        let mut last_emit = Instant::now() - Duration::from_millis(200);

        loop {
            if cancel_flag.load(Ordering::SeqCst) {
                let evt = BridgeProgressEvent {
                    transfer_id: transfer_id.to_owned(),
                    route,
                    bytes_done: done,
                    bytes_total: total,
                    speed_bps: 0,
                    completed: false,
                    cancelled: true,
                    fallback_reason,
                    ticket_bytes: None,
                };
                on_progress(evt.clone());
                return Ok(evt);
            }

            let read = file
                .read(&mut buf)
                .map_err(|e| DirectBridgeError::Io(e.to_string()))?;
            if read == 0 {
                break;
            }
            hasher.update(&buf[..read]);
            done += read as u64;

            if last_emit.elapsed() >= Duration::from_millis(100) {
                let secs = started.elapsed().as_secs_f64().max(0.001);
                let speed_bps = (done as f64 / secs) as u64;
                on_progress(BridgeProgressEvent {
                    transfer_id: transfer_id.to_owned(),
                    route,
                    bytes_done: done,
                    bytes_total: total,
                    speed_bps,
                    completed: false,
                    cancelled: false,
                    fallback_reason,
                    ticket_bytes: None,
                });
                last_emit = Instant::now();
            }
        }

        let secs = started.elapsed().as_secs_f64().max(0.001);
        let speed_bps = (done as f64 / secs) as u64;
        let ticket = ticket::DirectBridgeTicket {
            version: ticket::TICKET_VERSION,
            kind: ticket::BridgeTicketKind::File,
            blake3_hash: *hasher.finalize().as_bytes(),
            size_bytes: total,
            sender_endpoint_id,
            relay_url,
            file_name,
            mime_type,
            expires_at_ms,
        };
        let encoded = ticket::encode_ticket(&ticket)?;
        let done_evt = BridgeProgressEvent {
            transfer_id: transfer_id.to_owned(),
            route,
            bytes_done: done,
            bytes_total: total,
            speed_bps,
            completed: true,
            cancelled: false,
            fallback_reason,
            ticket_bytes: Some(encoded),
        };
        on_progress(done_evt.clone());
        Ok(done_evt)
    })();

    finish_transfer(transfer_id);
    result
}
