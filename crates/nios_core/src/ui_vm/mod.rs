//! Zero-JSON Rust ViewModels projected straight from encrypted storage rows.
//!
//! All text parsing, grouping, hidden-marker detection and flag packing run on
//! background threads inside `nios_core`, eliminating per-row `jsonDecode` and
//! regex work on the Flutter UI isolate.

pub mod projector;
pub mod text_parser;

use serde::{Deserialize, Serialize};

// ============================================================================
// Grouping flags (`group_flags: u32`)
// ============================================================================

pub const GFLAG_SHOW_DATE_HDR: u32 = 1 << 0;
pub const GFLAG_IS_PREV_SAME: u32 = 1 << 1;
pub const GFLAG_IS_NEXT_SAME: u32 = 1 << 2;
pub const GFLAG_BOUNDARY_UNKNOWN_PREV: u32 = 1 << 3;
pub const GFLAG_BOUNDARY_UNKNOWN_NEXT: u32 = 1 << 4;

// ============================================================================
// Message flags (`msg_flags: u32`)
// ============================================================================

pub const MFLAG_IS_DELETED: u32 = 1 << 0;
pub const MFLAG_IS_EDITED: u32 = 1 << 1;
pub const MFLAG_IS_FAILED: u32 = 1 << 2;
pub const MFLAG_IS_E2EE: u32 = 1 << 3;
pub const MFLAG_IS_DECRYPTED: u32 = 1 << 4;
pub const MFLAG_IS_READ: u32 = 1 << 5;
pub const MFLAG_IS_STICKER: u32 = 1 << 6;
pub const MFLAG_IS_CALL_EVENT: u32 = 1 << 7;
pub const MFLAG_IS_SYSTEM_EVENT: u32 = 1 << 8;
pub const MFLAG_HAS_REPLY_MARKUP: u32 = 1 << 9;
pub const MFLAG_HAS_SPOILER: u32 = 1 << 10;
pub const MFLAG_IS_INTERACTIVE: u32 = 1 << 11;
pub const MFLAG_HAS_INTERACTIVE_DOC: u32 = 1 << 12;
pub const MFLAG_IS_LIVE_LOCATION: u32 = 1 << 13;
pub const MFLAG_IS_CALL_VIDEO: u32 = 1 << 14;
pub const MFLAG_IS_CALL_MISSED: u32 = 1 << 15;

// ============================================================================
// Chat flags (`chat_flags: u32`)
// ============================================================================

pub const CFLAG_IS_SECRET: u32 = 1 << 0;
pub const CFLAG_KEY_MISMATCH: u32 = 1 << 1;
pub const CFLAG_IS_PRIVATE: u32 = 1 << 2;
pub const CFLAG_IS_BLOCKED_BY_ME: u32 = 1 << 3;
pub const CFLAG_IS_BLOCKED_BY_USER: u32 = 1 << 4;
pub const CFLAG_IS_BLOCKED: u32 = 1 << 5;
pub const CFLAG_IS_ONLINE: u32 = 1 << 6;
pub const CFLAG_IS_SAVED: u32 = 1 << 7;
pub const CFLAG_TOPICS_ENABLED: u32 = 1 << 8;
pub const CFLAG_TOPIC_CLOSED: u32 = 1 << 9;
pub const CFLAG_IS_ARCHIVED: u32 = 1 << 10;
pub const CFLAG_MARKED_UNREAD: u32 = 1 << 11;
pub const CFLAG_NOTIF_MUTED_PRESENT: u32 = 1 << 12;
pub const CFLAG_NOTIF_MUTED_VALUE: u32 = 1 << 13;
pub const CFLAG_IS_BOT: u32 = 1 << 14;
pub const CFLAG_IS_VERIFIED: u32 = 1 << 15;
pub const CFLAG_PREVIEW_IS_READ: u32 = 1 << 16;
pub const CFLAG_PREVIEW_IS_E2EE: u32 = 1 << 17;
pub const CFLAG_PREVIEW_IS_DELETED: u32 = 1 << 18;

pub const MS_PER_DAY: i64 = 86_400_000;
pub const GROUPING_WINDOW_MS: i64 = 5 * 60 * 1000;

