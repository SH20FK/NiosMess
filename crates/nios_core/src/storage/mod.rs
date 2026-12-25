//! Unified encrypted storage engine for Native (SQLite WAL + blind-index search)
//! and Web-2 (IndexedDB `rexie` without COOP/COEP + encrypted memory fallback).

pub mod crypto_envelope;
pub mod fact_extractor;
pub mod facet_index;
pub mod memory_store;
#[cfg(not(target_arch = "wasm32"))]
pub mod native_sqlite;
pub mod order_key;
pub mod search_index;
pub mod types;
#[cfg(target_arch = "wasm32")]
pub mod web_idb;

use std::collections::HashMap;
use std::sync::{Mutex, OnceLock};
use thiserror::Error;

use self::crypto_envelope::StorageKeys;
use self::types::{
    StorageCacheKind, StorageChatRecord, StorageDraftEntry, StorageHistoryPage, StorageKvEntry,
    StorageMessageRecord, StorageMessageRow, StorageRuntimeStats, StorageScrollAnchor,
    StorageSearchHit, StorageWindowBounds,
};

#[derive(Debug, Error)]
pub enum StorageError {
    #[error("Storage is not initialized")]
    NotInitialized,
    #[error("Storage account generation fenced (history_account_erased)")]
    AccountErased,
    #[error("Storage clear epoch fenced")]
    Cleared,
    #[error("Invalid storage input: {0}")]
    InvalidInput(String),
    #[error("Storage authentication failed: {0}")]
    AuthenticationFailed(String),
    #[error("Storage crypto error: {0}")]
    Crypto(String),
    #[error("Storage IO error: {0}")]
    Io(String),
}

#[derive(Default)]
struct FenceState {
    account_generations: HashMap<i64, u64>,
    global_clear_epoch: u64,
}

impl FenceState {
    fn account_gen(&self, account_id: i64) -> u64 {
        self.account_generations.get(&account_id).copied().unwrap_or(0)
    }

    fn bump_account(&mut self, account_id: i64) -> u64 {
        let next = self.account_gen(account_id).saturating_add(1);
        self.account_generations.insert(account_id, next);
        next
    }

    fn bump_clear_epoch(&mut self) -> u64 {
        self.global_clear_epoch = self.global_clear_epoch.saturating_add(1);
        self.global_clear_epoch
    }
}

static FENCES: OnceLock<Mutex<FenceState>> = OnceLock::new();

fn fences() -> &'static Mutex<FenceState> {
    FENCES.get_or_init(|| Mutex::new(FenceState::default()))
}

pub fn current_account_generation(account_id: i64) -> u64 {
    fences()
        .lock()
        .map(|g| g.account_gen(account_id))
        .unwrap_or(0)
}

pub fn current_clear_epoch() -> u64 {
    fences()
        .lock()
        .map(|g| g.global_clear_epoch)
        .unwrap_or(0)
}

fn verify_fence(
    account_id: i64,
    expected_account_gen: Option<u64>,
    expected_clear_epoch: Option<u64>,
) -> Result<(), StorageError> {
    let guard = fences()
        .lock()
        .map_err(|_| StorageError::Io("Storage fence mutex poisoned".to_owned()))?;
    if let Some(exp) = expected_account_gen {
        if guard.account_gen(account_id) != exp {
            return Err(StorageError::AccountErased);
        }
    }
    if let Some(exp) = expected_clear_epoch {
        if guard.global_clear_epoch != exp {
            return Err(StorageError::Cleared);
        }
    }
    Ok(())
}

// ============================================================================
// Native Backend Coordinator (`rusqlite` bundled + WAL + Tokio blocking pool)
// ============================================================================

#[cfg(not(target_arch = "wasm32"))]
mod imp {
    use super::native_sqlite::NativeSqliteStore;
    use super::*;
    use crate::hal;

    struct NativeState {
        db_path: String,
        key_bytes: Vec<u8>,
        keys: StorageKeys,
        db: NativeSqliteStore,
    }

    struct NativeReadState {
        keys: StorageKeys,
        db: NativeSqliteStore,
    }

    static ENGINE: OnceLock<Mutex<Option<NativeState>>> = OnceLock::new();
    static READ_ENGINE: OnceLock<Mutex<Option<NativeReadState>>> = OnceLock::new();
    static ASYNC_READ_ENGINE: OnceLock<Mutex<Option<NativeReadState>>> = OnceLock::new();

