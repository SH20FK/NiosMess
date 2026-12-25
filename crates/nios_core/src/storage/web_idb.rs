use std::cell::RefCell;
use std::collections::{HashMap, HashSet};
use std::rc::Rc;

use js_sys::{Object, Reflect, Uint8Array};
use rexie::{Direction, Index, KeyRange, ObjectStore, Rexie, Store, TransactionMode};
use wasm_bindgen::{JsCast, JsValue};

use super::crypto_envelope::{
    format_aad, StorageKeys, STORAGE_KEY_CHECK_AAD, STORAGE_KEY_CHECK_PLAINTEXT,
};
use super::fact_extractor::{extract_facts, FACET_HAS_AMOUNT, FACET_HAS_DATE, FACET_HAS_LINK};
use super::facet_index::{
    deserialize_bitmap, fact_kind_for_mask, msg_id_to_u32, serialize_bitmap, ALL_FACETS,
    StorageFacetCounts, StorageFacetHit,
};
use super::memory_store::{encode_anchor_json, parse_anchor_json, MemoryStore};
use super::order_key::{build_order_key, encode_signed_number, resolve_client_id};
use super::search_index::{
    extract_index_hashes, extract_query_hashes, extract_searchable_fields,
    extract_stem_query_hashes, verified_query_match, verified_stem_match,
};
use roaring::RoaringBitmap;
use super::types::{
    StorageCacheKind, StorageChatRecord, StorageDraftEntry, StorageHistoryPage, StorageKvEntry,
    StorageMessageRecord, StorageMessageRow, StorageRuntimeStats, StorageScrollAnchor,
    StorageSearchHit, StorageWindowBounds,
};
use super::StorageError;

pub const WEB_SCHEMA_VERSION: u32 = 3;

const STORE_META: &str = "meta";
const STORE_CHATS: &str = "chats";
const STORE_MESSAGES: &str = "messages";
const STORE_SEARCH_TOKENS: &str = "search_tokens";
const STORE_CHAT_STATE: &str = "chat_state";
const STORE_DRAFTS: &str = "drafts";
const STORE_CACHE_KV: &str = "cache_kv";
const STORE_MESSAGE_FACETS: &str = "message_facets";
const STORE_MESSAGE_FACT_ROWS: &str = "message_fact_rows";

const IDX_BY_ACCOUNT: &str = "by_account";
const IDX_BY_MSG: &str = "by_msg";
const IDX_BY_CLIENT: &str = "by_client";

enum WebBackend {
    IndexedDb(Rexie),
    Memory(MemoryStore),
}

pub struct WebStorageStore {
    backend: WebBackend,
    db_name: String,
    /// Shared synchronous mirror for cold-start caches (`chats`, `cache_kv`).
    hot_mirror: Rc<RefCell<MemoryStore>>,
    /// RAM-only plaintext mirror of projected `UiChatRow`s (eliminates 2 of 3
    /// AES passes on Web cold start). Cleared on close, clear, and erase.
    ui_chats_mirror: Rc<RefCell<HashMap<i64, Vec<crate::ui_vm::UiChatRow>>>>,
}

impl WebStorageStore {
    pub async fn open(db_name: &str, keys: &StorageKeys) -> Result<Self, StorageError> {
        let name = if db_name.trim().is_empty() {
            "nios_core_v2"
        } else {
            db_name.trim()
        };

        let idb_result = Rexie::builder(name)
            .version(WEB_SCHEMA_VERSION)
            .add_object_store(ObjectStore::new(STORE_META).key_path("k"))
            .add_object_store(
                ObjectStore::new(STORE_CHATS)
                    .key_path("k")
                    .add_index(Index::new(IDX_BY_ACCOUNT, "acc")),
            )
            .add_object_store(
                ObjectStore::new(STORE_MESSAGES)
                    .key_path("k")
                    .add_index(Index::new(IDX_BY_ACCOUNT, "acc"))
                    .add_index(Index::new(IDX_BY_MSG, "msg_key"))
                    .add_index(Index::new(IDX_BY_CLIENT, "client_key")),
            )
            .add_object_store(
                ObjectStore::new(STORE_SEARCH_TOKENS)
                    .key_path("k")
                    .add_index(Index::new(IDX_BY_ACCOUNT, "acc"))
                    .add_index(Index::new(IDX_BY_MSG, "msg_key")),
            )
            .add_object_store(
                ObjectStore::new(STORE_CHAT_STATE)
                    .key_path("k")
                    .add_index(Index::new(IDX_BY_ACCOUNT, "acc")),
            )
            .add_object_store(
                ObjectStore::new(STORE_DRAFTS)
                    .key_path("k")
                    .add_index(Index::new(IDX_BY_ACCOUNT, "acc")),
            )
            .add_object_store(
                ObjectStore::new(STORE_CACHE_KV)
                    .key_path("k")
                    .add_index(Index::new(IDX_BY_ACCOUNT, "acc")),
            )
            .add_object_store(
                ObjectStore::new(STORE_MESSAGE_FACETS)
                    .key_path("k")
                    .add_index(Index::new(IDX_BY_ACCOUNT, "acc")),
            )
            .add_object_store(
                ObjectStore::new(STORE_MESSAGE_FACT_ROWS)
                    .key_path("k")
                    .add_index(Index::new(IDX_BY_ACCOUNT, "acc"))
                    .add_index(Index::new(IDX_BY_MSG, "msg_key")),
            )
            .build()
            .await;

        let shared_mirror = Rc::new(RefCell::new(MemoryStore::new()));
        let ui_chats_mirror = Rc::new(RefCell::new(HashMap::new()));
        let mut store = match idb_result {
            Ok(rexie) => Self {
                backend: WebBackend::IndexedDb(rexie),
                db_name: name.to_owned(),
                hot_mirror: shared_mirror,
                ui_chats_mirror,
            },
            Err(_) => {
                // Incognito or sandboxed contexts may block IndexedDB; keep encrypted memory fallback.
                Self {
                    backend: WebBackend::Memory(MemoryStore::new()),
                    db_name: name.to_owned(),
                    hot_mirror: shared_mirror,
                    ui_chats_mirror,
                }
            }
        };

        store.verify_or_initialize_meta(keys).await?;
        store.warm_hot_mirror(keys).await?;
        Ok(store)
    }

    pub fn close(self) {
        self.ui_chats_mirror.borrow_mut().clear();
        if let WebBackend::IndexedDb(rexie) = self.backend {
            rexie.close();
        }
    }

    async fn verify_or_initialize_meta(&mut self, keys: &StorageKeys) -> Result<(), StorageError> {
        match &mut self.backend {
            WebBackend::Memory(mem) => {
                if let Some(blob) = mem.get_meta_raw("key_check") {
                    let plain = keys.open(blob, STORAGE_KEY_CHECK_AAD.as_bytes())?;
                    if plain.as_slice() != STORAGE_KEY_CHECK_PLAINTEXT {
                        return Err(StorageError::AuthenticationFailed(
                            "Storage key check payload mismatch".to_owned(),
                        ));
                    }
                } else {
                    let sealed = keys.seal(
                        STORAGE_KEY_CHECK_PLAINTEXT,
                        STORAGE_KEY_CHECK_AAD.as_bytes(),
                    )?;
                    mem.set_meta_raw("key_check".to_owned(), sealed);
                }
                Ok(())
            }
            WebBackend::IndexedDb(rexie) => {
                let tx = rexie
                    .transaction(&[STORE_META], TransactionMode::ReadWrite)
                    .map_err(map_rexie)?;
                let store = tx.store(STORE_META).map_err(map_rexie)?;
                if let Some(existing) = store.get(JsValue::from_str("key_check")).await.map_err(map_rexie)? {
                    let blob = get_bytes(&existing, "v")?;
                    let plain = keys.open(&blob, STORAGE_KEY_CHECK_AAD.as_bytes())?;
                    if plain.as_slice() != STORAGE_KEY_CHECK_PLAINTEXT {
                        return Err(StorageError::AuthenticationFailed(
                            "Storage key check payload mismatch".to_owned(),
                        ));
                    }
                    tx.done().await.map_err(map_rexie)?;
                    return Ok(());
                }

                let sealed = keys.seal(
                    STORAGE_KEY_CHECK_PLAINTEXT,
                    STORAGE_KEY_CHECK_AAD.as_bytes(),
                )?;
                let obj = js_obj(&[("k", JsValue::from_str("key_check")), ("v", bytes_to_js(&sealed))]);
                store.put(&obj, None).await.map_err(map_rexie)?;
                tx.commit().await.map_err(map_rexie)?;
                Ok(())
            }
        }
    }

