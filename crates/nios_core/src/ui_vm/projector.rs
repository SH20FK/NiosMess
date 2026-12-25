//! Projects `StorageMessageRow` and `StorageChatRecord` JSON payloads into flat
//! Zero-JSON `UiMessagePacket` / `UiChatRow` structs inside Rust.

use serde_json::Value;

use crate::storage::types::{StorageChatRecord, StorageMessageRow};

use super::text_parser::parse_message_runs;
use super::{
    same_local_day, within_group_window, BoundarySentinel, UiBadgeChip, UiChatRow, UiMediaKind,
    UiMediaMeta, UiMessagePacket, UiReaction, UiTextRun, CFLAG_IS_ARCHIVED, CFLAG_IS_BLOCKED,
    CFLAG_IS_BLOCKED_BY_ME, CFLAG_IS_BLOCKED_BY_USER, CFLAG_IS_BOT, CFLAG_IS_ONLINE,
    CFLAG_IS_PRIVATE, CFLAG_IS_SAVED, CFLAG_IS_SECRET, CFLAG_IS_VERIFIED, CFLAG_KEY_MISMATCH,
    CFLAG_MARKED_UNREAD, CFLAG_NOTIF_MUTED_PRESENT, CFLAG_NOTIF_MUTED_VALUE,
    CFLAG_PREVIEW_IS_DELETED, CFLAG_PREVIEW_IS_E2EE, CFLAG_PREVIEW_IS_READ, CFLAG_TOPICS_ENABLED,
    CFLAG_TOPIC_CLOSED, GFLAG_IS_NEXT_SAME, GFLAG_IS_PREV_SAME, GFLAG_SHOW_DATE_HDR,
    MFLAG_HAS_INTERACTIVE_DOC, MFLAG_HAS_REPLY_MARKUP, MFLAG_HAS_SPOILER, MFLAG_IS_CALL_EVENT,
    MFLAG_IS_CALL_MISSED, MFLAG_IS_CALL_VIDEO, MFLAG_IS_DECRYPTED, MFLAG_IS_DELETED,
    MFLAG_IS_E2EE, MFLAG_IS_EDITED, MFLAG_IS_FAILED, MFLAG_IS_INTERACTIVE, MFLAG_IS_LIVE_LOCATION,
    MFLAG_IS_READ, MFLAG_IS_STICKER, MFLAG_IS_SYSTEM_EVENT,
};

const INTERACTIVE_MARKER: &str = "\n\u{2063}nios-interactive-v1:";
const INTERACTIVE_MAX_LEN: usize = 12_000;
const LIVE_LOCATION_PREFIX: &str = "nios:location:1:";
const LIVE_LOCATION_MAX_LEN: usize = 2_048;

pub fn project_messages(
    rows: &[StorageMessageRow],
    tz_offset_minutes: i32,
    prev_sentinel: Option<BoundarySentinel>,
    next_sentinel: Option<BoundarySentinel>,
) -> Vec<UiMessagePacket> {
    let mut out = Vec::with_capacity(rows.len());
    for row in rows {
        out.push(project_single_message(row));
    }
    compute_group_flags(&mut out, tz_offset_minutes, prev_sentinel, next_sentinel);
    out
}

