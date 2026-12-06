use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::Arc;

use serde_json::{json, Value};

use super::envelope::NetError;

#[derive(Debug, Clone)]
pub struct WsClientConfig {
    pub base_url: String,
    pub connect_timeout_ms: u64,
    pub handshake_timeout_ms: u64,
    pub heartbeat_interval_ms: u64,
    pub heartbeat_timeout_ms: u64,
    pub probe_timeout_ms: u64,
    pub client_hello_json: String,
}

#[derive(Debug, Clone)]
pub enum WsActorEvent {
    Connected,
    Push { action: String, payload_json: String },
    Unauthorized {
        sent_token: Option<String>,
        action: Option<String>,
        error: String,
    },
    Closed,
}

#[derive(Debug, Clone)]
pub struct WsRequestReply {
    pub payload_json: String,
}

static NEXT_CLIENT_ID: AtomicU64 = AtomicU64::new(1);

// ============================================================================
// Native Coordinator (`tokio` + `tokio-tungstenite` + `rustls-tls-webpki-roots`)
// ============================================================================

#[cfg(not(target_arch = "wasm32"))]
mod imp {
    use std::collections::{BTreeMap, HashMap};
    use std::sync::{Mutex, OnceLock};
    use std::time::Duration;

    use base64::engine::general_purpose::STANDARD as BASE64;
    use base64::Engine;
    use futures_util::{SinkExt, StreamExt};
    use tokio::sync::{mpsc, oneshot, Semaphore};
    use tokio::time::Instant;
    use tokio_tungstenite::{connect_async, tungstenite::Message};
    use uuid::Uuid;
    use zeroize::Zeroizing;

    use super::*;
    use crate::crypto::E2EE_KEY_BYTES;
    use crate::hal;
    use crate::net::envelope::{
        build_ws_url, compute_reconnect_delay_ms, is_auth_action, is_unauthorized_error,
        open_ws_envelope, parse_incoming_outer_json, seal_ws_envelope,
    };

    const MAX_PENDING_REQUESTS: usize = 100;
    const MAX_PARALLEL_DECRYPTS: usize = 2;
    const HEAVY_FRAME_THRESHOLD: usize = 64 * 1024;