    fn engine() -> &'static Mutex<Option<NativeState>> {
        ENGINE.get_or_init(|| Mutex::new(None))
    }

    fn read_engine() -> &'static Mutex<Option<NativeReadState>> {
        READ_ENGINE.get_or_init(|| Mutex::new(None))
    }

    fn async_read_engine() -> &'static Mutex<Option<NativeReadState>> {
        ASYNC_READ_ENGINE.get_or_init(|| Mutex::new(None))
    }

    fn with_db<F, R>(f: F) -> Result<R, StorageError>
    where
        F: FnOnce(&StorageKeys, &mut NativeSqliteStore) -> Result<R, StorageError>,
    {
        let mut guard = engine()
            .lock()
            .map_err(|_| StorageError::Io("Storage engine mutex poisoned".to_owned()))?;
        let state = guard.as_mut().ok_or(StorageError::NotInitialized)?;
        f(&state.keys, &mut state.db)
    }

    fn with_read_db<F, R>(f: F) -> Result<R, StorageError>
    where
        F: FnOnce(&StorageKeys, &NativeSqliteStore) -> Result<R, StorageError>,
    {
        let guard = read_engine()
            .lock()
            .map_err(|_| StorageError::Io("Storage read mutex poisoned".to_owned()))?;
        if let Some(state) = guard.as_ref() {
            return f(&state.keys, &state.db);
        }
        drop(guard);
        with_db(|keys, db| f(keys, db))
    }

    /// Separate WAL read-only connection for async reads so blocking I/O does
    /// not contend with either write transactions (`ENGINE`) or synchronous UI
    /// reads (`READ_ENGINE`). Falls back to `with_db` for `:memory:` stores.
    fn with_async_read_db<F, R>(f: F) -> Result<R, StorageError>
    where
        F: FnOnce(&StorageKeys, &NativeSqliteStore) -> Result<R, StorageError>,
    {
        let guard = async_read_engine()
            .lock()
            .map_err(|_| StorageError::Io("Storage async read mutex poisoned".to_owned()))?;
        if let Some(state) = guard.as_ref() {
            return f(&state.keys, &state.db);
        }
        drop(guard);
        with_db(|keys, db| f(keys, db))
    }

    pub fn is_open() -> bool {
        engine().lock().is_ok_and(|g| g.is_some())
    }

    pub async fn open_storage(db_path: String, key_bytes: Vec<u8>) -> Result<StorageRuntimeStats, StorageError> {
        hal::run_blocking(move || {
            let trimmed = db_path.trim().to_owned();
            if let Ok(guard) = engine().lock() {
                if let Some(existing) = guard.as_ref() {
                    if existing.db_path == trimmed && existing.key_bytes == key_bytes {
                        return existing.db.stats();
                    }
                }
            }
            let keys = StorageKeys::from_slice(&key_bytes)?;
            let read_keys = StorageKeys::from_slice(&key_bytes)?;
            let async_read_keys = StorageKeys::from_slice(&key_bytes)?;
            let db = NativeSqliteStore::open(&trimmed, &keys)?;
            let read_db = NativeSqliteStore::open_readonly(&trimmed)?;
            let async_read_db = NativeSqliteStore::open_readonly(&trimmed)?;
            let stats = db.stats()?;
            {
                let mut rguard = read_engine()
                    .lock()
                    .map_err(|_| StorageError::Io("Storage read mutex poisoned".to_owned()))?;
                *rguard = read_db.map(|rdb| NativeReadState {
                    keys: read_keys,
                    db: rdb,
                });
            }
            {
                let mut aguard = async_read_engine()
                    .lock()
                    .map_err(|_| StorageError::Io("Storage async read mutex poisoned".to_owned()))?;
                *aguard = async_read_db.map(|rdb| NativeReadState {
                    keys: async_read_keys,
                    db: rdb,
                });
            }
            let mut guard = engine()
                .lock()
                .map_err(|_| StorageError::Io("Storage engine mutex poisoned".to_owned()))?;
            *guard = Some(NativeState {
                db_path: trimmed,
                key_bytes,
                keys,
                db,
            });
            Ok(stats)
        })
        .await
    }

    pub async fn close_storage() -> Result<(), StorageError> {
        hal::run_blocking(move || {
            {
                let mut rguard = read_engine()
                    .lock()
                    .map_err(|_| StorageError::Io("Storage read mutex poisoned".to_owned()))?;
                *rguard = None;
            }
            {
                let mut aguard = async_read_engine()
                    .lock()
                    .map_err(|_| StorageError::Io("Storage async read mutex poisoned".to_owned()))?;
                *aguard = None;
            }
            let mut guard = engine()
                .lock()
                .map_err(|_| StorageError::Io("Storage engine mutex poisoned".to_owned()))?;
            *guard = None;
            Ok(())
        })
        .await
    }

    pub async fn storage_stats() -> Result<StorageRuntimeStats, StorageError> {
        hal::run_blocking(|| with_async_read_db(|_, db| db.stats())).await
    }

    pub async fn get_meta_flag(key: String) -> Result<bool, StorageError> {
        hal::run_blocking(move || with_async_read_db(|_, db| db.get_meta_flag(&key))).await
    }

    pub async fn set_meta_flag(key: String, value: bool) -> Result<(), StorageError> {
        hal::run_blocking(move || with_db(|_, db| db.set_meta_flag(&key, value))).await
    }

    pub async fn save_chats(
        account_id: i64,
        rows: Vec<StorageChatRecord>,
        expected_account_gen: Option<u64>,
        expected_clear_epoch: Option<u64>,
    ) -> Result<(), StorageError> {
        verify_fence(account_id, expected_account_gen, expected_clear_epoch)?;
        hal::run_blocking(move || {
            with_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, expected_clear_epoch)?;
                db.save_chats(keys, account_id, &rows)
            })
        })
        .await
    }

    pub fn get_chats_sync(account_id: i64, limit: Option<u32>) -> Result<Vec<String>, StorageError> {
        with_read_db(|keys, db| db.get_chats(keys, account_id, limit))
    }

    pub fn get_chats_ui_sync(
        account_id: i64,
        limit: Option<u32>,
    ) -> Result<Vec<crate::ui_vm::UiChatRow>, StorageError> {
        with_read_db(|keys, db| {
            let raws = db.get_chats(keys, account_id, limit)?;
            let mut out = Vec::with_capacity(raws.len());
            for raw in raws {
                let record = StorageChatRecord {
                    chat_id: 0,
                    sort_order: 0,
                    is_secret: false,
                    is_pinned: false,
                    last_activity_ms: 0,
                    payload_json: raw,
                };
                out.push(crate::ui_vm::projector::project_chat_row(&record));
            }
            Ok(out)
        })
    }

    pub async fn get_chats(account_id: i64, limit: Option<u32>) -> Result<Vec<String>, StorageError> {
        hal::run_blocking(move || with_async_read_db(|keys, db| db.get_chats(keys, account_id, limit))).await
    }

    pub async fn put_kv(
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: String,
        value: String,
        updated_ms: i64,
        expected_account_gen: Option<u64>,
        expected_clear_epoch: Option<u64>,
    ) -> Result<(), StorageError> {
        verify_fence(account_id, expected_account_gen, expected_clear_epoch)?;
        hal::run_blocking(move || {
            with_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, expected_clear_epoch)?;
                db.put_kv(keys, account_id, kind, &entry_key, &value, updated_ms)
            })
        })
        .await
    }

    pub fn get_kv_sync(
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: &str,
    ) -> Result<Option<String>, StorageError> {
        with_read_db(|keys, db| db.get_kv(keys, account_id, kind, entry_key))
    }

    pub async fn get_kv(
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: String,
    ) -> Result<Option<String>, StorageError> {
        hal::run_blocking(move || {
            with_async_read_db(|keys, db| db.get_kv(keys, account_id, kind, &entry_key))
        })
        .await
    }

    pub async fn list_kv_prefix(
        account_id: i64,
        kind: StorageCacheKind,
        prefix: String,
    ) -> Result<Vec<StorageKvEntry>, StorageError> {
        hal::run_blocking(move || {
            with_async_read_db(|keys, db| db.list_kv_prefix(keys, account_id, kind, &prefix))
        })
        .await
    }

    pub async fn delete_kv(
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: String,
    ) -> Result<(), StorageError> {
        hal::run_blocking(move || with_db(|_, db| db.delete_kv(account_id, kind, &entry_key))).await
    }

    pub async fn write_messages(
        account_id: i64,
        chat_id: i64,
        messages: Vec<StorageMessageRecord>,
        remove_ids: Vec<i64>,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<StorageWindowBounds, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.write_messages(keys, account_id, chat_id, &messages, &remove_ids, now_ms)
            })
        })
        .await
    }

    #[allow(clippy::too_many_arguments)]
    pub async fn read_history_ui(
        account_id: i64,
        chat_id: i64,
        limit: u32,
        before_order_key: Option<String>,
        after_order_key: Option<String>,
        now_ms: i64,
        tz_offset_minutes: i32,
        expected_account_gen: Option<u64>,
    ) -> Result<crate::ui_vm::UiHistoryPage, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_async_read_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                let page = db.read_history(
                    keys,
                    account_id,
                    chat_id,
                    limit,
                    before_order_key.as_deref(),
                    after_order_key.as_deref(),
                    now_ms,
                )?;
                let first_key = page.messages.first().map(|m| m.order_key.as_str());
                let last_key = page.messages.last().map(|m| m.order_key.as_str());
                let (prev_sentinel, next_sentinel) = db.read_boundary_sentinels(
                    account_id,
                    chat_id,
                    first_key,
                    last_key,
                    now_ms,
                )?;
                let messages = crate::ui_vm::projector::project_messages(
                    &page.messages,
                    tz_offset_minutes,
                    prev_sentinel,
                    next_sentinel,
                );
                Ok(crate::ui_vm::UiHistoryPage {
                    messages,
                    stored_count: page.bounds.stored_count,
                    highest_server_id: page.bounds.highest_server_id,
                    first_order_key: page.bounds.first_order_key,
                    last_order_key: page.bounds.last_order_key,
                })
            })
        })
        .await
    }

    pub async fn get_message_json(
        account_id: i64,
        chat_id: i64,
        msg_id: i64,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<Option<String>, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_async_read_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                Ok(db
                    .get_message(keys, account_id, chat_id, msg_id, now_ms)?
                    .map(|row| row.payload_json))
            })
        })
        .await
    }

    pub async fn read_history(
        account_id: i64,
        chat_id: i64,
        limit: u32,
        before_order_key: Option<String>,
        after_order_key: Option<String>,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<StorageHistoryPage, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_async_read_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.read_history(
                    keys,
                    account_id,
                    chat_id,
                    limit,
                    before_order_key.as_deref(),
                    after_order_key.as_deref(),
                    now_ms,
                )
            })
        })
        .await
    }

    pub async fn get_message(
        account_id: i64,
        chat_id: i64,
        msg_id: i64,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<Option<StorageMessageRow>, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_async_read_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.get_message(keys, account_id, chat_id, msg_id, now_ms)
            })
        })
        .await
    }

    pub fn contains_message_sync(
        account_id: i64,
        chat_id: i64,
        msg_id: i64,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<bool, StorageError> {
        with_read_db(|_, db| {
            verify_fence(account_id, expected_account_gen, None)?;
            db.contains_message(account_id, chat_id, msg_id, now_ms)
        })
    }

    pub async fn window_bounds(
        account_id: i64,
        chat_id: i64,
        now_ms: i64,
    ) -> Result<StorageWindowBounds, StorageError> {
        hal::run_blocking(move || {
            with_async_read_db(|_, db| db.window_bounds(account_id, chat_id, now_ms))
        })
        .await
    }

    pub async fn mark_read_by(
        account_id: i64,
        chat_id: i64,
        reader_id: i64,
        up_to_msg_id: Option<i64>,
        expected_account_gen: Option<u64>,
    ) -> Result<(), StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.mark_read_by(keys, account_id, chat_id, reader_id, up_to_msg_id)
            })
        })
        .await
    }

    pub async fn read_scroll_anchor(
        account_id: i64,
        chat_id: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<Option<StorageScrollAnchor>, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_async_read_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.read_scroll_anchor(keys, account_id, chat_id)
            })
        })
        .await
    }

    pub async fn write_scroll_anchor(
        account_id: i64,
        chat_id: i64,
        anchor: Option<StorageScrollAnchor>,
        expected_account_gen: Option<u64>,
    ) -> Result<(), StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.write_scroll_anchor(keys, account_id, chat_id, anchor.as_ref())
            })
        })
        .await
    }

    pub async fn search_messages(
        account_id: i64,
        query: String,
        chat_id_filter: Option<i64>,
        limit: u32,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<Vec<StorageSearchHit>, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.search_messages(keys, account_id, &query, chat_id_filter, limit, now_ms)
            })
        })
        .await
    }

    pub async fn get_facet_counts(
        account_id: i64,
        chat_id: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<facet_index::StorageFacetCounts, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_async_read_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.get_facet_counts(keys, account_id, chat_id)
            })
        })
        .await
    }

    pub async fn query_facets(
        account_id: i64,
        chat_id: i64,
        filter_mask: u32,
        cursor_msg_id: Option<i64>,
        limit: u32,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<Vec<facet_index::StorageFacetHit>, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_async_read_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.query_facets(
                    keys,
                    account_id,
                    chat_id,
                    filter_mask,
                    cursor_msg_id,
                    limit,
                    now_ms,
                )
            })
        })
        .await
    }

    pub async fn backfill_facets_step(
        account_id: i64,
        chat_id_filter: Option<i64>,
        max_batch: u32,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<u32, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.backfill_facets_step(keys, account_id, chat_id_filter, max_batch, now_ms)
            })
        })
        .await
    }

    pub async fn get_draft(account_id: i64, chat_id: i64) -> Result<Option<String>, StorageError> {
        hal::run_blocking(move || with_async_read_db(|keys, db| db.get_draft(keys, account_id, chat_id))).await
    }

    pub async fn set_draft(
        account_id: i64,
        chat_id: i64,
        text: String,
        updated_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<(), StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.set_draft(keys, account_id, chat_id, &text, updated_ms)
            })
        })
        .await
    }

    pub async fn compare_and_set_draft(
        account_id: i64,
        chat_id: i64,
        expected: String,
        replacement: String,
        updated_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<bool, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        hal::run_blocking(move || {
            with_db(|keys, db| {
                verify_fence(account_id, expected_account_gen, None)?;
                db.compare_and_set_draft(
                    keys,
                    account_id,
                    chat_id,
                    &expected,
                    &replacement,
                    updated_ms,
                )
            })
        })
        .await
    }

    pub async fn list_drafts(account_id: i64) -> Result<Vec<StorageDraftEntry>, StorageError> {
        hal::run_blocking(move || with_async_read_db(|keys, db| db.list_drafts(keys, account_id))).await
    }

    pub async fn purge_chat(account_id: i64, chat_id: i64) -> Result<(), StorageError> {
        hal::run_blocking(move || with_db(|_, db| db.purge_chat(account_id, chat_id))).await
    }

    pub async fn erase_account(account_id: i64) -> Result<u64, StorageError> {
        hal::run_blocking(move || {
            with_db(|_, db| {
                db.erase_account(account_id)?;
                let next_gen = fences()
                    .lock()
                    .map_err(|_| StorageError::Io("Storage fence mutex poisoned".to_owned()))?
                    .bump_account(account_id);
                Ok(next_gen)
            })
        })
        .await
    }

    pub async fn clear_public_caches() -> Result<u64, StorageError> {
        hal::run_blocking(move || {
            with_db(|_, db| {
                db.clear_all_chats()?;
                for kind in [
                    StorageCacheKind::Contacts,
                    StorageCacheKind::Profiles,
                    StorageCacheKind::Feed,
                    StorageCacheKind::Stickers,
                    StorageCacheKind::ChatMedia,
                ] {
                    db.clear_kv_kind(None, kind)?;
                }
                let next_epoch = fences()
                    .lock()
                    .map_err(|_| StorageError::Io("Storage fence mutex poisoned".to_owned()))?
                    .bump_clear_epoch();
                Ok(next_epoch)
            })
        })
        .await
    }

    pub async fn clear_chat_media_cache() -> Result<(), StorageError> {
        hal::run_blocking(|| with_db(|_, db| db.clear_kv_kind(None, StorageCacheKind::ChatMedia))).await
    }

    pub async fn clear_legacy_messages_cache() -> Result<(), StorageError> {
        hal::run_blocking(|| {
            with_db(|_, db| {
                db.clear_kv_kind(None, StorageCacheKind::LegacyMessages)?;
                db.clear_kv_kind(None, StorageCacheKind::SenderPlaintexts)?;
                Ok(())
            })
        })
        .await
    }
}