pub fn project_single_message(row: &StorageMessageRow) -> UiMessagePacket {
    let json: Value = serde_json::from_str(&row.payload_json).unwrap_or(Value::Null);
    let obj = json.as_object();

    let chat_id = obj
        .and_then(|m| get_i64(m, "chat_id"))
        .unwrap_or(0);
    let sender_id = obj
        .and_then(|m| get_i64(m, "sender_id"))
        .unwrap_or(row.sender_id);
    let client_msg_id = obj
        .and_then(|m| get_opt_str(m, "client_message_id").or_else(|| get_opt_str(m, "client_msg_id")));
    let sender_username = obj
        .and_then(|m| get_opt_str(m, "sender_username"))
        .unwrap_or_default();
    let sender_display_name = obj
        .and_then(|m| get_opt_str(m, "sender_display_name"))
        .unwrap_or_default();
    let sender_avatar_url = obj.and_then(|m| get_opt_str(m, "sender_avatar_url"));
    let reply_to_id = obj.and_then(|m| get_i64(m, "reply_to_id"));
    let comments_count = obj
        .and_then(|m| get_i64(m, "comments_count"))
        .unwrap_or(0)
        .max(0) as u32;

    let sent_ms = obj
        .and_then(|m| parse_epoch_ms(m.get("sent_at")))
        .unwrap_or(0);
    let edited_ms = obj.and_then(|m| parse_epoch_ms(m.get("edited_at")));
    let expires_at_ms = obj.and_then(|m| parse_epoch_ms(m.get("expires_at")));

    let is_deleted = obj.and_then(|m| get_bool(m, "is_deleted")).unwrap_or(false);
    let is_edited = edited_ms.is_some()
        || obj.and_then(|m| get_bool(m, "is_edited")).unwrap_or(false);
    let is_sending = obj.and_then(|m| get_bool(m, "is_sending")).unwrap_or(false);
    // Exact parity with message_model.dart:285-290: persisted `is_sending`
    // becomes `isFailed` after restart so spinners never hang forever.
    let is_failed = obj.and_then(|m| get_bool(m, "is_failed")).unwrap_or(false) || is_sending;
    let is_e2ee = obj.and_then(|m| get_bool(m, "is_e2ee")).unwrap_or(false);
    let is_decrypted = obj.and_then(|m| get_bool(m, "is_decrypted")).unwrap_or(false);
    let is_read = row.read_by_watermark
        || obj.and_then(|m| get_bool(m, "is_read")).unwrap_or(false);
    let e2ee_file_key = obj.and_then(|m| get_opt_str(m, "e2ee_file_key"));
    let has_reply_markup = obj
        .and_then(|m| m.get("reply_markup"))
        .is_some_and(|v| !v.is_null());

    let msg_type = obj
        .and_then(|m| get_opt_str(m, "msg_type"))
        .unwrap_or_else(|| "text".to_owned());
    let system_event_type = obj.and_then(|m| get_opt_str(m, "system_event_type"));
    let system_event_status = obj
        .and_then(|m| m.get("system_event"))
        .and_then(Value::as_object)
        .and_then(|e| get_opt_str(e, "status"));

    let raw_content = obj
        .and_then(|m| get_opt_str(m, "content"))
        .unwrap_or_default();

    let mut msg_flags = 0u32;
    if is_deleted {
        msg_flags |= MFLAG_IS_DELETED;
    }
    if is_edited {
        msg_flags |= MFLAG_IS_EDITED;
    }
    if is_failed {
        msg_flags |= MFLAG_IS_FAILED;
    }
    if is_e2ee {
        msg_flags |= MFLAG_IS_E2EE;
    }
    if is_decrypted {
        msg_flags |= MFLAG_IS_DECRYPTED;
    }
    if is_read {
        msg_flags |= MFLAG_IS_READ;
    }
    if has_reply_markup {
        msg_flags |= MFLAG_HAS_REPLY_MARKUP;
    }

    let is_call_event = msg_type.eq_ignore_ascii_case("call")
        || system_event_type
            .as_deref()
            .is_some_and(|t| t.to_ascii_lowercase().starts_with("call"));
    let is_system_event = !is_call_event
        && (msg_type.eq_ignore_ascii_case("system") || system_event_type.is_some());
    if is_call_event {
        msg_flags |= MFLAG_IS_CALL_EVENT;
        if raw_content.starts_with('📹')
            || system_event_type
                .as_deref()
                .is_some_and(|t| t.to_ascii_lowercase().contains("video"))
        {
            msg_flags |= MFLAG_IS_CALL_VIDEO;
        }
        if system_event_status
            .as_deref()
            .is_some_and(|s| s.eq_ignore_ascii_case("missed") || s.eq_ignore_ascii_case("rejected"))
        {
            msg_flags |= MFLAG_IS_CALL_MISSED;
        }
    }
    if is_system_event {
        msg_flags |= MFLAG_IS_SYSTEM_EVENT;
    }

    // Extract hidden markers from `content`.
    let (forward_sender, after_fwd) = strip_forward_prefix(&raw_content);
    let mut visible_text = after_fwd;

    if !is_deleted
        && visible_text.len() <= LIVE_LOCATION_MAX_LEN
        && visible_text.starts_with(LIVE_LOCATION_PREFIX)
    {
        msg_flags |= MFLAG_IS_LIVE_LOCATION;
    }
    if !is_deleted && visible_text.len() <= INTERACTIVE_MAX_LEN {
        if let Some(marker_pos) = visible_text.find(INTERACTIVE_MARKER) {
            msg_flags |= MFLAG_IS_INTERACTIVE | MFLAG_HAS_INTERACTIVE_DOC;
            visible_text = &visible_text[..marker_pos];
        }
    }

    let (runs, has_spoiler) = parse_message_runs(visible_text, !is_deleted);
    if has_spoiler {
        msg_flags |= MFLAG_HAS_SPOILER;
    }

    let media = obj.and_then(|m| extract_media(m, &msg_type));
    if media.as_ref().is_some_and(|md| md.kind == UiMediaKind::Sticker) {
        msg_flags |= MFLAG_IS_STICKER;
    }

    let reactions = obj.map(extract_reactions).unwrap_or_default();
    let (sender_badges, hidden_badges_count) = obj
        .map(extract_badges)
        .unwrap_or_else(|| (Vec::new(), 0));

    let est_lines = estimate_lines(visible_text);

    UiMessagePacket {
        msg_id: row.msg_id,
        chat_id,
        client_msg_id,
        sender_id,
        sender_username,
        sender_display_name,
        sender_avatar_url,
        sender_badges,
        hidden_badges_count,
        sent_ms,
        edited_ms,
        expires_at_ms,
        msg_flags,
        group_flags: 0,
        reply_to_id,
        comments_count,
        forward_sender,
        runs,
        media,
        e2ee_file_key,
        reactions,
        order_key: row.order_key.clone(),
        est_lines,
    }
}