    async fn warm_hot_mirror(&mut self, keys: &StorageKeys) -> Result<(), StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            return Ok(());
        };
        let tx = rexie
            .transaction(&[STORE_CHATS, STORE_CACHE_KV], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let chat_rows = tx
            .store(STORE_CHATS)
            .map_err(map_rexie)?
            .get_all(None, None)
            .await
            .map_err(map_rexie)?;
        let mut chats_by_acc: HashMap<i64, Vec<StorageChatRecord>> = HashMap::new();
        for item in chat_rows {
            let acc = get_str(&item, "acc")?.parse::<i64>().unwrap_or(0);
            let chat_id = get_f64(&item, "chat_id")? as i64;
            let sort_order = get_f64(&item, "sort_order")? as i64;
            let is_secret = get_bool(&item, "is_secret");
            let is_pinned = get_bool(&item, "is_pinned");
            let last_activity_ms = get_f64(&item, "last_activity_ms").unwrap_or(0.0) as i64;
            let blob = get_bytes(&item, "payload_blob")?;
            let aad = format_aad("chats", acc, &chat_id.to_string());
            let plain = keys.open(&blob, &aad)?;
            let payload_json = String::from_utf8(plain)
                .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 chat: {e}")))?;
            chats_by_acc.entry(acc).or_default().push(StorageChatRecord {
                chat_id,
                sort_order,
                is_secret,
                is_pinned,
                last_activity_ms,
                payload_json,
            });
        }
        for (acc, rows) in chats_by_acc {
            self.hot_mirror.borrow_mut().save_chats(keys, acc, &rows)?;
            let mut ui_rows: Vec<crate::ui_vm::UiChatRow> = rows
                .iter()
                .map(crate::ui_vm::projector::project_chat_row)
                .collect();
            let mut sorted_pairs: Vec<(i64, i64, usize)> = rows
                .iter()
                .enumerate()
                .map(|(i, r)| (r.sort_order, r.chat_id, i))
                .collect();
            sorted_pairs.sort_by_key(|t| (t.0, t.1));
            let ordered_ui = sorted_pairs
                .into_iter()
                .map(|(_, _, idx)| ui_rows[idx].clone())
                .collect();
            ui_rows.clear();
            self.ui_chats_mirror.borrow_mut().insert(acc, ordered_ui);
        }

        let kv_rows = tx
            .store(STORE_CACHE_KV)
            .map_err(map_rexie)?
            .get_all(None, None)
            .await
            .map_err(map_rexie)?;
        for item in kv_rows {
            let acc = get_str(&item, "acc")?.parse::<i64>().unwrap_or(0);
            let kind_str = get_str(&item, "kind")?;
            let Some(kind) = parse_cache_kind(&kind_str) else {
                continue;
            };
            // Sync hot mirror is used by cold-start synchronous getters (`CacheService`, `ChatMediaCache`).
            if matches!(
                kind,
                StorageCacheKind::LegacyMessages | StorageCacheKind::SenderPlaintexts
            ) {
                continue;
            }
            let entry_key = get_str(&item, "entry_key")?;
            let updated_ms = get_f64(&item, "updated_ms").unwrap_or(0.0) as i64;
            let blob = get_bytes(&item, "payload_blob")?;
            let aad = format_aad(kind.as_str(), acc, &entry_key);
            let plain = keys.open(&blob, &aad)?;
            let value = String::from_utf8(plain)
                .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 KV: {e}")))?;
            self.hot_mirror
                .borrow_mut()
                .put_kv(keys, acc, kind, &entry_key, &value, updated_ms)?;
        }
        tx.done().await.map_err(map_rexie)?;
        Ok(())
    }

    pub fn hot_mirror_rc(&self) -> Rc<RefCell<MemoryStore>> {
        Rc::clone(&self.hot_mirror)
    }

    pub fn ui_chats_mirror_rc(&self) -> Rc<RefCell<HashMap<i64, Vec<crate::ui_vm::UiChatRow>>>> {
        Rc::clone(&self.ui_chats_mirror)
    }

    pub async fn get_meta_flag(&self, key: &str) -> Result<bool, StorageError> {
        match &self.backend {
            WebBackend::Memory(mem) => Ok(mem.get_meta_raw(key).is_some_and(|v| v.first() == Some(&1))),
            WebBackend::IndexedDb(rexie) => {
                let tx = rexie
                    .transaction(&[STORE_META], TransactionMode::ReadOnly)
                    .map_err(map_rexie)?;
                let item = tx
                    .store(STORE_META)
                    .map_err(map_rexie)?
                    .get(JsValue::from_str(key))
                    .await
                    .map_err(map_rexie)?;
                tx.done().await.map_err(map_rexie)?;
                match item {
                    None => Ok(false),
                    Some(v) => Ok(get_bytes(&v, "v").is_ok_and(|b| b.first() == Some(&1))),
                }
            }
        }
    }

    pub async fn set_meta_flag(&mut self, key: &str, value: bool) -> Result<(), StorageError> {
        let byte = if value { vec![1u8] } else { vec![0u8] };
        match &mut self.backend {
            WebBackend::Memory(mem) => {
                mem.set_meta_raw(key.to_owned(), byte);
                Ok(())
            }
            WebBackend::IndexedDb(rexie) => {
                let tx = rexie
                    .transaction(&[STORE_META], TransactionMode::ReadWrite)
                    .map_err(map_rexie)?;
                let obj = js_obj(&[("k", JsValue::from_str(key)), ("v", bytes_to_js(&byte))]);
                tx.store(STORE_META)
                    .map_err(map_rexie)?
                    .put(&obj, None)
                    .await
                    .map_err(map_rexie)?;
                tx.commit().await.map_err(map_rexie)?;
                Ok(())
            }
        }
    }

    pub async fn stats(&self) -> Result<StorageRuntimeStats, StorageError> {
        let hive_migrated_v1 = self.get_meta_flag("hive_migrated_v1").await?;
        match &self.backend {
            WebBackend::Memory(mem) => {
                let (message_count, chat_count, search_token_count) = mem.counts();
                Ok(StorageRuntimeStats {
                    backend: "web-memory".to_owned(),
                    schema_version: WEB_SCHEMA_VERSION,
                    db_path: self.db_name.clone(),
                    message_count,
                    chat_count,
                    search_token_count,
                    hive_migrated_v1,
                })
            }
            WebBackend::IndexedDb(rexie) => {
                let tx = rexie
                    .transaction(
                        &[STORE_MESSAGES, STORE_CHATS, STORE_SEARCH_TOKENS],
                        TransactionMode::ReadOnly,
                    )
                    .map_err(map_rexie)?;
                let message_count = tx
                    .store(STORE_MESSAGES)
                    .map_err(map_rexie)?
                    .count(None)
                    .await
                    .map_err(map_rexie)? as i64;
                let chat_count = tx
                    .store(STORE_CHATS)
                    .map_err(map_rexie)?
                    .count(None)
                    .await
                    .map_err(map_rexie)? as i64;
                let search_token_count = tx
                    .store(STORE_SEARCH_TOKENS)
                    .map_err(map_rexie)?
                    .count(None)
                    .await
                    .map_err(map_rexie)? as i64;
                tx.done().await.map_err(map_rexie)?;
                Ok(StorageRuntimeStats {
                    backend: "web-indexeddb".to_owned(),
                    schema_version: WEB_SCHEMA_VERSION,
                    db_path: self.db_name.clone(),
                    message_count,
                    chat_count,
                    search_token_count,
                    hive_migrated_v1,
                })
            }
        }
    }

    pub async fn save_chats(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        rows: &[StorageChatRecord],
    ) -> Result<(), StorageError> {
        if let WebBackend::IndexedDb(rexie) = &self.backend {
            let tx = rexie
                .transaction(&[STORE_CHATS], TransactionMode::ReadWrite)
                .map_err(map_rexie)?;
            let store = tx.store(STORE_CHATS).map_err(map_rexie)?;
            let existing = store
                .index(IDX_BY_ACCOUNT)
                .map_err(map_rexie)?
                .get_all_keys(Some(KeyRange::only(&JsValue::from_str(&account_id.to_string())).map_err(map_idb)?), None)
                .await
                .map_err(map_rexie)?;
            for k in existing {
                store.delete(k).await.map_err(map_rexie)?;
            }
            for row in rows {
                let aad = format_aad("chats", account_id, &row.chat_id.to_string());
                let blob = keys.seal(row.payload_json.as_bytes(), &aad)?;
                let key = format!("{account_id}:{}:{}", encode_signed_number(row.sort_order), row.chat_id);
                let obj = js_obj(&[
                    ("k", JsValue::from_str(&key)),
                    ("acc", JsValue::from_str(&account_id.to_string())),
                    ("chat_id", JsValue::from_f64(row.chat_id as f64)),
                    ("sort_order", JsValue::from_f64(row.sort_order as f64)),
                    ("is_secret", JsValue::from_bool(row.is_secret)),
                    ("is_pinned", JsValue::from_bool(row.is_pinned)),
                    ("last_activity_ms", JsValue::from_f64(row.last_activity_ms as f64)),
                    ("payload_blob", bytes_to_js(&blob)),
                ]);
                store.put(&obj, None).await.map_err(map_rexie)?;
            }
            tx.commit().await.map_err(map_rexie)?;
        } else if let WebBackend::Memory(mem) = &mut self.backend {
            mem.save_chats(keys, account_id, rows)?;
        }
        self.hot_mirror.borrow_mut().save_chats(keys, account_id, rows)?;
        let mut sorted: Vec<&StorageChatRecord> = rows.iter().collect();
        sorted.sort_by_key(|r| (r.sort_order, r.chat_id));
        let ordered_ui: Vec<crate::ui_vm::UiChatRow> = sorted
            .into_iter()
            .map(crate::ui_vm::projector::project_chat_row)
            .collect();
        self.ui_chats_mirror
            .borrow_mut()
            .insert(account_id, ordered_ui);
        Ok(())
    }

    pub fn get_chats_sync(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        limit: Option<u32>,
    ) -> Result<Vec<String>, StorageError> {
        self.hot_mirror.borrow().get_chats(keys, account_id, limit)
    }

    pub async fn put_kv(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: &str,
        value: &str,
        updated_ms: i64,
    ) -> Result<(), StorageError> {
        if let WebBackend::IndexedDb(rexie) = &self.backend {
            let aad = format_aad(kind.as_str(), account_id, entry_key);
            let blob = keys.seal(value.as_bytes(), &aad)?;
            let k = format!("{account_id}:{}:{entry_key}", kind.as_str());
            let tx = rexie
                .transaction(&[STORE_CACHE_KV], TransactionMode::ReadWrite)
                .map_err(map_rexie)?;
            let obj = js_obj(&[
                ("k", JsValue::from_str(&k)),
                ("acc", JsValue::from_str(&account_id.to_string())),
                ("kind", JsValue::from_str(kind.as_str())),
                ("entry_key", JsValue::from_str(entry_key)),
                ("updated_ms", JsValue::from_f64(updated_ms as f64)),
                ("payload_blob", bytes_to_js(&blob)),
            ]);
            tx.store(STORE_CACHE_KV)
                .map_err(map_rexie)?
                .put(&obj, None)
                .await
                .map_err(map_rexie)?;
            tx.commit().await.map_err(map_rexie)?;
        } else if let WebBackend::Memory(mem) = &mut self.backend {
            mem.put_kv(keys, account_id, kind, entry_key, value, updated_ms)?;
        }
        self.hot_mirror
            .borrow_mut()
            .put_kv(keys, account_id, kind, entry_key, value, updated_ms)?;
        Ok(())
    }

    pub async fn get_kv(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: &str,
    ) -> Result<Option<String>, StorageError> {
        if let Ok(Some(cached)) = self.hot_mirror.borrow().get_kv(keys, account_id, kind, entry_key) {
            return Ok(Some(cached));
        }
        match &self.backend {
            WebBackend::Memory(mem) => mem.get_kv(keys, account_id, kind, entry_key),
            WebBackend::IndexedDb(rexie) => {
                let k = format!("{account_id}:{}:{entry_key}", kind.as_str());
                let tx = rexie
                    .transaction(&[STORE_CACHE_KV], TransactionMode::ReadOnly)
                    .map_err(map_rexie)?;
                let item = tx
                    .store(STORE_CACHE_KV)
                    .map_err(map_rexie)?
                    .get(JsValue::from_str(&k))
                    .await
                    .map_err(map_rexie)?;
                tx.done().await.map_err(map_rexie)?;
                let Some(obj) = item else {
                    return Ok(None);
                };
                let blob = get_bytes(&obj, "payload_blob")?;
                let aad = format_aad(kind.as_str(), account_id, entry_key);
                let plain = keys.open(&blob, &aad)?;
                let text = String::from_utf8(plain)
                    .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 KV: {e}")))?;
                Ok(Some(text))
            }
        }
    }

    pub async fn list_kv_prefix(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        kind: StorageCacheKind,
        prefix: &str,
    ) -> Result<Vec<StorageKvEntry>, StorageError> {
        match &self.backend {
            WebBackend::Memory(mem) => mem.list_kv_prefix(keys, account_id, kind, prefix),
            WebBackend::IndexedDb(rexie) => {
                let lower = format!("{account_id}:{}:{prefix}", kind.as_str());
                let upper = format!("{account_id}:{}:{prefix}\u{ffff}", kind.as_str());
                let range = KeyRange::bound(
                    &JsValue::from_str(&lower),
                    &JsValue::from_str(&upper),
                    Some(false),
                    Some(true),
                )
                .map_err(map_idb)?;
                let tx = rexie
                    .transaction(&[STORE_CACHE_KV], TransactionMode::ReadOnly)
                    .map_err(map_rexie)?;
                let items = tx
                    .store(STORE_CACHE_KV)
                    .map_err(map_rexie)?
                    .get_all(Some(range), None)
                    .await
                    .map_err(map_rexie)?;
                tx.done().await.map_err(map_rexie)?;
                let mut out = Vec::with_capacity(items.len());
                for item in items {
                    let entry_key = get_str(&item, "entry_key")?;
                    let updated_ms = get_f64(&item, "updated_ms").unwrap_or(0.0) as i64;
                    let blob = get_bytes(&item, "payload_blob")?;
                    let aad = format_aad(kind.as_str(), account_id, &entry_key);
                    let plain = keys.open(&blob, &aad)?;
                    let value = String::from_utf8(plain).map_err(|e| {
                        StorageError::InvalidInput(format!("Invalid UTF-8 KV: {e}"))
                    })?;
                    out.push(StorageKvEntry {
                        entry_key,
                        value,
                        updated_ms,
                    });
                }
                Ok(out)
            }
        }
    }

    pub async fn delete_kv(
        &mut self,
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: &str,
    ) -> Result<(), StorageError> {
        if let WebBackend::IndexedDb(rexie) = &self.backend {
            let k = format!("{account_id}:{}:{entry_key}", kind.as_str());
            let tx = rexie
                .transaction(&[STORE_CACHE_KV], TransactionMode::ReadWrite)
                .map_err(map_rexie)?;
            tx.store(STORE_CACHE_KV)
                .map_err(map_rexie)?
                .delete(JsValue::from_str(&k))
                .await
                .map_err(map_rexie)?;
            tx.commit().await.map_err(map_rexie)?;
        } else if let WebBackend::Memory(mem) = &mut self.backend {
            mem.delete_kv(account_id, kind, entry_key);
        }
        self.hot_mirror.borrow_mut().delete_kv(account_id, kind, entry_key);
        Ok(())
    }

    pub async fn delete_kv_prefix(
        &mut self,
        account_id: i64,
        kind: StorageCacheKind,
        prefix: &str,
    ) -> Result<(), StorageError> {
        if let WebBackend::IndexedDb(rexie) = &self.backend {
            let lower = format!("{account_id}:{}:{prefix}", kind.as_str());
            let upper = format!("{account_id}:{}:{prefix}\u{ffff}", kind.as_str());
            let range = KeyRange::bound(
                &JsValue::from_str(&lower),
                &JsValue::from_str(&upper),
                Some(false),
                Some(true),
            )
            .map_err(map_idb)?;
            let tx = rexie
                .transaction(&[STORE_CACHE_KV], TransactionMode::ReadWrite)
                .map_err(map_rexie)?;
            let store = tx.store(STORE_CACHE_KV).map_err(map_rexie)?;
            for k in store.get_all_keys(Some(range), None).await.map_err(map_rexie)? {
                store.delete(k).await.map_err(map_rexie)?;
            }
            tx.commit().await.map_err(map_rexie)?;
        } else if let WebBackend::Memory(mem) = &mut self.backend {
            mem.delete_kv_prefix(account_id, kind, prefix);
        }
        self.hot_mirror.borrow_mut().delete_kv_prefix(account_id, kind, prefix);
        Ok(())
    }

    pub async fn clear_kv_kind(
        &mut self,
        account_id: Option<i64>,
        kind: StorageCacheKind,
    ) -> Result<(), StorageError> {
        if let WebBackend::IndexedDb(rexie) = &self.backend {
            let tx = rexie
                .transaction(&[STORE_CACHE_KV], TransactionMode::ReadWrite)
                .map_err(map_rexie)?;
            let store = tx.store(STORE_CACHE_KV).map_err(map_rexie)?;
            let keys_to_delete = match account_id {
                Some(acc) => {
                    let lower = format!("{acc}:{}:", kind.as_str());
                    let prefix_upper = format!("{acc}:{}:{}", kind.as_str(), "\u{ffff}");
                    let range = KeyRange::bound(
                        &JsValue::from_str(&lower),
                        &JsValue::from_str(&prefix_upper),
                        Some(false),
                        Some(true),
                    )
                    .map_err(map_idb)?;
                    store.get_all_keys(Some(range), None).await.map_err(map_rexie)?
                }
                None => {
                    let all = store.get_all(None, None).await.map_err(map_rexie)?;
                    let mut matched = Vec::new();
                    for item in all {
                        if get_str(&item, "kind").is_ok_and(|k| k == kind.as_str()) {
                            matched.push(JsValue::from_str(&get_str(&item, "k")?));
                        }
                    }
                    matched
                }
            };
            for k in keys_to_delete {
                store.delete(k).await.map_err(map_rexie)?;
            }
            tx.commit().await.map_err(map_rexie)?;
        } else if let WebBackend::Memory(mem) = &mut self.backend {
            mem.clear_kv_kind(account_id, kind);
        }
        self.hot_mirror.borrow_mut().clear_kv_kind(account_id, kind);
        Ok(())
    }

    pub async fn clear_all_chats(&mut self) -> Result<(), StorageError> {
        if let WebBackend::IndexedDb(rexie) = &self.backend {
            let tx = rexie
                .transaction(&[STORE_CHATS], TransactionMode::ReadWrite)
                .map_err(map_rexie)?;
            tx.store(STORE_CHATS).map_err(map_rexie)?.clear().await.map_err(map_rexie)?;
            tx.commit().await.map_err(map_rexie)?;
        } else if let WebBackend::Memory(mem) = &mut self.backend {
            mem.clear_all_chats();
        }
        self.hot_mirror.borrow_mut().clear_all_chats();
        self.ui_chats_mirror.borrow_mut().clear();
        Ok(())
    }

    pub async fn write_messages(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        messages: &[StorageMessageRecord],
        remove_ids: &[i64],
        now_ms: i64,
    ) -> Result<StorageWindowBounds, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &mut self.backend else {
                unreachable!();
            };
            return mem.write_messages(keys, account_id, chat_id, messages, remove_ids, now_ms);
        };

        let tx = rexie
            .transaction(
                &[STORE_MESSAGES, STORE_SEARCH_TOKENS, STORE_CHAT_STATE],
                TransactionMode::ReadWrite,
            )
            .map_err(map_rexie)?;
        let msg_store = tx.store(STORE_MESSAGES).map_err(map_rexie)?;
        let tok_store = tx.store(STORE_SEARCH_TOKENS).map_err(map_rexie)?;
        let state_store = tx.store(STORE_CHAT_STATE).map_err(map_rexie)?;

        for &id in remove_ids {
            delete_idb_message(&msg_store, &tok_store, account_id, chat_id, id).await?;
        }

        let mut max_new_server_id = 0i64;
        for record in messages {
            if record.msg_id > max_new_server_id {
                max_new_server_id = record.msg_id;
            }
            let client_id = resolve_client_id(
                account_id,
                chat_id,
                record.msg_id,
                record.client_msg_id.as_deref(),
            );
            if let Some(ref cid) = client_id {
                let ckey = format!("{account_id}:{chat_id}:{cid}");
                let existing = msg_store
                    .index(IDX_BY_CLIENT)
                    .map_err(map_rexie)?
                    .get_all(Some(KeyRange::only(&JsValue::from_str(&ckey)).map_err(map_idb)?), None)
                    .await
                    .map_err(map_rexie)?;
                for item in existing {
                    let old_id = get_str(&item, "msg_id_str")?.parse::<i64>().unwrap_or(0);
                    if old_id != record.msg_id {
                        delete_idb_message(&msg_store, &tok_store, account_id, chat_id, old_id).await?;
                    }
                }
            }

            delete_idb_message(&msg_store, &tok_store, account_id, chat_id, record.msg_id).await?;

            let order_key = build_order_key(
                account_id,
                chat_id,
                record.sent_micros,
                record.is_pending,
                record.msg_id,
            );
            let aad = format_aad("messages", account_id, &format!("{chat_id}:{}", record.msg_id));
            let payload_blob = keys.seal(record.payload_json.as_bytes(), &aad)?;
            let msg_key = format!("{account_id}:{chat_id}:{}", record.msg_id);
            let client_key = client_id
                .as_ref()
                .map(|c| format!("{account_id}:{chat_id}:{c}"))
                .unwrap_or_default();

            let obj = js_obj(&[
                ("k", JsValue::from_str(&order_key)),
                ("acc", JsValue::from_str(&account_id.to_string())),
                ("msg_key", JsValue::from_str(&msg_key)),
                ("client_key", JsValue::from_str(&client_key)),
                ("msg_id_str", JsValue::from_str(&record.msg_id.to_string())),
                ("sender_id_str", JsValue::from_str(&record.sender_id.to_string())),
                ("sent_micros", JsValue::from_f64(record.sent_micros as f64)),
                ("is_deleted", JsValue::from_bool(record.is_deleted)),
                (
                    "expires_at_ms",
                    match record.expires_at_ms {
                        Some(ms) => JsValue::from_f64(ms as f64),
                        None => JsValue::NULL,
                    },
                ),
                ("payload_blob", bytes_to_js(&payload_blob)),
            ]);
            msg_store.put(&obj, None).await.map_err(map_rexie)?;

            let not_expired = record.expires_at_ms.is_none_or(|exp| exp > now_ms);
            if !record.is_deleted && not_expired {
                let source = if record.search_text.trim().is_empty() {
                    extract_searchable_fields(&record.payload_json).join(" ")
                } else {
                    record.search_text.clone()
                };
                for token in extract_index_hashes(keys.search_key(), &source) {
                    let t_hex = format!("{:016x}", token as u64);
                    let tk = format!(
                        "{account_id}:{t_hex}:{}:{chat_id}:{}",
                        encode_signed_number(record.sent_micros),
                        record.msg_id
                    );
                    let tok_obj = js_obj(&[
                        ("k", JsValue::from_str(&tk)),
                        ("acc", JsValue::from_str(&account_id.to_string())),
                        ("msg_key", JsValue::from_str(&msg_key)),
                        ("chat_id", JsValue::from_f64(chat_id as f64)),
                        ("msg_id_str", JsValue::from_str(&record.msg_id.to_string())),
                        ("sent_micros", JsValue::from_f64(record.sent_micros as f64)),
                    ]);
                    tok_store.put(&tok_obj, None).await.map_err(map_rexie)?;
                }
            }
        }

        if max_new_server_id > 0 {
            let state_key = format!("{account_id}:{chat_id}");
            let existing = state_store
                .get(JsValue::from_str(&state_key))
                .await
                .map_err(map_rexie)?;
            let prev_high = existing
                .as_ref()
                .and_then(|o| get_f64(o, "highest_server_id").ok())
                .map_or(0, |v| v as i64);
            let next_high = prev_high.max(max_new_server_id);
            let obj = match existing {
                Some(o) => {
                    Reflect::set(&o, &JsValue::from_str("highest_server_id"), &JsValue::from_f64(next_high as f64)).ok();
                    Reflect::set(&o, &JsValue::from_str("bounds_valid"), &JsValue::from_bool(false)).ok();
                    o
                }
                None => js_obj(&[
                    ("k", JsValue::from_str(&state_key)),
                    ("acc", JsValue::from_str(&account_id.to_string())),
                    ("highest_server_id", JsValue::from_f64(next_high as f64)),
                    ("bounds_valid", JsValue::from_bool(false)),
                ]),
            };
            state_store.put(&obj, None).await.map_err(map_rexie)?;
        } else if !remove_ids.is_empty() || !messages.is_empty() {
            let state_key = format!("{account_id}:{chat_id}");
            let existing = state_store
                .get(JsValue::from_str(&state_key))
                .await
                .map_err(map_rexie)?;
            if let Some(o) = existing {
                Reflect::set(&o, &JsValue::from_str("bounds_valid"), &JsValue::from_bool(false)).ok();
                state_store.put(&o, None).await.map_err(map_rexie)?;
            }
        }

        tx.commit().await.map_err(map_rexie)?;
        self.window_bounds(account_id, chat_id, now_ms).await
    }

    pub async fn window_bounds(
        &self,
        account_id: i64,
        chat_id: i64,
        now_ms: i64,
    ) -> Result<StorageWindowBounds, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &self.backend else {
                unreachable!();
            };
            return Ok(mem.window_bounds(account_id, chat_id, now_ms));
        };

        let state_key = format!("{account_id}:{chat_id}");
        let fast_tx = rexie
            .transaction(&[STORE_CHAT_STATE], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let state_item = fast_tx
            .store(STORE_CHAT_STATE)
            .map_err(map_rexie)?
            .get(JsValue::from_str(&state_key))
            .await
            .map_err(map_rexie)?;
        fast_tx.done().await.map_err(map_rexie)?;

        let highest_server_id = state_item
            .as_ref()
            .and_then(|o| get_f64(o, "highest_server_id").ok())
            .map_or(0, |v| v as i64);

        // O(1) fast path when cached bounds are valid and no visible row expired.
        if let Some(ref st) = state_item {
            if get_bool(st, "bounds_valid") {
                let next_exp = get_f64(st, "next_expiry_ms").unwrap_or(0.0) as i64;
                if next_exp == 0 || now_ms < next_exp {
                    let stored_count = get_f64(st, "stored_count").unwrap_or(0.0) as i64;
                    let first_order_key = get_str(st, "first_order_key").ok().filter(|s| !s.is_empty());
                    let last_order_key = get_str(st, "last_order_key").ok().filter(|s| !s.is_empty());
                    return Ok(StorageWindowBounds {
                        stored_count,
                        highest_server_id,
                        first_order_key,
                        last_order_key,
                    });
                }
            }
        }

        let tx = rexie
            .transaction(&[STORE_MESSAGES], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let mut lower_bound = format!("m:{account_id}:{chat_id}:");
        let upper_bound = format!("m:{account_id}:{chat_id}:\u{ffff}");
        let mut lower_open = false;
        let msg_store = tx.store(STORE_MESSAGES).map_err(map_rexie)?;
        let mut stored_count = 0i64;
        let mut first_order_key: Option<String> = None;
        let mut last_order_key: Option<String> = None;
        let mut next_expiry_ms = 0i64;
        const CHUNK_SIZE: u32 = 512;
        loop {
            let range = KeyRange::bound(
                &JsValue::from_str(&lower_bound),
                &JsValue::from_str(&upper_bound),
                Some(lower_open),
                Some(true),
            )
            .map_err(map_idb)?;
            let pairs = msg_store
                .scan(Some(range), Some(CHUNK_SIZE), None, Some(Direction::Next))
                .await
                .map_err(map_rexie)?;
            let batch_len = pairs.len() as u32;
            let mut next_cursor: Option<String> = None;
            for (key_val, obj) in pairs {
                if let Some(k) = key_val.as_string() {
                    next_cursor = Some(k.clone());
                    if is_idb_row_visible(&obj, now_ms) {
                        stored_count += 1;
                        if first_order_key.is_none() {
                            first_order_key = Some(k.clone());
                        }
                        last_order_key = Some(k);
                        if let Ok(exp) = get_f64(&obj, "expires_at_ms") {
                            let exp_i = exp as i64;
                            if exp_i > now_ms && (next_expiry_ms == 0 || exp_i < next_expiry_ms) {
                                next_expiry_ms = exp_i;
                            }
                        }
                    }
                }
            }
            if batch_len < CHUNK_SIZE {
                break;
            }
            let Some(cursor) = next_cursor else {
                break;
            };
            lower_bound = cursor;
            lower_open = true;
        }
        tx.done().await.map_err(map_rexie)?;

        // Backfill cached bounds into STORE_CHAT_STATE so subsequent calls are O(1).
        if let Ok(wtx) = rexie.transaction(&[STORE_CHAT_STATE], TransactionMode::ReadWrite) {
            if let Ok(store) = wtx.store(STORE_CHAT_STATE) {
                let first_val = first_order_key
                    .as_deref()
                    .map_or(JsValue::NULL, JsValue::from_str);
                let last_val = last_order_key
                    .as_deref()
                    .map_or(JsValue::NULL, JsValue::from_str);
                let updated = match state_item {
                    Some(o) => {
                        Reflect::set(&o, &JsValue::from_str("bounds_valid"), &JsValue::from_bool(true)).ok();
                        Reflect::set(&o, &JsValue::from_str("stored_count"), &JsValue::from_f64(stored_count as f64)).ok();
                        Reflect::set(&o, &JsValue::from_str("first_order_key"), &first_val).ok();
                        Reflect::set(&o, &JsValue::from_str("last_order_key"), &last_val).ok();
                        Reflect::set(&o, &JsValue::from_str("next_expiry_ms"), &JsValue::from_f64(next_expiry_ms as f64)).ok();
                        o
                    }
                    None => js_obj(&[
                        ("k", JsValue::from_str(&state_key)),
                        ("acc", JsValue::from_str(&account_id.to_string())),
                        ("highest_server_id", JsValue::from_f64(highest_server_id as f64)),
                        ("bounds_valid", JsValue::from_bool(true)),
                        ("stored_count", JsValue::from_f64(stored_count as f64)),
                        ("first_order_key", first_val),
                        ("last_order_key", last_val),
                        ("next_expiry_ms", JsValue::from_f64(next_expiry_ms as f64)),
                    ]),
                };
                let _ = store.put(&updated, None).await;
                let _ = wtx.commit().await;
            }
        }

        Ok(StorageWindowBounds {
            stored_count,
            highest_server_id,
            first_order_key,
            last_order_key,
        })
    }

    async fn load_idb_watermarks(
        &self,
        rexie: &Rexie,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
    ) -> Result<Vec<(i64, i64)>, StorageError> {
        let tx = rexie
            .transaction(&[STORE_CHAT_STATE], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let item = tx
            .store(STORE_CHAT_STATE)
            .map_err(map_rexie)?
            .get(JsValue::from_str(&format!("{account_id}:{chat_id}")))
            .await
            .map_err(map_rexie)?;
        tx.done().await.map_err(map_rexie)?;
        let Some(obj) = item else {
            return Ok(Vec::new());
        };
        let Ok(blob) = get_bytes(&obj, "read_watermarks_blob") else {
            return Ok(Vec::new());
        };
        let aad = format_aad("watermarks", account_id, &chat_id.to_string());
        let plain = keys.open(&blob, &aad)?;
        let map: HashMap<String, i64> = serde_json::from_slice(&plain)
            .map_err(|e| StorageError::InvalidInput(format!("Corrupt watermark JSON: {e}")))?;
        Ok(map
            .into_iter()
            .filter_map(|(k, v)| k.parse::<i64>().ok().map(|id| (id, v)))
            .collect())
    }

    pub async fn mark_read_by(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        reader_id: i64,
        up_to_msg_id: Option<i64>,
    ) -> Result<(), StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &mut self.backend else {
                unreachable!();
            };
            return mem.mark_read_by(keys, account_id, chat_id, reader_id, up_to_msg_id);
        };
        let tx = rexie
            .transaction(&[STORE_CHAT_STATE], TransactionMode::ReadWrite)
            .map_err(map_rexie)?;
        let store = tx.store(STORE_CHAT_STATE).map_err(map_rexie)?;
        let state_key = format!("{account_id}:{chat_id}");
        let existing = store
            .get(JsValue::from_str(&state_key))
            .await
            .map_err(map_rexie)?;
        let current_high = existing
            .as_ref()
            .and_then(|o| get_f64(o, "highest_server_id").ok())
            .map_or(0, |v| v as i64);
        let target_high = up_to_msg_id.unwrap_or(current_high);
        let aad = format_aad("watermarks", account_id, &chat_id.to_string());
        let mut map: HashMap<String, i64> = match existing
            .as_ref()
            .and_then(|o| get_bytes(o, "read_watermarks_blob").ok())
        {
            Some(blob) => {
                let plain = keys.open(&blob, &aad)?;
                serde_json::from_slice(&plain).unwrap_or_default()
            }
            None => HashMap::new(),
        };
        map.insert(reader_id.to_string(), target_high);
        let serialized = serde_json::to_vec(&map)
            .map_err(|e| StorageError::InvalidInput(format!("Serialize watermarks failed: {e}")))?;
        let sealed = keys.seal(&serialized, &aad)?;
        let obj = match existing {
            Some(o) => {
                Reflect::set(&o, &JsValue::from_str("read_watermarks_blob"), &bytes_to_js(&sealed)).ok();
                o
            }
            None => js_obj(&[
                ("k", JsValue::from_str(&state_key)),
                ("acc", JsValue::from_str(&account_id.to_string())),
                ("highest_server_id", JsValue::from_f64(0.0)),
                ("read_watermarks_blob", bytes_to_js(&sealed)),
            ]),
        };
        store.put(&obj, None).await.map_err(map_rexie)?;
        tx.commit().await.map_err(map_rexie)?;
        Ok(())
    }

    pub async fn read_history(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        limit: u32,
        before_order_key: Option<&str>,
        after_order_key: Option<&str>,
        now_ms: i64,
    ) -> Result<StorageHistoryPage, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &self.backend else {
                unreachable!();
            };
            return mem.read_history(
                keys,
                account_id,
                chat_id,
                limit,
                before_order_key,
                after_order_key,
                now_ms,
            );
        };

        let bounds = self.window_bounds(account_id, chat_id, now_ms).await?;
        let watermarks = self
            .load_idb_watermarks(rexie, keys, account_id, chat_id)
            .await?;

        let prefix = format!("m:{account_id}:{chat_id}:");
        let default_upper = format!("m:{account_id}:{chat_id}:\u{ffff}");
        let mut lower_bound = after_order_key.unwrap_or(&prefix).to_owned();
        let mut upper_bound = before_order_key.unwrap_or(&default_upper).to_owned();
        let mut lower_open = after_order_key.is_some();
        let dir = if after_order_key.is_none() {
            Direction::Prev
        } else {
            Direction::Next
        };
        let chunk_size = limit.saturating_mul(2).clamp(64, 512);

        let tx = rexie
            .transaction(&[STORE_MESSAGES], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let msg_store = tx.store(STORE_MESSAGES).map_err(map_rexie)?;
        let mut selected = Vec::new();
        loop {
            let range = KeyRange::bound(
                &JsValue::from_str(&lower_bound),
                &JsValue::from_str(&upper_bound),
                Some(lower_open),
                Some(true),
            )
            .map_err(map_idb)?;
            let pairs = msg_store
                .scan(Some(range), Some(chunk_size), None, Some(dir))
                .await
                .map_err(map_rexie)?;
            let batch_len = pairs.len() as u32;
            let mut next_cursor: Option<String> = None;
            for (key_val, obj) in pairs {
                let Some(order_key) = key_val.as_string() else {
                    continue;
                };
                next_cursor = Some(order_key.clone());
                if !is_idb_row_visible(&obj, now_ms) {
                    continue;
                }
                selected.push((order_key, obj));
                if selected.len() >= limit as usize {
                    break;
                }
            }
            if selected.len() >= limit as usize || batch_len < chunk_size {
                break;
            }
            let Some(cursor) = next_cursor else {
                break;
            };
            if after_order_key.is_none() {
                upper_bound = cursor;
            } else {
                lower_bound = cursor;
                lower_open = true;
            }
        }
        tx.done().await.map_err(map_rexie)?;
        if after_order_key.is_none() {
            selected.reverse();
        }

        let mut messages = Vec::with_capacity(selected.len());
        for (order_key, obj) in selected {
            messages.push(decrypt_idb_message(
                keys,
                account_id,
                chat_id,
                &order_key,
                &obj,
                &watermarks,
            )?);
        }
        Ok(StorageHistoryPage { messages, bounds })
    }

    /// Metadata-only neighbor lookup across pagination boundaries (zero `keys.open`).
    pub async fn read_boundary_sentinels(
        &self,
        account_id: i64,
        chat_id: i64,
        first_order_key: Option<&str>,
        last_order_key: Option<&str>,
        now_ms: i64,
    ) -> Result<
        (
            Option<crate::ui_vm::BoundarySentinel>,
            Option<crate::ui_vm::BoundarySentinel>,
        ),
        StorageError,
    > {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &self.backend else {
                unreachable!();
            };
            return Ok(mem.read_boundary_sentinels(
                account_id,
                chat_id,
                first_order_key,
                last_order_key,
                now_ms,
            ));
        };
        let tx = rexie
            .transaction(&[STORE_MESSAGES], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let msg_store = tx.store(STORE_MESSAGES).map_err(map_rexie)?;
        let prefix = format!("m:{account_id}:{chat_id}:");
        let default_upper = format!("m:{account_id}:{chat_id}:\u{ffff}");
        let prev = if let Some(first_key) = first_order_key {
            let range = KeyRange::bound(
                &JsValue::from_str(&prefix),
                &JsValue::from_str(first_key),
                Some(false),
                Some(true),
            )
            .map_err(map_idb)?;
            let pairs = msg_store
                .scan(Some(range), Some(8), None, Some(Direction::Prev))
                .await
                .map_err(map_rexie)?;
            pairs.into_iter().find_map(|(_, obj)| {
                if !is_idb_row_visible(&obj, now_ms) {
                    return None;
                }
                let sender_id = get_str(&obj, "sender_id_str").ok()?.parse::<i64>().ok()?;
                let sent_micros = get_f64(&obj, "sent_micros").ok()? as i64;
                Some(crate::ui_vm::BoundarySentinel {
                    sender_id,
                    sent_ms: sent_micros / 1_000,
                    is_deleted: false,
                })
            })
        } else {
            None
        };
        let next = if let Some(last_key) = last_order_key {
            let range = KeyRange::bound(
                &JsValue::from_str(last_key),
                &JsValue::from_str(&default_upper),
                Some(true),
                Some(true),
            )
            .map_err(map_idb)?;
            let pairs = msg_store
                .scan(Some(range), Some(8), None, Some(Direction::Next))
                .await
                .map_err(map_rexie)?;
            pairs.into_iter().find_map(|(_, obj)| {
                if !is_idb_row_visible(&obj, now_ms) {
                    return None;
                }
                let sender_id = get_str(&obj, "sender_id_str").ok()?.parse::<i64>().ok()?;
                let sent_micros = get_f64(&obj, "sent_micros").ok()? as i64;
                Some(crate::ui_vm::BoundarySentinel {
                    sender_id,
                    sent_ms: sent_micros / 1_000,
                    is_deleted: false,
                })
            })
        } else {
            None
        };
        tx.done().await.map_err(map_rexie)?;
        Ok((prev, next))
    }

    pub async fn get_message(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        msg_id: i64,
        now_ms: i64,
    ) -> Result<Option<StorageMessageRow>, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &self.backend else {
                unreachable!();
            };
            return mem.get_message(keys, account_id, chat_id, msg_id, now_ms);
        };

        let tx = rexie
            .transaction(&[STORE_MESSAGES], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let msg_key = format!("{account_id}:{chat_id}:{msg_id}");
        let item = tx
            .store(STORE_MESSAGES)
            .map_err(map_rexie)?
            .index(IDX_BY_MSG)
            .map_err(map_rexie)?
            .get(JsValue::from_str(&msg_key))
            .await
            .map_err(map_rexie)?;
        tx.done().await.map_err(map_rexie)?;

        let Some(obj) = item else {
            return Ok(None);
        };
        if !is_idb_row_visible(&obj, now_ms) {
            return Ok(None);
        }
        let order_key = get_str(&obj, "k")?;
        let watermarks = self
            .load_idb_watermarks(rexie, keys, account_id, chat_id)
            .await?;
        Ok(Some(decrypt_idb_message(
            keys,
            account_id,
            chat_id,
            &order_key,
            &obj,
            &watermarks,
        )?))
    }

    pub async fn contains_message(
        &self,
        account_id: i64,
        chat_id: i64,
        msg_id: i64,
        now_ms: i64,
    ) -> Result<bool, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &self.backend else {
                unreachable!();
            };
            return Ok(mem.contains_message(account_id, chat_id, msg_id, now_ms));
        };
        let tx = rexie
            .transaction(&[STORE_MESSAGES], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let msg_key = format!("{account_id}:{chat_id}:{msg_id}");
        let item = tx
            .store(STORE_MESSAGES)
            .map_err(map_rexie)?
            .index(IDX_BY_MSG)
            .map_err(map_rexie)?
            .get(JsValue::from_str(&msg_key))
            .await
            .map_err(map_rexie)?;
        tx.done().await.map_err(map_rexie)?;
        Ok(item.is_some_and(|o| is_idb_row_visible(&o, now_ms)))
    }

    pub async fn read_scroll_anchor(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
    ) -> Result<Option<StorageScrollAnchor>, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &self.backend else {
                unreachable!();
            };
            return mem.read_scroll_anchor(keys, account_id, chat_id);
        };
        let tx = rexie
            .transaction(&[STORE_CHAT_STATE], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let item = tx
            .store(STORE_CHAT_STATE)
            .map_err(map_rexie)?
            .get(JsValue::from_str(&format!("{account_id}:{chat_id}")))
            .await
            .map_err(map_rexie)?;
        tx.done().await.map_err(map_rexie)?;
        let Some(obj) = item else {
            return Ok(None);
        };
        let Ok(blob) = get_bytes(&obj, "anchor_blob") else {
            return Ok(None);
        };
        let aad = format_aad("anchor", account_id, &chat_id.to_string());
        let Ok(plain) = keys.open(&blob, &aad) else {
            return Ok(None);
        };
        Ok(parse_anchor_json(&plain))
    }

    pub async fn write_scroll_anchor(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        anchor: Option<&StorageScrollAnchor>,
    ) -> Result<(), StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &mut self.backend else {
                unreachable!();
            };
            return mem.write_scroll_anchor(keys, account_id, chat_id, anchor);
        };
        let tx = rexie
            .transaction(&[STORE_CHAT_STATE], TransactionMode::ReadWrite)
            .map_err(map_rexie)?;
        let store = tx.store(STORE_CHAT_STATE).map_err(map_rexie)?;
        let state_key = format!("{account_id}:{chat_id}");
        let existing = store
            .get(JsValue::from_str(&state_key))
            .await
            .map_err(map_rexie)?;
        let blob_val = match anchor {
            None => JsValue::NULL,
            Some(a) => {
                let aad = format_aad("anchor", account_id, &chat_id.to_string());
                bytes_to_js(&keys.seal(&encode_anchor_json(a), &aad)?)
            }
        };
        let obj = match existing {
            Some(o) => {
                Reflect::set(&o, &JsValue::from_str("anchor_blob"), &blob_val).ok();
                o
            }
            None => js_obj(&[
                ("k", JsValue::from_str(&state_key)),
                ("acc", JsValue::from_str(&account_id.to_string())),
                ("highest_server_id", JsValue::from_f64(0.0)),
                ("anchor_blob", blob_val),
            ]),
        };
        store.put(&obj, None).await.map_err(map_rexie)?;
        tx.commit().await.map_err(map_rexie)?;
        Ok(())
    }

    pub async fn search_messages(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        query: &str,
        chat_id_filter: Option<i64>,
        limit: u32,
        now_ms: i64,
    ) -> Result<Vec<StorageSearchHit>, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &self.backend else {
                unreachable!();
            };
            return mem.search_messages(keys, account_id, query, chat_id_filter, limit, now_ms);
        };

        let query_hashes = extract_query_hashes(keys.search_key(), query);
        if !query_hashes.is_empty() {
            let exact = self
                .search_idb_by_hashes(
                    rexie,
                    keys,
                    account_id,
                    query,
                    &query_hashes,
                    chat_id_filter,
                    limit,
                    now_ms,
                    false,
                )
                .await?;
            if !exact.is_empty() {
                return Ok(exact);
            }
        }
        let stem_hashes = extract_stem_query_hashes(keys.search_key(), query);
        if stem_hashes.is_empty() {
            return Ok(Vec::new());
        }
        self.search_idb_by_hashes(
            rexie,
            keys,
            account_id,
            query,
            &stem_hashes,
            chat_id_filter,
            limit,
            now_ms,
            true,
        )
        .await
    }

    #[allow(clippy::too_many_arguments)]
    async fn search_idb_by_hashes(
        &self,
        rexie: &Rexie,
        keys: &StorageKeys,
        account_id: i64,
        query: &str,
        query_hashes: &[i64],
        chat_id_filter: Option<i64>,
        limit: u32,
        now_ms: i64,
        use_stem_verify: bool,
    ) -> Result<Vec<StorageSearchHit>, StorageError> {
        if query_hashes.is_empty() {
            return Ok(Vec::new());
        }
        let max_candidates = ((limit as usize) * 6).clamp(64, 512);
        let tx = rexie
            .transaction(&[STORE_SEARCH_TOKENS, STORE_MESSAGES], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let tok_store = tx.store(STORE_SEARCH_TOKENS).map_err(map_rexie)?;

        let mut intersecting: Option<HashSet<(i64, i64, i64)>> = None;
        for &token in query_hashes {
            let t_hex = format!("{:016x}", token as u64);
            let lower = format!("{account_id}:{t_hex}:");
            let upper = format!("{account_id}:{t_hex}:\u{ffff}");
            let range = KeyRange::bound(
                &JsValue::from_str(&lower),
                &JsValue::from_str(&upper),
                Some(false),
                Some(true),
            )
            .map_err(map_idb)?;
            let pairs = tok_store
                .scan(
                    Some(range),
                    Some((max_candidates * 4) as u32),
                    None,
                    Some(Direction::Prev),
                )
                .await
                .map_err(map_rexie)?;
            let mut bucket = HashSet::new();
            for (_, obj) in pairs {
                let cid = get_f64(&obj, "chat_id").unwrap_or(0.0) as i64;
                if chat_id_filter.is_some_and(|f| f != cid) {
                    continue;
                }
                let msg_id = get_str(&obj, "msg_id_str")
                    .ok()
                    .and_then(|s| s.parse::<i64>().ok())
                    .unwrap_or(0);
                let sent_micros = get_f64(&obj, "sent_micros").unwrap_or(0.0) as i64;
                bucket.insert((sent_micros, cid, msg_id));
            }
            intersecting = Some(match intersecting {
                None => bucket,
                Some(prev) => prev.intersection(&bucket).copied().collect(),
            });
            if intersecting.as_ref().is_some_and(HashSet::is_empty) {
                tx.done().await.map_err(map_rexie)?;
                return Ok(Vec::new());
            }
        }

        let mut candidates: Vec<(i64, i64, i64)> = intersecting
            .unwrap_or_default()
            .into_iter()
            .collect();
        candidates.sort_by(|a, b| b.0.cmp(&a.0).then_with(|| b.2.cmp(&a.2)));
        candidates.truncate(max_candidates);

        let msg_index = tx
            .store(STORE_MESSAGES)
            .map_err(map_rexie)?
            .index(IDX_BY_MSG)
            .map_err(map_rexie)?;
        let mut hits = Vec::new();
        for (sent_micros, cid, msg_id) in candidates {
            if hits.len() >= limit as usize {
                break;
            }
            let msg_key = format!("{account_id}:{cid}:{msg_id}");
            let Some(obj) = msg_index.get(JsValue::from_str(&msg_key)).await.map_err(map_rexie)? else {
                continue;
            };
            if !is_idb_row_visible(&obj, now_ms) {
                continue;
            }
            let blob = get_bytes(&obj, "payload_blob")?;
            let aad = format_aad("messages", account_id, &format!("{cid}:{msg_id}"));
            let plain = keys.open(&blob, &aad)?;
            let payload_json = String::from_utf8(plain).map_err(|e| {
                StorageError::InvalidInput(format!("Invalid UTF-8 message JSON: {e}"))
            })?;
            let searchable = extract_searchable_fields(&payload_json);
            let matched = if use_stem_verify {
                verified_stem_match(&searchable, query)
            } else {
                verified_query_match(&searchable, query)
            };
            if matched {
                hits.push(StorageSearchHit {
                    chat_id: cid,
                    msg_id,
                    sent_micros,
                    payload_json,
                });
            }
        }
        tx.done().await.map_err(map_rexie)?;
        Ok(hits)
    }

    pub async fn get_facet_counts(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
    ) -> Result<StorageFacetCounts, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &self.backend else {
                unreachable!();
            };
            return Ok(mem.get_facet_counts(account_id, chat_id));
        };
        let tx = rexie
            .transaction(&[STORE_MESSAGE_FACETS], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let store = tx.store(STORE_MESSAGE_FACETS).map_err(map_rexie)?;
        let mut counts = StorageFacetCounts::default();
        for &(bit, key) in ALL_FACETS {
            let fk = format!("{account_id}:{chat_id}:{key}");
            let len = if let Some(obj) = store.get(JsValue::from_str(&fk)).await.map_err(map_rexie)? {
                let blob = get_bytes(&obj, "bitmap_blob")?;
                let aad = format_aad("facet_bitmap", account_id, &format!("{chat_id}:{key}"));
                let plain = keys.open(&blob, &aad)?;
                deserialize_bitmap(&plain)?.len() as u32
            } else {
                0
            };
            match bit {
                FACET_HAS_LINK => counts.link_count = len,
                FACET_HAS_AMOUNT => counts.amount_count = len,
                FACET_HAS_DATE => counts.date_count = len,
                _ => {}
            }
        }
        tx.done().await.map_err(map_rexie)?;
        Ok(counts)
    }

    #[allow(clippy::too_many_arguments)]
    pub async fn query_facets(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        filter_mask: u32,
        cursor_msg_id: Option<i64>,
        limit: u32,
        now_ms: i64,
    ) -> Result<Vec<StorageFacetHit>, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &self.backend else {
                unreachable!();
            };
            return mem.query_facets(keys, account_id, chat_id, filter_mask, cursor_msg_id, limit, now_ms);
        };
        let clamped_limit = limit.clamp(1, 50) as usize;
        if filter_mask == 0 {
            return Ok(Vec::new());
        }
        let tx = rexie
            .transaction(
                &[STORE_MESSAGE_FACETS, STORE_MESSAGE_FACT_ROWS, STORE_MESSAGES],
                TransactionMode::ReadOnly,
            )
            .map_err(map_rexie)?;
        let f_store = tx.store(STORE_MESSAGE_FACETS).map_err(map_rexie)?;
        let mut intersection: Option<RoaringBitmap> = None;
        for &(bit, key) in ALL_FACETS {
            if (filter_mask & bit) == 0 {
                continue;
            }
            let fk = format!("{account_id}:{chat_id}:{key}");
            let Some(obj) = f_store.get(JsValue::from_str(&fk)).await.map_err(map_rexie)? else {
                tx.done().await.map_err(map_rexie)?;
                return Ok(Vec::new());
            };
            let blob = get_bytes(&obj, "bitmap_blob")?;
            let aad = format_aad("facet_bitmap", account_id, &format!("{chat_id}:{key}"));
            let plain = keys.open(&blob, &aad)?;
            let bm = deserialize_bitmap(&plain)?;
            intersection = Some(match intersection {
                None => bm,
                Some(prev) => prev & bm,
            });
            if intersection.as_ref().is_some_and(RoaringBitmap::is_empty) {
                tx.done().await.map_err(map_rexie)?;
                return Ok(Vec::new());
            }
        }
        let Some(bm) = intersection else {
            tx.done().await.map_err(map_rexie)?;
            return Ok(Vec::new());
        };
        let cursor = cursor_msg_id.and_then(msg_id_to_u32);
        let preferred_kind = fact_kind_for_mask(filter_mask);
        let msg_index = tx
            .store(STORE_MESSAGES)
            .map_err(map_rexie)?
            .index(IDX_BY_MSG)
            .map_err(map_rexie)?;
        let fact_index = tx
            .store(STORE_MESSAGE_FACT_ROWS)
            .map_err(map_rexie)?
            .index(IDX_BY_MSG)
            .map_err(map_rexie)?;
        let mut hits = Vec::with_capacity(clamped_limit);
        for id_u32 in bm.iter().rev() {
            if let Some(c) = cursor {
                if id_u32 >= c {
                    continue;
                }
            }
            let msg_id = i64::from(id_u32);
            let msg_key = format!("{account_id}:{chat_id}:{msg_id}");
            let Some(obj) = msg_index.get(JsValue::from_str(&msg_key)).await.map_err(map_rexie)? else {
                continue;
            };
            if !is_idb_row_visible(&obj, now_ms) {
                continue;
            }
            let blob = get_bytes(&obj, "payload_blob")?;
            let aad = format_aad("messages", account_id, &format!("{chat_id}:{msg_id}"));
            let plain = keys.open(&blob, &aad)?;
            let payload_json = String::from_utf8(plain).map_err(|e| {
                StorageError::InvalidInput(format!("Invalid UTF-8 message JSON: {e}"))
            })?;
            let sent_micros = get_f64(&obj, "sent_micros").unwrap_or(0.0) as i64;
            let f_rows = fact_index
                .get_all(Some(KeyRange::only(&JsValue::from_str(&msg_key)).map_err(map_idb)?), None)
                .await
                .map_err(map_rexie)?;
            let mut fact_kind = 0u8;
            let mut norm_version = 1u8;
            let mut norm_display = String::new();
            for fr in f_rows {
                let k = get_f64(&fr, "kind").unwrap_or(0.0) as u8;
                if preferred_kind.is_none_or(|pk| pk == k) {
                    fact_kind = k;
                    norm_version = get_f64(&fr, "norm_version").unwrap_or(1.0) as u8;
                    if let Ok(db) = get_bytes(&fr, "norm_display_blob") {
                        let daad = format_aad("fact_disp", account_id, &format!("{chat_id}:{msg_id}:{k}"));
                        if let Ok(dp) = keys.open(&db, &daad) {
                            norm_display = String::from_utf8(dp).unwrap_or_default();
                        }
                    }
                    break;
                }
            }
            hits.push(StorageFacetHit {
                chat_id,
                msg_id,
                sent_micros,
                facet_mask: filter_mask,
                fact_kind,
                norm_version,
                norm_display,
                payload_json,
            });
            if hits.len() >= clamped_limit {
                break;
            }
        }
        tx.done().await.map_err(map_rexie)?;
        Ok(hits)
    }

    pub async fn backfill_facets_step(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id_filter: Option<i64>,
        max_batch: u32,
        now_ms: i64,
    ) -> Result<u32, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &mut self.backend else {
                unreachable!();
            };
            return mem.backfill_facets_step(keys, account_id, chat_id_filter, max_batch, now_ms);
        };
        let Some(target_chat) = chat_id_filter else {
            return Ok(0);
        };
        let batch_limit = max_batch.clamp(1, 64);
        let tx = rexie
            .transaction(
                &[STORE_MESSAGES, STORE_MESSAGE_FACETS, STORE_MESSAGE_FACT_ROWS],
                TransactionMode::ReadWrite,
            )
            .map_err(map_rexie)?;
        let msg_store = tx.store(STORE_MESSAGES).map_err(map_rexie)?;
        let f_store = tx.store(STORE_MESSAGE_FACETS).map_err(map_rexie)?;
        let row_store = tx.store(STORE_MESSAGE_FACT_ROWS).map_err(map_rexie)?;
        let lower = format!("m:{account_id}:{target_chat}:");
        let upper = format!("m:{account_id}:{target_chat}:\u{ffff}");
        let range = KeyRange::bound(
            &JsValue::from_str(&lower),
            &JsValue::from_str(&upper),
            Some(false),
            Some(true),
        )
        .map_err(map_idb)?;
        let pairs = msg_store
            .scan(Some(range), Some(batch_limit), None, Some(Direction::Prev))
            .await
            .map_err(map_rexie)?;
        let mut bitmaps: HashMap<&'static str, RoaringBitmap> = HashMap::new();
        for &(_, key) in ALL_FACETS {
            let fk = format!("{account_id}:{target_chat}:{key}");
            let bm = if let Some(obj) = f_store.get(JsValue::from_str(&fk)).await.map_err(map_rexie)? {
                let blob = get_bytes(&obj, "bitmap_blob")?;
                let aad = format_aad("facet_bitmap", account_id, &format!("{target_chat}:{key}"));
                deserialize_bitmap(&keys.open(&blob, &aad)?)?
            } else {
                RoaringBitmap::new()
            };
            bitmaps.insert(key, bm);
        }
        let mut dirty = false;
        let processed = pairs.len() as u32;
        for (_, obj) in pairs {
            if !is_idb_row_visible(&obj, now_ms) {
                continue;
            }
            let msg_id = get_str(&obj, "msg_id_str")
                .ok()
                .and_then(|s| s.parse::<i64>().ok())
                .unwrap_or(0);
            let sent_micros = get_f64(&obj, "sent_micros").unwrap_or(0.0) as i64;
            let blob = get_bytes(&obj, "payload_blob")?;
            let aad = format_aad("messages", account_id, &format!("{target_chat}:{msg_id}"));
            let Ok(plain) = keys.open(&blob, &aad) else {
                continue;
            };
            let Ok(payload_json) = String::from_utf8(plain) else {
                continue;
            };
            let source = extract_searchable_fields(&payload_json).join(" ");
            let extracted = extract_facts(&source, sent_micros / 1000);
            if extracted.facts.is_empty() {
                continue;
            }
            if let Some(u) = msg_id_to_u32(msg_id) {
                for &(bit, key) in ALL_FACETS {
                    if (extracted.facet_mask & bit) != 0 {
                        if let Some(bm) = bitmaps.get_mut(key) {
                            if bm.insert(u) {
                                dirty = true;
                            }
                        }
                    }
                }
            }
            let msg_key = format!("{account_id}:{target_chat}:{msg_id}");
            for (idx, fact) in extracted.facts.iter().enumerate() {
                let daad = format_aad("fact_disp", account_id, &format!("{target_chat}:{msg_id}:{}", fact.kind));
                let disp_sealed = keys.seal(fact.norm_display.as_bytes(), &daad)?;
                let rk = format!("{account_id}:{target_chat}:{msg_id}:{idx}");
                let robj = js_obj(&[
                    ("k", JsValue::from_str(&rk)),
                    ("acc", JsValue::from_str(&account_id.to_string())),
                    ("msg_key", JsValue::from_str(&msg_key)),
                    ("kind", JsValue::from_f64(f64::from(fact.kind))),
                    ("norm_version", JsValue::from_f64(f64::from(fact.norm_version))),
                    ("norm_display_blob", bytes_to_js(&disp_sealed)),
                ]);
                row_store.put(&robj, None).await.map_err(map_rexie)?;
            }
        }
        if dirty {
            for &(_, key) in ALL_FACETS {
                if let Some(bm) = bitmaps.get(key) {
                    let raw = serialize_bitmap(bm)?;
                    let aad = format_aad("facet_bitmap", account_id, &format!("{target_chat}:{key}"));
                    let sealed = keys.seal(&raw, &aad)?;
                    let fk = format!("{account_id}:{target_chat}:{key}");
                    let fobj = js_obj(&[
                        ("k", JsValue::from_str(&fk)),
                        ("acc", JsValue::from_str(&account_id.to_string())),
                        ("bitmap_blob", bytes_to_js(&sealed)),
                    ]);
                    f_store.put(&fobj, None).await.map_err(map_rexie)?;
                }
            }
        }
        tx.commit().await.map_err(map_rexie)?;
        Ok(processed)
    }

    pub async fn get_draft(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
    ) -> Result<Option<String>, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &self.backend else {
                unreachable!();
            };
            return mem.get_draft(keys, account_id, chat_id);
        };
        let tx = rexie
            .transaction(&[STORE_DRAFTS], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let item = tx
            .store(STORE_DRAFTS)
            .map_err(map_rexie)?
            .get(JsValue::from_str(&format!("{account_id}:{chat_id}")))
            .await
            .map_err(map_rexie)?;
        tx.done().await.map_err(map_rexie)?;
        let Some(obj) = item else {
            return Ok(None);
        };
        let blob = get_bytes(&obj, "payload_blob")?;
        let aad = format_aad("drafts", account_id, &chat_id.to_string());
        let plain = keys.open(&blob, &aad)?;
        let text = String::from_utf8(plain)
            .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 draft: {e}")))?;
        Ok(Some(text))
    }

    pub async fn set_draft(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        text: &str,
        updated_ms: i64,
    ) -> Result<(), StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &mut self.backend else {
                unreachable!();
            };
            return mem.set_draft(keys, account_id, chat_id, text, updated_ms);
        };
        let tx = rexie
            .transaction(&[STORE_DRAFTS], TransactionMode::ReadWrite)
            .map_err(map_rexie)?;
        let store = tx.store(STORE_DRAFTS).map_err(map_rexie)?;
        let key = format!("{account_id}:{chat_id}");
        if text.trim().is_empty() {
            store.delete(JsValue::from_str(&key)).await.map_err(map_rexie)?;
        } else {
            let aad = format_aad("drafts", account_id, &chat_id.to_string());
            let blob = keys.seal(text.as_bytes(), &aad)?;
            let obj = js_obj(&[
                ("k", JsValue::from_str(&key)),
                ("acc", JsValue::from_str(&account_id.to_string())),
                ("chat_id", JsValue::from_f64(chat_id as f64)),
                ("updated_ms", JsValue::from_f64(updated_ms as f64)),
                ("payload_blob", bytes_to_js(&blob)),
            ]);
            store.put(&obj, None).await.map_err(map_rexie)?;
        }
        tx.commit().await.map_err(map_rexie)?;
        Ok(())
    }

    pub async fn compare_and_set_draft(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        expected: &str,
        replacement: &str,
        updated_ms: i64,
    ) -> Result<bool, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &mut self.backend else {
                unreachable!();
            };
            return mem.compare_and_set_draft(
                keys,
                account_id,
                chat_id,
                expected,
                replacement,
                updated_ms,
            );
        };
        let tx = rexie
            .transaction(&[STORE_DRAFTS], TransactionMode::ReadWrite)
            .map_err(map_rexie)?;
        let store = tx.store(STORE_DRAFTS).map_err(map_rexie)?;
        let key = format!("{account_id}:{chat_id}");
        let existing = store.get(JsValue::from_str(&key)).await.map_err(map_rexie)?;
        let current = match existing {
            None => String::new(),
            Some(obj) => {
                let blob = get_bytes(&obj, "payload_blob")?;
                let aad = format_aad("drafts", account_id, &chat_id.to_string());
                let plain = keys.open(&blob, &aad)?;
                String::from_utf8(plain).map_err(|e| {
                    StorageError::InvalidInput(format!("Invalid UTF-8 draft: {e}"))
                })?
            }
        };
        if current != expected {
            tx.done().await.map_err(map_rexie)?;
            return Ok(false);
        }
        if replacement.trim().is_empty() {
            store.delete(JsValue::from_str(&key)).await.map_err(map_rexie)?;
        } else {
            let aad = format_aad("drafts", account_id, &chat_id.to_string());
            let blob = keys.seal(replacement.as_bytes(), &aad)?;
            let obj = js_obj(&[
                ("k", JsValue::from_str(&key)),
                ("acc", JsValue::from_str(&account_id.to_string())),
                ("chat_id", JsValue::from_f64(chat_id as f64)),
                ("updated_ms", JsValue::from_f64(updated_ms as f64)),
                ("payload_blob", bytes_to_js(&blob)),
            ]);
            store.put(&obj, None).await.map_err(map_rexie)?;
        }
        tx.commit().await.map_err(map_rexie)?;
        Ok(true)
    }

    pub async fn list_drafts(
        &self,
        keys: &StorageKeys,
        account_id: i64,
    ) -> Result<Vec<StorageDraftEntry>, StorageError> {
        let WebBackend::IndexedDb(rexie) = &self.backend else {
            let WebBackend::Memory(mem) = &self.backend else {
                unreachable!();
            };
            return mem.list_drafts(keys, account_id);
        };
        let tx = rexie
            .transaction(&[STORE_DRAFTS], TransactionMode::ReadOnly)
            .map_err(map_rexie)?;
        let items = tx
            .store(STORE_DRAFTS)
            .map_err(map_rexie)?
            .index(IDX_BY_ACCOUNT)
            .map_err(map_rexie)?
            .get_all(
                Some(KeyRange::only(&JsValue::from_str(&account_id.to_string())).map_err(map_idb)?),
                None,
            )
            .await
            .map_err(map_rexie)?;
        tx.done().await.map_err(map_rexie)?;
        let mut out = Vec::new();
        for obj in items {
            let chat_id = get_f64(&obj, "chat_id").unwrap_or(0.0) as i64;
            let updated_ms = get_f64(&obj, "updated_ms").unwrap_or(0.0) as i64;
            let blob = get_bytes(&obj, "payload_blob")?;
            let aad = format_aad("drafts", account_id, &chat_id.to_string());
            let plain = keys.open(&blob, &aad)?;
            let text = String::from_utf8(plain)
                .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 draft: {e}")))?;
            if !text.trim().is_empty() {
                out.push(StorageDraftEntry {
                    chat_id,
                    text,
                    updated_ms,
                });
            }
        }
        out.sort_by_key(|d| d.chat_id);
        Ok(out)
    }

    pub async fn purge_chat(&mut self, account_id: i64, chat_id: i64) -> Result<(), StorageError> {
        if let WebBackend::IndexedDb(rexie) = &self.backend {
            let tx = rexie
                .transaction(
                    &[
                        STORE_MESSAGES,
                        STORE_SEARCH_TOKENS,
                        STORE_CHAT_STATE,
                        STORE_DRAFTS,
                        STORE_MESSAGE_FACETS,
                        STORE_MESSAGE_FACT_ROWS,
                    ],
                    TransactionMode::ReadWrite,
                )
                .map_err(map_rexie)?;
            let msg_store = tx.store(STORE_MESSAGES).map_err(map_rexie)?;
            let tok_store = tx.store(STORE_SEARCH_TOKENS).map_err(map_rexie)?;
            let prefix = format!("m:{account_id}:{chat_id}:");
            let upper = format!("m:{account_id}:{chat_id}:\u{ffff}");
            let range = KeyRange::bound(
                &JsValue::from_str(&prefix),
                &JsValue::from_str(&upper),
                Some(false),
                Some(true),
            )
            .map_err(map_idb)?;
            for k in msg_store.get_all_keys(Some(range), None).await.map_err(map_rexie)? {
                msg_store.delete(k).await.map_err(map_rexie)?;
            }

            let tok_prefix = format!("{account_id}:{chat_id}:");
            let tok_upper = format!("{account_id}:{chat_id}:\u{ffff}");
            let tok_range = KeyRange::bound(
                &JsValue::from_str(&tok_prefix),
                &JsValue::from_str(&tok_upper),
                Some(false),
                Some(true),
            )
            .map_err(map_idb)?;
            for k in tok_store
                .index(IDX_BY_MSG)
                .map_err(map_rexie)?
                .get_all_keys(Some(tok_range), None)
                .await
                .map_err(map_rexie)?
            {
                tok_store.delete(k).await.map_err(map_rexie)?;
            }
            let chat_key = JsValue::from_str(&format!("{account_id}:{chat_id}"));
            tx.store(STORE_CHAT_STATE)
                .map_err(map_rexie)?
                .delete(chat_key.clone())
                .await
                .map_err(map_rexie)?;
            tx.store(STORE_DRAFTS)
                .map_err(map_rexie)?
                .delete(chat_key)
                .await
                .map_err(map_rexie)?;
            let facet_store = tx.store(STORE_MESSAGE_FACETS).map_err(map_rexie)?;
            for &(_, key) in ALL_FACETS {
                facet_store
                    .delete(JsValue::from_str(&format!("{account_id}:{chat_id}:{key}")))
                    .await
                    .map_err(map_rexie)?;
            }
            let fact_store = tx.store(STORE_MESSAGE_FACT_ROWS).map_err(map_rexie)?;
            let fact_range = KeyRange::bound(
                &JsValue::from_str(&tok_prefix),
                &JsValue::from_str(&tok_upper),
                Some(false),
                Some(true),
            )
            .map_err(map_idb)?;
            for k in fact_store
                .index(IDX_BY_MSG)
                .map_err(map_rexie)?
                .get_all_keys(Some(fact_range), None)
                .await
                .map_err(map_rexie)?
            {
                fact_store.delete(k).await.map_err(map_rexie)?;
            }
            tx.commit().await.map_err(map_rexie)?;
        } else if let WebBackend::Memory(mem) = &mut self.backend {
            mem.purge_chat(account_id, chat_id);
        }
        let sender_prefix = format!("{account_id}_{chat_id}_");
        self.delete_kv_prefix(account_id, StorageCacheKind::SenderPlaintexts, &sender_prefix)
            .await?;
        let legacy_sender_prefix = format!("0_{chat_id}_");
        self.delete_kv_prefix(0, StorageCacheKind::SenderPlaintexts, &legacy_sender_prefix)
            .await?;
        self.delete_kv(
            account_id,
            StorageCacheKind::LegacyMessages,
            &format!("{account_id}_{chat_id}"),
        )
        .await?;
        self.delete_kv(0, StorageCacheKind::LegacyMessages, &chat_id.to_string())
            .await?;
        self.delete_kv(account_id, StorageCacheKind::ChatMedia, &format!("chat_{chat_id}"))
            .await?;
        self.delete_kv(0, StorageCacheKind::ChatMedia, &format!("chat_{chat_id}"))
            .await?;
        Ok(())
    }

    pub async fn erase_account(&mut self, account_id: i64) -> Result<(), StorageError> {
        if let WebBackend::IndexedDb(rexie) = &self.backend {
            let acc_range =
                KeyRange::only(&JsValue::from_str(&account_id.to_string())).map_err(map_idb)?;
            let tx = rexie
                .transaction(
                    &[
                        STORE_CHATS,
                        STORE_MESSAGES,
                        STORE_SEARCH_TOKENS,
                        STORE_CHAT_STATE,
                        STORE_DRAFTS,
                        STORE_CACHE_KV,
                        STORE_MESSAGE_FACETS,
                        STORE_MESSAGE_FACT_ROWS,
                    ],
                    TransactionMode::ReadWrite,
                )
                .map_err(map_rexie)?;
            for name in [
                STORE_CHATS,
                STORE_MESSAGES,
                STORE_SEARCH_TOKENS,
                STORE_CHAT_STATE,
                STORE_DRAFTS,
                STORE_CACHE_KV,
                STORE_MESSAGE_FACETS,
                STORE_MESSAGE_FACT_ROWS,
            ] {
                let store = tx.store(name).map_err(map_rexie)?;
                let keys_to_del = store
                    .index(IDX_BY_ACCOUNT)
                    .map_err(map_rexie)?
                    .get_all_keys(Some(acc_range.clone()), None)
                    .await
                    .map_err(map_rexie)?;
                for k in keys_to_del {
                    store.delete(k).await.map_err(map_rexie)?;
                }
            }
            tx.commit().await.map_err(map_rexie)?;
        } else if let WebBackend::Memory(mem) = &mut self.backend {
            mem.erase_account(account_id);
        }
        self.hot_mirror.borrow_mut().erase_account(account_id);
        self.ui_chats_mirror.borrow_mut().remove(&account_id);
        Ok(())
    }
}