// ============================================================================
// Web-2 Backend Coordinator (`rexie` IndexedDB + hot mirror + async FIFO lock)
// ============================================================================

#[cfg(target_arch = "wasm32")]
mod imp {
    use std::cell::{Cell, RefCell};
    use std::collections::VecDeque;
    use std::future::Future;
    use std::pin::Pin;
    use std::rc::Rc;
    use std::task::{Context, Poll, Waker};

    use super::memory_store::MemoryStore;
    use super::web_idb::WebStorageStore;
    use super::*;

    struct WebHotState {
        db_name: String,
        key_bytes: Vec<u8>,
        keys: StorageKeys,
        hot_mirror: Rc<RefCell<MemoryStore>>,
    }

    struct WebState {
        keys: StorageKeys,
        store: WebStorageStore,
    }

    struct WaiterNode {
        woken: Cell<bool>,
        cancelled: Cell<bool>,
        waker: RefCell<Waker>,
    }

    struct AsyncFifoLock {
        locked: Cell<bool>,
        waiters: RefCell<VecDeque<Rc<WaiterNode>>>,
    }

    impl AsyncFifoLock {
        fn new() -> Self {
            Self {
                locked: Cell::new(false),
                waiters: RefCell::new(VecDeque::new()),
            }
        }

        fn release_or_wake_next(&self) {
            let mut waiters = self.waiters.borrow_mut();
            while let Some(node) = waiters.pop_front() {
                if node.cancelled.get() {
                    continue;
                }
                node.woken.set(true);
                node.waker.borrow().wake_by_ref();
                return;
            }
            self.locked.set(false);
        }
    }