pub fn project_chat_row(record: &StorageChatRecord) -> UiChatRow {
    let json: Value = serde_json::from_str(&record.payload_json).unwrap_or(Value::Null);
    let obj = json.as_object();

    let chat_type_str = obj
        .and_then(|m| get_opt_str(m, "chat_type"))
        .unwrap_or_default();
    let chat_type = match chat_type_str.as_str() {
        "direct" => 0,
        "group" => 1,
        "channel" => 2,
        "bot" => 3,
        "saved" => 4,
        _ => 0,
    };

    let mut chat_flags = 0u32;
    if record.is_secret || obj.and_then(|m| get_bool(m, "is_secret")).unwrap_or(false) {
        chat_flags |= CFLAG_IS_SECRET;
    }
    if obj.and_then(|m| get_bool(m, "key_mismatch")).unwrap_or(false) {
        chat_flags |= CFLAG_KEY_MISMATCH;
    }
    if obj.and_then(|m| get_bool(m, "is_private")).unwrap_or(false) {
        chat_flags |= CFLAG_IS_PRIVATE;
    }
    if obj.and_then(|m| get_bool(m, "is_blocked_by_me")).unwrap_or(false) {
        chat_flags |= CFLAG_IS_BLOCKED_BY_ME;
    }
    if obj.and_then(|m| get_bool(m, "is_blocked_by_user")).unwrap_or(false) {
        chat_flags |= CFLAG_IS_BLOCKED_BY_USER;
    }
    if obj.and_then(|m| get_bool(m, "is_blocked")).unwrap_or(false) {
        chat_flags |= CFLAG_IS_BLOCKED;
    }
    if obj.and_then(|m| get_bool(m, "is_online")).unwrap_or(false) {
        chat_flags |= CFLAG_IS_ONLINE;
    }
    if obj.and_then(|m| get_bool(m, "is_saved")).unwrap_or(false) {
        chat_flags |= CFLAG_IS_SAVED;
    }
    if obj.and_then(|m| get_bool(m, "topics_enabled")).unwrap_or(false) {
        chat_flags |= CFLAG_TOPICS_ENABLED;
    }
    if obj.and_then(|m| get_bool(m, "topic_closed")).unwrap_or(false) {
        chat_flags |= CFLAG_TOPIC_CLOSED;
    }
    if obj.and_then(|m| get_bool(m, "is_archived")).unwrap_or(false) {
        chat_flags |= CFLAG_IS_ARCHIVED;
    }
    if obj.and_then(|m| get_bool(m, "marked_unread")).unwrap_or(false) {
        chat_flags |= CFLAG_MARKED_UNREAD;
    }
    if let Some(muted) = obj.and_then(|m| get_bool(m, "notifications_muted")) {
        chat_flags |= CFLAG_NOTIF_MUTED_PRESENT;
        if muted {
            chat_flags |= CFLAG_NOTIF_MUTED_VALUE;
        }
    }
    if let Some(badges) = obj.and_then(|m| m.get("partner_badges")).and_then(Value::as_array) {
        for b in badges {
            if let Some(name) = b.as_object().and_then(|bo| get_opt_str(bo, "name")) {
                let lower = name.to_ascii_lowercase();
                if lower.contains("bot") {
                    chat_flags |= CFLAG_IS_BOT;
                }
                if lower.contains("verif") {
                    chat_flags |= CFLAG_IS_VERIFIED;
                }
            }
        }
    }

    let name = obj
        .and_then(|m| get_opt_str(m, "name"))
        .unwrap_or_default();
    let username = obj.and_then(|m| get_opt_str(m, "username"));
    let avatar_url = obj.and_then(|m| get_opt_str(m, "avatar_url"));
    let topic_parent_id = obj.and_then(|m| get_i64(m, "topic_parent_id"));
    let partner_user_id = obj.and_then(|m| get_i64(m, "partner_user_id"));
    let unread_count = obj
        .and_then(|m| get_i64(m, "unread_count"))
        .unwrap_or(0)
        .max(0) as u32;
    let members_count = obj
        .and_then(|m| get_i64(m, "members_count"))
        .unwrap_or(0)
        .max(0) as u32;
    let pinned_ms = obj.and_then(|m| parse_epoch_ms(m.get("pinned_at")));
    let auto_delete_seconds = obj
        .and_then(|m| get_i64(m, "auto_delete_seconds"))
        .map(|v| v.max(0) as u32);

    let status_emoji_obj = obj
        .and_then(|m| m.get("partner_status_emoji"))
        .and_then(Value::as_object);
    let status_emoji_code = status_emoji_obj.and_then(|s| get_opt_str(s, "shortcode"));
    let status_emoji_url = status_emoji_obj.and_then(|s| get_opt_str(s, "url"));

    let last_msg = obj
        .and_then(|m| m.get("last_message"))
        .and_then(Value::as_object);
    let chat_id = if record.chat_id != 0 {
        record.chat_id
    } else {
        obj.and_then(|m| get_i64(m, "id")).unwrap_or(0)
    };
    let last_activity_ms = if record.last_activity_ms != 0 {
        record.last_activity_ms
    } else {
        last_msg
            .and_then(|lm| parse_epoch_ms(lm.get("sent_at")))
            .or_else(|| obj.and_then(|m| parse_epoch_ms(m.get("updated_at"))))
            .unwrap_or(0)
    };
    let mut preview_sender_id = 0i64;
    let mut preview_media_kind = UiMediaKind::None;
    let mut preview_forward_sender: Option<String> = None;
    let mut preview_runs: Vec<UiTextRun> = Vec::new();
    if let Some(lm) = last_msg {
        preview_sender_id = get_i64(lm, "sender_id").unwrap_or(0);
        if get_bool(lm, "is_read").unwrap_or(false) {
            chat_flags |= CFLAG_PREVIEW_IS_READ;
        }
        if get_bool(lm, "is_e2ee").unwrap_or(false) {
            chat_flags |= CFLAG_PREVIEW_IS_E2EE;
        }
        if get_bool(lm, "is_deleted").unwrap_or(false) {
            chat_flags |= CFLAG_PREVIEW_IS_DELETED;
        }
        let lm_type = get_opt_str(lm, "msg_type").unwrap_or_else(|| "text".to_owned());
        preview_media_kind = classify_media_kind(
            &lm_type,
            get_opt_str(lm, "media_type").as_deref(),
            get_opt_str(lm, "media_name").as_deref(),
            get_opt_str(lm, "media_url").as_deref(),
            get_bool(lm, "is_sticker").unwrap_or(false) || lm.get("sticker").is_some_and(|v| !v.is_null()),
        );
        let content = get_opt_str(lm, "content").unwrap_or_default();
        let (fwd, body) = strip_forward_prefix(&content);
        preview_forward_sender = fwd;
        let trimmed = match body.find(INTERACTIVE_MARKER) {
            Some(pos) => &body[..pos],
            None => body,
        };
        preview_runs = parse_message_runs(trimmed, false).0;
    }

    UiChatRow {
        chat_id,
        chat_type,
        chat_flags,
        topic_parent_id,
        partner_user_id,
        unread_count,
        members_count,
        pinned_ms,
        last_activity_ms,
        auto_delete_seconds,
        name,
        username,
        avatar_url,
        status_emoji_code,
        status_emoji_url,
        preview_sender_id,
        preview_media_kind,
        preview_forward_sender,
        preview_runs,
    }
}