    pub fn shared_runtime() -> Result<&'static tokio::runtime::Runtime, NetError> {
        static RT: OnceLock<Result<tokio::runtime::Runtime, String>> = OnceLock::new();
        let res = RT.get_or_init(|| {
            tokio::runtime::Builder::new_multi_thread()
                .enable_all()
                .worker_threads(2)
                .thread_name("nios-net")
                .build()
                .map_err(|e| e.to_string())
        });
        match res {
            Ok(rt) => Ok(rt),
            Err(err) => Err(NetError::Transport(format!("Tokio runtime init failed: {err}"))),
        }
    }

    enum ActorCmd {
        Connect {
            reply: oneshot::Sender<Result<(), NetError>>,
        },
        Request {
            action: String,
            payload_json: String,
            token: Option<String>,
            timeout_ms: u64,
            reply: oneshot::Sender<Result<WsRequestReply, NetError>>,
        },
        SendRaw {
            data: String,
        },
        ReconnectNow,
        PauseForBackground,
        ResumeFromBackground,
        Disconnect,
        Close,
    }

    enum InternalMsg {
        SocketOpened {
            epoch: u64,
            write_tx: mpsc::UnboundedSender<String>,
            read_task: tokio::task::JoinHandle<()>,
        },
        SocketOpenFailed {
            epoch: u64,
            reason: String,
        },
        RawFrame {
            epoch: u64,
            wire_seq: u64,
            text: String,
        },
        DecodedEncrypted {
            epoch: u64,
            wire_seq: u64,
            result: Result<Value, NetError>,
        },
        SocketClosed {
            epoch: u64,
            reason: String,
        },
    }

    struct PendingRequest {
        reply: oneshot::Sender<Result<WsRequestReply, NetError>>,
        sent_token: Option<String>,
        action: String,
        deadline: Instant,
    }

    struct ClientSlot {
        is_connected: Arc<AtomicBool>,
        is_background_paused: Arc<AtomicBool>,
        cmd_tx: mpsc::UnboundedSender<ActorCmd>,
        event_rx: Mutex<Option<mpsc::UnboundedReceiver<WsActorEvent>>>,
    }

    static CLIENTS: OnceLock<Mutex<HashMap<u64, ClientSlot>>> = OnceLock::new();

    fn clients() -> &'static Mutex<HashMap<u64, ClientSlot>> {
        CLIENTS.get_or_init(|| Mutex::new(HashMap::new()))
    }

    pub fn ws_create_client(config: WsClientConfig) -> Result<u64, NetError> {
        let rt = shared_runtime()?;
        // Validate URL upfront so invalid baseUrl fails eagerly if checked later.
        let _ = build_ws_url(&config.base_url)?;

        let id = NEXT_CLIENT_ID.fetch_add(1, Ordering::Relaxed);
        let is_connected = Arc::new(AtomicBool::new(false));
        let is_background_paused = Arc::new(AtomicBool::new(false));
        let (cmd_tx, cmd_rx) = mpsc::unbounded_channel();
        let (event_tx, event_rx) = mpsc::unbounded_channel();

        let slot = ClientSlot {
            is_connected: Arc::clone(&is_connected),
            is_background_paused: Arc::clone(&is_background_paused),
            cmd_tx,
            event_rx: Mutex::new(Some(event_rx)),
        };

        clients()
            .lock()
            .map_err(|_| NetError::Transport("Client registry poisoned".to_owned()))?
            .insert(id, slot);

        rt.spawn(run_actor(
            id,
            config,
            is_connected,
            is_background_paused,
            cmd_rx,
            event_tx,
        ));
        Ok(id)
    }

    pub fn ws_attach_event_stream(
        client_id: u64,
    ) -> Result<mpsc::UnboundedReceiver<WsActorEvent>, NetError> {
        let guard = clients()
            .lock()
            .map_err(|_| NetError::Transport("Client registry poisoned".to_owned()))?;
        let slot = guard.get(&client_id).ok_or(NetError::Closed)?;
        let rx = slot
            .event_rx
            .lock()
            .map_err(|_| NetError::Transport("Event rx lock poisoned".to_owned()))?
            .take()
            .ok_or_else(|| NetError::InvalidInput("WS event stream already attached".to_owned()))?;
        Ok(rx)
    }

    pub fn ws_pump_event_stream<F>(client_id: u64, mut on_event: F) -> Result<(), NetError>
    where
        F: FnMut(WsActorEvent) -> bool + Send + 'static,
    {
        let mut rx = ws_attach_event_stream(client_id)?;
        let rt = shared_runtime()?;
        rt.spawn(async move {
            while let Some(ev) = rx.recv().await {
                if !on_event(ev) {
                    break;
                }
            }
        });
        Ok(())
    }

    pub fn ws_is_connected(client_id: u64) -> bool {
        clients()
            .lock()
            .ok()
            .and_then(|g| g.get(&client_id).map(|s| s.is_connected.load(Ordering::Acquire)))
            .unwrap_or(false)
    }

    pub fn ws_is_background_paused(client_id: u64) -> bool {
        clients()
            .lock()
            .ok()
            .and_then(|g| {
                g.get(&client_id)
                    .map(|s| s.is_background_paused.load(Ordering::Acquire))
            })
            .unwrap_or(false)
    }

    fn send_cmd(client_id: u64, cmd: ActorCmd) -> Result<(), NetError> {
        let tx = clients()
            .lock()
            .map_err(|_| NetError::Transport("Client registry poisoned".to_owned()))?
            .get(&client_id)
            .map(|s| s.cmd_tx.clone())
            .ok_or(NetError::Closed)?;
        tx.send(cmd).map_err(|_| NetError::Closed)
    }

    pub async fn ws_connect(client_id: u64) -> Result<(), NetError> {
        let (tx, rx) = oneshot::channel();
        send_cmd(client_id, ActorCmd::Connect { reply: tx })?;
        rx.await.map_err(|_| NetError::Closed)?
    }

    pub async fn ws_send_request(
        client_id: u64,
        action: String,
        payload_json: String,
        token: Option<String>,
        timeout_ms: u64,
    ) -> Result<WsRequestReply, NetError> {
        let (tx, rx) = oneshot::channel();
        send_cmd(
            client_id,
            ActorCmd::Request {
                action,
                payload_json,
                token,
                timeout_ms,
                reply: tx,
            },
        )?;
        rx.await.map_err(|_| NetError::Closed)?
    }

    pub fn ws_send_raw(client_id: u64, data: String) -> Result<(), NetError> {
        send_cmd(client_id, ActorCmd::SendRaw { data })
    }

    pub fn ws_reconnect_now(client_id: u64) {
        let _ = send_cmd(client_id, ActorCmd::ReconnectNow);
    }

    pub fn ws_pause_for_background(client_id: u64) {
        let _ = send_cmd(client_id, ActorCmd::PauseForBackground);
    }

    pub fn ws_resume_from_background(client_id: u64) {
        let _ = send_cmd(client_id, ActorCmd::ResumeFromBackground);
    }

    pub fn ws_disconnect(client_id: u64) {
        let _ = send_cmd(client_id, ActorCmd::Disconnect);
    }

    pub fn ws_close_client(client_id: u64) {
        let _ = send_cmd(client_id, ActorCmd::Close);
    }

    struct ActorState {
        client_id: u64,
        config: WsClientConfig,
        epoch: u64,
        closed: bool,
        disposed: bool,
        is_connecting: bool,
        is_socket_open: bool,
        is_background_paused: Arc<AtomicBool>,
        is_connected_flag: Arc<AtomicBool>,
        secret_key: Option<Zeroizing<[u8; E2EE_KEY_BYTES]>>,
        last_received_at: Instant,
        reconnect_attempts: u32,
        request_counter: i64,
        write_tx: Option<mpsc::UnboundedSender<String>>,
        read_task: Option<tokio::task::JoinHandle<()>>,
        connect_waiters: Vec<oneshot::Sender<Result<(), NetError>>>,
        pending_requests: HashMap<i64, PendingRequest>,
        next_emit_push_seq: u64,
        pending_pushes: BTreeMap<u64, Option<(String, String)>>,
        handshake_deadline: Option<Instant>,
        next_heartbeat_at: Option<Instant>,
        probe_deadline: Option<(Instant, u64, Instant)>,
        reconnect_deadline: Option<Instant>,
        internal_tx: mpsc::UnboundedSender<InternalMsg>,
        event_tx: mpsc::UnboundedSender<WsActorEvent>,
        decrypt_sem: Arc<Semaphore>,
    }

    impl ActorState {
        fn sync_connected_flag(&self) {
            let ok = !self.closed
                && !self.disposed
                && self.is_socket_open
                && self.secret_key.is_some();
            self.is_connected_flag.store(ok, Ordering::Release);
        }

        fn is_connected(&self) -> bool {
            !self.closed
                && !self.disposed
                && self.is_socket_open
                && self.secret_key.is_some()
        }

        fn start_connect(&mut self) {
            if self.disposed || self.closed || self.is_connected() || self.is_connecting {
                return;
            }
            self.reconnect_deadline = None;
            self.epoch = self.epoch.saturating_add(1);
            let epoch = self.epoch;
            self.is_connecting = true;
            self.sync_connected_flag();

            let ws_url = match build_ws_url(&self.config.base_url) {
                Ok(u) => u,
                Err(_) => {
                    self.retire(epoch, "Connection handshake failed", true);
                    return;
                }
            };
            let connect_timeout = Duration::from_millis(self.config.connect_timeout_ms.max(50));
            let internal_tx = self.internal_tx.clone();
            tokio::spawn(async move {
                let connect_res = tokio::time::timeout(connect_timeout, connect_async(&ws_url)).await;
                let Ok(Ok((ws_stream, _))) = connect_res else {
                    let _ = internal_tx.send(InternalMsg::SocketOpenFailed {
                        epoch,
                        reason: "Connection handshake failed".to_owned(),
                    });
                    return;
                };
                let (mut sink, mut stream) = ws_stream.split();
                let (write_tx, mut write_rx) = mpsc::unbounded_channel::<String>();
                let write_tx_abort = internal_tx.clone();
                tokio::spawn(async move {
                    while let Some(msg) = write_rx.recv().await {
                        if sink.send(Message::Text(msg.into())).await.is_err() {
                            let _ = write_tx_abort.send(InternalMsg::SocketClosed {
                                epoch,
                                reason: "Connection to server lost".to_owned(),
                            });
                            break;
                        }
                    }
                    let _ = sink.close().await;
                });

                let read_internal_tx = internal_tx.clone();
                let read_task = tokio::spawn(async move {
                    let mut wire_seq: u64 = 0;
                    while let Some(frame_res) = stream.next().await {
                        match frame_res {
                            Ok(Message::Text(text)) => {
                                let seq = wire_seq;
                                wire_seq = wire_seq.saturating_add(1);
                                if read_internal_tx
                                    .send(InternalMsg::RawFrame {
                                        epoch,
                                        wire_seq: seq,
                                        text: text.to_string(),
                                    })
                                    .is_err()
                                {
                                    break;
                                }
                            }
                            Ok(Message::Binary(bin)) => {
                                if let Ok(text) = String::from_utf8(bin.to_vec()) {
                                    let seq = wire_seq;
                                    wire_seq = wire_seq.saturating_add(1);
                                    if read_internal_tx
                                        .send(InternalMsg::RawFrame {
                                            epoch,
                                            wire_seq: seq,
                                            text,
                                        })
                                        .is_err()
                                    {
                                        break;
                                    }
                                }
                            }
                            Ok(Message::Close(_)) => {
                                let _ = read_internal_tx.send(InternalMsg::SocketClosed {
                                    epoch,
                                    reason: "Connection to server closed".to_owned(),
                                });
                                return;
                            }
                            Ok(_) => {}
                            Err(_) => {
                                let _ = read_internal_tx.send(InternalMsg::SocketClosed {
                                    epoch,
                                    reason: "Connection to server lost".to_owned(),
                                });
                                return;
                            }
                        }
                    }
                    let _ = read_internal_tx.send(InternalMsg::SocketClosed {
                        epoch,
                        reason: "Connection to server closed".to_owned(),
                    });
                });

                let _ = internal_tx.send(InternalMsg::SocketOpened {
                    epoch,
                    write_tx,
                    read_task,
                });
            });
        }

        fn retire(&mut self, epoch: u64, reason: &str, reconnect: bool) {
            if epoch != self.epoch {
                return;
            }
            self.epoch = self.epoch.saturating_add(1);
            self.handshake_deadline = None;
            self.next_heartbeat_at = None;
            self.probe_deadline = None;
            if let Some(handle) = self.read_task.take() {
                handle.abort();
            }
            self.write_tx = None;
            self.is_socket_open = false;
            self.secret_key = None;
            self.is_connecting = false;
            self.sync_connected_flag();

            for waiter in self.connect_waiters.drain(..) {
                let _ = waiter.send(Err(NetError::Transport(reason.to_owned())));
            }
            for (_, pending) in self.pending_requests.drain() {
                let _ = pending
                    .reply
                    .send(Err(NetError::Transport(reason.to_owned())));
            }
            if reconnect {
                self.schedule_reconnect();
            }
        }

        fn schedule_reconnect(&mut self) {
            if self.closed || self.disposed || self.is_background_paused.load(Ordering::Acquire) {
                self.reconnect_deadline = None;
                return;
            }
            self.reconnect_attempts = self.reconnect_attempts.saturating_add(1);
            let mut rand_byte = [0u8; 1];
            let _ = hal::fill_random(&mut rand_byte);
            let delay_ms = compute_reconnect_delay_ms(self.reconnect_attempts, rand_byte[0]);
            self.reconnect_deadline = Some(Instant::now() + Duration::from_millis(delay_ms));
        }

        fn start_heartbeat(&mut self) {
            self.next_heartbeat_at = None;
            self.probe_deadline = None;
            if self.is_background_paused.load(Ordering::Acquire) || self.closed || self.disposed {
                return;
            }
            self.next_heartbeat_at =
                Some(Instant::now() + Duration::from_millis(self.config.heartbeat_interval_ms.max(10)));
        }

        fn send_ping(&mut self) {
            if !self.is_connected() {
                return;
            }
            let ts = std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .map_or(0, |d| d.as_millis() as i64);
            let msg = json!({ "action": "ping", "timestamp": ts }).to_string();
            if let Some(tx) = &self.write_tx {
                if tx.send(msg).is_err() {
                    let e = self.epoch;
                    self.retire(e, "Connection write failed", true);
                }
            }
        }

        fn send_client_hello(&mut self) {
            if !self.is_connected() {
                return;
            }
            let payload: Value =
                serde_json::from_str(&self.config.client_hello_json).unwrap_or_else(|_| json!({}));
            let frame = json!({
                "action": "client_hello",
                "payload": payload,
            })
            .to_string();
            if let Some(tx) = &self.write_tx {
                let _ = tx.send(frame);
            }
        }

        fn finish_push_seq(&mut self, seq: u64, push: Option<(String, String)>) {
            self.pending_pushes.insert(seq, push);
            while let Some(entry) = self.pending_pushes.remove(&self.next_emit_push_seq) {
                self.next_emit_push_seq = self.next_emit_push_seq.saturating_add(1);
                if let Some((action, payload_json)) = entry {
                    let _ = self
                        .event_tx
                        .send(WsActorEvent::Push { action, payload_json });
                }
            }
        }

        fn handle_decrypted_message(&mut self, epoch: u64, wire_seq: u64, msg: Value) {
            if epoch != self.epoch || self.closed || self.disposed {
                return;
            }
            let action = msg
                .get("action")
                .and_then(|v| v.as_str())
                .map(ToOwned::to_owned);

            if action.as_deref() == Some("key_exchange") {
                if let Some(key_b64) = msg.get("key").and_then(|v| v.as_str()) {
                    let Ok(decoded) = BASE64.decode(key_b64.as_bytes()) else {
                        self.retire(epoch, "Invalid connection key", true);
                        self.finish_push_seq(wire_seq, None);
                        return;
                    };
                    if decoded.len() != E2EE_KEY_BYTES {
                        self.retire(epoch, "Invalid connection key", true);
                        self.finish_push_seq(wire_seq, None);
                        return;
                    }
                    let mut arr = Zeroizing::new([0u8; E2EE_KEY_BYTES]);
                    arr.copy_from_slice(&decoded);
                    self.secret_key = Some(arr);
                    self.is_connecting = false;
                    self.reconnect_attempts = 0;
                    self.handshake_deadline = None;
                    self.sync_connected_flag();
                    self.start_heartbeat();
                    self.send_client_hello();
                    for waiter in self.connect_waiters.drain(..) {
                        let _ = waiter.send(Ok(()));
                    }
                    let _ = self.event_tx.send(WsActorEvent::Connected);
                }
                self.finish_push_seq(wire_seq, None);
                return;
            }

            if matches!(action.as_deref(), Some("ping") | Some("pong")) {
                self.finish_push_seq(wire_seq, None);
                return;
            }

            let request_id = msg.get("request_id").and_then(|v| {
                v.as_i64()
                    .or_else(|| v.as_str().and_then(|s| s.parse::<i64>().ok()))
            });

            if let Some(req_id) = request_id {
                if let Some(pending) = self.pending_requests.remove(&req_id) {
                    let err_msg = msg
                        .get("error")
                        .and_then(|v| v.as_str())
                        .filter(|s| !s.is_empty())
                        .map(ToOwned::to_owned);
                    let payload_json = msg
                        .get("payload")
                        .map(|v| v.to_string())
                        .unwrap_or_else(|| "null".to_owned());
                    if let Some(err) = err_msg {
                        if !is_auth_action(action.as_deref().unwrap_or(&pending.action))
                            && is_unauthorized_error(&err)
                        {
                            let _ = self.event_tx.send(WsActorEvent::Unauthorized {
                                sent_token: pending.sent_token,
                                action: action.or(Some(pending.action)),
                                error: err.clone(),
                            });
                        }
                        let _ = pending.reply.send(Err(NetError::Server {
                            status_code: 400,
                            message: err,
                            payload_json: Some(payload_json),
                        }));
                    } else {
                        let _ = pending.reply.send(Ok(WsRequestReply { payload_json }));
                    }
                }
                self.finish_push_seq(wire_seq, None);
                return;
            }

            // Stateful push: insert into wire-sequence reorder buffer so pushes stay strictly ordered.
            if let Some(act) = action.filter(|a| !a.is_empty()) {
                self.finish_push_seq(wire_seq, Some((act, msg.to_string())));
            } else {
                self.finish_push_seq(wire_seq, None);
            }
        }

        fn next_deadline(&self) -> Option<Instant> {
            let mut min_t: Option<Instant> = None;
            let mut push = |cand: Option<Instant>| {
                if let Some(t) = cand {
                    min_t = Some(match min_t {
                        Some(cur) if cur <= t => cur,
                        _ => t,
                    });
                }
            };
            push(self.handshake_deadline);
            push(self.next_heartbeat_at);
            push(self.probe_deadline.map(|p| p.0));
            push(self.reconnect_deadline);
            for pending in self.pending_requests.values() {
                push(Some(pending.deadline));
            }
            min_t
        }

        fn handle_timeouts(&mut self, now: Instant) {
            let expired_ids: Vec<i64> = self
                .pending_requests
                .iter()
                .filter(|(_, p)| p.deadline <= now)
                .map(|(&id, _)| id)
                .collect();
            for id in expired_ids {
                if let Some(pending) = self.pending_requests.remove(&id) {
                    let _ = pending.reply.send(Err(NetError::Timeout));
                }
            }

            if let Some(deadline) = self.handshake_deadline {
                if deadline <= now {
                    let e = self.epoch;
                    self.retire(e, "Connection handshake failed", true);
                    return;
                }
            }

            if let Some((deadline, probe_epoch, observed_rx)) = self.probe_deadline {
                if deadline <= now {
                    self.probe_deadline = None;
                    if probe_epoch == self.epoch
                        && self.is_connected()
                        && self.last_received_at <= observed_rx
                    {
                        self.retire(probe_epoch, "Connection probe timed out", true);
                        return;
                    }
                }
            }

            if let Some(hb_at) = self.next_heartbeat_at {
                if hb_at <= now {
                    if self.is_connected() {
                        if now.duration_since(self.last_received_at).as_millis() as u64
                            >= self.config.heartbeat_timeout_ms
                        {
                            let e = self.epoch;
                            self.retire(e, "Connection heartbeat timed out", true);
                            return;
                        }
                        self.send_ping();
                        if self.is_connected()
                            && !self.is_background_paused.load(Ordering::Acquire)
                        {
                            self.next_heartbeat_at = Some(
                                now + Duration::from_millis(self.config.heartbeat_interval_ms.max(10)),
                            );
                        }
                    } else {
                        self.next_heartbeat_at = None;
                    }
                }
            }

            if let Some(rc_at) = self.reconnect_deadline {
                if rc_at <= now {
                    self.reconnect_deadline = None;
                    if !self.closed
                        && !self.disposed
                        && !self.is_background_paused.load(Ordering::Acquire)
                        && !self.is_connected()
                        && !self.is_connecting
                    {
                        self.start_connect();
                    }
                }
            }
        }
    }

    async fn run_actor(
        client_id: u64,
        config: WsClientConfig,
        is_connected_flag: Arc<AtomicBool>,
        is_background_paused: Arc<AtomicBool>,
        mut cmd_rx: mpsc::UnboundedReceiver<ActorCmd>,
        event_tx: mpsc::UnboundedSender<WsActorEvent>,
    ) {
        let (internal_tx, mut internal_rx) = mpsc::unbounded_channel();
        let mut state = ActorState {
            client_id,
            config,
            epoch: 0,
            closed: false,
            disposed: false,
            is_connecting: false,
            is_socket_open: false,
            is_background_paused,
            is_connected_flag,
            secret_key: None,
            last_received_at: Instant::now(),
            reconnect_attempts: 0,
            request_counter: 0,
            write_tx: None,
            read_task: None,
            connect_waiters: Vec::new(),
            pending_requests: HashMap::new(),
            next_emit_push_seq: 0,
            pending_pushes: BTreeMap::new(),
            handshake_deadline: None,
            next_heartbeat_at: None,
            probe_deadline: None,
            reconnect_deadline: None,
            internal_tx,
            event_tx,
            decrypt_sem: Arc::new(Semaphore::new(MAX_PARALLEL_DECRYPTS)),
        };

        loop {
            let next_deadline = state.next_deadline();
            let sleep_fut = async move {
                match next_deadline {
                    Some(deadline) => tokio::time::sleep_until(deadline).await,
                    None => std::future::pending::<()>().await,
                }
            };
            tokio::pin!(sleep_fut);

            tokio::select! {
                cmd_opt = cmd_rx.recv() => {
                    let Some(cmd) = cmd_opt else { break; };
                    match cmd {
                        ActorCmd::Connect { reply } => {
                            if state.disposed {
                                let _ = reply.send(Err(NetError::Closed));
                                continue;
                            }
                            state.closed = false;
                            if state.is_connected() {
                                let _ = reply.send(Ok(()));
                                continue;
                            }
                            state.reconnect_deadline = None;
                            state.connect_waiters.push(reply);
                            if !state.is_connecting {
                                state.start_connect();
                            }
                        }
                        ActorCmd::Request { action, payload_json, token, timeout_ms, reply } => {
                            if state.disposed || state.closed || !state.is_connected() {
                                let _ = reply.send(Err(NetError::NotConnected));
                                continue;
                            }
                            let Some(key) = &state.secret_key else {
                                let _ = reply.send(Err(NetError::NotConnected));
                                continue;
                            };
                            if state.pending_requests.len() >= MAX_PENDING_REQUESTS {
                                let _ = reply.send(Err(NetError::TooManyPending));
                                continue;
                            }
                            state.request_counter = state.request_counter.saturating_add(1);
                            let req_id = state.request_counter;
                            let payload_val: Value = serde_json::from_str(&payload_json)
                                .unwrap_or_else(|_| json!({}));
                            let mut envelope_obj = json!({
                                "action": action,
                                "payload": payload_val,
                                "request_id": req_id,
                                "message_id": Uuid::new_v4().to_string(),
                            });
                            if let Some(tok) = token.as_deref().filter(|t| !t.is_empty()) {
                                envelope_obj["token"] = Value::String(tok.to_owned());
                            }
                            let sealed = match seal_ws_envelope(key, &envelope_obj.to_string()) {
                                Ok(s) => s,
                                Err(e) => {
                                    let _ = reply.send(Err(e));
                                    continue;
                                }
                            };
                            let sent = state
                                .write_tx
                                .as_ref()
                                .is_some_and(|tx| tx.send(sealed).is_ok());
                            if !sent {
                                let _ = reply.send(Err(NetError::NotConnected));
                                let e = state.epoch;
                                state.retire(e, "Connection write failed", true);
                                continue;
                            }
                            state.pending_requests.insert(
                                req_id,
                                PendingRequest {
                                    reply,
                                    sent_token: token,
                                    action,
                                    deadline: Instant::now() + Duration::from_millis(timeout_ms.max(10)),
                                },
                            );
                        }
                        ActorCmd::SendRaw { data } => {
                            if state.is_connected() {
                                if let Some(tx) = &state.write_tx {
                                    if tx.send(data).is_err() {
                                        let e = state.epoch;
                                        state.retire(e, "Connection write failed", true);
                                    }
                                }
                            }
                        }
                        ActorCmd::ReconnectNow => {
                            if state.closed
                                || state.disposed
                                || state.is_background_paused.load(Ordering::Acquire)
                            {
                                continue;
                            }
                            state.reconnect_deadline = None;
                            state.reconnect_attempts = 0;
                            if state.is_connected()
                                && Instant::now()
                                    .duration_since(state.last_received_at)
                                    .as_millis() as u64
                                    >= state.config.heartbeat_timeout_ms
                            {
                                let e = state.epoch;
                                state.retire(e, "Connection stale after resume", false);
                            }
                            if state.is_connected() {
                                let e = state.epoch;
                                let observed = state.last_received_at;
                                state.send_ping();
                                if state.is_connected() {
                                    state.probe_deadline = Some((
                                        Instant::now()
                                            + Duration::from_millis(state.config.probe_timeout_ms.max(10)),
                                        e,
                                        observed,
                                    ));
                                }
                            } else if !state.is_connecting {
                                state.start_connect();
                            }
                        }
                        ActorCmd::PauseForBackground => {
                            if !state.is_background_paused.swap(true, Ordering::AcqRel) {
                                state.next_heartbeat_at = None;
                                state.probe_deadline = None;
                                state.reconnect_deadline = None;
                            }
                        }
                        ActorCmd::ResumeFromBackground => {
                            if state.is_background_paused.swap(false, Ordering::AcqRel) {
                                if state.closed || state.disposed {
                                    continue;
                                }
                                if state.is_connected() {
                                    state.start_heartbeat();
                                }
                                state.reconnect_deadline = None;
                                state.reconnect_attempts = 0;
                                if state.is_connected()
                                    && Instant::now()
                                        .duration_since(state.last_received_at)
                                        .as_millis() as u64
                                        >= state.config.heartbeat_timeout_ms
                                {
                                    let e = state.epoch;
                                    state.retire(e, "Connection stale after resume", false);
                                }
                                if state.is_connected() {
                                    let e = state.epoch;
                                    let observed = state.last_received_at;
                                    state.send_ping();
                                    if state.is_connected() {
                                        state.probe_deadline = Some((
                                            Instant::now()
                                                + Duration::from_millis(state.config.probe_timeout_ms.max(10)),
                                            e,
                                            observed,
                                        ));
                                    }
                                } else if !state.is_connecting {
                                    state.start_connect();
                                }
                            }
                        }
                        ActorCmd::Disconnect => {
                            state.closed = true;
                            state.reconnect_deadline = None;
                            let e = state.epoch;
                            state.retire(e, "WebSocket disconnected", false);
                        }
                        ActorCmd::Close => {
                            state.closed = true;
                            state.disposed = true;
                            state.reconnect_deadline = None;
                            let e = state.epoch;
                            state.retire(e, "WebSocket client closed", false);
                            let _ = state.event_tx.send(WsActorEvent::Closed);
                            break;
                        }
                    }
                }
                msg_opt = internal_rx.recv() => {
                    let Some(msg) = msg_opt else { break; };
                    match msg {
                        InternalMsg::SocketOpened { epoch, write_tx, read_task } => {
                            if epoch != state.epoch || state.closed || state.disposed {
                                read_task.abort();
                                continue;
                            }
                            state.write_tx = Some(write_tx);
                            state.read_task = Some(read_task);
                            state.is_socket_open = true;
                            state.last_received_at = Instant::now();
                            state.pending_pushes.clear();
                            state.next_emit_push_seq = 0;
                            state.handshake_deadline = Some(
                                Instant::now() + Duration::from_millis(state.config.handshake_timeout_ms.max(50)),
                            );
                        }
                        InternalMsg::SocketOpenFailed { epoch, reason }
                        | InternalMsg::SocketClosed { epoch, reason } => {
                            state.retire(epoch, &reason, true);
                        }
                        InternalMsg::RawFrame { epoch, wire_seq, text } => {
                            if epoch != state.epoch || state.closed || state.disposed {
                                continue;
                            }
                            let Some(outer) = parse_incoming_outer_json(&text) else {
                                state.finish_push_seq(wire_seq, None);
                                continue;
                            };
                            state.last_received_at = Instant::now();
                            state.probe_deadline = None;

                            if outer.get("encrypted").and_then(|v| v.as_bool()) == Some(true) {
                                let Some(key) = state.secret_key.clone() else {
                                    state.finish_push_seq(wire_seq, None);
                                    continue;
                                };
                                let sem = Arc::clone(&state.decrypt_sem);
                                let tx = state.internal_tx.clone();
                                if text.len() >= HEAVY_FRAME_THRESHOLD {
                                    tokio::spawn(async move {
                                        let _permit = sem.acquire_owned().await;
                                        let res = tokio::task::spawn_blocking(move || {
                                            open_ws_envelope(&key, &outer)
                                        })
                                        .await
                                        .unwrap_or_else(|e| Err(NetError::Crypto(format!("Decrypt task panicked: {e}"))));
                                        let _ = tx.send(InternalMsg::DecodedEncrypted {
                                            epoch,
                                            wire_seq,
                                            result: res,
                                        });
                                    });
                                } else {
                                    let res = open_ws_envelope(&key, &outer);
                                    match res {
                                        Ok(val) => state.handle_decrypted_message(epoch, wire_seq, val),
                                        Err(_) => state.retire(epoch, "Invalid encrypted server frame", true),
                                    }
                                }
                            } else {
                                state.handle_decrypted_message(epoch, wire_seq, outer);
                            }
                        }
                        InternalMsg::DecodedEncrypted { epoch, wire_seq, result } => {
                            if epoch != state.epoch || state.closed || state.disposed {
                                continue;
                            }
                            match result {
                                Ok(val) => state.handle_decrypted_message(epoch, wire_seq, val),
                                Err(_) => state.retire(epoch, "Invalid encrypted server frame", true),
                            }
                        }
                    }
                }
                () = &mut sleep_fut => {
                    state.handle_timeouts(Instant::now());
                }
            }
        }

        if let Ok(mut guard) = clients().lock() {
            guard.remove(&state.client_id);
        }
    }
}

