//! FRB API surface for Zero-JSON Rust ViewModels (`crates/nios_core/src/ui_vm`).

use flutter_rust_bridge::frb;

use crate::api::core::{NiosCoreError, NiosCoreErrorCode};
use crate::storage::{self, StorageError};
use crate::ui_vm::{
    text_parser, UiBadgeChip, UiChatRow, UiHistoryPage, UiMediaKind, UiMediaMeta, UiMessagePacket,
    UiReaction, UiTextRun,
};

fn map_storage_err(err: StorageError) -> NiosCoreError {
    let code = match err {
        StorageError::NotInitialized => NiosCoreErrorCode::NotInitialized,
        StorageError::AccountErased => NiosCoreErrorCode::AccountErased,
        StorageError::Cleared => NiosCoreErrorCode::Cleared,
        StorageError::InvalidInput(_) => NiosCoreErrorCode::InvalidInput,
        StorageError::AuthenticationFailed(_) => NiosCoreErrorCode::AuthenticationFailed,
        StorageError::Crypto(_) | StorageError::Io(_) => NiosCoreErrorCode::IoError,
    };
    NiosCoreError::new(code, err.to_string())
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ApiUiTextRunKind {
    Plain,
    Url,
    Mention,
    CustomEmoji,
    Spoiler,
}

#[derive(Debug, Clone)]
pub struct ApiUiTextRun {
    pub kind: ApiUiTextRunKind,
    pub text: String,
    pub href: String,
    pub trailing: String,
    pub bold: bool,
}

impl From<UiTextRun> for ApiUiTextRun {
    fn from(v: UiTextRun) -> Self {
        match v {
            UiTextRun::Plain { text, bold } => Self {
                kind: ApiUiTextRunKind::Plain,
                text,
                href: String::new(),
                trailing: String::new(),
                bold,
            },
            UiTextRun::Url {
                text,
                href,
                trailing,
                bold,
            } => Self {
                kind: ApiUiTextRunKind::Url,
                text,
                href,
                trailing,
                bold,
            },
            UiTextRun::Mention {
                text,
                handle,
                trailing,
                bold,
            } => Self {
                kind: ApiUiTextRunKind::Mention,
                text,
                href: handle,
                trailing,
                bold,
            },
            UiTextRun::CustomEmoji { shortcode, bold } => Self {
                kind: ApiUiTextRunKind::CustomEmoji,
                text: shortcode,
                href: String::new(),
                trailing: String::new(),
                bold,
            },
            UiTextRun::Spoiler { text } => Self {
                kind: ApiUiTextRunKind::Spoiler,
                text,
                href: String::new(),
                trailing: String::new(),
                bold: false,
            },
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ApiUiMediaKind {
    None,
    Image,
    Video,
    Voice,
    Circle,
    Sticker,
    File,
    Album,
}

impl From<UiMediaKind> for ApiUiMediaKind {
    fn from(v: UiMediaKind) -> Self {
        match v {
            UiMediaKind::None => Self::None,
            UiMediaKind::Image => Self::Image,
            UiMediaKind::Video => Self::Video,
            UiMediaKind::Voice => Self::Voice,
            UiMediaKind::Circle => Self::Circle,
            UiMediaKind::Sticker => Self::Sticker,
            UiMediaKind::File => Self::File,
            UiMediaKind::Album => Self::Album,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiUiMediaMeta {
    pub kind: ApiUiMediaKind,
    pub url: String,
    pub extra_urls: Vec<String>,
    pub mime: Option<String>,
    pub name: Option<String>,
    pub size_bytes: Option<i64>,
    pub duration_sec: Option<u32>,
    pub width: u32,
    pub height: u32,
    pub sticker_id: Option<i64>,
    pub sticker_set_id: Option<i64>,
    pub sticker_emoji: Option<String>,
    pub is_animated: bool,
}

impl From<UiMediaMeta> for ApiUiMediaMeta {
    fn from(v: UiMediaMeta) -> Self {
        Self {
            kind: v.kind.into(),
            url: v.url,
            extra_urls: v.extra_urls,
            mime: v.mime,
            name: v.name,
            size_bytes: v.size_bytes,
            duration_sec: v.duration_sec,
            width: v.width,
            height: v.height,
            sticker_id: v.sticker_id,
            sticker_set_id: v.sticker_set_id,
            sticker_emoji: v.sticker_emoji,
            is_animated: v.is_animated,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiUiReaction {
    pub emoji: String,
    pub count: u32,
}

impl From<UiReaction> for ApiUiReaction {
    fn from(v: UiReaction) -> Self {
        Self {
            emoji: v.emoji,
            count: v.count,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiUiBadgeChip {
    pub id: i64,
    pub name: String,
    pub icon: String,
    pub color: String,
}

impl From<UiBadgeChip> for ApiUiBadgeChip {
    fn from(v: UiBadgeChip) -> Self {
        Self {
            id: v.id,
            name: v.name,
            icon: v.icon,
            color: v.color,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiUiMessagePacket {
    pub msg_id: i64,
    pub chat_id: i64,
    pub client_msg_id: Option<String>,
    pub sender_id: i64,
    pub sender_username: String,
    pub sender_display_name: String,
    pub sender_avatar_url: Option<String>,
    pub sender_badges: Vec<ApiUiBadgeChip>,
    pub hidden_badges_count: u16,
    pub sent_ms: i64,
    pub edited_ms: Option<i64>,
    pub expires_at_ms: Option<i64>,
    pub msg_flags: u32,
    pub group_flags: u32,
    pub reply_to_id: Option<i64>,
    pub comments_count: u32,
    pub forward_sender: Option<String>,
    pub runs: Vec<ApiUiTextRun>,
    pub media: Option<ApiUiMediaMeta>,
    pub e2ee_file_key: Option<String>,
    pub reactions: Vec<ApiUiReaction>,
    pub order_key: String,
    pub est_lines: u16,
}

impl From<UiMessagePacket> for ApiUiMessagePacket {
    fn from(v: UiMessagePacket) -> Self {
        Self {
            msg_id: v.msg_id,
            chat_id: v.chat_id,
            client_msg_id: v.client_msg_id,
            sender_id: v.sender_id,
            sender_username: v.sender_username,
            sender_display_name: v.sender_display_name,
            sender_avatar_url: v.sender_avatar_url,
            sender_badges: v.sender_badges.into_iter().map(Into::into).collect(),
            hidden_badges_count: v.hidden_badges_count,
            sent_ms: v.sent_ms,
            edited_ms: v.edited_ms,
            expires_at_ms: v.expires_at_ms,
            msg_flags: v.msg_flags,
            group_flags: v.group_flags,
            reply_to_id: v.reply_to_id,
            comments_count: v.comments_count,
            forward_sender: v.forward_sender,
            runs: v.runs.into_iter().map(Into::into).collect(),
            media: v.media.map(Into::into),
            e2ee_file_key: v.e2ee_file_key,
            reactions: v.reactions.into_iter().map(Into::into).collect(),
            order_key: v.order_key,
            est_lines: v.est_lines,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiUiChatRow {
    pub chat_id: i64,
    pub chat_type: u8,
    pub chat_flags: u32,
    pub topic_parent_id: Option<i64>,
    pub partner_user_id: Option<i64>,
    pub unread_count: u32,
    pub members_count: u32,
    pub pinned_ms: Option<i64>,
    pub last_activity_ms: i64,
    pub auto_delete_seconds: Option<u32>,
    pub name: String,
    pub username: Option<String>,
    pub avatar_url: Option<String>,
    pub status_emoji_code: Option<String>,
    pub status_emoji_url: Option<String>,
    pub preview_sender_id: i64,
    pub preview_media_kind: ApiUiMediaKind,
    pub preview_forward_sender: Option<String>,
    pub preview_runs: Vec<ApiUiTextRun>,
}

impl From<UiChatRow> for ApiUiChatRow {
    fn from(v: UiChatRow) -> Self {
        Self {
            chat_id: v.chat_id,
            chat_type: v.chat_type,
            chat_flags: v.chat_flags,
            topic_parent_id: v.topic_parent_id,
            partner_user_id: v.partner_user_id,
            unread_count: v.unread_count,
            members_count: v.members_count,
            pinned_ms: v.pinned_ms,
            last_activity_ms: v.last_activity_ms,
            auto_delete_seconds: v.auto_delete_seconds,
            name: v.name,
            username: v.username,
            avatar_url: v.avatar_url,
            status_emoji_code: v.status_emoji_code,
            status_emoji_url: v.status_emoji_url,
            preview_sender_id: v.preview_sender_id,
            preview_media_kind: v.preview_media_kind.into(),
            preview_forward_sender: v.preview_forward_sender,
            preview_runs: v.preview_runs.into_iter().map(Into::into).collect(),
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiUiHistoryPage {
    pub messages: Vec<ApiUiMessagePacket>,
    pub stored_count: i64,
    pub highest_server_id: i64,
    pub first_order_key: Option<String>,
    pub last_order_key: Option<String>,
}

impl From<UiHistoryPage> for ApiUiHistoryPage {
    fn from(v: UiHistoryPage) -> Self {
        Self {
            messages: v.messages.into_iter().map(Into::into).collect(),
            stored_count: v.stored_count,
            highest_server_id: v.highest_server_id,
            first_order_key: v.first_order_key,
            last_order_key: v.last_order_key,
        }
    }
}

/// Zero-JSON paginated history read returning projected `ApiUiMessagePacket`s.
#[allow(clippy::too_many_arguments)]
pub async fn storage_read_history_ui(
    account_id: i64,
    chat_id: i64,
    limit: u32,
    before_order_key: Option<String>,
    after_order_key: Option<String>,
    now_ms: i64,
    tz_offset_minutes: i32,
    expected_account_gen: Option<u64>,
) -> Result<ApiUiHistoryPage, NiosCoreError> {
    storage::read_history_ui(
        account_id,
        chat_id,
        limit,
        before_order_key,
        after_order_key,
        now_ms,
        tz_offset_minutes,
        expected_account_gen,
    )
    .await
    .map(Into::into)
    .map_err(map_storage_err)
}

/// Synchronous Zero-JSON chat-list snapshot for frame-0 cold start.
#[frb(sync)]
pub fn storage_get_chats_ui_sync(
    account_id: i64,
    limit: Option<u32>,
) -> Result<Vec<ApiUiChatRow>, NiosCoreError> {
    storage::get_chats_ui_sync(account_id, limit)
        .map(|rows| rows.into_iter().map(Into::into).collect())
        .map_err(map_storage_err)
}

/// Lazy raw-JSON fetch for rare messages carrying `reply_markup` or an
/// interactive document (`poll`/`quiz`/`list`).
pub async fn storage_get_message_json(
    account_id: i64,
    chat_id: i64,
    msg_id: i64,
    now_ms: i64,
    expected_account_gen: Option<u64>,
) -> Result<Option<String>, NiosCoreError> {
    storage::get_message_json(account_id, chat_id, msg_id, now_ms, expected_account_gen)
        .await
        .map_err(map_storage_err)
}

/// Direct O(N) text-run parser exposed for parity testing and live previews.
#[frb(sync)]
pub fn ui_vm_parse_text(text: String, parse_spoilers: bool) -> Vec<ApiUiTextRun> {
    text_parser::parse_message_runs(&text, parse_spoilers)
        .0
        .into_iter()
        .map(Into::into)
        .collect()
}

// ============================================================================
// Rust-owned StoreWindow FRB surface (flat structs — zero `freezed` dep)
// ============================================================================

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ApiWindowDirection {
    Older,
    Newer,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ApiUiWindowDeltaKind {
    ResetWindow,
    ShiftSlice,
    InsertBatch,
    ReplaceId,
    PatchOne,
    RemoveIds,
    ReadWatermark,
    Invalidated,
}

#[derive(Debug, Clone)]
pub struct ApiUiWindowDelta {
    pub kind: ApiUiWindowDeltaKind,
    pub seq: u64,
    pub items: Vec<ApiUiMessagePacket>,
    pub msg_ids: Vec<i64>,
    pub anchor_id: i64,
    pub old_id: i64,
    pub reader_id: i64,
    pub up_to_msg_id: i64,
    pub at_start: bool,
    pub has_before: bool,
    pub has_after: bool,
    pub following_latest: bool,
    pub reason: u8,
}

impl From<storage::window::UiWindowDelta> for ApiUiWindowDelta {
    fn from(v: storage::window::UiWindowDelta) -> Self {
        use storage::window::UiWindowDelta as D;
        match v {
            D::ResetWindow {
                seq,
                items,
                anchor_id,
                has_before,
                has_after,
                following_latest,
            } => Self {
                kind: ApiUiWindowDeltaKind::ResetWindow,
                seq,
                items: items.into_iter().map(Into::into).collect(),
                msg_ids: Vec::new(),
                anchor_id,
                old_id: 0,
                reader_id: 0,
                up_to_msg_id: 0,
                at_start: false,
                has_before,
                has_after,
                following_latest,
                reason: 0,
            },
            D::ShiftSlice {
                seq,
                insert,
                at_start,
                evicted_ids,
                has_before,
                has_after,
            } => Self {
                kind: ApiUiWindowDeltaKind::ShiftSlice,
                seq,
                items: insert.into_iter().map(Into::into).collect(),
                msg_ids: evicted_ids,
                anchor_id: 0,
                old_id: 0,
                reader_id: 0,
                up_to_msg_id: 0,
                at_start,
                has_before,
                has_after,
                following_latest: false,
                reason: 0,
            },
            D::InsertBatch {
                seq,
                items,
                at_start,
            } => Self {
                kind: ApiUiWindowDeltaKind::InsertBatch,
                seq,
                items: items.into_iter().map(Into::into).collect(),
                msg_ids: Vec::new(),
                anchor_id: 0,
                old_id: 0,
                reader_id: 0,
                up_to_msg_id: 0,
                at_start,
                has_before: false,
                has_after: false,
                following_latest: false,
                reason: 0,
            },
            D::ReplaceId { seq, old_id, item } => Self {
                kind: ApiUiWindowDeltaKind::ReplaceId,
                seq,
                items: vec![item.into()],
                msg_ids: Vec::new(),
                anchor_id: 0,
                old_id,
                reader_id: 0,
                up_to_msg_id: 0,
                at_start: false,
                has_before: false,
                has_after: false,
                following_latest: false,
                reason: 0,
            },
            D::PatchOne { seq, item } => Self {
                kind: ApiUiWindowDeltaKind::PatchOne,
                seq,
                items: vec![item.into()],
                msg_ids: Vec::new(),
                anchor_id: 0,
                old_id: 0,
                reader_id: 0,
                up_to_msg_id: 0,
                at_start: false,
                has_before: false,
                has_after: false,
                following_latest: false,
                reason: 0,
            },
            D::RemoveIds { seq, msg_ids } => Self {
                kind: ApiUiWindowDeltaKind::RemoveIds,
                seq,
                items: Vec::new(),
                msg_ids,
                anchor_id: 0,
                old_id: 0,
                reader_id: 0,
                up_to_msg_id: 0,
                at_start: false,
                has_before: false,
                has_after: false,
                following_latest: false,
                reason: 0,
            },
            D::ReadWatermark {
                seq,
                reader_id,
                up_to_msg_id,
            } => Self {
                kind: ApiUiWindowDeltaKind::ReadWatermark,
                seq,
                items: Vec::new(),
                msg_ids: Vec::new(),
                anchor_id: 0,
                old_id: 0,
                reader_id,
                up_to_msg_id,
                at_start: false,
                has_before: false,
                has_after: false,
                following_latest: false,
                reason: 0,
            },
            D::Invalidated { seq, reason } => Self {
                kind: ApiUiWindowDeltaKind::Invalidated,
                seq,
                items: Vec::new(),
                msg_ids: Vec::new(),
                anchor_id: 0,
                old_id: 0,
                reader_id: 0,
                up_to_msg_id: 0,
                at_start: false,
                has_before: false,
                has_after: false,
                following_latest: false,
                reason,
            },
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ApiWindowJumpKind {
    InWindow,
    Reset,
    NeedRemoteFetch,
}

#[derive(Debug, Clone)]
pub struct ApiWindowJumpResult {
    pub kind: ApiWindowJumpKind,
    pub anchor_id: i64,
    pub delta: Option<ApiUiWindowDelta>,
    pub before_id: i64,
    pub page_size: u32,
}

pub async fn window_open(
    account_id: i64,
    chat_id: i64,
    anchor_id: Option<i64>,
    now_ms: i64,
    tz_offset_minutes: i32,
    expected_account_gen: Option<u64>,
) -> Result<ApiUiWindowDelta, NiosCoreError> {
    let page = storage::read_history_ui(
        account_id,
        chat_id,
        (storage::window::WINDOW_TARGET + 1) as u32,
        None,
        None,
        now_ms,
        tz_offset_minutes,
        expected_account_gen,
    )
    .await
    .map_err(map_storage_err)?;

    let has_before = page.messages.len() > storage::window::WINDOW_TARGET;
    let items = if has_before {
        page.messages
            .into_iter()
            .skip(1)
            .collect::<Vec<_>>()
    } else {
        page.messages
    };
    let resolved_anchor = anchor_id
        .or_else(|| items.last().map(|m| m.msg_id))
        .unwrap_or(0);
    let current_gen = expected_account_gen
        .unwrap_or_else(|| storage::current_account_generation(account_id));

    let mut win = storage::window::StoreWindow::new(
        account_id,
        chat_id,
        current_gen,
        tz_offset_minutes,
    );
    let delta = win.reset(items, resolved_anchor, has_before, false, true);
    if let Ok(mut guard) = storage::window::windows_registry().lock() {
        guard.insert((account_id, chat_id), win);
    }
    Ok(delta.into())
}

pub async fn window_shift(
    account_id: i64,
    chat_id: i64,
    direction: ApiWindowDirection,
    now_ms: i64,
    expected_account_gen: Option<u64>,
) -> Result<ApiUiWindowDelta, NiosCoreError> {
    let (before_key, after_key, tz_offset_minutes) = {
        let guard = storage::window::windows_registry()
            .lock()
            .map_err(|_| NiosCoreError::new(NiosCoreErrorCode::IoError, "window mutex poisoned"))?;
        let win = guard
            .get(&(account_id, chat_id))
            .ok_or_else(|| NiosCoreError::new(NiosCoreErrorCode::NotInitialized, "window_not_open"))?;
        match direction {
            ApiWindowDirection::Older => (
                win.first_order_key().map(str::to_owned),
                None,
                win.tz_offset_minutes,
            ),
            ApiWindowDirection::Newer => (
                None,
                win.last_order_key().map(str::to_owned),
                win.tz_offset_minutes,
            ),
        }
    };

    let fetch_limit = (storage::window::WINDOW_SHIFT_BATCH + 1) as u32;
    let page = storage::read_history_ui(
        account_id,
        chat_id,
        fetch_limit,
        before_key,
        after_key,
        now_ms,
        tz_offset_minutes,
        expected_account_gen,
    )
    .await
    .map_err(map_storage_err)?;

    let more_in_dir = page.messages.len() > storage::window::WINDOW_SHIFT_BATCH;
    let batch = match direction {
        ApiWindowDirection::Older if more_in_dir => page.messages.into_iter().skip(1).collect(),
        ApiWindowDirection::Newer if more_in_dir => {
            page.messages
                .into_iter()
                .take(storage::window::WINDOW_SHIFT_BATCH)
                .collect()
        }
        _ => page.messages,
    };

    let win_dir = match direction {
        ApiWindowDirection::Older => storage::window::WindowDirection::Older,
        ApiWindowDirection::Newer => storage::window::WindowDirection::Newer,
    };
    let mut guard = storage::window::windows_registry()
        .lock()
        .map_err(|_| NiosCoreError::new(NiosCoreErrorCode::IoError, "window mutex poisoned"))?;
    let win = guard
        .get_mut(&(account_id, chat_id))
        .ok_or_else(|| NiosCoreError::new(NiosCoreErrorCode::NotInitialized, "window_not_open"))?;
    Ok(win.apply_shift(win_dir, batch, more_in_dir).into())
}

pub async fn window_jump(
    account_id: i64,
    chat_id: i64,
    target_msg_id: i64,
    now_ms: i64,
    expected_account_gen: Option<u64>,
) -> Result<ApiWindowJumpResult, NiosCoreError> {
    let tz_offset_minutes = {
        let guard = storage::window::windows_registry()
            .lock()
            .map_err(|_| NiosCoreError::new(NiosCoreErrorCode::IoError, "window mutex poisoned"))?;
        if let Some(win) = guard.get(&(account_id, chat_id)) {
            if win.contains(target_msg_id) {
                return Ok(ApiWindowJumpResult {
                    kind: ApiWindowJumpKind::InWindow,
                    anchor_id: target_msg_id,
                    delta: None,
                    before_id: 0,
                    page_size: 0,
                });
            }
            win.tz_offset_minutes
        } else {
            0
        }
    };

    let target_row = storage::get_message_json(
        account_id,
        chat_id,
        target_msg_id,
        now_ms,
        expected_account_gen,
    )
    .await
    .map_err(map_storage_err)?;
    if target_row.is_none() {
        return Ok(ApiWindowJumpResult {
            kind: ApiWindowJumpKind::NeedRemoteFetch,
            anchor_id: target_msg_id,
            delta: None,
            before_id: target_msg_id.saturating_add(1),
            page_size: 80,
        });
    }

    let delta = window_open(
        account_id,
        chat_id,
        Some(target_msg_id),
        now_ms,
        tz_offset_minutes,
        expected_account_gen,
    )
    .await?;
    Ok(ApiWindowJumpResult {
        kind: ApiWindowJumpKind::Reset,
        anchor_id: target_msg_id,
        delta: Some(delta),
        before_id: 0,
        page_size: 0,
    })
}

pub fn window_apply_watermark(
    account_id: i64,
    chat_id: i64,
    reader_id: i64,
    up_to_msg_id: i64,
) -> Result<Option<ApiUiWindowDelta>, NiosCoreError> {
    let mut guard = storage::window::windows_registry()
        .lock()
        .map_err(|_| NiosCoreError::new(NiosCoreErrorCode::IoError, "window mutex poisoned"))?;
    let Some(win) = guard.get_mut(&(account_id, chat_id)) else {
        return Ok(None);
    };
    Ok(win.apply_watermark(reader_id, up_to_msg_id).map(Into::into))
}

pub fn window_close(account_id: i64, chat_id: i64) -> Result<(), NiosCoreError> {
    if let Ok(mut guard) = storage::window::windows_registry().lock() {
        guard.remove(&(account_id, chat_id));
    }
    Ok(())
}