fn compute_group_flags(
    packets: &mut [UiMessagePacket],
    tz_offset_minutes: i32,
    prev_sentinel: Option<BoundarySentinel>,
    next_sentinel: Option<BoundarySentinel>,
) {
    let len = packets.len();
    for i in 0..len {
        let cur_sender = packets[i].sender_id;
        let cur_ms = packets[i].sent_ms;
        let mut flags = 0u32;

        let prev_info = if i > 0 {
            Some(BoundarySentinel {
                sender_id: packets[i - 1].sender_id,
                sent_ms: packets[i - 1].sent_ms,
                is_deleted: (packets[i - 1].msg_flags & MFLAG_IS_DELETED) != 0,
            })
        } else {
            prev_sentinel
        };

        let show_date = match prev_info {
            None => true,
            Some(p) => !same_local_day(p.sent_ms, cur_ms, tz_offset_minutes),
        };
        if show_date {
            flags |= GFLAG_SHOW_DATE_HDR;
        }
        if !show_date {
            if let Some(p) = prev_info {
                if p.sender_id == cur_sender
                    && !p.is_deleted
                    && within_group_window(p.sent_ms, cur_ms, tz_offset_minutes)
                {
                    flags |= GFLAG_IS_PREV_SAME;
                }
            }
        }

        let next_info = if i + 1 < len {
            Some(BoundarySentinel {
                sender_id: packets[i + 1].sender_id,
                sent_ms: packets[i + 1].sent_ms,
                is_deleted: (packets[i + 1].msg_flags & MFLAG_IS_DELETED) != 0,
            })
        } else {
            next_sentinel
        };
        if let Some(n) = next_info {
            if n.sender_id == cur_sender
                && !n.is_deleted
                && within_group_window(cur_ms, n.sent_ms, tz_offset_minutes)
            {
                flags |= GFLAG_IS_NEXT_SAME;
            }
        }

        packets[i].group_flags = flags;
    }
}