// ============================================================================
// Web-2 Coordinator (`web_sys::WebSocket` + JS event loop, zero COOP/COEP)
// ============================================================================

#[cfg(target_arch = "wasm32")]
mod imp {
    use std::cell::RefCell;
    use std::collections::HashMap;
    use std::rc::Rc;

    use base64::engine::general_purpose::STANDARD as BASE64;
    use base64::Engine;
    use futures_channel::{mpsc, oneshot};
    use futures_util::StreamExt;
    use js_sys::{ArrayBuffer, Date, Uint8Array};
    use uuid::Uuid;
    use wasm_bindgen::closure::Closure;
    use wasm_bindgen::{JsCast, JsValue};
    use wasm_bindgen_futures::spawn_local;
    use web_sys::{BinaryType, MessageEvent, WebSocket};
    use zeroize::Zeroizing;

    use super::*;
    use crate::crypto::E2EE_KEY_BYTES;
    use crate::hal;
    use crate::net::envelope::{
        build_ws_url, compute_reconnect_delay_ms, is_auth_action, is_unauthorized_error,
        open_ws_envelope, parse_incoming_outer_json, seal_ws_envelope,
    };

    const MAX_PENDING_REQUESTS: usize = 100;

    enum ActorCmd {
        Connect {
            reply: oneshot::Sender<Result<(), NetError>>,
        },
        Request {
            action: String,
            payload_json: String,
            token: Option<String>,
            timeout_ms: u64,
            reply: oneshot::Sender<Result<WsRequestReply, NetError>>,
        },
        SendRaw {
            data: String,
        },
        ReconnectNow,
        PauseForBackground,
        ResumeFromBackground,
        Disconnect,
        Close,
    }