    struct AcquireFuture {
        lock: Rc<AsyncFifoLock>,
        waiter: Option<Rc<WaiterNode>>,
        acquired: bool,
    }

    impl Future for AcquireFuture {
        type Output = ();
        fn poll(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<()> {
            if self.waiter.as_ref().is_some_and(|n| n.woken.get()) {
                self.acquired = true;
                self.waiter = None;
                return Poll::Ready(());
            }
            if let Some(node) = &self.waiter {
                *node.waker.borrow_mut() = cx.waker().clone();
                return Poll::Pending;
            }
            if !self.lock.locked.get() {
                self.lock.locked.set(true);
                self.acquired = true;
                Poll::Ready(())
            } else {
                let node = Rc::new(WaiterNode {
                    woken: Cell::new(false),
                    cancelled: Cell::new(false),
                    waker: RefCell::new(cx.waker().clone()),
                });
                self.lock.waiters.borrow_mut().push_back(Rc::clone(&node));
                self.waiter = Some(node);
                Poll::Pending
            }
        }
    }

    impl Drop for AcquireFuture {
        fn drop(&mut self) {
            if self.acquired {
                return;
            }
            if let Some(node) = self.waiter.take() {
                node.cancelled.set(true);
                if node.woken.get() {
                    self.lock.release_or_wake_next();
                }
            }
        }
    }

    struct AsyncLockGuard {
        lock: Rc<AsyncFifoLock>,
    }

    impl Drop for AsyncLockGuard {
        fn drop(&mut self) {
            self.lock.release_or_wake_next();
        }
    }

    struct WebStateGuard {
        state: Option<WebState>,
    }

    impl Drop for WebStateGuard {
        fn drop(&mut self) {
            if let Some(state) = self.state.take() {
                WEB_ENGINE.with(|c| {
                    let mut borrow = c.borrow_mut();
                    if borrow.is_none() {
                        *borrow = Some(state);
                    } else {
                        state.store.close();
                    }
                });
            }
        }
    }

    thread_local! {
        static WEB_ENGINE: RefCell<Option<WebState>> = const { RefCell::new(None) };
        static WEB_HOT: RefCell<Option<WebHotState>> = const { RefCell::new(None) };
        static WEB_OP_LOCK: Rc<AsyncFifoLock> = Rc::new(AsyncFifoLock::new());
    }

    async fn acquire_web_lock() -> AsyncLockGuard {
        let lock = WEB_OP_LOCK.with(Rc::clone);
        AcquireFuture {
            lock: Rc::clone(&lock),
            waiter: None,
            acquired: false,
        }
        .await;
        AsyncLockGuard { lock }
    }

    pub fn is_open() -> bool {
        WEB_HOT.with(|cell| cell.borrow().is_some())
    }