/// Strips `^_fwd(?: from\s+(.+?))?:\s*(.*)$` without regex.
fn strip_forward_prefix(content: &str) -> (Option<String>, &str) {
    let Some(rest) = content.strip_prefix("_fwd") else {
        return (None, content);
    };
    if let Some(after_from) = rest.strip_prefix(" from ") {
        let trimmed = after_from.trim_start();
        if let Some(colon) = trimmed.find(':') {
            let sender = trimmed[..colon].trim();
            let body = trimmed[colon + 1..].trim_start();
            return (
                if sender.is_empty() {
                    None
                } else {
                    Some(sender.to_owned())
                },
                body,
            );
        }
        return (None, content);
    }
    if let Some(after_colon) = rest.strip_prefix(':') {
        return (Some(String::new()), after_colon.trim_start());
    }
    (None, content)
}

fn classify_media_kind(
    msg_type: &str,
    mime: Option<&str>,
    name: Option<&str>,
    url: Option<&str>,
    is_sticker: bool,
) -> UiMediaKind {
    if is_sticker || msg_type.eq_ignore_ascii_case("sticker") {
        return UiMediaKind::Sticker;
    }
    let mt = msg_type.to_ascii_lowercase();
    if matches!(
        mt.as_str(),
        "circle" | "circle_video" | "video_note" | "round_video"
    ) {
        return UiMediaKind::Circle;
    }
    if name
        .is_some_and(|n| n.to_ascii_lowercase().ends_with(".niosalbum.zip"))
    {
        return UiMediaKind::Album;
    }
    let mime_lower = mime.unwrap_or("").to_ascii_lowercase();
    if mt == "voice" || mime_lower.starts_with("audio/") {
        return UiMediaKind::Voice;
    }
    if mt == "video" || mime_lower.starts_with("video/") {
        return UiMediaKind::Video;
    }
    if mt == "image" || mime_lower.starts_with("image/") {
        return UiMediaKind::Image;
    }
    if url.is_some_and(|u| !u.trim().is_empty()) {
        return UiMediaKind::File;
    }
    UiMediaKind::None
}