    enum InternalMsg {
        SocketOpened { epoch: u64 },
        RawFrame { epoch: u64, wire_seq: u64, text: String },
        SocketClosed { epoch: u64, reason: String },
        ConnectTimeout { epoch: u64 },
        HandshakeTimeout { epoch: u64 },
        HeartbeatTick { epoch: u64 },
        ProbeTimeout { epoch: u64, observed_rx: f64 },
        ReconnectTick,
        RequestTimeout { req_id: i64 },
    }

    struct WebTimer {
        id: i32,
        _cb: Closure<dyn FnMut()>,
    }

    impl Drop for WebTimer {
        fn drop(&mut self) {
            if let Some(win) = web_sys::window() {
                win.clear_timeout_with_handle(self.id);
            }
        }
    }

    struct PendingRequest {
        reply: oneshot::Sender<Result<WsRequestReply, NetError>>,
        sent_token: Option<String>,
        action: String,
        timer_handle: Option<WebTimer>,
    }

    struct ActiveWebSocket {
        ws: WebSocket,
        _onopen: Closure<dyn FnMut(JsValue)>,
        _onmessage: Closure<dyn FnMut(MessageEvent)>,
        _onerror: Closure<dyn FnMut(JsValue)>,
        _onclose: Closure<dyn FnMut(JsValue)>,
    }