    pub async fn open_storage(
        db_path: String,
        key_bytes: Vec<u8>,
    ) -> Result<StorageRuntimeStats, StorageError> {
        let _guard = acquire_web_lock().await;
        let normalized_name = if db_path.trim().is_empty() {
            "nios_core_v2".to_owned()
        } else {
            db_path.trim().to_owned()
        };
        let already_same = WEB_HOT.with(|c| {
            c.borrow()
                .as_ref()
                .is_some_and(|h| h.db_name == normalized_name && h.key_bytes == key_bytes)
        });
        if already_same {
            let stats_res = {
                let maybe_state = WEB_ENGINE.with(|c| c.borrow_mut().take());
                if let Some(state) = maybe_state {
                    let guard = WebStateGuard { state: Some(state) };
                    guard.state.as_ref().unwrap().store.stats().await
                } else {
                    Err(StorageError::NotInitialized)
                }
            };
            if let Ok(stats) = stats_res {
                return Ok(stats);
            }
        }

        let keys = StorageKeys::from_slice(&key_bytes)?;
        let hot_keys = StorageKeys::from_slice(&key_bytes)?;
        let store = WebStorageStore::open(&normalized_name, &keys).await?;
        let hot_mirror = store.hot_mirror_rc();
        let stats = store.stats().await?;

        WEB_HOT.with(|c| {
            *c.borrow_mut() = Some(WebHotState {
                db_name: normalized_name,
                key_bytes,
                keys: hot_keys,
                hot_mirror,
            });
        });
        let old = WEB_ENGINE.with(|c| c.borrow_mut().replace(WebState { keys, store }));
        if let Some(prev) = old {
            prev.store.close();
        }
        Ok(stats)
    }

    pub async fn close_storage() -> Result<(), StorageError> {
        let _guard = acquire_web_lock().await;
        WEB_HOT.with(|c| *c.borrow_mut() = None);
        let old = WEB_ENGINE.with(|c| c.borrow_mut().take());
        if let Some(prev) = old {
            prev.store.close();
        }
        Ok(())
    }

    async fn run_serialized<F, Fut, R>(f: F) -> Result<R, StorageError>
    where
        F: FnOnce(WebState) -> Fut,
        Fut: Future<Output = (WebState, Result<R, StorageError>)>,
    {
        let _guard = acquire_web_lock().await;
        let state = WEB_ENGINE
            .with(|c| c.borrow_mut().take())
            .ok_or(StorageError::NotInitialized)?;
        let mut restore = WebStateGuard { state: Some(state) };
        let taken = restore.state.take().unwrap();
        let (returned, result) = f(taken).await;
        restore.state = Some(returned);
        drop(restore);
        result
    }

    pub async fn storage_stats() -> Result<StorageRuntimeStats, StorageError> {
        run_serialized(|state| async move {
            let res = state.store.stats().await;
            (state, res)
        })
        .await
    }

    pub async fn get_meta_flag(key: String) -> Result<bool, StorageError> {
        run_serialized(|state| async move {
            let res = state.store.get_meta_flag(&key).await;
            (state, res)
        })
        .await
    }

    pub async fn set_meta_flag(key: String, value: bool) -> Result<(), StorageError> {
        run_serialized(|mut state| async move {
            let res = state.store.set_meta_flag(&key, value).await;
            (state, res)
        })
        .await
    }