fn extract_media(obj: &serde_json::Map<String, Value>, msg_type: &str) -> Option<UiMediaMeta> {
    let raw_url = get_opt_str(obj, "media_url").unwrap_or_default();
    let mime = get_opt_str(obj, "media_type");
    let name = get_opt_str(obj, "media_name");
    let sticker_obj = obj.get("sticker").and_then(Value::as_object);
    let is_sticker = obj.get_bool_opt("is_sticker").unwrap_or(false)
        || sticker_obj.is_some()
        || msg_type.eq_ignore_ascii_case("sticker");

    let kind = classify_media_kind(
        msg_type,
        mime.as_deref(),
        name.as_deref(),
        if raw_url.is_empty() { None } else { Some(&raw_url) },
        is_sticker,
    );
    if kind == UiMediaKind::None {
        return None;
    }

    let (primary_url, extra_urls) = if kind == UiMediaKind::Image && raw_url.contains(',') {
        let mut parts = raw_url
            .split(',')
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(str::to_owned);
        let first = parts.next().unwrap_or_default();
        (first, parts.collect())
    } else {
        (raw_url, Vec::new())
    };

    Some(UiMediaMeta {
        kind,
        url: primary_url,
        extra_urls,
        mime,
        name,
        size_bytes: get_i64(obj, "media_size"),
        duration_sec: get_i64(obj, "media_duration").map(|v| v.max(0) as u32),
        width: get_i64(obj, "media_width").unwrap_or(0).max(0) as u32,
        height: get_i64(obj, "media_height").unwrap_or(0).max(0) as u32,
        sticker_id: sticker_obj.and_then(|s| get_i64(s, "id")),
        sticker_set_id: get_i64(obj, "sticker_set_id")
            .or_else(|| sticker_obj.and_then(|s| get_i64(s, "set_id"))),
        sticker_emoji: sticker_obj.and_then(|s| get_opt_str(s, "emoji")),
        is_animated: sticker_obj
            .and_then(|s| get_bool(s, "is_animated"))
            .unwrap_or(false),
    })
}

fn extract_reactions(obj: &serde_json::Map<String, Value>) -> Vec<UiReaction> {
    let Some(map) = obj.get("reactions").and_then(Value::as_object) else {
        return Vec::new();
    };
    let mut out = Vec::with_capacity(map.len());
    for (emoji, val) in map {
        let count = val.as_i64().unwrap_or(0).max(0) as u32;
        if count > 0 {
            out.push(UiReaction {
                emoji: emoji.trim().to_owned(),
                count,
            });
        }
    }
    out
}

fn extract_badges(obj: &serde_json::Map<String, Value>) -> (Vec<UiBadgeChip>, u16) {
    let Some(arr) = obj.get("sender_badges").and_then(Value::as_array) else {
        return (Vec::new(), 0);
    };
    let mut chips = Vec::with_capacity(arr.len().min(3));
    for item in arr.iter().take(3) {
        if let Some(b) = item.as_object() {
            chips.push(UiBadgeChip {
                id: get_i64(b, "id").unwrap_or(0),
                name: get_opt_str(b, "name").unwrap_or_default(),
                icon: get_opt_str(b, "icon").unwrap_or_default(),
                color: get_opt_str(b, "color").unwrap_or_default(),
            });
        }
    }
    let hidden = arr.len().saturating_sub(3) as u16;
    (chips, hidden)
}