    impl Drop for ActiveWebSocket {
        fn drop(&mut self) {
            self.ws.set_onopen(None);
            self.ws.set_onmessage(None);
            self.ws.set_onerror(None);
            self.ws.set_onclose(None);
            let _ = self.ws.close();
        }
    }

    struct ClientSlot {
        is_connected: Arc<AtomicBool>,
        is_background_paused: Arc<AtomicBool>,
        cmd_tx: mpsc::UnboundedSender<ActorCmd>,
        event_rx: Option<mpsc::UnboundedReceiver<WsActorEvent>>,
    }

    thread_local! {
        static WEB_CLIENTS: RefCell<HashMap<u64, ClientSlot>> = RefCell::new(HashMap::new());
    }

    fn monotonic_now_ms() -> f64 {
        web_sys::window()
            .and_then(|win| win.performance())
            .map_or_else(Date::now, |perf| perf.now())
    }

    fn clear_timer(handle: &mut Option<WebTimer>) {
        let _ = handle.take();
    }

    fn set_timer(
        delay_ms: u64,
        tx: mpsc::UnboundedSender<InternalMsg>,
        msg_fn: impl FnOnce() -> InternalMsg + 'static,
    ) -> Option<WebTimer> {
        let win = web_sys::window()?;
        let mut opt_fn = Some(msg_fn);
        let cb = Closure::wrap(Box::new(move || {
            if let Some(f) = opt_fn.take() {
                let _ = tx.unbounded_send(f());
            }
        }) as Box<dyn FnMut()>);
        let id = win
            .set_timeout_with_callback_and_timeout_and_arguments_0(
                cb.as_ref().unchecked_ref(),
                delay_ms.min(i32::MAX as u64) as i32,
            )
            .ok()?;
        Some(WebTimer { id, _cb: cb })
    }

    pub fn ws_create_client(config: WsClientConfig) -> Result<u64, NetError> {
        let _ = build_ws_url(&config.base_url)?;
        let id = NEXT_CLIENT_ID.fetch_add(1, Ordering::Relaxed);
        let is_connected = Arc::new(AtomicBool::new(false));
        let is_background_paused = Arc::new(AtomicBool::new(false));
        let (cmd_tx, cmd_rx) = mpsc::unbounded();
        let (event_tx, event_rx) = mpsc::unbounded();

        WEB_CLIENTS.with(|c| {
            c.borrow_mut().insert(
                id,
                ClientSlot {
                    is_connected: Arc::clone(&is_connected),
                    is_background_paused: Arc::clone(&is_background_paused),
                    cmd_tx,
                    event_rx: Some(event_rx),
                },
            );
        });

        spawn_local(run_web_actor(
            id,
            config,
            is_connected,
            is_background_paused,
            cmd_rx,
            event_tx,
        ));
        Ok(id)
    }

    pub fn ws_attach_event_stream(
        client_id: u64,
    ) -> Result<mpsc::UnboundedReceiver<WsActorEvent>, NetError> {
        WEB_CLIENTS.with(|c| {
            let mut map = c.borrow_mut();
            let slot = map.get_mut(&client_id).ok_or(NetError::Closed)?;
            slot.event_rx
                .take()
                .ok_or_else(|| NetError::InvalidInput("WS event stream already attached".to_owned()))
        })
    }

    pub fn ws_pump_event_stream<F>(client_id: u64, mut on_event: F) -> Result<(), NetError>
    where
        F: FnMut(WsActorEvent) -> bool + 'static,
    {
        let mut rx = ws_attach_event_stream(client_id)?;
        spawn_local(async move {
            while let Some(ev) = rx.next().await {
                if !on_event(ev) {
                    break;
                }
            }
        });
        Ok(())
    }

    pub fn ws_is_connected(client_id: u64) -> bool {
        WEB_CLIENTS.with(|c| {
            c.borrow()
                .get(&client_id)
                .is_some_and(|s| s.is_connected.load(Ordering::Acquire))
        })
    }

    pub fn ws_is_background_paused(client_id: u64) -> bool {
        WEB_CLIENTS.with(|c| {
            c.borrow()
                .get(&client_id)
                .is_some_and(|s| s.is_background_paused.load(Ordering::Acquire))
        })
    }

    fn send_cmd(client_id: u64, cmd: ActorCmd) -> Result<(), NetError> {
        let tx = WEB_CLIENTS.with(|c| c.borrow().get(&client_id).map(|s| s.cmd_tx.clone()));
        let tx = tx.ok_or(NetError::Closed)?;
        tx.unbounded_send(cmd).map_err(|_| NetError::Closed)
    }

    pub async fn ws_connect(client_id: u64) -> Result<(), NetError> {
        let (tx, rx) = oneshot::channel();
        send_cmd(client_id, ActorCmd::Connect { reply: tx })?;
        rx.await.map_err(|_| NetError::Closed)?
    }

    pub async fn ws_send_request(
        client_id: u64,
        action: String,
        payload_json: String,
        token: Option<String>,
        timeout_ms: u64,
    ) -> Result<WsRequestReply, NetError> {
        let (tx, rx) = oneshot::channel();
        send_cmd(
            client_id,
            ActorCmd::Request {
                action,
                payload_json,
                token,
                timeout_ms,
                reply: tx,
            },
        )?;
        rx.await.map_err(|_| NetError::Closed)?
    }

    pub fn ws_send_raw(client_id: u64, data: String) -> Result<(), NetError> {
        send_cmd(client_id, ActorCmd::SendRaw { data })
    }

    pub fn ws_reconnect_now(client_id: u64) {
        let _ = send_cmd(client_id, ActorCmd::ReconnectNow);
    }

    pub fn ws_pause_for_background(client_id: u64) {
        let _ = send_cmd(client_id, ActorCmd::PauseForBackground);
    }

    pub fn ws_resume_from_background(client_id: u64) {
        let _ = send_cmd(client_id, ActorCmd::ResumeFromBackground);
    }

    pub fn ws_disconnect(client_id: u64) {
        let _ = send_cmd(client_id, ActorCmd::Disconnect);
    }

    pub fn ws_close_client(client_id: u64) {
        let _ = send_cmd(client_id, ActorCmd::Close);
    }

    struct WebActorState {
        client_id: u64,
        config: WsClientConfig,
        epoch: u64,
        closed: bool,
        disposed: bool,
        is_connecting: bool,
        is_socket_open: bool,
        is_background_paused: Arc<AtomicBool>,
        is_connected_flag: Arc<AtomicBool>,
        secret_key: Option<Zeroizing<[u8; E2EE_KEY_BYTES]>>,
        last_received_ms: f64,
        reconnect_attempts: u32,
        request_counter: i64,
        socket: Option<ActiveWebSocket>,
        connect_waiters: Vec<oneshot::Sender<Result<(), NetError>>>,
        pending_requests: HashMap<i64, PendingRequest>,
        // Note: WASM decrypts synchronously in RawFrame order, so no BTreeMap reorder buffer is needed.
        connect_timer: Option<WebTimer>,
        handshake_timer: Option<WebTimer>,
        heartbeat_timer: Option<WebTimer>,
        probe_timer: Option<WebTimer>,
        reconnect_timer: Option<WebTimer>,
        internal_tx: mpsc::UnboundedSender<InternalMsg>,
        event_tx: mpsc::UnboundedSender<WsActorEvent>,
    }

    impl WebActorState {
        fn sync_connected_flag(&self) {
            let ok = !self.closed
                && !self.disposed
                && self.is_socket_open
                && self.secret_key.is_some();
            self.is_connected_flag.store(ok, Ordering::Release);
        }

        fn is_connected(&self) -> bool {
            !self.closed
                && !self.disposed
                && self.is_socket_open
                && self.secret_key.is_some()
        }