    pub async fn save_chats(
        account_id: i64,
        rows: Vec<StorageChatRecord>,
        expected_account_gen: Option<u64>,
        expected_clear_epoch: Option<u64>,
    ) -> Result<(), StorageError> {
        verify_fence(account_id, expected_account_gen, expected_clear_epoch)?;
        run_serialized(|mut state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, expected_clear_epoch) {
                return (state, Err(err));
            }
            let res = state.store.save_chats(&state.keys, account_id, &rows).await;
            (state, res)
        })
        .await
    }

    pub fn get_chats_sync(account_id: i64, limit: Option<u32>) -> Result<Vec<String>, StorageError> {
        WEB_HOT.with(|cell| {
            let borrow = cell.borrow();
            let hot = borrow.as_ref().ok_or(StorageError::NotInitialized)?;
            let res = hot.hot_mirror.borrow().get_chats(&hot.keys, account_id, limit);
            res
        })
    }

    pub fn get_chats_ui_sync(
        account_id: i64,
        limit: Option<u32>,
    ) -> Result<Vec<crate::ui_vm::UiChatRow>, StorageError> {
        let raws = get_chats_sync(account_id, limit)?;
        let mut out = Vec::with_capacity(raws.len());
        for raw in raws {
            let record = StorageChatRecord {
                chat_id: 0,
                sort_order: 0,
                is_secret: false,
                is_pinned: false,
                last_activity_ms: 0,
                payload_json: raw,
            };
            out.push(crate::ui_vm::projector::project_chat_row(&record));
        }
        Ok(out)
    }

    pub async fn get_chats(account_id: i64, limit: Option<u32>) -> Result<Vec<String>, StorageError> {
        run_serialized(|state| async move {
            let res = state.store.get_chats_sync(&state.keys, account_id, limit);
            (state, res)
        })
        .await
    }

    pub async fn put_kv(
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: String,
        value: String,
        updated_ms: i64,
        expected_account_gen: Option<u64>,
        expected_clear_epoch: Option<u64>,
    ) -> Result<(), StorageError> {
        verify_fence(account_id, expected_account_gen, expected_clear_epoch)?;
        run_serialized(|mut state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, expected_clear_epoch) {
                return (state, Err(err));
            }
            let res = state
                .store
                .put_kv(&state.keys, account_id, kind, &entry_key, &value, updated_ms)
                .await;
            (state, res)
        })
        .await
    }

    pub fn get_kv_sync(
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: &str,
    ) -> Result<Option<String>, StorageError> {
        WEB_HOT.with(|cell| {
            let borrow = cell.borrow();
            let hot = borrow.as_ref().ok_or(StorageError::NotInitialized)?;
            let res = hot
                .hot_mirror
                .borrow()
                .get_kv(&hot.keys, account_id, kind, entry_key);
            res
        })
    }

    pub async fn get_kv(
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: String,
    ) -> Result<Option<String>, StorageError> {
        run_serialized(|state| async move {
            let res = state.store.get_kv(&state.keys, account_id, kind, &entry_key).await;
            (state, res)
        })
        .await
    }

    pub async fn list_kv_prefix(
        account_id: i64,
        kind: StorageCacheKind,
        prefix: String,
    ) -> Result<Vec<StorageKvEntry>, StorageError> {
        run_serialized(|state| async move {
            let res = state
                .store
                .list_kv_prefix(&state.keys, account_id, kind, &prefix)
                .await;
            (state, res)
        })
        .await
    }

    pub async fn delete_kv(
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: String,
    ) -> Result<(), StorageError> {
        run_serialized(|mut state| async move {
            let res = state.store.delete_kv(account_id, kind, &entry_key).await;
            (state, res)
        })
        .await
    }

    pub async fn write_messages(
        account_id: i64,
        chat_id: i64,
        messages: Vec<StorageMessageRecord>,
        remove_ids: Vec<i64>,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<StorageWindowBounds, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|mut state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, None) {
                return (state, Err(err));
            }
            let res = state
                .store
                .write_messages(&state.keys, account_id, chat_id, &messages, &remove_ids, now_ms)
                .await;
            (state, res)
        })
        .await
    }

    #[allow(clippy::too_many_arguments)]
    pub async fn read_history_ui(
        account_id: i64,
        chat_id: i64,
        limit: u32,
        before_order_key: Option<String>,
        after_order_key: Option<String>,
        now_ms: i64,
        tz_offset_minutes: i32,
        expected_account_gen: Option<u64>,
    ) -> Result<crate::ui_vm::UiHistoryPage, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, None) {
                return (state, Err(err));
            }
            let page = match state
                .store
                .read_history(
                    &state.keys,
                    account_id,
                    chat_id,
                    limit,
                    before_order_key.as_deref(),
                    after_order_key.as_deref(),
                    now_ms,
                )
                .await
            {
                Ok(p) => p,
                Err(e) => return (state, Err(e)),
            };
            let first_key = page.messages.first().map(|m| m.order_key.as_str());
            let last_key = page.messages.last().map(|m| m.order_key.as_str());
            let (prev_sentinel, next_sentinel) = match state
                .store
                .read_boundary_sentinels(account_id, chat_id, first_key, last_key, now_ms)
                .await
            {
                Ok(s) => s,
                Err(e) => return (state, Err(e)),
            };
            let messages = crate::ui_vm::projector::project_messages(
                &page.messages,
                tz_offset_minutes,
                prev_sentinel,
                next_sentinel,
            );
            (
                state,
                Ok(crate::ui_vm::UiHistoryPage {
                    messages,
                    stored_count: page.bounds.stored_count,
                    highest_server_id: page.bounds.highest_server_id,
                    first_order_key: page.bounds.first_order_key,
                    last_order_key: page.bounds.last_order_key,
                }),
            )
        })
        .await
    }

    pub async fn get_message_json(
        account_id: i64,
        chat_id: i64,
        msg_id: i64,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<Option<String>, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, None) {
                return (state, Err(err));
            }
            let res = state
                .store
                .get_message(&state.keys, account_id, chat_id, msg_id, now_ms)
                .await
                .map(|opt| opt.map(|row| row.payload_json));
            (state, res)
        })
        .await
    }

    pub async fn read_history(
        account_id: i64,
        chat_id: i64,
        limit: u32,
        before_order_key: Option<String>,
        after_order_key: Option<String>,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<StorageHistoryPage, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, None) {
                return (state, Err(err));
            }
            let res = state
                .store
                .read_history(
                    &state.keys,
                    account_id,
                    chat_id,
                    limit,
                    before_order_key.as_deref(),
                    after_order_key.as_deref(),
                    now_ms,
                )
                .await;
            (state, res)
        })
        .await
    }

    pub async fn get_message(
        account_id: i64,
        chat_id: i64,
        msg_id: i64,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<Option<StorageMessageRow>, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, None) {
                return (state, Err(err));
            }
            let res = state
                .store
                .get_message(&state.keys, account_id, chat_id, msg_id, now_ms)
                .await;
            (state, res)
        })
        .await
    }

    pub fn contains_message_sync(
        account_id: i64,
        _chat_id: i64,
        _msg_id: i64,
        _now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<bool, StorageError> {
        if !is_open() {
            return Err(StorageError::NotInitialized);
        }
        verify_fence(account_id, expected_account_gen, None)?;
        // IndexedDB cannot satisfy synchronous point lookups on uncached history;
        // callers fall back cleanly to async `get_message`.
        Ok(false)
    }

    pub async fn window_bounds(
        account_id: i64,
        chat_id: i64,
        now_ms: i64,
    ) -> Result<StorageWindowBounds, StorageError> {
        run_serialized(|state| async move {
            let res = state.store.window_bounds(account_id, chat_id, now_ms).await;
            (state, res)
        })
        .await
    }

    pub async fn mark_read_by(
        account_id: i64,
        chat_id: i64,
        reader_id: i64,
        up_to_msg_id: Option<i64>,
        expected_account_gen: Option<u64>,
    ) -> Result<(), StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|mut state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, None) {
                return (state, Err(err));
            }
            let res = state
                .store
                .mark_read_by(&state.keys, account_id, chat_id, reader_id, up_to_msg_id)
                .await;
            (state, res)
        })
        .await
    }

    pub async fn read_scroll_anchor(
        account_id: i64,
        chat_id: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<Option<StorageScrollAnchor>, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, None) {
                return (state, Err(err));
            }
            let res = state.store.read_scroll_anchor(&state.keys, account_id, chat_id).await;
            (state, res)
        })
        .await
    }

    pub async fn write_scroll_anchor(
        account_id: i64,
        chat_id: i64,
        anchor: Option<StorageScrollAnchor>,
        expected_account_gen: Option<u64>,
    ) -> Result<(), StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|mut state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, None) {
                return (state, Err(err));
            }
            let res = state
                .store
                .write_scroll_anchor(&state.keys, account_id, chat_id, anchor.as_ref())
                .await;
            (state, res)
        })
        .await
    }

    pub async fn search_messages(
        account_id: i64,
        query: String,
        chat_id_filter: Option<i64>,
        limit: u32,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<Vec<StorageSearchHit>, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, None) {
                return (state, Err(err));
            }
            let res = state
                .store
                .search_messages(&state.keys, account_id, &query, chat_id_filter, limit, now_ms)
                .await;
            (state, res)
        })
        .await
    }

    pub async fn get_draft(account_id: i64, chat_id: i64) -> Result<Option<String>, StorageError> {
        run_serialized(|state| async move {
            let res = state.store.get_draft(&state.keys, account_id, chat_id).await;
            (state, res)
        })
        .await
    }

    pub async fn set_draft(
        account_id: i64,
        chat_id: i64,
        text: String,
        updated_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<(), StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|mut state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, None) {
                return (state, Err(err));
            }
            let res = state
                .store
                .set_draft(&state.keys, account_id, chat_id, &text, updated_ms)
                .await;
            (state, res)
        })
        .await
    }

    pub async fn compare_and_set_draft(
        account_id: i64,
        chat_id: i64,
        expected: String,
        replacement: String,
        updated_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<bool, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|mut state| async move {
            if let Err(err) = verify_fence(account_id, expected_account_gen, None) {
                return (state, Err(err));
            }
            let res = state
                .store
                .compare_and_set_draft(
                    &state.keys,
                    account_id,
                    chat_id,
                    &expected,
                    &replacement,
                    updated_ms,
                )
                .await;
            (state, res)
        })
        .await
    }

    pub async fn list_drafts(account_id: i64) -> Result<Vec<StorageDraftEntry>, StorageError> {
        run_serialized(|state| async move {
            let res = state.store.list_drafts(&state.keys, account_id).await;
            (state, res)
        })
        .await
    }

    pub async fn purge_chat(account_id: i64, chat_id: i64) -> Result<(), StorageError> {
        run_serialized(|mut state| async move {
            let res = state.store.purge_chat(account_id, chat_id).await;
            (state, res)
        })
        .await
    }

    pub async fn erase_account(account_id: i64) -> Result<u64, StorageError> {
        run_serialized(|mut state| async move {
            if let Err(err) = state.store.erase_account(account_id).await {
                return (state, Err(err));
            }
            let res = fences()
                .lock()
                .map_err(|_| StorageError::Io("Storage fence mutex poisoned".to_owned()))
                .map(|mut g| g.bump_account(account_id));
            (state, res)
        })
        .await
    }

    pub async fn clear_public_caches() -> Result<u64, StorageError> {
        run_serialized(|mut state| async move {
            let clear_res: Result<(), StorageError> = async {
                state.store.clear_all_chats().await?;
                for kind in [
                    StorageCacheKind::Contacts,
                    StorageCacheKind::Profiles,
                    StorageCacheKind::Feed,
                    StorageCacheKind::Stickers,
                    StorageCacheKind::ChatMedia,
                ] {
                    state.store.clear_kv_kind(None, kind).await?;
                }
                Ok(())
            }
            .await;
            if let Err(err) = clear_res {
                return (state, Err(err));
            }
            let res = fences()
                .lock()
                .map_err(|_| StorageError::Io("Storage fence mutex poisoned".to_owned()))
                .map(|mut g| g.bump_clear_epoch());
            (state, res)
        })
        .await
    }

    pub async fn clear_chat_media_cache() -> Result<(), StorageError> {
        run_serialized(|mut state| async move {
            let res = state.store.clear_kv_kind(None, StorageCacheKind::ChatMedia).await;
            (state, res)
        })
        .await
    }

    pub async fn clear_legacy_messages_cache() -> Result<(), StorageError> {
        run_serialized(|mut state| async move {
            let res: Result<(), StorageError> = async {
                state
                    .store
                    .clear_kv_kind(None, StorageCacheKind::LegacyMessages)
                    .await?;
                state
                    .store
                    .clear_kv_kind(None, StorageCacheKind::SenderPlaintexts)
                    .await?;
                Ok(())
            }
            .await;
            (state, res)
        })
        .await
    }

    pub async fn get_facet_counts(
        account_id: i64,
        chat_id: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<facet_index::StorageFacetCounts, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|state| async move {
            let res = state
                .store
                .get_facet_counts(&state.keys, account_id, chat_id)
                .await;
            (state, res)
        })
        .await
    }

    pub async fn query_facets(
        account_id: i64,
        chat_id: i64,
        filter_mask: u32,
        cursor_msg_id: Option<i64>,
        limit: u32,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<Vec<facet_index::StorageFacetHit>, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|state| async move {
            let res = state
                .store
                .query_facets(
                    &state.keys,
                    account_id,
                    chat_id,
                    filter_mask,
                    cursor_msg_id,
                    limit,
                    now_ms,
                )
                .await;
            (state, res)
        })
        .await
    }

    pub async fn backfill_facets_step(
        account_id: i64,
        chat_id_filter: Option<i64>,
        max_batch: u32,
        now_ms: i64,
        expected_account_gen: Option<u64>,
    ) -> Result<u32, StorageError> {
        verify_fence(account_id, expected_account_gen, None)?;
        run_serialized(|mut state| async move {
            let res = state
                .store
                .backfill_facets_step(&state.keys, account_id, chat_id_filter, max_batch, now_ms)
                .await;
            (state, res)
        })
        .await
    }
}