#[inline]
fn estimate_lines(text: &str) -> u16 {
    if text.is_empty() {
        return 0;
    }
    let mut lines = 0usize;
    for seg in text.split('\n') {
        lines += (seg.chars().count() / 36).max(1);
    }
    lines.min(u16::MAX as usize) as u16
}

trait BoolLookup {
    fn get_bool_opt(&self, key: &str) -> Option<bool>;
}

impl BoolLookup for serde_json::Map<String, Value> {
    fn get_bool_opt(&self, key: &str) -> Option<bool> {
        get_bool(self, key)
    }
}

#[inline]
fn get_bool(obj: &serde_json::Map<String, Value>, key: &str) -> Option<bool> {
    obj.get(key).and_then(Value::as_bool)
}

#[inline]
fn get_i64(obj: &serde_json::Map<String, Value>, key: &str) -> Option<i64> {
    let v = obj.get(key)?;
    if let Some(n) = v.as_i64() {
        return Some(n);
    }
    v.as_str().and_then(|s| s.parse::<i64>().ok())
}

#[inline]
fn get_opt_str(obj: &serde_json::Map<String, Value>, key: &str) -> Option<String> {
    obj.get(key).and_then(Value::as_str).map(str::to_owned)
}

fn parse_epoch_ms(val: Option<&Value>) -> Option<i64> {
    let v = val?;
    if let Some(ms) = v.as_i64() {
        return Some(ms);
    }
    let s = v.as_str()?.trim();
    if s.is_empty() {
        return None;
    }
    parse_rfc3339_ms(s)
}

/// Minimal dependency-free ISO-8601/RFC-3339 timestamp parser returning UTC epoch ms.
fn parse_rfc3339_ms(s: &str) -> Option<i64> {
    let bytes = s.as_bytes();
    if bytes.len() < 19 {
        return None;
    }
    let year: i64 = s.get(0..4)?.parse().ok()?;
    let month: u32 = s.get(5..7)?.parse().ok()?;
    let day: u32 = s.get(8..10)?.parse().ok()?;
    let hour: i64 = s.get(11..13)?.parse().ok()?;
    let min: i64 = s.get(14..16)?.parse().ok()?;
    let sec: i64 = s.get(17..19)?.parse().ok()?;
    let days = days_from_civil(year, month, day)?;
    let mut ms = days * 86_400_000 + (hour * 3_600 + min * 60 + sec) * 1_000;
    let rest = &s[19..];
    let after_frac = if let Some(stripped) = rest.strip_prefix('.') {
        let digits_end = stripped
            .bytes()
            .position(|b| !b.is_ascii_digit())
            .unwrap_or(stripped.len());
        let frac = &stripped[..digits_end];
        let mut mul = 100i64;
        for b in frac.bytes().take(3) {
            ms += i64::from(b - b'0') * mul;
            mul /= 10;
        }
        &stripped[digits_end..]
    } else {
        rest
    };
    if let Some(tz) = after_frac.strip_prefix('+') {
        if tz.len() >= 5 {
            let th: i64 = tz.get(0..2)?.parse().ok()?;
            let tm: i64 = tz.get(3..5)?.parse().ok()?;
            ms -= (th * 60 + tm) * 60_000;
        }
    } else if let Some(tz) = after_frac.strip_prefix('-') {
        if tz.len() >= 5 {
            let th: i64 = tz.get(0..2)?.parse().ok()?;
            let tm: i64 = tz.get(3..5)?.parse().ok()?;
            ms += (th * 60 + tm) * 60_000;
        }
    }
    Some(ms)
}