        fn start_connect(&mut self) {
            if self.disposed || self.closed || self.is_connected() || self.is_connecting {
                return;
            }
            clear_timer(&mut self.reconnect_timer);
            self.epoch = self.epoch.saturating_add(1);
            let epoch = self.epoch;
            self.is_connecting = true;
            self.sync_connected_flag();

            let Ok(ws_url) = build_ws_url(&self.config.base_url) else {
                self.retire(epoch, "Connection handshake failed", true);
                return;
            };
            let Ok(ws) = WebSocket::new(&ws_url) else {
                self.retire(epoch, "Connection handshake failed", true);
                return;
            };
            ws.set_binary_type(BinaryType::Arraybuffer);

            let tx_open = self.internal_tx.clone();
            let onopen = Closure::wrap(Box::new(move |_: JsValue| {
                let _ = tx_open.unbounded_send(InternalMsg::SocketOpened { epoch });
            }) as Box<dyn FnMut(JsValue)>);
            ws.set_onopen(Some(onopen.as_ref().unchecked_ref()));

            let tx_msg = self.internal_tx.clone();
            let seq_cell = Rc::new(std::cell::Cell::new(0u64));
            let onmessage = Closure::wrap(Box::new(move |ev: MessageEvent| {
                let data = ev.data();
                let maybe_text = if let Some(s) = data.as_string() {
                    Some(s)
                } else if let Ok(ab) = data.dyn_into::<ArrayBuffer>() {
                    String::from_utf8(Uint8Array::new(&ab).to_vec()).ok()
                } else {
                    None
                };
                if let Some(text) = maybe_text {
                    let seq = seq_cell.get();
                    seq_cell.set(seq.saturating_add(1));
                    let _ = tx_msg.unbounded_send(InternalMsg::RawFrame {
                        epoch,
                        wire_seq: seq,
                        text,
                    });
                }
            }) as Box<dyn FnMut(MessageEvent)>);
            ws.set_onmessage(Some(onmessage.as_ref().unchecked_ref()));

            let tx_err = self.internal_tx.clone();
            let onerror = Closure::wrap(Box::new(move |_: JsValue| {
                let _ = tx_err.unbounded_send(InternalMsg::SocketClosed {
                    epoch,
                    reason: "Connection to server lost".to_owned(),
                });
            }) as Box<dyn FnMut(JsValue)>);
            ws.set_onerror(Some(onerror.as_ref().unchecked_ref()));

            let tx_close = self.internal_tx.clone();
            let onclose = Closure::wrap(Box::new(move |_: JsValue| {
                let _ = tx_close.unbounded_send(InternalMsg::SocketClosed {
                    epoch,
                    reason: "Connection to server closed".to_owned(),
                });
            }) as Box<dyn FnMut(JsValue)>);
            ws.set_onclose(Some(onclose.as_ref().unchecked_ref()));

            self.socket = Some(ActiveWebSocket {
                ws,
                _onopen: onopen,
                _onmessage: onmessage,
                _onerror: onerror,
                _onclose: onclose,
            });
            self.connect_timer = set_timer(
                self.config.connect_timeout_ms.max(50),
                self.internal_tx.clone(),
                move || InternalMsg::ConnectTimeout { epoch },
            );
        }

        fn retire(&mut self, epoch: u64, reason: &str, reconnect: bool) {
            if epoch != self.epoch {
                return;
            }
            self.epoch = self.epoch.saturating_add(1);
            clear_timer(&mut self.connect_timer);
            clear_timer(&mut self.handshake_timer);
            clear_timer(&mut self.heartbeat_timer);
            clear_timer(&mut self.probe_timer);
            self.socket = None;
            self.is_socket_open = false;
            self.secret_key = None;
            self.is_connecting = false;
            self.sync_connected_flag();

            for waiter in self.connect_waiters.drain(..) {
                let _ = waiter.send(Err(NetError::Transport(reason.to_owned())));
            }
            for (_, mut pending) in self.pending_requests.drain() {
                clear_timer(&mut pending.timer_handle);
                let _ = pending
                    .reply
                    .send(Err(NetError::Transport(reason.to_owned())));
            }
            if reconnect {
                self.schedule_reconnect();
            }
        }

        fn schedule_reconnect(&mut self) {
            clear_timer(&mut self.reconnect_timer);
            if self.closed || self.disposed || self.is_background_paused.load(Ordering::Acquire) {
                return;
            }
            self.reconnect_attempts = self.reconnect_attempts.saturating_add(1);
            let mut rand_byte = [0u8; 1];
            let _ = hal::fill_random(&mut rand_byte);
            let delay_ms = compute_reconnect_delay_ms(self.reconnect_attempts, rand_byte[0]);
            self.reconnect_timer = set_timer(
                delay_ms,
                self.internal_tx.clone(),
                || InternalMsg::ReconnectTick,
            );
        }

        fn arm_heartbeat(&mut self) {
            clear_timer(&mut self.heartbeat_timer);
            if self.is_background_paused.load(Ordering::Acquire)
                || self.closed
                || self.disposed
                || !self.is_connected()
            {
                return;
            }
            let epoch = self.epoch;
            self.heartbeat_timer = set_timer(
                self.config.heartbeat_interval_ms.max(10),
                self.internal_tx.clone(),
                move || InternalMsg::HeartbeatTick { epoch },
            );
        }

        fn send_text(&mut self, text: &str) -> bool {
            let Some(active) = &self.socket else {
                return false;
            };
            if active.ws.send_with_str(text).is_err() {
                let e = self.epoch;
                self.retire(e, "Connection write failed", true);
                return false;
            }
            true
        }

        fn send_ping(&mut self) {
            if !self.is_connected() {
                return;
            }
            let msg = json!({
                "action": "ping",
                "timestamp": Date::now() as i64,
            })
            .to_string();
            let _ = self.send_text(&msg);
        }

        fn send_client_hello(&mut self) {
            if !self.is_connected() {
                return;
            }
            let payload: Value =
                serde_json::from_str(&self.config.client_hello_json).unwrap_or_else(|_| json!({}));
            let frame = json!({
                "action": "client_hello",
                "payload": payload,
            })
            .to_string();
            let _ = self.send_text(&frame);
        }

        fn reconnect_now(&mut self) {
            if self.closed || self.disposed || self.is_background_paused.load(Ordering::Acquire) {
                return;
            }
            clear_timer(&mut self.reconnect_timer);
            self.reconnect_attempts = 0;
            let now_ms = monotonic_now_ms();
            if self.is_connected()
                && now_ms - self.last_received_ms >= self.config.heartbeat_timeout_ms as f64
            {
                let e = self.epoch;
                self.retire(e, "Connection stale after resume", false);
            }
            if self.is_connected() {
                let epoch = self.epoch;
                let observed_rx = self.last_received_ms;
                self.send_ping();
                if self.is_connected() {
                    clear_timer(&mut self.probe_timer);
                    self.probe_timer = set_timer(
                        self.config.probe_timeout_ms.max(10),
                        self.internal_tx.clone(),
                        move || InternalMsg::ProbeTimeout { epoch, observed_rx },
                    );
                }
            } else if !self.is_connecting {
                self.start_connect();
            }
        }

        fn handle_message(&mut self, epoch: u64, _wire_seq: u64, msg: Value) {
            if epoch != self.epoch || self.closed || self.disposed {
                return;
            }
            let action = msg
                .get("action")
                .and_then(|v| v.as_str())
                .map(ToOwned::to_owned);

            if action.as_deref() == Some("key_exchange") {
                if let Some(key_b64) = msg.get("key").and_then(|v| v.as_str()) {
                    let Ok(decoded) = BASE64.decode(key_b64.as_bytes()) else {
                        self.retire(epoch, "Invalid connection key", true);
                        return;
                    };
                    if decoded.len() != E2EE_KEY_BYTES {
                        self.retire(epoch, "Invalid connection key", true);
                        return;
                    }
                    let mut arr = Zeroizing::new([0u8; E2EE_KEY_BYTES]);
                    arr.copy_from_slice(&decoded);
                    self.secret_key = Some(arr);
                    self.is_connecting = false;
                    self.reconnect_attempts = 0;
                    clear_timer(&mut self.handshake_timer);
                    self.sync_connected_flag();
                    self.arm_heartbeat();
                    self.send_client_hello();
                    for waiter in self.connect_waiters.drain(..) {
                        let _ = waiter.send(Ok(()));
                    }
                    let _ = self.event_tx.unbounded_send(WsActorEvent::Connected);
                }
                return;
            }

            if matches!(action.as_deref(), Some("ping") | Some("pong")) {
                return;
            }

            let request_id = msg.get("request_id").and_then(|v| {
                v.as_i64()
                    .or_else(|| v.as_str().and_then(|s| s.parse::<i64>().ok()))
            });

            if let Some(req_id) = request_id {
                if let Some(mut pending) = self.pending_requests.remove(&req_id) {
                    clear_timer(&mut pending.timer_handle);
                    let err_msg = msg
                        .get("error")
                        .and_then(|v| v.as_str())
                        .filter(|s| !s.is_empty())
                        .map(ToOwned::to_owned);
                    let payload_json = msg
                        .get("payload")
                        .map(|v| v.to_string())
                        .unwrap_or_else(|| "null".to_owned());
                    if let Some(err) = err_msg {
                        if !is_auth_action(action.as_deref().unwrap_or(&pending.action))
                            && is_unauthorized_error(&err)
                        {
                            let _ = self.event_tx.unbounded_send(WsActorEvent::Unauthorized {
                                sent_token: pending.sent_token,
                                action: action.or(Some(pending.action)),
                                error: err.clone(),
                            });
                        }
                        let _ = pending.reply.send(Err(NetError::Server {
                            status_code: 400,
                            message: err,
                            payload_json: Some(payload_json),
                        }));
                    } else {
                        let _ = pending.reply.send(Ok(WsRequestReply { payload_json }));
                    }
                }
                return;
            }

            if let Some(act) = action.filter(|a| !a.is_empty()) {
                let _ = self.event_tx.unbounded_send(WsActorEvent::Push {
                    action: act,
                    payload_json: msg.to_string(),
                });
            }
        }
    }

