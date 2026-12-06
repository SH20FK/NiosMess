use std::fmt;

use crate::daemon::{
    self, DaemonError, DaemonNotificationDecision, DaemonPushEvent, DaemonStatus,
    DaemonSyncSnapshot,
};

#[derive(Debug, Clone)]
pub struct ApiDaemonError {
    pub message: String,
}

impl From<DaemonError> for ApiDaemonError {
    fn from(err: DaemonError) -> Self {
        Self {
            message: err.to_string(),
        }
    }
}

impl fmt::Display for ApiDaemonError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}", self.message)
    }
}

impl std::error::Error for ApiDaemonError {}

#[derive(Debug, Clone)]
pub struct ApiDaemonPushEvent {
    pub event_type: String,
    pub chat_id: Option<i64>,
    pub message_id: Option<i64>,
    pub room_id: Option<String>,
    pub is_secret: bool,
    pub payload_json: String,
}

impl From<DaemonPushEvent> for ApiDaemonPushEvent {
    fn from(v: DaemonPushEvent) -> Self {
        Self {
            event_type: v.event_type,
            chat_id: v.chat_id,
            message_id: v.message_id,
            room_id: v.room_id,
            is_secret: v.is_secret,
            payload_json: v.payload_json,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiDaemonNotificationDecision {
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

impl From<DaemonNotificationDecision> for ApiDaemonNotificationDecision {
    fn from(v: DaemonNotificationDecision) -> Self {
        Self {
            show: v.show,
            channel_id: v.channel_id,
            notification_id: v.notification_id,
            title: v.title,
            body: v.body,
            route: v.route,
            is_call: v.is_call,
            is_secret: v.is_secret,
            suppressed_reason: v.suppressed_reason,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiDaemonStatus {
    pub running: bool,
    pub authenticated: bool,
    pub user_id: i64,
    pub account_epoch: u64,
    pub wake_lock: bool,
    pub ui_attached: bool,
    pub pending_events_count: u32,
    pub locale: String,
}

impl From<DaemonStatus> for ApiDaemonStatus {
    fn from(v: DaemonStatus) -> Self {
        Self {
            running: v.running,
            authenticated: v.authenticated,
            user_id: v.user_id,
            account_epoch: v.account_epoch,
            wake_lock: v.wake_lock,
            ui_attached: v.ui_attached,
            pending_events_count: v.pending_events_count,
            locale: v.locale,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiDaemonSyncSnapshot {
    pub status: ApiDaemonStatus,
    pub pending_events: Vec<ApiDaemonPushEvent>,
}

impl From<DaemonSyncSnapshot> for ApiDaemonSyncSnapshot {
    fn from(v: DaemonSyncSnapshot) -> Self {
        Self {
            status: v.status.into(),
            pending_events: v.pending_events.into_iter().map(Into::into).collect(),
        }
    }
}

#[flutter_rust_bridge::frb(sync)]
pub fn daemon_configure_account(
    user_id: i64,
    authenticated: bool,
    locale: Option<String>,
) -> Result<ApiDaemonStatus, ApiDaemonError> {
    daemon::daemon_configure_account(user_id, authenticated, locale)
        .map(Into::into)
        .map_err(ApiDaemonError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn daemon_start(wake_lock: bool) -> Result<ApiDaemonStatus, ApiDaemonError> {
    daemon::daemon_start(wake_lock)
        .map(Into::into)
        .map_err(ApiDaemonError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn daemon_update(wake_lock: bool) -> Result<ApiDaemonStatus, ApiDaemonError> {
    daemon::daemon_update(wake_lock)
        .map(Into::into)
        .map_err(ApiDaemonError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn daemon_stop() -> Result<ApiDaemonStatus, ApiDaemonError> {
    daemon::daemon_stop()
        .map(Into::into)
        .map_err(ApiDaemonError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn daemon_is_running() -> bool {
    daemon::daemon_is_running()
}

#[flutter_rust_bridge::frb(sync)]
pub fn daemon_status() -> Result<ApiDaemonStatus, ApiDaemonError> {
    daemon::daemon_status()
        .map(Into::into)
        .map_err(ApiDaemonError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn daemon_attach_ui() -> Result<ApiDaemonSyncSnapshot, ApiDaemonError> {
    daemon::daemon_attach_ui()
        .map(Into::into)
        .map_err(ApiDaemonError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn daemon_detach_ui() -> Result<ApiDaemonStatus, ApiDaemonError> {
    daemon::daemon_detach_ui()
        .map(Into::into)
        .map_err(ApiDaemonError::from)
}

#[flutter_rust_bridge::frb(sync)]
pub fn daemon_ingest_fcm_push(
    payload_json: String,
) -> Result<ApiDaemonNotificationDecision, ApiDaemonError> {
    daemon::daemon_ingest_fcm_push(&payload_json)
        .map(Into::into)
        .map_err(ApiDaemonError::from)
}