/// Howard Hinnant's civil-from-days inverse (`1970-01-01` -> `0`).
fn days_from_civil(y: i64, m: u32, d: u32) -> Option<i64> {
    if !(1..=12).contains(&m) || !(1..=31).contains(&d) {
        return None;
    }
    let y = y - if m <= 2 { 1 } else { 0 };
    let era = y.div_euclid(400);
    let yoe = y - era * 400;
    let mp = i64::from(m) + if m > 2 { -3 } else { 9 };
    let doy = (153 * mp + 2) / 5 + i64::from(d) - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    Some(era * 146_097 + doe - 719_468)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn row(id: i64, sender_id: i64, payload_json: &str) -> StorageMessageRow {
        StorageMessageRow {
            msg_id: id,
            sender_id,
            payload_json: payload_json.to_owned(),
            read_by_watermark: false,
            order_key: format!("m:1:1:{id:021}:0:{id:021}:{id}"),
        }
    }

    #[test]
    fn persisted_is_sending_maps_to_failed_flag() {
        let r = row(
            -1,
            7,
            r#"{"chat_id":1,"sender_id":7,"content":"hi","is_sending":true,"sent_at":"2026-12-25T12:00:00Z"}"#,
        );
        let pkt = project_single_message(&r);
        assert_ne!(pkt.msg_flags & MFLAG_IS_FAILED, 0);
    }

    #[test]
    fn extracts_hidden_forward_interactive_album_and_carousel() {
        let fwd = row(
            1,
            7,
            r#"{"chat_id":1,"sender_id":7,"content":"_fwd from Alice: **hello**","sent_at":"2026-12-25T12:00:00Z"}"#,
        );
        let p = project_single_message(&fwd);
        assert_eq!(p.forward_sender.as_deref(), Some("Alice"));
        assert!(!p.runs.is_empty());

        let poll_json = format!(
            r#"{{"chat_id":1,"sender_id":7,"content":"Vote!\n\u2063nios-interactive-v1:{{}}","sent_at":"2026-12-25T12:01:00Z"}}"#
        );
        let p2 = project_single_message(&row(2, 7, &poll_json));
        assert_ne!(p2.msg_flags & MFLAG_IS_INTERACTIVE, 0);
        assert_ne!(p2.msg_flags & MFLAG_HAS_INTERACTIVE_DOC, 0);

        let album = row(
            3,
            7,
            r#"{"chat_id":1,"sender_id":7,"msg_type":"file","media_url":"/a.zip","media_name":"trip.niosalbum.zip","sent_at":"2026-12-25T12:02:00Z"}"#,
        );
        assert_eq!(
            project_single_message(&album).media.unwrap().kind,
            UiMediaKind::Album
        );

        let carousel = row(
            4,
            7,
            r#"{"chat_id":1,"sender_id":7,"msg_type":"image","media_url":"/1.jpg,/2.jpg,/3.jpg","sent_at":"2026-12-25T12:03:00Z"}"#,
        );
        let m = project_single_message(&carousel).media.unwrap();
        assert_eq!(m.url, "/1.jpg");
        assert_eq!(m.extra_urls, vec!["/2.jpg", "/3.jpg"]);
    }

    #[test]
    fn group_flags_respect_boundary_sentinels_and_div_euclid() {
        let r1 = row(
            10,
            5,
            r#"{"chat_id":1,"sender_id":5,"content":"a","sent_at":"2026-12-25T12:01:00Z"}"#,
        );
        let sent_ms = parse_rfc3339_ms("2026-12-25T12:00:00Z").unwrap();
        let prev = BoundarySentinel {
            sender_id: 5,
            sent_ms,
            is_deleted: false,
        };
        let next = BoundarySentinel {
            sender_id: 5,
            sent_ms: sent_ms + 120_000,
            is_deleted: false,
        };
        let out = project_messages(&[r1], 0, Some(prev), Some(next));
        assert_eq!(out[0].group_flags & GFLAG_SHOW_DATE_HDR, 0);
        assert_ne!(out[0].group_flags & GFLAG_IS_PREV_SAME, 0);
        assert_ne!(out[0].group_flags & GFLAG_IS_NEXT_SAME, 0);

        // Pre-1970 day boundary uses div_euclid cleanly.
        assert_eq!(super::super::local_day_index(-1, 0), -1);
        assert_eq!(super::super::local_day_index(0, 0), 0);
    }
}