    async fn run_web_actor(
        client_id: u64,
        config: WsClientConfig,
        is_connected_flag: Arc<AtomicBool>,
        is_background_paused: Arc<AtomicBool>,
        mut cmd_rx: mpsc::UnboundedReceiver<ActorCmd>,
        event_tx: mpsc::UnboundedSender<WsActorEvent>,
    ) {
        let (internal_tx, mut internal_rx) = mpsc::unbounded();
        let mut state = WebActorState {
            client_id,
            config,
            epoch: 0,
            closed: false,
            disposed: false,
            is_connecting: false,
            is_socket_open: false,
            is_background_paused,
            is_connected_flag,
            secret_key: None,
            last_received_ms: monotonic_now_ms(),
            reconnect_attempts: 0,
            request_counter: 0,
            socket: None,
            connect_waiters: Vec::new(),
            pending_requests: HashMap::new(),
            connect_timer: None,
            handshake_timer: None,
            heartbeat_timer: None,
            probe_timer: None,
            reconnect_timer: None,
            internal_tx,
            event_tx,
        };

        enum Mux {
            Cmd(Option<ActorCmd>),
            Int(Option<InternalMsg>),
        }

        loop {
            let ev = futures_util::future::select(cmd_rx.next(), internal_rx.next()).await;
            let mux = match ev {
                futures_util::future::Either::Left((v, _)) => Mux::Cmd(v),
                futures_util::future::Either::Right((v, _)) => Mux::Int(v),
            };
            match mux {
                Mux::Cmd(None) | Mux::Int(None) => break,
                Mux::Cmd(Some(cmd)) => match cmd {
                    ActorCmd::Connect { reply } => {
                        if state.disposed {
                            let _ = reply.send(Err(NetError::Closed));
                            continue;
                        }
                        state.closed = false;
                        if state.is_connected() {
                            let _ = reply.send(Ok(()));
                            continue;
                        }
                        clear_timer(&mut state.reconnect_timer);
                        state.connect_waiters.push(reply);
                        if !state.is_connecting {
                            state.start_connect();
                        }
                    }
                    ActorCmd::Request { action, payload_json, token, timeout_ms, reply } => {
                        if state.disposed || state.closed || !state.is_connected() {
                            let _ = reply.send(Err(NetError::NotConnected));
                            continue;
                        }
                        let Some(key) = &state.secret_key else {
                            let _ = reply.send(Err(NetError::NotConnected));
                            continue;
                        };
                        if state.pending_requests.len() >= MAX_PENDING_REQUESTS {
                            let _ = reply.send(Err(NetError::TooManyPending));
                            continue;
                        }
                        state.request_counter = state.request_counter.saturating_add(1);
                        let req_id = state.request_counter;
                        let payload_val: Value =
                            serde_json::from_str(&payload_json).unwrap_or_else(|_| json!({}));
                        let mut env = json!({
                            "action": action,
                            "payload": payload_val,
                            "request_id": req_id,
                            "message_id": Uuid::new_v4().to_string(),
                        });
                        if let Some(tok) = token.as_deref().filter(|t| !t.is_empty()) {
                            env["token"] = Value::String(tok.to_owned());
                        }
                        let sealed = match seal_ws_envelope(key, &env.to_string()) {
                            Ok(s) => s,
                            Err(e) => {
                                let _ = reply.send(Err(e));
                                continue;
                            }
                        };
                        if !state.send_text(&sealed) {
                            let _ = reply.send(Err(NetError::NotConnected));
                            continue;
                        }
                        let timer_handle = set_timer(
                            timeout_ms.max(10),
                            state.internal_tx.clone(),
                            move || InternalMsg::RequestTimeout { req_id },
                        );
                        state.pending_requests.insert(
                            req_id,
                            PendingRequest {
                                reply,
                                sent_token: token,
                                action,
                                timer_handle,
                            },
                        );
                    }
                    ActorCmd::SendRaw { data } => {
                        if state.is_connected() {
                            let _ = state.send_text(&data);
                        }
                    }
                    ActorCmd::ReconnectNow => state.reconnect_now(),
                    ActorCmd::PauseForBackground => {
                        if !state.is_background_paused.swap(true, Ordering::AcqRel) {
                            clear_timer(&mut state.heartbeat_timer);
                            clear_timer(&mut state.probe_timer);
                            clear_timer(&mut state.reconnect_timer);
                        }
                    }
                    ActorCmd::ResumeFromBackground => {
                        if state.is_background_paused.swap(false, Ordering::AcqRel) {
                            if state.closed || state.disposed {
                                continue;
                            }
                            if state.is_connected() {
                                state.arm_heartbeat();
                            }
                            state.reconnect_now();
                        }
                    }
                    ActorCmd::Disconnect => {
                        state.closed = true;
                        clear_timer(&mut state.reconnect_timer);
                        let e = state.epoch;
                        state.retire(e, "WebSocket disconnected", false);
                    }
                    ActorCmd::Close => {
                        state.closed = true;
                        state.disposed = true;
                        clear_timer(&mut state.reconnect_timer);
                        let e = state.epoch;
                        state.retire(e, "WebSocket client closed", false);
                        let _ = state.event_tx.unbounded_send(WsActorEvent::Closed);
                        break;
                    }
                },
                Mux::Int(Some(msg)) => match msg {
                    InternalMsg::SocketOpened { epoch } => {
                        if epoch != state.epoch || state.closed || state.disposed {
                            continue;
                        }
                        clear_timer(&mut state.connect_timer);
                        state.is_socket_open = true;
                        state.last_received_ms = monotonic_now_ms();
                        let e = state.epoch;
                        state.handshake_timer = set_timer(
                            state.config.handshake_timeout_ms.max(50),
                            state.internal_tx.clone(),
                            move || InternalMsg::HandshakeTimeout { epoch: e },
                        );
                    }
                    InternalMsg::RawFrame { epoch, wire_seq, text } => {
                        if epoch != state.epoch || state.closed || state.disposed {
                            continue;
                        }
                        let Some(outer) = parse_incoming_outer_json(&text) else {
                            continue;
                        };
                        state.last_received_ms = monotonic_now_ms();
                        clear_timer(&mut state.probe_timer);
                        let msg = if outer.get("encrypted").and_then(|v| v.as_bool()) == Some(true) {
                            let Some(key) = &state.secret_key else {
                                continue;
                            };
                            match open_ws_envelope(key, &outer) {
                                Ok(v) => v,
                                Err(_) => {
                                    state.retire(epoch, "Invalid encrypted server frame", true);
                                    continue;
                                }
                            }
                        } else {
                            outer
                        };
                        state.handle_message(epoch, wire_seq, msg);
                    }
                    InternalMsg::SocketClosed { epoch, reason } => {
                        state.retire(epoch, &reason, true);
                    }
                    InternalMsg::ConnectTimeout { epoch } => {
                        state.connect_timer = None;
                        if epoch == state.epoch
                            && !state.closed
                            && !state.disposed
                            && !state.is_socket_open
                        {
                            state.retire(epoch, "Connection handshake failed", true);
                        }
                    }
                    InternalMsg::HandshakeTimeout { epoch } => {
                        state.handshake_timer = None;
                        if epoch == state.epoch
                            && !state.closed
                            && !state.disposed
                            && !state.is_connected()
                        {
                            state.retire(epoch, "Connection handshake failed", true);
                        }
                    }
                    InternalMsg::HeartbeatTick { epoch } => {
                        state.heartbeat_timer = None;
                        if epoch == state.epoch && state.is_connected() {
                            if monotonic_now_ms() - state.last_received_ms
                                >= state.config.heartbeat_timeout_ms as f64
                            {
                                state.retire(epoch, "Connection heartbeat timed out", true);
                            } else {
                                state.send_ping();
                                state.arm_heartbeat();
                            }
                        }
                    }
                    InternalMsg::ProbeTimeout { epoch, observed_rx } => {
                        state.probe_timer = None;
                        if epoch == state.epoch
                            && state.is_connected()
                            && state.last_received_ms <= observed_rx
                        {
                            state.retire(epoch, "Connection probe timed out", true);
                        }
                    }
                    InternalMsg::ReconnectTick => {
                        state.reconnect_timer = None;
                        if !state.closed
                            && !state.disposed
                            && !state.is_background_paused.load(Ordering::Acquire)
                            && !state.is_connected()
                            && !state.is_connecting
                        {
                            state.start_connect();
                        }
                    }
                    InternalMsg::RequestTimeout { req_id } => {
                        if let Some(pending) = state.pending_requests.remove(&req_id) {
                            let _ = pending.reply.send(Err(NetError::Timeout));
                        }
                    }
                },
            }
        }

        WEB_CLIENTS.with(|c| {
            c.borrow_mut().remove(&state.client_id);
        });
    }
}