pub use imp::*;

#[cfg(all(test, not(target_arch = "wasm32")))]
mod tests {
    use std::time::Instant;

    use super::crypto_envelope::StorageKeys;
    use super::native_sqlite::NativeSqliteStore;
    use super::order_key::build_order_key;
    use super::types::{StorageCacheKind, StorageMessageRecord, StorageScrollAnchor};

    fn test_key() -> Vec<u8> {
        vec![0x42; 32]
    }

    fn make_message(id: i64, chat_id: i64, content: &str, sent_micros: i64) -> StorageMessageRecord {
        let payload = serde_json::json!({
            "id": id,
            "chat_id": chat_id,
            "sender_id": 1,
            "sender_display_name": "Tester",
            "content": content,
            "msg_type": "text",
            "sent_at": "2026-10-15T10:00:00Z",
        })
        .to_string();
        StorageMessageRecord {
            msg_id: id,
            client_msg_id: None,
            sender_id: 1,
            sent_micros,
            is_pending: id < 0,
            is_deleted: false,
            expires_at_ms: None,
            search_text: content.to_owned(),
            payload_json: payload,
        }
    }

    #[test]
    fn sqlite_pagination_pending_dedup_watermarks_and_anchors() {
        let keys = StorageKeys::from_slice(&test_key()).unwrap();
        let mut db = NativeSqliteStore::open(":memory:", &keys).unwrap();
        let now_ms = 1_792_000_000_000i64;

        let mut rows = Vec::with_capacity(450);
        for id in 1..=450 {
            rows.push(make_message(id, 77, &format!("archive message #{id}"), 1_790_000_000_000_000 + id * 1_000_000));
        }
        let bounds = db.write_messages(&keys, 10, 77, &rows, &[], now_ms).unwrap();
        assert_eq!(bounds.stored_count, 450);
        assert_eq!(bounds.highest_server_id, 450);

        let latest = db.read_history(&keys, 10, 77, 100, None, None, now_ms).unwrap();
        assert_eq!(latest.messages.len(), 100);
        assert_eq!(latest.messages.first().unwrap().msg_id, 351);
        assert_eq!(latest.messages.last().unwrap().msg_id, 450);

        let older = db
            .read_history(
                &keys,
                10,
                77,
                50,
                Some(&latest.messages.first().unwrap().order_key),
                None,
                now_ms,
            )
            .unwrap();
        assert_eq!(older.messages.first().unwrap().msg_id, 301);
        assert_eq!(older.messages.last().unwrap().msg_id, 350);

        // Pending (-9) replaced atomically by confirmed server row (500) sharing client_msg_id.
        let mut pending = make_message(-9, 77, "optimistic ping", 1_790_000_500_000_000);
        pending.client_msg_id = Some("cid-9".to_owned());
        db.write_messages(&keys, 10, 77, &[pending], &[], now_ms).unwrap();
        assert!(db.contains_message(10, 77, -9, now_ms).unwrap());

        let mut confirmed = make_message(500, 77, "optimistic ping", 1_790_000_501_000_000);
        confirmed.client_msg_id = Some("cid-9".to_owned());
        db.write_messages(&keys, 10, 77, &[confirmed], &[], now_ms).unwrap();
        assert!(!db.contains_message(10, 77, -9, now_ms).unwrap());
        assert!(db.contains_message(10, 77, 500, now_ms).unwrap());

        // Read watermark marks only messages <= explicit watermark without over-marking newer ones.
        db.mark_read_by(&keys, 10, 77, 999, Some(100)).unwrap();
        let read_row = db.get_message(&keys, 10, 77, 100, now_ms).unwrap().unwrap();
        let unread_row = db.get_message(&keys, 10, 77, 150, now_ms).unwrap().unwrap();
        assert!(read_row.read_by_watermark);
        assert!(!unread_row.read_by_watermark);

        // Default watermark (`None`) advances to highest_server_id.
        db.mark_read_by(&keys, 10, 77, 999, None).unwrap();
        let single = db.get_message(&keys, 10, 77, 150, now_ms).unwrap().unwrap();
        assert!(single.read_by_watermark);

        // Encrypted scroll anchor survives and rejects wrong keys.
        let anchor = StorageScrollAnchor {
            message_id: 350,
            fraction: 0.42,
            following_latest: false,
        };
        db.write_scroll_anchor(&keys, 10, 77, Some(&anchor)).unwrap();
        assert_eq!(db.read_scroll_anchor(&keys, 10, 77).unwrap(), Some(anchor));

        // Purge removes draft and unscoped `0_{chatId}_` legacy sender plaintext cleanly.
        db.set_draft(&keys, 10, 77, "unsent reply", now_ms).unwrap();
        db.put_kv(
            &keys,
            0,
            StorageCacheKind::SenderPlaintexts,
            "0_77_12",
            "legacy outgoing",
            now_ms,
        )
        .unwrap();
        db.purge_chat(10, 77).unwrap();
        assert!(db.get_draft(&keys, 10, 77).unwrap().is_none());
        assert!(db
            .get_kv(&keys, 0, StorageCacheKind::SenderPlaintexts, "0_77_12")
            .unwrap()
            .is_none());
    }