/// Metadata-only neighbor row fetched across pagination boundaries without
/// decrypting `payload_blob`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct BoundarySentinel {
    pub sender_id: i64,
    pub sent_ms: i64,
    pub is_deleted: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub enum UiTextRun {
    Plain {
        text: String,
        bold: bool,
    },
    Url {
        text: String,
        href: String,
        trailing: String,
        bold: bool,
    },
    Mention {
        text: String,
        handle: String,
        trailing: String,
        bold: bool,
    },
    CustomEmoji {
        shortcode: String,
        bold: bool,
    },
    Spoiler {
        text: String,
    },
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[repr(u8)]
pub enum UiMediaKind {
    None = 0,
    Image = 1,
    Video = 2,
    Voice = 3,
    Circle = 4,
    Sticker = 5,
    File = 6,
    Album = 7,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct UiMediaMeta {
    pub kind: UiMediaKind,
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

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct UiReaction {
    pub emoji: String,
    pub count: u32,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct UiBadgeChip {
    pub id: i64,
    pub name: String,
    pub icon: String,
    pub color: String,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct UiMessagePacket {
    pub msg_id: i64,
    pub chat_id: i64,
    pub client_msg_id: Option<String>,
    pub sender_id: i64,
    pub sender_username: String,
    pub sender_display_name: String,
    pub sender_avatar_url: Option<String>,
    pub sender_badges: Vec<UiBadgeChip>,
    pub hidden_badges_count: u16,
    pub sent_ms: i64,
    pub edited_ms: Option<i64>,
    pub expires_at_ms: Option<i64>,
    pub msg_flags: u32,
    pub group_flags: u32,
    pub reply_to_id: Option<i64>,
    pub comments_count: u32,
    pub forward_sender: Option<String>,
    pub runs: Vec<UiTextRun>,
    pub media: Option<UiMediaMeta>,
    pub e2ee_file_key: Option<String>,
    pub reactions: Vec<UiReaction>,
    pub order_key: String,
    pub est_lines: u16,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct UiChatRow {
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
    pub preview_media_kind: UiMediaKind,
    pub preview_forward_sender: Option<String>,
    pub preview_runs: Vec<UiTextRun>,
}

#[derive(Debug, Clone)]
pub struct UiHistoryPage {
    pub messages: Vec<UiMessagePacket>,
    pub stored_count: i64,
    pub highest_server_id: i64,
    pub first_order_key: Option<String>,
    pub last_order_key: Option<String>,
}

#[inline]
pub fn local_day_index(sent_ms: i64, tz_offset_minutes: i32) -> i64 {
    let offset_ms = i64::from(tz_offset_minutes) * 60_000;
    sent_ms.saturating_add(offset_ms).div_euclid(MS_PER_DAY)
}

#[inline]
pub fn same_local_day(a_ms: i64, b_ms: i64, tz_offset_minutes: i32) -> bool {
    local_day_index(a_ms, tz_offset_minutes) == local_day_index(b_ms, tz_offset_minutes)
}

#[inline]
pub fn within_group_window(a_ms: i64, b_ms: i64, tz_offset_minutes: i32) -> bool {
    same_local_day(a_ms, b_ms, tz_offset_minutes)
        && a_ms.abs_diff(b_ms) <= GROUPING_WINDOW_MS as u64
}

/// O(1) seam reconciliation between two adjacent ascending messages after a
/// page stitch or live WS insert.
pub fn recompute_seam(
    prev: &mut UiMessagePacket,
    next: &mut UiMessagePacket,
    tz_offset_minutes: i32,
) {
    let prev_deleted = (prev.msg_flags & MFLAG_IS_DELETED) != 0;
    let next_deleted = (next.msg_flags & MFLAG_IS_DELETED) != 0;
    let same_day = same_local_day(prev.sent_ms, next.sent_ms, tz_offset_minutes);
    let can_group = same_day
        && prev.sender_id == next.sender_id
        && prev.sent_ms.abs_diff(next.sent_ms) <= GROUPING_WINDOW_MS as u64;

    // Update `next` flags relative to `prev`.
    next.group_flags &= !(GFLAG_SHOW_DATE_HDR | GFLAG_IS_PREV_SAME | GFLAG_BOUNDARY_UNKNOWN_PREV);
    if !same_day {
        next.group_flags |= GFLAG_SHOW_DATE_HDR;
    } else if can_group && !prev_deleted {
        next.group_flags |= GFLAG_IS_PREV_SAME;
    }

    // Update `prev` flags relative to `next`.
    prev.group_flags &= !(GFLAG_IS_NEXT_SAME | GFLAG_BOUNDARY_UNKNOWN_NEXT);
    if can_group && !next_deleted {
        prev.group_flags |= GFLAG_IS_NEXT_SAME;
    }
}