async fn delete_idb_message(
    msg_store: &Store,
    tok_store: &Store,
    account_id: i64,
    chat_id: i64,
    msg_id: i64,
) -> Result<(), StorageError> {
    let msg_key = format!("{account_id}:{chat_id}:{msg_id}");
    let range = KeyRange::only(&JsValue::from_str(&msg_key)).map_err(map_idb)?;
    for k in msg_store
        .index(IDX_BY_MSG)
        .map_err(map_rexie)?
        .get_all_keys(Some(range.clone()), None)
        .await
        .map_err(map_rexie)?
    {
        msg_store.delete(k).await.map_err(map_rexie)?;
    }
    for k in tok_store
        .index(IDX_BY_MSG)
        .map_err(map_rexie)?
        .get_all_keys(Some(range), None)
        .await
        .map_err(map_rexie)?
    {
        tok_store.delete(k).await.map_err(map_rexie)?;
    }
    Ok(())
}

fn is_idb_row_visible(obj: &JsValue, now_ms: i64) -> bool {
    if get_bool(obj, "is_deleted") {
        return false;
    }
    if let Ok(exp) = get_f64(obj, "expires_at_ms") {
        if (exp as i64) <= now_ms {
            return false;
        }
    }
    true
}

fn decrypt_idb_message(
    keys: &StorageKeys,
    account_id: i64,
    chat_id: i64,
    order_key: &str,
    obj: &JsValue,
    watermarks: &[(i64, i64)],
) -> Result<StorageMessageRow, StorageError> {
    let msg_id = get_str(obj, "msg_id_str")?
        .parse::<i64>()
        .map_err(|_| StorageError::InvalidInput("Corrupt msg_id in IDB".to_owned()))?;
    let sender_id = get_str(obj, "sender_id_str")?
        .parse::<i64>()
        .unwrap_or(0);
    let blob = get_bytes(obj, "payload_blob")?;
    let aad = format_aad("messages", account_id, &format!("{chat_id}:{msg_id}"));
    let plain = keys.open(&blob, &aad)?;
    let payload_json = String::from_utf8(plain)
        .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 message JSON: {e}")))?;
    let read_by_watermark = msg_id > 0
        && watermarks
            .iter()
            .any(|&(reader_id, high)| sender_id != reader_id && msg_id <= high);
    Ok(StorageMessageRow {
        msg_id,
        sender_id,
        payload_json,
        read_by_watermark,
        order_key: order_key.to_owned(),
    })
}