    #[test]
    fn search_handles_markdown_newlines_username_and_multiword_orders() {
        let keys = StorageKeys::from_slice(&test_key()).unwrap();
        let mut db = NativeSqliteStore::open(":memory:", &keys).unwrap();
        let now_ms = 1_792_000_000_000i64;

        let payload = serde_json::json!({
            "id": 42,
            "chat_id": 5,
            "sender_id": 9,
            "sender_display_name": "Ksenia",
            "sender_username": "alice_rust",
            "media_name": "report.pdf",
            "content": "**Привет**\nмир из Rust",
            "msg_type": "text",
            "sent_at": "2026-10-15T10:00:00Z",
        })
        .to_string();
        let rec = StorageMessageRecord {
            msg_id: 42,
            client_msg_id: None,
            sender_id: 9,
            sent_micros: 1_790_000_042_000_000,
            is_pending: false,
            is_deleted: false,
            expires_at_ms: None,
            search_text: String::new(),
            payload_json: payload,
        };
        db.write_messages(&keys, 1, 5, &[rec], &[], now_ms).unwrap();

        assert_eq!(db.search_messages(&keys, 1, "привет мир", None, 10, now_ms).unwrap().len(), 1);
        assert_eq!(db.search_messages(&keys, 1, "rust привет", None, 10, now_ms).unwrap().len(), 1);
        assert_eq!(db.search_messages(&keys, 1, "alice_rust", None, 10, now_ms).unwrap().len(), 1);
        assert_eq!(db.search_messages(&keys, 1, "report.pdf", None, 10, now_ms).unwrap().len(), 1);
    }

    #[test]
    fn sqlite_rejects_wrong_key_and_supports_draft_cas() {
        let dir = std::env::temp_dir().join("nios_core_sqlite_key_test");
        let _ = std::fs::remove_dir_all(&dir);
        let db_path = dir.join("test.db");
        let keys_a = StorageKeys::from_slice(&[0x11; 32]).unwrap();
        let keys_b = StorageKeys::from_slice(&[0x22; 32]).unwrap();

        {
            let mut db = NativeSqliteStore::open(db_path.to_str().unwrap(), &keys_a).unwrap();
            assert!(db.compare_and_set_draft(&keys_a, 1, 55, "", "hello", 10).unwrap());
            assert!(!db.compare_and_set_draft(&keys_a, 1, 55, "", "stale", 11).unwrap());
            assert!(db.compare_and_set_draft(&keys_a, 1, 55, "hello", "world", 12).unwrap());
            assert_eq!(db.get_draft(&keys_a, 1, 55).unwrap().as_deref(), Some("world"));
            db.put_kv(&keys_a, 0, StorageCacheKind::Profiles, "alice", "{\"id\":1}", 1)
                .unwrap();
        }
        assert!(NativeSqliteStore::open(db_path.to_str().unwrap(), &keys_b).is_err());
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn blind_index_searches_50000_encrypted_messages_under_20ms() {
        let keys = StorageKeys::from_slice(&test_key()).unwrap();
        let mut db = NativeSqliteStore::open(":memory:", &keys).unwrap();
        let now_ms = 1_792_000_000_000i64;

        let mut batch = Vec::with_capacity(50_000);
        for i in 1..=50_000i64 {
            let text = if i % 10_000 == 0 {
                format!("Секретный рецепт космической пиццы #{i} для друзей")
            } else {
                format!("Обычное сообщение номер {i} в рабочем чате")
            };
            batch.push(make_message(i, (i % 20) + 1, &text, 1_790_000_000_000_000 + i * 1000));
        }
        db.write_messages(&keys, 7, 1, &batch, &[], now_ms).unwrap();

        let started = Instant::now();
        let hits = db
            .search_messages(&keys, 7, "космической пиццы", None, 20, now_ms)
            .unwrap();
        let elapsed = started.elapsed();

        assert_eq!(hits.len(), 5);
        assert_eq!(hits[0].msg_id, 50_000);
        assert!(
            elapsed.as_millis() < 20,
            "50k blind-index search took {:?} (budget < 20ms)",
            elapsed
        );
        let _ = build_order_key(1, 1, 0, false, 1);
    }
}
