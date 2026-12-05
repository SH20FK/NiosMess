/// Shared data-transfer models for `nios_core` unified Native + Web-2 storage.

/// Categories of lightweight KV caches stored alongside encrypted chats and history.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum StorageCacheKind {
    Contacts = 0,
    Profiles = 1,
    Feed = 2,
    Stickers = 3,
    LegacyMessages = 4,
    SenderPlaintexts = 5,
    ChatMedia = 6,
    MetaFlags = 7,
}

impl StorageCacheKind {
    pub const fn as_str(self) -> &'static str {
        match self {
            Self::Contacts => "contacts",
            Self::Profiles => "profiles",
            Self::Feed => "feed",
            Self::Stickers => "stickers",
            Self::LegacyMessages => "legacy_messages",
            Self::SenderPlaintexts => "sender_plaintexts",
            Self::ChatMedia => "chat_media",
            Self::MetaFlags => "meta_flags",
        }
    }
}

/// Summary row for a cached chat in the inbox list.
#[derive(Debug, Clone)]
pub struct StorageChatRecord {
    pub chat_id: i64,
    pub sort_order: i64,
    pub is_secret: bool,
    pub is_pinned: bool,
    pub last_activity_ms: i64,
    pub payload_json: String,
}

/// Message payload + extracted index/sort metadata written to the persistent archive.
#[derive(Debug, Clone)]
pub struct StorageMessageRecord {
    pub msg_id: i64,
    pub client_msg_id: Option<String>,
    pub sender_id: i64,
    pub sent_micros: i64,
    pub is_pending: bool,
    pub is_deleted: bool,
    pub expires_at_ms: Option<i64>,
    pub search_text: String,
    pub payload_json: String,
}

/// Decrypted message returned from a paginated read or single lookup.
#[derive(Debug, Clone)]
pub struct StorageMessageRow {
    pub msg_id: i64,
    pub sender_id: i64,
    pub payload_json: String,
    pub read_by_watermark: bool,
    pub order_key: String,
}

/// Stored scroll bookmark for a single `(account_id, chat_id)` history view.
#[derive(Debug, Clone, PartialEq)]
pub struct StorageScrollAnchor {
    pub message_id: i64,
    pub fraction: f64,
    pub following_latest: bool,
}

/// Cached window bounds for synchronous `hasBefore`/`hasAfter`/`storedCount` checks in Dart.
#[derive(Debug, Clone, Default)]
pub struct StorageWindowBounds {
    pub stored_count: i64,
    pub highest_server_id: i64,
    pub first_order_key: Option<String>,
    pub last_order_key: Option<String>,
}

/// Paginated history read result bundled with refreshed window bounds.
#[derive(Debug, Clone)]
pub struct StorageHistoryPage {
    pub messages: Vec<StorageMessageRow>,
    pub bounds: StorageWindowBounds,
}

/// Local blind-indexed search match.
#[derive(Debug, Clone)]
pub struct StorageSearchHit {
    pub chat_id: i64,
    pub msg_id: i64,
    pub sent_micros: i64,
    pub payload_json: String,
}

/// Stored per-chat draft entry.
#[derive(Debug, Clone)]
pub struct StorageDraftEntry {
    pub chat_id: i64,
    pub text: String,
    pub updated_ms: i64,
}

/// Keyed KV entry inside `cache_kv`.
#[derive(Debug, Clone)]
pub struct StorageKvEntry {
    pub entry_key: String,
    pub value: String,
    pub updated_ms: i64,
}

/// Diagnostics reported after opening or inspecting `nios_core` storage.
#[derive(Debug, Clone)]
pub struct StorageRuntimeStats {
    pub backend: String,
    pub schema_version: u32,
    pub db_path: String,
    pub message_count: i64,
    pub chat_count: i64,
    pub search_token_count: i64,
    pub hive_migrated_v1: bool,
}