fn parse_cache_kind(raw: &str) -> Option<StorageCacheKind> {
    match raw {
        "contacts" => Some(StorageCacheKind::Contacts),
        "profiles" => Some(StorageCacheKind::Profiles),
        "feed" => Some(StorageCacheKind::Feed),
        "stickers" => Some(StorageCacheKind::Stickers),
        "legacy_messages" => Some(StorageCacheKind::LegacyMessages),
        "sender_plaintexts" => Some(StorageCacheKind::SenderPlaintexts),
        "chat_media" => Some(StorageCacheKind::ChatMedia),
        "meta_flags" => Some(StorageCacheKind::MetaFlags),
        _ => None,
    }
}

fn js_obj(entries: &[(&str, JsValue)]) -> JsValue {
    let obj = Object::new();
    for (k, v) in entries {
        let _ = Reflect::set(&obj, &JsValue::from_str(k), v);
    }
    obj.into()
}

fn bytes_to_js(bytes: &[u8]) -> JsValue {
    Uint8Array::from(bytes).into()
}

fn get_str(obj: &JsValue, prop: &str) -> Result<String, StorageError> {
    Reflect::get(obj, &JsValue::from_str(prop))
        .ok()
        .and_then(|v| v.as_string())
        .ok_or_else(|| StorageError::Io(format!("Missing string property {prop} in IDB record")))
}