pub use imp::*;

#[cfg(all(test, not(target_arch = "wasm32")))]
mod tests {
    use std::time::Duration;

    use base64::engine::general_purpose::STANDARD as BASE64;
    use base64::Engine;
    use futures_util::{SinkExt, StreamExt};
    use serde_json::json;
    use tokio::net::TcpListener;
    use tokio_tungstenite::{accept_async, tungstenite::Message};

    use super::*;
    use crate::net::envelope::{open_ws_envelope, seal_ws_envelope};

    fn test_config(port: u16) -> WsClientConfig {
        WsClientConfig {
            base_url: format!("http://127.0.0.1:{port}"),
            connect_timeout_ms: 2_000,
            handshake_timeout_ms: 2_000,
            heartbeat_interval_ms: 25_000,
            heartbeat_timeout_ms: 60_000,
            probe_timeout_ms: 300,
            client_hello_json: json!({
                "type": "client_hello",
                "platform": "rust_test",
                "app_version": "4.3.0",
            })
            .to_string(),
        }
    }

    #[test]
    fn native_ws_handshake_request_ack_and_ordered_pushes() {
        let rt = imp::shared_runtime().expect("runtime");
        rt.block_on(async {
            let listener = TcpListener::bind("127.0.0.1:0").await.expect("bind");
            let port = listener.local_addr().expect("addr").port();
            let key = [0x42u8; 32];

            let server = tokio::spawn(async move {
                let (stream, _) = listener.accept().await.expect("accept");
                let mut ws = accept_async(stream).await.expect("ws accept");
                let key_msg = json!({
                    "action": "key_exchange",
                    "key": BASE64.encode(key),
                });
                ws.send(Message::Text(key_msg.to_string().into()))
                    .await
                    .expect("send key");

                // Expect unencrypted client_hello
                let hello_frame = ws.next().await.expect("hello frame").expect("msg");
                let hello_plain: serde_json::Value =
                    serde_json::from_str(hello_frame.to_text().expect("txt")).expect("json");
                assert_eq!(hello_plain["action"], "client_hello");

                // Wait for request
                let req_frame = ws.next().await.expect("req frame").expect("msg");
                let req_outer: serde_json::Value =
                    serde_json::from_str(req_frame.to_text().expect("txt")).expect("json");
                let req_plain = open_ws_envelope(&key, &req_outer).expect("open req");
                let request_id = req_plain["request_id"].as_i64().expect("request_id");

                // Send heavy 180KB push 1, then request reply, then push 2
                let big_text = "A".repeat(180 * 1024);
                let push1 = json!({
                    "action": "new_message",
                    "payload": { "seq": 1, "body": big_text }
                });
                let ack = json!({
                    "request_id": request_id,
                    "status": 200,
                    "payload": { "ok": true }
                });
                let push2 = json!({
                    "action": "new_message",
                    "payload": { "seq": 2 }
                });
                ws.send(Message::Text(
                    seal_ws_envelope(&key, &push1.to_string()).unwrap().into(),
                ))
                .await
                .unwrap();
                ws.send(Message::Text(
                    seal_ws_envelope(&key, &ack.to_string()).unwrap().into(),
                ))
                .await
                .unwrap();
                ws.send(Message::Text(
                    seal_ws_envelope(&key, &push2.to_string()).unwrap().into(),
                ))
                .await
                .unwrap();

                tokio::time::sleep(Duration::from_millis(200)).await;
            });

            let client_id = ws_create_client(test_config(port)).expect("create");
            let mut rx = ws_attach_event_stream(client_id).expect("attach");
            ws_connect(client_id).await.expect("connect");
            assert!(ws_is_connected(client_id));

            let reply = ws_send_request(
                client_id,
                "echo".to_owned(),
                json!({"hello": "world"}).to_string(),
                Some("tok_1".to_owned()),
                3_000,
            )
            .await
            .expect("reply");
            let reply_json: serde_json::Value = serde_json::from_str(&reply.payload_json).unwrap();
            assert_eq!(reply_json["ok"], true);

            let mut pushes = Vec::new();
            let deadline = tokio::time::Instant::now() + Duration::from_secs(3);
            while pushes.len() < 2 {
                let remaining = deadline.saturating_duration_since(tokio::time::Instant::now());
                let ev = tokio::time::timeout(remaining, rx.recv())
                    .await
                    .expect("push timeout")
                    .expect("stream open");
                if let WsActorEvent::Push { payload_json, .. } = ev {
                    let v: serde_json::Value = serde_json::from_str(&payload_json).unwrap();
                    pushes.push(v["payload"]["seq"].as_i64().unwrap());
                }
            }
            assert_eq!(pushes, vec![1, 2]);
            ws_close_client(client_id);
            server.await.unwrap();
        });
    }

    #[test]
    fn native_ws_rejects_short_key_exchange_fail_closed() {
        let rt = imp::shared_runtime().expect("runtime");
        rt.block_on(async {
            let listener = TcpListener::bind("127.0.0.1:0").await.expect("bind");
            let port = listener.local_addr().expect("addr").port();

            let server = tokio::spawn(async move {
                let (stream, _) = listener.accept().await.expect("accept");
                let mut ws = accept_async(stream).await.expect("ws accept");
                let key_msg = json!({
                    "action": "key_exchange",
                    "key": BASE64.encode([1u8, 2, 3]),
                });
                let _ = ws.send(Message::Text(key_msg.to_string().into())).await;
                tokio::time::sleep(Duration::from_millis(150)).await;
            });

            let client_id = ws_create_client(test_config(port)).expect("create");
            let err = ws_connect(client_id).await.expect_err("must fail closed");
            assert!(!err.to_string().is_empty());
            ws_close_client(client_id);
            let _ = server.await;
        });
    }

    #[test]
    fn native_ws_request_timeout_and_reconnect_now() {
        let rt = imp::shared_runtime().expect("runtime");
        rt.block_on(async {
            let listener = TcpListener::bind("127.0.0.1:0").await.expect("bind");
            let port = listener.local_addr().expect("addr").port();
            let key = [0x17u8; 32];

            let server = tokio::spawn(async move {
                for _conn in 0..2 {
                    let Ok((stream, _)) = listener.accept().await else {
                        break;
                    };
                    let Ok(mut ws) = accept_async(stream).await else {
                        continue;
                    };
                    let key_msg = json!({
                        "action": "key_exchange",
                        "key": BASE64.encode(key),
                    });
                    if ws
                        .send(Message::Text(key_msg.to_string().into()))
                        .await
                        .is_err()
                    {
                        continue;
                    }
                    // Consume frames without answering requests or pings on first connection,
                    // then respond on second connection.
                    while let Some(Ok(frame)) = ws.next().await {
                        if let Ok(txt) = frame.to_text() {
                            if let Some(outer) = crate::net::envelope::parse_incoming_outer_json(txt)
                            {
                                if outer.get("encrypted").and_then(|v| v.as_bool()) == Some(true) {
                                    if let Ok(plain) = open_ws_envelope(&key, &outer) {
                                        if plain.get("action").and_then(|v| v.as_str())
                                            == Some("after_reconnect")
                                        {
                                            let rid = plain["request_id"].as_i64().unwrap();
                                            let ack = json!({
                                                "request_id": rid,
                                                "status": 200,
                                                "payload": {"reconnected": true}
                                            });
                                            let _ = ws
                                                .send(Message::Text(
                                                    seal_ws_envelope(&key, &ack.to_string())
                                                        .unwrap()
                                                        .into(),
                                                ))
                                                .await;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            });

            let client_id = ws_create_client(test_config(port)).expect("create");
            let mut rx = ws_attach_event_stream(client_id).expect("attach");
            ws_connect(client_id).await.expect("connect");

            let err = ws_send_request(
                client_id,
                "ignore_me".to_owned(),
                json!({}).to_string(),
                None,
                150,
            )
            .await
            .expect_err("must time out");
            assert!(matches!(err, NetError::Timeout));

            ws_reconnect_now(client_id);
            // Wait for probe timeout + reconnect Connected event
            let mut connected_count = 0;
            let deadline = tokio::time::Instant::now() + Duration::from_secs(4);
            while connected_count < 2 {
                let remaining = deadline.saturating_duration_since(tokio::time::Instant::now());
                if let Ok(Some(WsActorEvent::Connected)) =
                    tokio::time::timeout(remaining, rx.recv()).await
                {
                    connected_count += 1;
                }
            }

            let reply = ws_send_request(
                client_id,
                "after_reconnect".to_owned(),
                json!({}).to_string(),
                None,
                2_000,
            )
            .await
            .expect("after reconnect reply");
            assert!(reply.payload_json.contains("reconnected"));
            ws_close_client(client_id);
            server.abort();
        });
    }
}
