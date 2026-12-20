use crate::api::core::{NiosCoreError, NiosCoreErrorCode};
use crate::storage;
use crate::storage::order_key;
use crate::storage::types::{
    StorageCacheKind, StorageChatRecord, StorageDraftEntry, StorageHistoryPage, StorageKvEntry,
    StorageMessageRecord, StorageMessageRow, StorageRuntimeStats, StorageScrollAnchor,
    StorageSearchHit, StorageWindowBounds,
};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ApiCacheKind {
    Contacts,
    Profiles,
    Feed,
    Stickers,
    LegacyMessages,
    SenderPlaintexts,
    ChatMedia,
    MetaFlags,
}

impl From<ApiCacheKind> for StorageCacheKind {
    fn from(value: ApiCacheKind) -> Self {
        match value {
            ApiCacheKind::Contacts => Self::Contacts,
            ApiCacheKind::Profiles => Self::Profiles,
            ApiCacheKind::Feed => Self::Feed,
            ApiCacheKind::Stickers => Self::Stickers,
            ApiCacheKind::LegacyMessages => Self::LegacyMessages,
            ApiCacheKind::SenderPlaintexts => Self::SenderPlaintexts,
            ApiCacheKind::ChatMedia => Self::ChatMedia,
            ApiCacheKind::MetaFlags => Self::MetaFlags,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiChatRowInput {
    pub chat_id: i64,
    pub sort_order: i64,
    pub is_secret: bool,
    pub is_pinned: bool,
    pub last_activity_ms: i64,
    pub payload_json: String,
}

impl From<ApiChatRowInput> for StorageChatRecord {
    fn from(v: ApiChatRowInput) -> Self {
        Self {
            chat_id: v.chat_id,
            sort_order: v.sort_order,
            is_secret: v.is_secret,
            is_pinned: v.is_pinned,
            last_activity_ms: v.last_activity_ms,
            payload_json: v.payload_json,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiMessageRecordInput {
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

impl From<ApiMessageRecordInput> for StorageMessageRecord {
    fn from(v: ApiMessageRecordInput) -> Self {
        Self {
            msg_id: v.msg_id,
            client_msg_id: v.client_msg_id,
            sender_id: v.sender_id,
            sent_micros: v.sent_micros,
            is_pending: v.is_pending,
            is_deleted: v.is_deleted,
            expires_at_ms: v.expires_at_ms,
            search_text: v.search_text,
            payload_json: v.payload_json,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiMessageRow {
    pub msg_id: i64,
    pub sender_id: i64,
    pub payload_json: String,
    pub read_by_watermark: bool,
    pub order_key: String,
}

impl From<StorageMessageRow> for ApiMessageRow {
    fn from(v: StorageMessageRow) -> Self {
        Self {
            msg_id: v.msg_id,
            sender_id: v.sender_id,
            payload_json: v.payload_json,
            read_by_watermark: v.read_by_watermark,
            order_key: v.order_key,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiScrollAnchor {
    pub message_id: i64,
    pub fraction: f64,
    pub following_latest: bool,
}

impl From<ApiScrollAnchor> for StorageScrollAnchor {
    fn from(v: ApiScrollAnchor) -> Self {
        Self {
            message_id: v.message_id,
            fraction: v.fraction,
            following_latest: v.following_latest,
        }
    }
}

impl From<StorageScrollAnchor> for ApiScrollAnchor {
    fn from(v: StorageScrollAnchor) -> Self {
        Self {
            message_id: v.message_id,
            fraction: v.fraction,
            following_latest: v.following_latest,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiWindowBounds {
    pub stored_count: i64,
    pub highest_server_id: i64,
    pub first_order_key: Option<String>,
    pub last_order_key: Option<String>,
}

impl From<StorageWindowBounds> for ApiWindowBounds {
    fn from(v: StorageWindowBounds) -> Self {
        Self {
            stored_count: v.stored_count,
            highest_server_id: v.highest_server_id,
            first_order_key: v.first_order_key,
            last_order_key: v.last_order_key,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiHistoryPage {
    pub messages: Vec<ApiMessageRow>,
    pub bounds: ApiWindowBounds,
}

impl From<StorageHistoryPage> for ApiHistoryPage {
    fn from(v: StorageHistoryPage) -> Self {
        Self {
            messages: v.messages.into_iter().map(Into::into).collect(),
            bounds: v.bounds.into(),
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiSearchHit {
    pub chat_id: i64,
    pub msg_id: i64,
    pub sent_micros: i64,
    pub payload_json: String,
}

impl From<StorageSearchHit> for ApiSearchHit {
    fn from(v: StorageSearchHit) -> Self {
        Self {
            chat_id: v.chat_id,
            msg_id: v.msg_id,
            sent_micros: v.sent_micros,
            payload_json: v.payload_json,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiDraftEntry {
    pub chat_id: i64,
    pub text: String,
    pub updated_ms: i64,
}

impl From<StorageDraftEntry> for ApiDraftEntry {
    fn from(v: StorageDraftEntry) -> Self {
        Self {
            chat_id: v.chat_id,
            text: v.text,
            updated_ms: v.updated_ms,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiKvEntry {
    pub entry_key: String,
    pub value: String,
    pub updated_ms: i64,
}

impl From<StorageKvEntry> for ApiKvEntry {
    fn from(v: StorageKvEntry) -> Self {
        Self {
            entry_key: v.entry_key,
            value: v.value,
            updated_ms: v.updated_ms,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiStorageStats {
    pub backend: String,
    pub schema_version: u32,
    pub db_path: String,
    pub message_count: i64,
    pub chat_count: i64,
    pub search_token_count: i64,
    pub hive_migrated_v1: bool,
}

impl From<StorageRuntimeStats> for ApiStorageStats {
    fn from(v: StorageRuntimeStats) -> Self {
        Self {
            backend: v.backend,
            schema_version: v.schema_version,
            db_path: v.db_path,
            message_count: v.message_count,
            chat_count: v.chat_count,
            search_token_count: v.search_token_count,
            hive_migrated_v1: v.hive_migrated_v1,
        }
    }
}

pub async fn storage_open(
    db_path: String,
    key_bytes: Vec<u8>,
) -> Result<ApiStorageStats, NiosCoreError> {
    storage::open_storage(db_path, key_bytes)
        .await
        .map(Into::into)
        .map_err(map_storage_err)
}

pub async fn storage_close() -> Result<(), NiosCoreError> {
    storage::close_storage().await.map_err(map_storage_err)
}

#[flutter_rust_bridge::frb(sync)]
pub fn storage_is_open() -> bool {
    storage::is_open()
}

pub async fn storage_stats() -> Result<ApiStorageStats, NiosCoreError> {
    storage::storage_stats()
        .await
        .map(Into::into)
        .map_err(map_storage_err)
}

pub async fn storage_get_meta_flag(key: String) -> Result<bool, NiosCoreError> {
    storage::get_meta_flag(key).await.map_err(map_storage_err)
}

pub async fn storage_set_meta_flag(key: String, value: bool) -> Result<(), NiosCoreError> {
    storage::set_meta_flag(key, value)
        .await
        .map_err(map_storage_err)
}

#[flutter_rust_bridge::frb(sync)]
pub fn storage_account_generation(account_id: i64) -> i64 {
    storage::current_account_generation(account_id) as i64
}

#[flutter_rust_bridge::frb(sync)]
pub fn storage_clear_epoch() -> i64 {
    storage::current_clear_epoch() as i64
}

pub async fn storage_save_chats(
    account_id: i64,
    rows: Vec<ApiChatRowInput>,
    expected_account_gen: Option<i64>,
    expected_clear_epoch: Option<i64>,
) -> Result<(), NiosCoreError> {
    let converted: Vec<StorageChatRecord> = rows.into_iter().map(Into::into).collect();
    storage::save_chats(
        account_id,
        converted,
        expected_account_gen.map(|g| g.max(0) as u64),
        expected_clear_epoch.map(|e| e.max(0) as u64),
    )
    .await
    .map_err(map_storage_err)
}

#[flutter_rust_bridge::frb(sync)]
pub fn storage_get_chats_sync(
    account_id: i64,
    limit: Option<u32>,
) -> Result<Vec<String>, NiosCoreError> {
    storage::get_chats_sync(account_id, limit).map_err(map_storage_err)
}

pub async fn storage_get_chats(
    account_id: i64,
    limit: Option<u32>,
) -> Result<Vec<String>, NiosCoreError> {
    storage::get_chats(account_id, limit)
        .await
        .map_err(map_storage_err)
}

pub async fn storage_put_kv(
    account_id: i64,
    kind: ApiCacheKind,
    entry_key: String,
    value: String,
    updated_ms: i64,
    expected_account_gen: Option<i64>,
    expected_clear_epoch: Option<i64>,
) -> Result<(), NiosCoreError> {
    storage::put_kv(
        account_id,
        kind.into(),
        entry_key,
        value,
        updated_ms,
        expected_account_gen.map(|g| g.max(0) as u64),
        expected_clear_epoch.map(|e| e.max(0) as u64),
    )
    .await
    .map_err(map_storage_err)
}

#[flutter_rust_bridge::frb(sync)]
pub fn storage_get_kv_sync(
    account_id: i64,
    kind: ApiCacheKind,
    entry_key: String,
) -> Result<Option<String>, NiosCoreError> {
    storage::get_kv_sync(account_id, kind.into(), &entry_key).map_err(map_storage_err)
}

pub async fn storage_get_kv(
    account_id: i64,
    kind: ApiCacheKind,
    entry_key: String,
) -> Result<Option<String>, NiosCoreError> {
    storage::get_kv(account_id, kind.into(), entry_key)
        .await
        .map_err(map_storage_err)
}

pub async fn storage_list_kv_prefix(
    account_id: i64,
    kind: ApiCacheKind,
    prefix: String,
) -> Result<Vec<ApiKvEntry>, NiosCoreError> {
    storage::list_kv_prefix(account_id, kind.into(), prefix)
        .await
        .map(|items| items.into_iter().map(Into::into).collect())
        .map_err(map_storage_err)
}

pub async fn storage_delete_kv(
    account_id: i64,
    kind: ApiCacheKind,
    entry_key: String,
) -> Result<(), NiosCoreError> {
    storage::delete_kv(account_id, kind.into(), entry_key)
        .await
        .map_err(map_storage_err)
}

pub async fn storage_write_messages(
    account_id: i64,
    chat_id: i64,
    messages: Vec<ApiMessageRecordInput>,
    remove_ids: Vec<i64>,
    now_ms: i64,
    expected_account_gen: Option<i64>,
) -> Result<ApiWindowBounds, NiosCoreError> {
    let converted: Vec<StorageMessageRecord> = messages.into_iter().map(Into::into).collect();
    storage::write_messages(
        account_id,
        chat_id,
        converted,
        remove_ids,
        now_ms,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map(Into::into)
    .map_err(map_storage_err)
}

pub async fn storage_read_history(
    account_id: i64,
    chat_id: i64,
    limit: u32,
    before_order_key: Option<String>,
    after_order_key: Option<String>,
    now_ms: i64,
    expected_account_gen: Option<i64>,
) -> Result<ApiHistoryPage, NiosCoreError> {
    storage::read_history(
        account_id,
        chat_id,
        limit,
        before_order_key,
        after_order_key,
        now_ms,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map(Into::into)
    .map_err(map_storage_err)
}

pub async fn storage_get_message(
    account_id: i64,
    chat_id: i64,
    msg_id: i64,
    now_ms: i64,
    expected_account_gen: Option<i64>,
) -> Result<Option<ApiMessageRow>, NiosCoreError> {
    storage::get_message(
        account_id,
        chat_id,
        msg_id,
        now_ms,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map(|opt| opt.map(Into::into))
    .map_err(map_storage_err)
}

#[flutter_rust_bridge::frb(sync)]
pub fn storage_contains_message_sync(
    account_id: i64,
    chat_id: i64,
    msg_id: i64,
    now_ms: i64,
    expected_account_gen: Option<i64>,
) -> Result<bool, NiosCoreError> {
    storage::contains_message_sync(
        account_id,
        chat_id,
        msg_id,
        now_ms,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .map_err(map_storage_err)
}

pub async fn storage_window_bounds(
    account_id: i64,
    chat_id: i64,
    now_ms: i64,
) -> Result<ApiWindowBounds, NiosCoreError> {
    storage::window_bounds(account_id, chat_id, now_ms)
        .await
        .map(Into::into)
        .map_err(map_storage_err)
}

pub async fn storage_mark_read_by(
    account_id: i64,
    chat_id: i64,
    reader_id: i64,
    up_to_msg_id: Option<i64>,
    expected_account_gen: Option<i64>,
) -> Result<(), NiosCoreError> {
    storage::mark_read_by(
        account_id,
        chat_id,
        reader_id,
        up_to_msg_id,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map_err(map_storage_err)
}

pub async fn storage_read_scroll_anchor(
    account_id: i64,
    chat_id: i64,
    expected_account_gen: Option<i64>,
) -> Result<Option<ApiScrollAnchor>, NiosCoreError> {
    storage::read_scroll_anchor(
        account_id,
        chat_id,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map(|opt| opt.map(Into::into))
    .map_err(map_storage_err)
}

pub async fn storage_write_scroll_anchor(
    account_id: i64,
    chat_id: i64,
    anchor: Option<ApiScrollAnchor>,
    expected_account_gen: Option<i64>,
) -> Result<(), NiosCoreError> {
    storage::write_scroll_anchor(
        account_id,
        chat_id,
        anchor.map(Into::into),
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map_err(map_storage_err)
}

#[derive(Debug, Clone)]
pub struct ApiFacetCounts {
    pub link_count: u32,
    pub amount_count: u32,
    pub date_count: u32,
    pub total_indexed: u32,
}

impl From<storage::facet_index::StorageFacetCounts> for ApiFacetCounts {
    fn from(v: storage::facet_index::StorageFacetCounts) -> Self {
        Self {
            link_count: v.link_count,
            amount_count: v.amount_count,
            date_count: v.date_count,
            total_indexed: v.total_indexed,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ApiFacetHit {
    pub chat_id: i64,
    pub msg_id: i64,
    pub sent_micros: i64,
    pub facet_mask: u32,
    pub fact_kind: u8,
    pub norm_version: u8,
    pub norm_display: String,
    pub payload_json: String,
}

impl From<storage::facet_index::StorageFacetHit> for ApiFacetHit {
    fn from(v: storage::facet_index::StorageFacetHit) -> Self {
        Self {
            chat_id: v.chat_id,
            msg_id: v.msg_id,
            sent_micros: v.sent_micros,
            facet_mask: v.facet_mask,
            fact_kind: v.fact_kind,
            norm_version: v.norm_version,
            norm_display: v.norm_display,
            payload_json: v.payload_json,
        }
    }
}

pub async fn storage_search_messages(
    account_id: i64,
    query: String,
    chat_id_filter: Option<i64>,
    limit: u32,
    now_ms: i64,
    expected_account_gen: Option<i64>,
) -> Result<Vec<ApiSearchHit>, NiosCoreError> {
    storage::search_messages(
        account_id,
        query,
        chat_id_filter,
        limit,
        now_ms,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map(|rows| rows.into_iter().map(Into::into).collect())
    .map_err(map_storage_err)
}

pub async fn storage_get_facet_counts(
    account_id: i64,
    chat_id: i64,
    expected_account_gen: Option<i64>,
) -> Result<ApiFacetCounts, NiosCoreError> {
    storage::get_facet_counts(
        account_id,
        chat_id,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map(Into::into)
    .map_err(map_storage_err)
}

pub async fn storage_query_facets(
    account_id: i64,
    chat_id: i64,
    filter_mask: u32,
    cursor_msg_id: Option<i64>,
    limit: u32,
    now_ms: i64,
    expected_account_gen: Option<i64>,
) -> Result<Vec<ApiFacetHit>, NiosCoreError> {
    storage::query_facets(
        account_id,
        chat_id,
        filter_mask,
        cursor_msg_id,
        limit,
        now_ms,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map(|rows| rows.into_iter().map(Into::into).collect())
    .map_err(map_storage_err)
}

pub async fn storage_backfill_facets_step(
    account_id: i64,
    chat_id_filter: Option<i64>,
    max_batch: u32,
    now_ms: i64,
    expected_account_gen: Option<i64>,
) -> Result<u32, NiosCoreError> {
    storage::backfill_facets_step(
        account_id,
        chat_id_filter,
        max_batch,
        now_ms,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map_err(map_storage_err)
}

#[flutter_rust_bridge::frb(sync)]
pub fn storage_order_key(
    account_id: i64,
    chat_id: i64,
    sent_micros: i64,
    is_pending: bool,
    msg_id: i64,
) -> String {
    order_key::build_order_key(account_id, chat_id, sent_micros, is_pending, msg_id)
}

pub async fn storage_get_draft(
    account_id: i64,
    chat_id: i64,
) -> Result<Option<String>, NiosCoreError> {
    storage::get_draft(account_id, chat_id)
        .await
        .map_err(map_storage_err)
}

pub async fn storage_set_draft(
    account_id: i64,
    chat_id: i64,
    text: String,
    updated_ms: i64,
    expected_account_gen: Option<i64>,
) -> Result<(), NiosCoreError> {
    storage::set_draft(
        account_id,
        chat_id,
        text,
        updated_ms,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map_err(map_storage_err)
}

pub async fn storage_compare_and_set_draft(
    account_id: i64,
    chat_id: i64,
    expected: String,
    replacement: String,
    updated_ms: i64,
    expected_account_gen: Option<i64>,
) -> Result<bool, NiosCoreError> {
    storage::compare_and_set_draft(
        account_id,
        chat_id,
        expected,
        replacement,
        updated_ms,
        expected_account_gen.map(|g| g.max(0) as u64),
    )
    .await
    .map_err(map_storage_err)
}

pub async fn storage_list_drafts(account_id: i64) -> Result<Vec<ApiDraftEntry>, NiosCoreError> {
    storage::list_drafts(account_id)
        .await
        .map(|rows| rows.into_iter().map(Into::into).collect())
        .map_err(map_storage_err)
}

pub async fn storage_purge_chat(account_id: i64, chat_id: i64) -> Result<(), NiosCoreError> {
    storage::purge_chat(account_id, chat_id)
        .await
        .map_err(map_storage_err)
}

pub async fn storage_erase_account(account_id: i64) -> Result<i64, NiosCoreError> {
    storage::erase_account(account_id)
        .await
        .map(|g| g as i64)
        .map_err(map_storage_err)
}

pub async fn storage_clear_public_caches() -> Result<i64, NiosCoreError> {
    storage::clear_public_caches()
        .await
        .map(|e| e as i64)
        .map_err(map_storage_err)
}

pub async fn storage_clear_chat_media_cache() -> Result<(), NiosCoreError> {
    storage::clear_chat_media_cache()
        .await
        .map_err(map_storage_err)
}

pub async fn storage_clear_legacy_messages_cache() -> Result<(), NiosCoreError> {
    storage::clear_legacy_messages_cache()
        .await
        .map_err(map_storage_err)
}

fn map_storage_err(err: storage::StorageError) -> NiosCoreError {
    let code = match err {
        storage::StorageError::NotInitialized => NiosCoreErrorCode::NotInitialized,
        storage::StorageError::AccountErased => NiosCoreErrorCode::AccountErased,
        storage::StorageError::Cleared => NiosCoreErrorCode::Cleared,
        storage::StorageError::InvalidInput(_) | storage::StorageError::Crypto(_) => {
            NiosCoreErrorCode::InvalidInput
        }
        storage::StorageError::AuthenticationFailed(_) => NiosCoreErrorCode::AuthenticationFailed,
        storage::StorageError::Io(_) => NiosCoreErrorCode::IoError,
    };
    NiosCoreError::new(code, err.to_string())
}