fn get_f64(obj: &JsValue, prop: &str) -> Result<f64, StorageError> {
    Reflect::get(obj, &JsValue::from_str(prop))
        .ok()
        .and_then(|v| v.as_f64())
        .ok_or_else(|| StorageError::Io(format!("Missing numeric property {prop} in IDB record")))
}

fn get_bool(obj: &JsValue, prop: &str) -> bool {
    Reflect::get(obj, &JsValue::from_str(prop))
        .ok()
        .and_then(|v| v.as_bool())
        .unwrap_or(false)
}

fn get_bytes(obj: &JsValue, prop: &str) -> Result<Vec<u8>, StorageError> {
    let val = Reflect::get(obj, &JsValue::from_str(prop))
        .map_err(|_| StorageError::Io(format!("Missing property {prop} in IDB record")))?;
    if let Ok(arr) = val.dyn_into::<Uint8Array>() {
        return Ok(arr.to_vec());
    }
    Err(StorageError::Io(format!("Property {prop} is not a Uint8Array")))
}

fn map_rexie(err: rexie::Error) -> StorageError {
    StorageError::Io(format!("IndexedDB error: {err}"))
}

fn map_idb(err: impl std::fmt::Display) -> StorageError {
    StorageError::Io(format!("IndexedDB range error: {err}"))
}
