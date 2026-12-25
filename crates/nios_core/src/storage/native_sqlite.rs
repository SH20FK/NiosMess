use std::collections::HashMap;
use std::path::Path;

use rusqlite::{params, Connection, OpenFlags, OptionalExtension, TransactionBehavior};

use super::crypto_envelope::{
    format_aad, StorageKeys, STORAGE_KEY_CHECK_AAD, STORAGE_KEY_CHECK_PLAINTEXT,
};
use super::fact_extractor::{extract_facts, FACET_HAS_AMOUNT, FACET_HAS_DATE, FACET_HAS_LINK};
use super::facet_index::{
    deserialize_bitmap, fact_kind_for_mask, msg_id_to_u32, serialize_bitmap, ALL_FACETS,
    StorageFacetCounts, StorageFacetHit,
};
use super::memory_store::{encode_anchor_json, parse_anchor_json};
use super::order_key::{build_order_key, resolve_client_id};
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

pub const NATIVE_SCHEMA_VERSION: u32 = 1;

fn ensure_chats_ui_row_blob_column(conn: &Connection) -> Result<(), StorageError> {
    let mut has_col = false;
    let mut stmt = conn
        .prepare("PRAGMA table_info(chats)")
        .map_err(map_sql_err)?;
    let mut rows = stmt.query([]).map_err(map_sql_err)?;
    while let Some(r) = rows.next().map_err(map_sql_err)? {
        let name: String = r.get(1).map_err(map_sql_err)?;
        if name == "ui_row_blob" {
            has_col = true;
            break;
        }
    }
    if !has_col {
        conn.execute("ALTER TABLE chats ADD COLUMN ui_row_blob BLOB", [])
            .map_err(map_sql_err)?;
    }
    Ok(())
}

const SCHEMA_SQL: &str = r#"
CREATE TABLE IF NOT EXISTS meta (
    k TEXT PRIMARY KEY,
    v BLOB NOT NULL
);

CREATE TABLE IF NOT EXISTS chats (
    account_id INTEGER NOT NULL,
    chat_id INTEGER NOT NULL,
    sort_order INTEGER NOT NULL,
    is_secret INTEGER NOT NULL,
    is_pinned INTEGER NOT NULL,
    last_activity_ms INTEGER NOT NULL,
    payload_blob BLOB NOT NULL,
    PRIMARY KEY (account_id, chat_id)
);
CREATE INDEX IF NOT EXISTS idx_chats_order
    ON chats(account_id, sort_order ASC, chat_id ASC);

CREATE TABLE IF NOT EXISTS messages (
    account_id INTEGER NOT NULL,
    chat_id INTEGER NOT NULL,
    msg_id INTEGER NOT NULL,
    client_msg_id TEXT,
    sender_id INTEGER NOT NULL,
    sent_micros INTEGER NOT NULL,
    order_key TEXT NOT NULL,
    is_deleted INTEGER NOT NULL DEFAULT 0,
    expires_at_ms INTEGER,
    payload_blob BLOB NOT NULL,
    PRIMARY KEY (account_id, chat_id, msg_id)
);
CREATE INDEX IF NOT EXISTS idx_messages_order
    ON messages(account_id, chat_id, order_key);
CREATE INDEX IF NOT EXISTS idx_messages_client
    ON messages(account_id, chat_id, client_msg_id)
    WHERE client_msg_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS message_search_tokens (
    account_id INTEGER NOT NULL,
    token INTEGER NOT NULL,
    sent_micros INTEGER NOT NULL,
    chat_id INTEGER NOT NULL,
    msg_id INTEGER NOT NULL,
    PRIMARY KEY (account_id, token, sent_micros, chat_id, msg_id)
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS idx_search_tokens_msg
    ON message_search_tokens(account_id, chat_id, msg_id);

CREATE TABLE IF NOT EXISTS chat_state (
    account_id INTEGER NOT NULL,
    chat_id INTEGER NOT NULL,
    highest_server_id INTEGER NOT NULL DEFAULT 0,
    anchor_blob BLOB,
    read_watermarks_blob BLOB,
    PRIMARY KEY (account_id, chat_id)
);

CREATE TABLE IF NOT EXISTS drafts (
    account_id INTEGER NOT NULL,
    chat_id INTEGER NOT NULL,
    updated_ms INTEGER NOT NULL,
    payload_blob BLOB NOT NULL,
    PRIMARY KEY (account_id, chat_id)
);

CREATE TABLE IF NOT EXISTS cache_kv (
    account_id INTEGER NOT NULL,
    kind TEXT NOT NULL,
    entry_key TEXT NOT NULL,
    updated_ms INTEGER NOT NULL,
    payload_blob BLOB NOT NULL,
    PRIMARY KEY (account_id, kind, entry_key)
);

CREATE TABLE IF NOT EXISTS message_facets (
    account_id INTEGER NOT NULL,
    chat_id INTEGER NOT NULL,
    facet_key TEXT NOT NULL,
    bitmap_blob BLOB NOT NULL,
    updated_at INTEGER NOT NULL,
    PRIMARY KEY (account_id, chat_id, facet_key)
);

CREATE TABLE IF NOT EXISTS message_fact_rows (
    account_id INTEGER NOT NULL,
    chat_id INTEGER NOT NULL,
    msg_id INTEGER NOT NULL,
    kind INTEGER NOT NULL,
    norm_version INTEGER NOT NULL,
    norm_blob BLOB NOT NULL,
    norm_display_blob BLOB NOT NULL,
    created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_fact_rows_chat_kind
    ON message_fact_rows(account_id, chat_id, kind, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_fact_rows_msg
    ON message_fact_rows(account_id, chat_id, msg_id);
"#;

pub struct NativeSqliteStore {
    conn: Connection,
    db_path: String,
}

impl NativeSqliteStore {
    pub fn open(db_path: &str, keys: &StorageKeys) -> Result<Self, StorageError> {
        let trimmed = db_path.trim();
        let conn = if trimmed == ":memory:" {
            Connection::open_in_memory().map_err(map_sql_err)?
        } else {
            let path = Path::new(trimmed);
            if let Some(parent) = path.parent().filter(|p| !p.as_os_str().is_empty()) {
                std::fs::create_dir_all(parent)
                    .map_err(|e| StorageError::Io(format!("Failed to create storage dir: {e}")))?;
            }
            Connection::open(path).map_err(map_sql_err)?
        };

        conn.busy_timeout(std::time::Duration::from_secs(5))
            .map_err(map_sql_err)?;
        if trimmed != ":memory:" {
            conn.pragma_update(None, "journal_mode", "WAL")
                .map_err(map_sql_err)?;
            conn.pragma_update(None, "synchronous", "NORMAL")
                .map_err(map_sql_err)?;
        }
        conn.pragma_update(None, "temp_store", "MEMORY")
            .map_err(map_sql_err)?;
        conn.pragma_update(None, "foreign_keys", "ON")
            .map_err(map_sql_err)?;

        conn.execute_batch(SCHEMA_SQL).map_err(map_sql_err)?;
        ensure_chats_ui_row_blob_column(&conn)?;

        let store = Self {
            conn,
            db_path: trimmed.to_owned(),
        };
        store.verify_or_initialize_meta(keys)?;
        Ok(store)
    }

    /// Opens a concurrent WAL read-only connection so UI-thread synchronous lookups
    /// (`get_chats_sync`, `get_kv_sync`, `contains_message_sync`) never wait behind a background writer.
    pub fn open_readonly(db_path: &str) -> Result<Option<Self>, StorageError> {
        let trimmed = db_path.trim();
        if trimmed == ":memory:" {
            return Ok(None);
        }
        let conn = Connection::open_with_flags(
            Path::new(trimmed),
            OpenFlags::SQLITE_OPEN_READ_ONLY | OpenFlags::SQLITE_OPEN_NO_MUTEX,
        )
        .map_err(map_sql_err)?;
        conn.busy_timeout(std::time::Duration::from_secs(5))
            .map_err(map_sql_err)?;
        conn.pragma_update(None, "temp_store", "MEMORY")
            .map_err(map_sql_err)?;
        Ok(Some(Self {
            conn,
            db_path: trimmed.to_owned(),
        }))
    }

    fn verify_or_initialize_meta(&self, keys: &StorageKeys) -> Result<(), StorageError> {
        let existing_check: Option<Vec<u8>> = self
            .conn
            .query_row("SELECT v FROM meta WHERE k = 'key_check'", [], |row| row.get(0))
            .optional()
            .map_err(map_sql_err)?;

        if let Some(blob) = existing_check {
            let plain = keys.open(&blob, STORAGE_KEY_CHECK_AAD.as_bytes())?;
            if plain.as_slice() != STORAGE_KEY_CHECK_PLAINTEXT {
                return Err(StorageError::AuthenticationFailed(
                    "Storage key check payload mismatch".to_owned(),
                ));
            }
            return Ok(());
        }

        let sealed_check = keys.seal(
            STORAGE_KEY_CHECK_PLAINTEXT,
            STORAGE_KEY_CHECK_AAD.as_bytes(),
        )?;
        self.conn
            .execute(
                "INSERT OR REPLACE INTO meta(k, v) VALUES ('key_check', ?1)",
                params![sealed_check],
            )
            .map_err(map_sql_err)?;
        self.conn
            .execute(
                "INSERT OR REPLACE INTO meta(k, v) VALUES ('schema_version', ?1)",
                params![NATIVE_SCHEMA_VERSION.to_le_bytes().to_vec()],
            )
            .map_err(map_sql_err)?;
        Ok(())
    }

    pub fn get_meta_flag(&self, key: &str) -> Result<bool, StorageError> {
        let val: Option<Vec<u8>> = self
            .conn
            .query_row("SELECT v FROM meta WHERE k = ?1", params![key], |row| row.get(0))
            .optional()
            .map_err(map_sql_err)?;
        Ok(val.is_some_and(|v| v.first().copied() == Some(1)))
    }

    pub fn set_meta_flag(&self, key: &str, value: bool) -> Result<(), StorageError> {
        let byte = if value { vec![1u8] } else { vec![0u8] };
        self.conn
            .execute(
                "INSERT OR REPLACE INTO meta(k, v) VALUES (?1, ?2)",
                params![key, byte],
            )
            .map_err(map_sql_err)?;
        Ok(())
    }

    pub fn stats(&self) -> Result<StorageRuntimeStats, StorageError> {
        let message_count: i64 = self
            .conn
            .query_row("SELECT COUNT(*) FROM messages WHERE is_deleted = 0", [], |r| r.get(0))
            .map_err(map_sql_err)?;
        let chat_count: i64 = self
            .conn
            .query_row("SELECT COUNT(*) FROM chats", [], |r| r.get(0))
            .map_err(map_sql_err)?;
        let search_token_count: i64 = self
            .conn
            .query_row("SELECT COUNT(*) FROM message_search_tokens", [], |r| r.get(0))
            .map_err(map_sql_err)?;
        let hive_migrated_v1 = self.get_meta_flag("hive_migrated_v1")?;

        Ok(StorageRuntimeStats {
            backend: "sqlite".to_owned(),
            schema_version: NATIVE_SCHEMA_VERSION,
            db_path: self.db_path.clone(),
            message_count,
            chat_count,
            search_token_count,
            hive_migrated_v1,
        })
    }

    pub fn save_chats(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        rows: &[StorageChatRecord],
    ) -> Result<(), StorageError> {
        let tx = self
            .conn
            .transaction_with_behavior(TransactionBehavior::Immediate)
            .map_err(map_sql_err)?;
        tx.execute("DELETE FROM chats WHERE account_id = ?1", params![account_id])
            .map_err(map_sql_err)?;
        {
            let mut stmt = tx
                .prepare_cached(
                    "INSERT INTO chats(account_id, chat_id, sort_order, is_secret, is_pinned, last_activity_ms, payload_blob, ui_row_blob)
                     VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)",
                )
                .map_err(map_sql_err)?;
            for row in rows {
                let aad = format_aad("chats", account_id, &row.chat_id.to_string());
                let blob = keys.seal(row.payload_json.as_bytes(), &aad)?;
                let ui_row = crate::ui_vm::projector::project_chat_row(row);
                let ui_json = serde_json::to_vec(&ui_row)
                    .map_err(|e| StorageError::Io(format!("Failed to encode UiChatRow: {e}")))?;
                let ui_aad = format_aad("chats_ui", account_id, &row.chat_id.to_string());
                let ui_blob = keys.seal(&ui_json, &ui_aad)?;
                stmt.execute(params![
                    account_id,
                    row.chat_id,
                    row.sort_order,
                    i64::from(row.is_secret),
                    i64::from(row.is_pinned),
                    row.last_activity_ms,
                    blob,
                    ui_blob,
                ])
                .map_err(map_sql_err)?;
            }
        }
        tx.commit().map_err(map_sql_err)?;
        Ok(())
    }

    pub fn get_chats(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        limit: Option<u32>,
    ) -> Result<Vec<String>, StorageError> {
        let mut out = Vec::new();
        if let Some(lim) = limit {
            let mut stmt = self
                .conn
                .prepare_cached(
                    "SELECT chat_id, payload_blob FROM chats WHERE account_id = ?1
                     ORDER BY sort_order ASC, chat_id ASC LIMIT ?2",
                )
                .map_err(map_sql_err)?;
            let mut rows = stmt
                .query(params![account_id, i64::from(lim)])
                .map_err(map_sql_err)?;
            while let Some(row) = rows.next().map_err(map_sql_err)? {
                let chat_id: i64 = row.get(0).map_err(map_sql_err)?;
                let blob: Vec<u8> = row.get(1).map_err(map_sql_err)?;
                let aad = format_aad("chats", account_id, &chat_id.to_string());
                let plain = keys.open(&blob, &aad)?;
                let text = String::from_utf8(plain).map_err(|e| {
                    StorageError::InvalidInput(format!("Invalid UTF-8 chat JSON: {e}"))
                })?;
                out.push(text);
            }
        } else {
            let mut stmt = self
                .conn
                .prepare_cached(
                    "SELECT chat_id, payload_blob FROM chats WHERE account_id = ?1
                     ORDER BY sort_order ASC, chat_id ASC",
                )
                .map_err(map_sql_err)?;
            let mut rows = stmt.query(params![account_id]).map_err(map_sql_err)?;
            while let Some(row) = rows.next().map_err(map_sql_err)? {
                let chat_id: i64 = row.get(0).map_err(map_sql_err)?;
                let blob: Vec<u8> = row.get(1).map_err(map_sql_err)?;
                let aad = format_aad("chats", account_id, &chat_id.to_string());
                let plain = keys.open(&blob, &aad)?;
                let text = String::from_utf8(plain).map_err(|e| {
                    StorageError::InvalidInput(format!("Invalid UTF-8 chat JSON: {e}"))
                })?;
                out.push(text);
            }
        }
        Ok(out)
    }

    pub fn get_chats_ui(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        limit: Option<u32>,
    ) -> Result<Vec<crate::ui_vm::UiChatRow>, StorageError> {
        let mut out = Vec::new();
        let sql_limited = "SELECT chat_id, is_secret, is_pinned, last_activity_ms, ui_row_blob, payload_blob
             FROM chats WHERE account_id = ?1
             ORDER BY sort_order ASC, chat_id ASC LIMIT ?2";
        let sql_all = "SELECT chat_id, is_secret, is_pinned, last_activity_ms, ui_row_blob, payload_blob
             FROM chats WHERE account_id = ?1
             ORDER BY sort_order ASC, chat_id ASC";
        let mut process_row = |row: &rusqlite::Row<'_>| -> Result<(), StorageError> {
            let chat_id: i64 = row.get(0).map_err(map_sql_err)?;
            let is_secret: i64 = row.get(1).map_err(map_sql_err)?;
            let is_pinned: i64 = row.get(2).map_err(map_sql_err)?;
            let last_activity_ms: i64 = row.get(3).map_err(map_sql_err)?;
            let ui_blob: Option<Vec<u8>> = row.get(4).map_err(map_sql_err)?;
            if let Some(b) = ui_blob {
                let ui_aad = format_aad("chats_ui", account_id, &chat_id.to_string());
                if let Ok(plain) = keys.open(&b, &ui_aad) {
                    if let Ok(ui_row) = serde_json::from_slice::<crate::ui_vm::UiChatRow>(&plain) {
                        out.push(ui_row);
                        return Ok(());
                    }
                }
            }
            let blob: Vec<u8> = row.get(5).map_err(map_sql_err)?;
            let aad = format_aad("chats", account_id, &chat_id.to_string());
            let plain = keys.open(&blob, &aad)?;
            let payload_json = String::from_utf8(plain).map_err(|e| {
                StorageError::InvalidInput(format!("Invalid UTF-8 chat JSON: {e}"))
            })?;
            let rec = StorageChatRecord {
                chat_id,
                sort_order: 0,
                is_secret: is_secret != 0,
                is_pinned: is_pinned != 0,
                last_activity_ms,
                payload_json,
            };
            out.push(crate::ui_vm::projector::project_chat_row(&rec));
            Ok(())
        };
        if let Some(lim) = limit {
            let mut stmt = self.conn.prepare_cached(sql_limited).map_err(map_sql_err)?;
            let mut rows = stmt
                .query(params![account_id, i64::from(lim)])
                .map_err(map_sql_err)?;
            while let Some(r) = rows.next().map_err(map_sql_err)? {
                process_row(r)?;
            }
        } else {
            let mut stmt = self.conn.prepare_cached(sql_all).map_err(map_sql_err)?;
            let mut rows = stmt.query(params![account_id]).map_err(map_sql_err)?;
            while let Some(r) = rows.next().map_err(map_sql_err)? {
                process_row(r)?;
            }
        }
        Ok(out)
    }

    pub fn put_kv(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: &str,
        value: &str,
        updated_ms: i64,
    ) -> Result<(), StorageError> {
        let aad = format_aad(kind.as_str(), account_id, entry_key);
        let blob = keys.seal(value.as_bytes(), &aad)?;
        self.conn
            .prepare_cached(
                "INSERT OR REPLACE INTO cache_kv(account_id, kind, entry_key, updated_ms, payload_blob)
                 VALUES (?1, ?2, ?3, ?4, ?5)",
            )
            .map_err(map_sql_err)?
            .execute(params![account_id, kind.as_str(), entry_key, updated_ms, blob])
            .map_err(map_sql_err)?;
        Ok(())
    }

    pub fn get_kv(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: &str,
    ) -> Result<Option<String>, StorageError> {
        let blob: Option<Vec<u8>> = self
            .conn
            .prepare_cached(
                "SELECT payload_blob FROM cache_kv WHERE account_id = ?1 AND kind = ?2 AND entry_key = ?3",
            )
            .map_err(map_sql_err)?
            .query_row(params![account_id, kind.as_str(), entry_key], |r| r.get(0))
            .optional()
            .map_err(map_sql_err)?;
        let Some(blob) = blob else {
            return Ok(None);
        };
        let aad = format_aad(kind.as_str(), account_id, entry_key);
        let plain = keys.open(&blob, &aad)?;
        let text = String::from_utf8(plain)
            .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 KV value: {e}")))?;
        Ok(Some(text))
    }

    pub fn list_kv_prefix(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        kind: StorageCacheKind,
        prefix: &str,
    ) -> Result<Vec<StorageKvEntry>, StorageError> {
        let upper = format!("{prefix}\u{ffff}");
        let mut stmt = self
            .conn
            .prepare_cached(
                "SELECT entry_key, updated_ms, payload_blob FROM cache_kv
                 WHERE account_id = ?1 AND kind = ?2 AND entry_key >= ?3 AND entry_key < ?4
                 ORDER BY entry_key ASC",
            )
            .map_err(map_sql_err)?;
        let mut rows = stmt
            .query(params![account_id, kind.as_str(), prefix, upper])
            .map_err(map_sql_err)?;
        let mut out = Vec::new();
        while let Some(row) = rows.next().map_err(map_sql_err)? {
            let entry_key: String = row.get(0).map_err(map_sql_err)?;
            let updated_ms: i64 = row.get(1).map_err(map_sql_err)?;
            let blob: Vec<u8> = row.get(2).map_err(map_sql_err)?;
            let aad = format_aad(kind.as_str(), account_id, &entry_key);
            let plain = keys.open(&blob, &aad)?;
            let value = String::from_utf8(plain).map_err(|e| {
                StorageError::InvalidInput(format!("Invalid UTF-8 KV value: {e}"))
            })?;
            out.push(StorageKvEntry {
                entry_key,
                value,
                updated_ms,
            });
        }
        Ok(out)
    }

    pub fn delete_kv(
        &self,
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: &str,
    ) -> Result<(), StorageError> {
        self.conn
            .prepare_cached(
                "DELETE FROM cache_kv WHERE account_id = ?1 AND kind = ?2 AND entry_key = ?3",
            )
            .map_err(map_sql_err)?
            .execute(params![account_id, kind.as_str(), entry_key])
            .map_err(map_sql_err)?;
        Ok(())
    }

    pub fn delete_kv_prefix(
        &self,
        account_id: i64,
        kind: StorageCacheKind,
        prefix: &str,
    ) -> Result<(), StorageError> {
        let upper = format!("{prefix}\u{ffff}");
        self.conn
            .prepare_cached(
                "DELETE FROM cache_kv WHERE account_id = ?1 AND kind = ?2 AND entry_key >= ?3 AND entry_key < ?4",
            )
            .map_err(map_sql_err)?
            .execute(params![account_id, kind.as_str(), prefix, upper])
            .map_err(map_sql_err)?;
        Ok(())
    }

    pub fn clear_kv_kind(
        &self,
        account_id: Option<i64>,
        kind: StorageCacheKind,
    ) -> Result<(), StorageError> {
        if let Some(acc) = account_id {
            self.conn
                .execute(
                    "DELETE FROM cache_kv WHERE account_id = ?1 AND kind = ?2",
                    params![acc, kind.as_str()],
                )
                .map_err(map_sql_err)?;
        } else {
            self.conn
                .execute("DELETE FROM cache_kv WHERE kind = ?1", params![kind.as_str()])
                .map_err(map_sql_err)?;
        }
        Ok(())
    }

    pub fn clear_all_chats(&self) -> Result<(), StorageError> {
        self.conn.execute("DELETE FROM chats", []).map_err(map_sql_err)?;
        Ok(())
    }

    pub fn write_messages(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        messages: &[StorageMessageRecord],
        remove_ids: &[i64],
        now_ms: i64,
    ) -> Result<StorageWindowBounds, StorageError> {
        let tx = self
            .conn
            .transaction_with_behavior(TransactionBehavior::Immediate)
            .map_err(map_sql_err)?;

        if !remove_ids.is_empty() {
            let mut del_msg = tx
                .prepare_cached(
                    "DELETE FROM messages WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3",
                )
                .map_err(map_sql_err)?;
            let mut del_tok = tx
                .prepare_cached(
                    "DELETE FROM message_search_tokens WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3",
                )
                .map_err(map_sql_err)?;
            let mut del_facts = tx
                .prepare_cached(
                    "DELETE FROM message_fact_rows WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3",
                )
                .map_err(map_sql_err)?;
            for &id in remove_ids {
                del_msg.execute(params![account_id, chat_id, id]).map_err(map_sql_err)?;
                del_tok.execute(params![account_id, chat_id, id]).map_err(map_sql_err)?;
                del_facts.execute(params![account_id, chat_id, id]).map_err(map_sql_err)?;
            }
        }

        let mut facet_bitmaps: HashMap<&'static str, RoaringBitmap> = HashMap::new();
        for &(_, key) in ALL_FACETS {
            let blob: Option<Vec<u8>> = tx
                .query_row(
                    "SELECT bitmap_blob FROM message_facets
                     WHERE account_id = ?1 AND chat_id = ?2 AND facet_key = ?3",
                    params![account_id, chat_id, key],
                    |r| r.get(0),
                )
                .optional()
                .map_err(map_sql_err)?;
            let bm = match blob {
                Some(b) => {
                    let aad = format_aad("facet_bitmap", account_id, &format!("{chat_id}:{key}"));
                    let plain = keys.open(&b, &aad)?;
                    deserialize_bitmap(&plain)?
                }
                None => RoaringBitmap::new(),
            };
            facet_bitmaps.insert(key, bm);
        }
        let mut facets_dirty = false;
        for &id in remove_ids {
            if let Some(u) = msg_id_to_u32(id) {
                for bm in facet_bitmaps.values_mut() {
                    if bm.remove(u) {
                        facets_dirty = true;
                    }
                }
            }
        }

        let mut max_new_server_id = 0i64;
        {
            let mut find_client = tx
                .prepare_cached(
                    "SELECT msg_id FROM messages WHERE account_id = ?1 AND chat_id = ?2 AND client_msg_id = ?3",
                )
                .map_err(map_sql_err)?;
            let mut del_msg = tx
                .prepare_cached(
                    "DELETE FROM messages WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3",
                )
                .map_err(map_sql_err)?;
            let mut del_tok = tx
                .prepare_cached(
                    "DELETE FROM message_search_tokens WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3",
                )
                .map_err(map_sql_err)?;
            let mut del_facts = tx
                .prepare_cached(
                    "DELETE FROM message_fact_rows WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3",
                )
                .map_err(map_sql_err)?;
            let mut upsert_msg = tx
                .prepare_cached(
                    "INSERT OR REPLACE INTO messages
                     (account_id, chat_id, msg_id, client_msg_id, sender_id, sent_micros, order_key, is_deleted, expires_at_ms, payload_blob)
                     VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10)",
                )
                .map_err(map_sql_err)?;
            let mut ins_tok = tx
                .prepare_cached(
                    "INSERT OR IGNORE INTO message_search_tokens(account_id, token, sent_micros, chat_id, msg_id)
                     VALUES (?1, ?2, ?3, ?4, ?5)",
                )
                .map_err(map_sql_err)?;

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
                    let prev_ids: Vec<i64> = {
                        let mut q = find_client
                            .query(params![account_id, chat_id, cid])
                            .map_err(map_sql_err)?;
                        let mut ids = Vec::new();
                        while let Some(r) = q.next().map_err(map_sql_err)? {
                            let existing_id: i64 = r.get(0).map_err(map_sql_err)?;
                            if existing_id != record.msg_id {
                                ids.push(existing_id);
                            }
                        }
                        ids
                    };
                    for old_id in prev_ids {
                        del_msg
                            .execute(params![account_id, chat_id, old_id])
                            .map_err(map_sql_err)?;
                        del_tok
                            .execute(params![account_id, chat_id, old_id])
                            .map_err(map_sql_err)?;
                        del_facts
                            .execute(params![account_id, chat_id, old_id])
                            .map_err(map_sql_err)?;
                    }
                }

                del_tok
                    .execute(params![account_id, chat_id, record.msg_id])
                    .map_err(map_sql_err)?;

                let order_key = build_order_key(
                    account_id,
                    chat_id,
                    record.sent_micros,
                    record.is_pending,
                    record.msg_id,
                );
                let aad = format_aad("messages", account_id, &format!("{chat_id}:{}", record.msg_id));
                let payload_blob = keys.seal(record.payload_json.as_bytes(), &aad)?;

                upsert_msg
                    .execute(params![
                        account_id,
                        chat_id,
                        record.msg_id,
                        client_id,
                        record.sender_id,
                        record.sent_micros,
                        order_key,
                        i64::from(record.is_deleted),
                        record.expires_at_ms,
                        payload_blob,
                    ])
                    .map_err(map_sql_err)?;

                let not_expired = record.expires_at_ms.is_none_or(|exp| exp > now_ms);
                tx.execute(
                    "DELETE FROM message_fact_rows WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3",
                    params![account_id, chat_id, record.msg_id],
                )
                .map_err(map_sql_err)?;
                if let Some(u) = msg_id_to_u32(record.msg_id) {
                    for bm in facet_bitmaps.values_mut() {
                        if bm.remove(u) {
                            facets_dirty = true;
                        }
                    }
                }
                if !record.is_deleted && not_expired {
                    let source = if record.search_text.trim().is_empty() {
                        extract_searchable_fields(&record.payload_json).join(" ")
                    } else {
                        record.search_text.clone()
                    };
                    for token in extract_index_hashes(keys.search_key(), &source) {
                        ins_tok
                            .execute(params![
                                account_id,
                                token,
                                record.sent_micros,
                                chat_id,
                                record.msg_id
                            ])
                            .map_err(map_sql_err)?;
                    }
                    let extracted = extract_facts(&source, record.sent_micros / 1000);
                    if let Some(u) = msg_id_to_u32(record.msg_id) {
                        for &(bit, key) in ALL_FACETS {
                            if (extracted.facet_mask & bit) != 0 {
                                if let Some(bm) = facet_bitmaps.get_mut(key) {
                                    if bm.insert(u) {
                                        facets_dirty = true;
                                    }
                                }
                            }
                        }
                    }
                    for fact in &extracted.facts {
                        let norm_aad = format_aad(
                            "fact_norm",
                            account_id,
                            &format!("{chat_id}:{}:{}", record.msg_id, fact.kind),
                        );
                        let disp_aad = format_aad(
                            "fact_disp",
                            account_id,
                            &format!("{chat_id}:{}:{}", record.msg_id, fact.kind),
                        );
                        let norm_sealed = keys.seal(&fact.norm_blob, &norm_aad)?;
                        let disp_sealed = keys.seal(fact.norm_display.as_bytes(), &disp_aad)?;
                        tx.execute(
                            "INSERT INTO message_fact_rows(account_id, chat_id, msg_id, kind, norm_version, norm_blob, norm_display_blob, created_at)
                             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)",
                            params![
                                account_id,
                                chat_id,
                                record.msg_id,
                                i64::from(fact.kind),
                                i64::from(fact.norm_version),
                                norm_sealed,
                                disp_sealed,
                                record.sent_micros,
                            ],
                        )
                        .map_err(map_sql_err)?;
                    }
                }
            }
        }

        if max_new_server_id > 0 {
            tx.execute(
                "INSERT INTO chat_state(account_id, chat_id, highest_server_id)
                 VALUES (?1, ?2, ?3)
                 ON CONFLICT(account_id, chat_id) DO UPDATE SET
                   highest_server_id = MAX(chat_state.highest_server_id, excluded.highest_server_id)",
                params![account_id, chat_id, max_new_server_id],
            )
            .map_err(map_sql_err)?;
        }

        if facets_dirty {
            for &(_, key) in ALL_FACETS {
                if let Some(bm) = facet_bitmaps.get(key) {
                    let raw = serialize_bitmap(bm)?;
                    let aad = format_aad("facet_bitmap", account_id, &format!("{chat_id}:{key}"));
                    let sealed = keys.seal(&raw, &aad)?;
                    tx.execute(
                        "INSERT OR REPLACE INTO message_facets(account_id, chat_id, facet_key, bitmap_blob, updated_at)
                         VALUES (?1, ?2, ?3, ?4, ?5)",
                        params![account_id, chat_id, key, sealed, now_ms],
                    )
                    .map_err(map_sql_err)?;
                }
            }
        }

        tx.commit().map_err(map_sql_err)?;
        self.window_bounds(account_id, chat_id, now_ms)
    }

    pub fn window_bounds(
        &self,
        account_id: i64,
        chat_id: i64,
        now_ms: i64,
    ) -> Result<StorageWindowBounds, StorageError> {
        let (stored_count, first_order_key, last_order_key): (i64, Option<String>, Option<String>) =
            self.conn
                .prepare_cached(
                    "SELECT COUNT(*), MIN(order_key), MAX(order_key) FROM messages
                     WHERE account_id = ?1 AND chat_id = ?2
                       AND is_deleted = 0 AND (expires_at_ms IS NULL OR expires_at_ms > ?3)",
                )
                .map_err(map_sql_err)?
                .query_row(params![account_id, chat_id, now_ms], |r| {
                    Ok((r.get(0)?, r.get(1)?, r.get(2)?))
                })
                .map_err(map_sql_err)?;

        let highest_server_id: i64 = self
            .conn
            .prepare_cached(
                "SELECT highest_server_id FROM chat_state WHERE account_id = ?1 AND chat_id = ?2",
            )
            .map_err(map_sql_err)?
            .query_row(params![account_id, chat_id], |r| r.get(0))
            .optional()
            .map_err(map_sql_err)?
            .unwrap_or(0);

        Ok(StorageWindowBounds {
            stored_count,
            highest_server_id,
            first_order_key,
            last_order_key,
        })
    }

    fn load_watermarks(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
    ) -> Result<Vec<(i64, i64)>, StorageError> {
        let blob: Option<Option<Vec<u8>>> = self
            .conn
            .prepare_cached(
                "SELECT read_watermarks_blob FROM chat_state WHERE account_id = ?1 AND chat_id = ?2",
            )
            .map_err(map_sql_err)?
            .query_row(params![account_id, chat_id], |r| r.get(0))
            .optional()
            .map_err(map_sql_err)?;
        let Some(Some(blob)) = blob else {
            return Ok(Vec::new());
        };
        let aad = format_aad("watermarks", account_id, &chat_id.to_string());
        let plain = keys.open(&blob, &aad)?;
        let map: HashMap<String, i64> = serde_json::from_slice(&plain)
            .map_err(|e| StorageError::InvalidInput(format!("Corrupt watermark JSON: {e}")))?;
        let mut out = Vec::with_capacity(map.len());
        for (reader_str, high) in map {
            if let Ok(reader_id) = reader_str.parse::<i64>() {
                out.push((reader_id, high));
            }
        }
        Ok(out)
    }

    pub fn mark_read_by(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        reader_id: i64,
        up_to_msg_id: Option<i64>,
    ) -> Result<(), StorageError> {
        let tx = self
            .conn
            .transaction_with_behavior(TransactionBehavior::Immediate)
            .map_err(map_sql_err)?;
        let existing: Option<(i64, Option<Vec<u8>>)> = tx
            .query_row(
                "SELECT highest_server_id, read_watermarks_blob FROM chat_state
                 WHERE account_id = ?1 AND chat_id = ?2",
                params![account_id, chat_id],
                |r| Ok((r.get(0)?, r.get(1)?)),
            )
            .optional()
            .map_err(map_sql_err)?;

        let (highest_server_id, existing_blob) = existing.unwrap_or((0, None));
        let target_high = up_to_msg_id.unwrap_or(highest_server_id);
        let aad = format_aad("watermarks", account_id, &chat_id.to_string());
        let mut map: HashMap<String, i64> = match existing_blob {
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

        tx.execute(
            "INSERT INTO chat_state(account_id, chat_id, highest_server_id, read_watermarks_blob)
             VALUES (?1, ?2, ?3, ?4)
             ON CONFLICT(account_id, chat_id) DO UPDATE SET
               read_watermarks_blob = excluded.read_watermarks_blob",
            params![account_id, chat_id, highest_server_id, sealed],
        )
        .map_err(map_sql_err)?;
        tx.commit().map_err(map_sql_err)?;
        Ok(())
    }

    pub fn read_history(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        limit: u32,
        before_order_key: Option<&str>,
        after_order_key: Option<&str>,
        now_ms: i64,
    ) -> Result<StorageHistoryPage, StorageError> {
        let bounds = self.window_bounds(account_id, chat_id, now_ms)?;
        let watermarks = self.load_watermarks(keys, account_id, chat_id)?;

        let mut raw_rows: Vec<(i64, i64, String, Vec<u8>)> = Vec::new();
        if let Some(after) = after_order_key {
            let mut stmt = self
                .conn
                .prepare_cached(
                    "SELECT msg_id, sender_id, order_key, payload_blob FROM messages
                     WHERE account_id = ?1 AND chat_id = ?2
                       AND order_key > ?3
                       AND (?4 IS NULL OR order_key < ?4)
                       AND is_deleted = 0 AND (expires_at_ms IS NULL OR expires_at_ms > ?5)
                     ORDER BY order_key ASC LIMIT ?6",
                )
                .map_err(map_sql_err)?;
            let mut rows = stmt
                .query(params![
                    account_id,
                    chat_id,
                    after,
                    before_order_key,
                    now_ms,
                    i64::from(limit),
                ])
                .map_err(map_sql_err)?;
            while let Some(r) = rows.next().map_err(map_sql_err)? {
                raw_rows.push((
                    r.get(0).map_err(map_sql_err)?,
                    r.get(1).map_err(map_sql_err)?,
                    r.get(2).map_err(map_sql_err)?,
                    r.get(3).map_err(map_sql_err)?,
                ));
            }
        } else {
            let mut stmt = self
                .conn
                .prepare_cached(
                    "SELECT msg_id, sender_id, order_key, payload_blob FROM messages
                     WHERE account_id = ?1 AND chat_id = ?2
                       AND (?3 IS NULL OR order_key < ?3)
                       AND is_deleted = 0 AND (expires_at_ms IS NULL OR expires_at_ms > ?4)
                     ORDER BY order_key DESC LIMIT ?5",
                )
                .map_err(map_sql_err)?;
            let mut rows = stmt
                .query(params![
                    account_id,
                    chat_id,
                    before_order_key,
                    now_ms,
                    i64::from(limit),
                ])
                .map_err(map_sql_err)?;
            while let Some(r) = rows.next().map_err(map_sql_err)? {
                raw_rows.push((
                    r.get(0).map_err(map_sql_err)?,
                    r.get(1).map_err(map_sql_err)?,
                    r.get(2).map_err(map_sql_err)?,
                    r.get(3).map_err(map_sql_err)?,
                ));
            }
            raw_rows.reverse();
        }

        let mut messages = Vec::with_capacity(raw_rows.len());
        for (msg_id, sender_id, order_key, blob) in raw_rows {
            let aad = format_aad("messages", account_id, &format!("{chat_id}:{msg_id}"));
            let plain = keys.open(&blob, &aad)?;
            let payload_json = String::from_utf8(plain).map_err(|e| {
                StorageError::InvalidInput(format!("Invalid UTF-8 message JSON: {e}"))
            })?;
            let read_by_watermark = msg_id > 0
                && watermarks
                    .iter()
                    .any(|&(reader_id, high)| sender_id != reader_id && msg_id <= high);
            messages.push(StorageMessageRow {
                msg_id,
                sender_id,
                payload_json,
                read_by_watermark,
                order_key,
            });
        }

        Ok(StorageHistoryPage { messages, bounds })
    }

    /// Metadata-only neighbor lookup across pagination boundaries (zero `keys.open`).
    pub fn read_boundary_sentinels(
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
        let prev = if let Some(first_key) = first_order_key {
            self.conn
                .query_row(
                    "SELECT sender_id, sent_micros, is_deleted FROM messages
                     WHERE account_id = ?1 AND chat_id = ?2
                       AND order_key < ?3
                       AND is_deleted = 0 AND (expires_at_ms IS NULL OR expires_at_ms > ?4)
                     ORDER BY order_key DESC LIMIT 1",
                    params![account_id, chat_id, first_key, now_ms],
                    |r| {
                        let sender_id: i64 = r.get(0)?;
                        let sent_micros: i64 = r.get(1)?;
                        let is_deleted: i64 = r.get(2)?;
                        Ok(crate::ui_vm::BoundarySentinel {
                            sender_id,
                            sent_ms: sent_micros / 1_000,
                            is_deleted: is_deleted != 0,
                        })
                    },
                )
                .optional()
                .map_err(map_sql_err)?
        } else {
            None
        };
        let next = if let Some(last_key) = last_order_key {
            self.conn
                .query_row(
                    "SELECT sender_id, sent_micros, is_deleted FROM messages
                     WHERE account_id = ?1 AND chat_id = ?2
                       AND order_key > ?3
                       AND is_deleted = 0 AND (expires_at_ms IS NULL OR expires_at_ms > ?4)
                     ORDER BY order_key ASC LIMIT 1",
                    params![account_id, chat_id, last_key, now_ms],
                    |r| {
                        let sender_id: i64 = r.get(0)?;
                        let sent_micros: i64 = r.get(1)?;
                        let is_deleted: i64 = r.get(2)?;
                        Ok(crate::ui_vm::BoundarySentinel {
                            sender_id,
                            sent_ms: sent_micros / 1_000,
                            is_deleted: is_deleted != 0,
                        })
                    },
                )
                .optional()
                .map_err(map_sql_err)?
        } else {
            None
        };
        Ok((prev, next))
    }

    pub fn get_message(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        msg_id: i64,
        now_ms: i64,
    ) -> Result<Option<StorageMessageRow>, StorageError> {
        let row: Option<(i64, String, Vec<u8>)> = self
            .conn
            .prepare_cached(
                "SELECT sender_id, order_key, payload_blob FROM messages
                 WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3
                   AND is_deleted = 0 AND (expires_at_ms IS NULL OR expires_at_ms > ?4)",
            )
            .map_err(map_sql_err)?
            .query_row(params![account_id, chat_id, msg_id, now_ms], |r| {
                Ok((r.get(0)?, r.get(1)?, r.get(2)?))
            })
            .optional()
            .map_err(map_sql_err)?;
        let Some((sender_id, order_key, blob)) = row else {
            return Ok(None);
        };
        let aad = format_aad("messages", account_id, &format!("{chat_id}:{msg_id}"));
        let plain = keys.open(&blob, &aad)?;
        let payload_json = String::from_utf8(plain).map_err(|e| {
            StorageError::InvalidInput(format!("Invalid UTF-8 message JSON: {e}"))
        })?;
        let watermarks = self.load_watermarks(keys, account_id, chat_id)?;
        let read_by_watermark = msg_id > 0
            && watermarks
                .iter()
                .any(|&(reader_id, high)| sender_id != reader_id && msg_id <= high);
        Ok(Some(StorageMessageRow {
            msg_id,
            sender_id,
            payload_json,
            read_by_watermark,
            order_key,
        }))
    }

    pub fn contains_message(
        &self,
        account_id: i64,
        chat_id: i64,
        msg_id: i64,
        now_ms: i64,
    ) -> Result<bool, StorageError> {
        let hit: Option<i64> = self
            .conn
            .prepare_cached(
                "SELECT 1 FROM messages WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3
                   AND is_deleted = 0 AND (expires_at_ms IS NULL OR expires_at_ms > ?4) LIMIT 1",
            )
            .map_err(map_sql_err)?
            .query_row(params![account_id, chat_id, msg_id, now_ms], |r| r.get(0))
            .optional()
            .map_err(map_sql_err)?;
        Ok(hit.is_some())
    }

    pub fn read_scroll_anchor(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
    ) -> Result<Option<StorageScrollAnchor>, StorageError> {
        let blob: Option<Option<Vec<u8>>> = self
            .conn
            .prepare_cached(
                "SELECT anchor_blob FROM chat_state WHERE account_id = ?1 AND chat_id = ?2",
            )
            .map_err(map_sql_err)?
            .query_row(params![account_id, chat_id], |r| r.get(0))
            .optional()
            .map_err(map_sql_err)?;
        let Some(Some(blob)) = blob else {
            return Ok(None);
        };
        let aad = format_aad("anchor", account_id, &chat_id.to_string());
        let Ok(plain) = keys.open(&blob, &aad) else {
            return Ok(None);
        };
        Ok(parse_anchor_json(&plain))
    }

    pub fn write_scroll_anchor(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        anchor: Option<&StorageScrollAnchor>,
    ) -> Result<(), StorageError> {
        let blob = match anchor {
            None => None,
            Some(a) => {
                let aad = format_aad("anchor", account_id, &chat_id.to_string());
                Some(keys.seal(&encode_anchor_json(a), &aad)?)
            }
        };
        self.conn
            .execute(
                "INSERT INTO chat_state(account_id, chat_id, anchor_blob)
                 VALUES (?1, ?2, ?3)
                 ON CONFLICT(account_id, chat_id) DO UPDATE SET anchor_blob = excluded.anchor_blob",
                params![account_id, chat_id, blob],
            )
            .map_err(map_sql_err)?;
        Ok(())
    }

    pub fn search_messages(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        query: &str,
        chat_id_filter: Option<i64>,
        limit: u32,
        now_ms: i64,
    ) -> Result<Vec<StorageSearchHit>, StorageError> {
        let query_hashes = extract_query_hashes(keys.search_key(), query);
        if !query_hashes.is_empty() {
            let exact = self.search_by_hashes(
                keys,
                account_id,
                query,
                &query_hashes,
                chat_id_filter,
                limit,
                now_ms,
                false,
            )?;
            if !exact.is_empty() {
                return Ok(exact);
            }
        }
        // Additive Snowball stemmer fallback ONLY when exact search returned 0 hits.
        let stem_hashes = extract_stem_query_hashes(keys.search_key(), query);
        if stem_hashes.is_empty() {
            return Ok(Vec::new());
        }
        self.search_by_hashes(
            keys,
            account_id,
            query,
            &stem_hashes,
            chat_id_filter,
            limit,
            now_ms,
            true,
        )
    }

    #[allow(clippy::too_many_arguments)]
    fn search_by_hashes(
        &self,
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
        let max_candidates = ((limit as usize) * 6).clamp(64, 512) as i64;

        // Build primary-key driven equi-join over WITHOUT ROWID token buckets.
        let mut sql = String::from(
            "SELECT m.chat_id, m.msg_id, m.sent_micros, m.payload_blob
             FROM message_search_tokens t0 ",
        );
        for idx in 1..query_hashes.len() {
            sql.push_str(&format!(
                "JOIN message_search_tokens t{idx}
                   ON t{idx}.account_id = t0.account_id
                  AND t{idx}.token = ?
                  AND t{idx}.sent_micros = t0.sent_micros
                  AND t{idx}.chat_id = t0.chat_id
                  AND t{idx}.msg_id = t0.msg_id "
            ));
        }
        sql.push_str(
            "JOIN messages m
               ON m.account_id = t0.account_id
              AND m.chat_id = t0.chat_id
              AND m.msg_id = t0.msg_id
             WHERE t0.account_id = ?
               AND t0.token = ?
               AND (? IS NULL OR t0.chat_id = ?)
               AND m.is_deleted = 0
               AND (m.expires_at_ms IS NULL OR m.expires_at_ms > ?)
             ORDER BY t0.sent_micros DESC, t0.msg_id DESC
             LIMIT ?",
        );

        let mut stmt = self.conn.prepare_cached(&sql).map_err(map_sql_err)?;
        let mut bind_values: Vec<rusqlite::types::Value> = Vec::with_capacity(query_hashes.len() + 6);
        for &tok in &query_hashes[1..] {
            bind_values.push(rusqlite::types::Value::Integer(tok));
        }
        bind_values.push(rusqlite::types::Value::Integer(account_id));
        bind_values.push(rusqlite::types::Value::Integer(query_hashes[0]));
        bind_values.push(match chat_id_filter {
            Some(cid) => rusqlite::types::Value::Integer(cid),
            None => rusqlite::types::Value::Null,
        });
        bind_values.push(match chat_id_filter {
            Some(cid) => rusqlite::types::Value::Integer(cid),
            None => rusqlite::types::Value::Null,
        });
        bind_values.push(rusqlite::types::Value::Integer(now_ms));
        bind_values.push(rusqlite::types::Value::Integer(max_candidates));

        let mut rows = stmt
            .query(rusqlite::params_from_iter(bind_values))
            .map_err(map_sql_err)?;
        let mut hits = Vec::new();
        while let Some(row) = rows.next().map_err(map_sql_err)? {
            if hits.len() >= limit as usize {
                break;
            }
            let cid: i64 = row.get(0).map_err(map_sql_err)?;
            let msg_id: i64 = row.get(1).map_err(map_sql_err)?;
            let sent_micros: i64 = row.get(2).map_err(map_sql_err)?;
            let blob: Vec<u8> = row.get(3).map_err(map_sql_err)?;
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
        Ok(hits)
    }

    pub fn get_facet_counts(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
    ) -> Result<StorageFacetCounts, StorageError> {
        let mut counts = StorageFacetCounts::default();
        for &(bit, key) in ALL_FACETS {
            let blob: Option<Vec<u8>> = self
                .conn
                .prepare_cached(
                    "SELECT bitmap_blob FROM message_facets
                     WHERE account_id = ?1 AND chat_id = ?2 AND facet_key = ?3",
                )
                .map_err(map_sql_err)?
                .query_row(params![account_id, chat_id, key], |r| r.get(0))
                .optional()
                .map_err(map_sql_err)?;
            let len = match blob {
                Some(b) => {
                    let aad = format_aad("facet_bitmap", account_id, &format!("{chat_id}:{key}"));
                    let plain = keys.open(&b, &aad)?;
                    deserialize_bitmap(&plain)?.len() as u32
                }
                None => 0,
            };
            match bit {
                FACET_HAS_LINK => counts.link_count = len,
                FACET_HAS_AMOUNT => counts.amount_count = len,
                FACET_HAS_DATE => counts.date_count = len,
                _ => {}
            }
        }
        counts.total_indexed = self
            .conn
            .query_row(
                "SELECT COUNT(*) FROM messages WHERE account_id = ?1 AND chat_id = ?2 AND is_deleted = 0",
                params![account_id, chat_id],
                |r| r.get::<_, i64>(0),
            )
            .map_err(map_sql_err)? as u32;
        Ok(counts)
    }

    #[allow(clippy::too_many_arguments)]
    pub fn query_facets(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        filter_mask: u32,
        cursor_msg_id: Option<i64>,
        limit: u32,
        now_ms: i64,
    ) -> Result<Vec<StorageFacetHit>, StorageError> {
        let clamped_limit = limit.clamp(1, 50) as usize;
        if filter_mask == 0 {
            return Ok(Vec::new());
        }

        let mut intersection: Option<RoaringBitmap> = None;
        for &(bit, key) in ALL_FACETS {
            if (filter_mask & bit) == 0 {
                continue;
            }
            let blob: Option<Vec<u8>> = self
                .conn
                .prepare_cached(
                    "SELECT bitmap_blob FROM message_facets
                     WHERE account_id = ?1 AND chat_id = ?2 AND facet_key = ?3",
                )
                .map_err(map_sql_err)?
                .query_row(params![account_id, chat_id, key], |r| r.get(0))
                .optional()
                .map_err(map_sql_err)?;
            let bm = match blob {
                Some(b) => {
                    let aad = format_aad("facet_bitmap", account_id, &format!("{chat_id}:{key}"));
                    let plain = keys.open(&b, &aad)?;
                    deserialize_bitmap(&plain)?
                }
                None => return Ok(Vec::new()),
            };
            intersection = Some(match intersection {
                None => bm,
                Some(prev) => prev & bm,
            });
            if intersection.as_ref().is_some_and(RoaringBitmap::is_empty) {
                return Ok(Vec::new());
            }
        }

        let Some(bm) = intersection else {
            return Ok(Vec::new());
        };
        let cursor = cursor_msg_id.and_then(msg_id_to_u32);
        let preferred_kind = fact_kind_for_mask(filter_mask);

        let mut hits = Vec::with_capacity(clamped_limit);
        for id_u32 in bm.iter().rev() {
            if let Some(c) = cursor {
                if id_u32 >= c {
                    continue;
                }
            }
            let msg_id = i64::from(id_u32);
            let msg_row: Option<(i64, Vec<u8>)> = self
                .conn
                .prepare_cached(
                    "SELECT sent_micros, payload_blob FROM messages
                     WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3
                       AND is_deleted = 0 AND (expires_at_ms IS NULL OR expires_at_ms > ?4)",
                )
                .map_err(map_sql_err)?
                .query_row(params![account_id, chat_id, msg_id, now_ms], |r| {
                    Ok((r.get(0)?, r.get(1)?))
                })
                .optional()
                .map_err(map_sql_err)?;
            let Some((sent_micros, blob)) = msg_row else {
                continue;
            };
            let aad = format_aad("messages", account_id, &format!("{chat_id}:{msg_id}"));
            let plain = keys.open(&blob, &aad)?;
            let payload_json = String::from_utf8(plain).map_err(|e| {
                StorageError::InvalidInput(format!("Invalid UTF-8 message JSON: {e}"))
            })?;

            let fact_row: Option<(i64, i64, Vec<u8>)> = if let Some(kind) = preferred_kind {
                self.conn
                    .prepare_cached(
                        "SELECT kind, norm_version, norm_display_blob FROM message_fact_rows
                         WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3 AND kind = ?4 LIMIT 1",
                    )
                    .map_err(map_sql_err)?
                    .query_row(params![account_id, chat_id, msg_id, i64::from(kind)], |r| {
                        Ok((r.get(0)?, r.get(1)?, r.get(2)?))
                    })
                    .optional()
                    .map_err(map_sql_err)?
            } else {
                self.conn
                    .prepare_cached(
                        "SELECT kind, norm_version, norm_display_blob FROM message_fact_rows
                         WHERE account_id = ?1 AND chat_id = ?2 AND msg_id = ?3 AND kind > 0 LIMIT 1",
                    )
                    .map_err(map_sql_err)?
                    .query_row(params![account_id, chat_id, msg_id], |r| {
                        Ok((r.get(0)?, r.get(1)?, r.get(2)?))
                    })
                    .optional()
                    .map_err(map_sql_err)?
            };

            let (fact_kind, norm_version, norm_display) = match fact_row {
                Some((k, ver, disp_blob)) => {
                    let disp_aad = format_aad(
                        "fact_disp",
                        account_id,
                        &format!("{chat_id}:{msg_id}:{k}"),
                    );
                    let disp = keys
                        .open(&disp_blob, &disp_aad)
                        .ok()
                        .and_then(|b| String::from_utf8(b).ok())
                        .unwrap_or_default();
                    (k as u8, ver as u8, disp)
                }
                None => (0u8, 1u8, String::new()),
            };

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
        Ok(hits)
    }

    /// Cooperative batched facet backfill committing all `<= max_batch` messages in ONE transaction.
    pub fn backfill_facets_step(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id_filter: Option<i64>,
        max_batch: u32,
        now_ms: i64,
    ) -> Result<u32, StorageError> {
        let batch_limit = i64::from(max_batch.clamp(1, 64));
        let tx = self
            .conn
            .transaction_with_behavior(TransactionBehavior::Immediate)
            .map_err(map_sql_err)?;

        let mut rows: Vec<(i64, i64, i64, Vec<u8>)> = Vec::new();
        {
            let mut stmt = tx
                .prepare_cached(
                    "SELECT m.chat_id, m.msg_id, m.sent_micros, m.payload_blob
                     FROM messages m
                     LEFT JOIN message_fact_rows f
                       ON f.account_id = m.account_id AND f.chat_id = m.chat_id AND f.msg_id = m.msg_id
                     WHERE m.account_id = ?1
                       AND (?2 IS NULL OR m.chat_id = ?2)
                       AND m.is_deleted = 0
                       AND f.msg_id IS NULL
                     ORDER BY m.sent_micros DESC
                     LIMIT ?3",
                )
                .map_err(map_sql_err)?;
            let mut iter = stmt
                .query(params![account_id, chat_id_filter, batch_limit])
                .map_err(map_sql_err)?;
            while let Some(r) = iter.next().map_err(map_sql_err)? {
                rows.push((
                    r.get(0).map_err(map_sql_err)?,
                    r.get(1).map_err(map_sql_err)?,
                    r.get(2).map_err(map_sql_err)?,
                    r.get(3).map_err(map_sql_err)?,
                ));
            }
        }

        if rows.is_empty() {
            return Ok(0);
        }

        let mut bitmaps_by_chat: HashMap<(i64, &'static str), RoaringBitmap> = HashMap::new();
        let mut dirty_chats: HashMap<i64, ()> = HashMap::new();
        let processed = rows.len() as u32;

        for (cid, msg_id, sent_micros, blob) in rows {
            let aad = format_aad("messages", account_id, &format!("{cid}:{msg_id}"));
            let Ok(plain) = keys.open(&blob, &aad) else {
                continue;
            };
            let Ok(payload_json) = String::from_utf8(plain) else {
                continue;
            };
            let source = extract_searchable_fields(&payload_json).join(" ");
            let extracted = extract_facts(&source, sent_micros / 1000);
            if extracted.facts.is_empty() {
                tx.execute(
                    "INSERT INTO message_fact_rows(account_id, chat_id, msg_id, kind, norm_version, norm_blob, norm_display_blob, created_at)
                     VALUES (?1, ?2, ?3, 0, 1, ?4, ?4, ?5)",
                    params![account_id, cid, msg_id, Vec::<u8>::new(), sent_micros],
                )
                .map_err(map_sql_err)?;
                continue;
            }
            if let Some(u) = msg_id_to_u32(msg_id) {
                for &(bit, key) in ALL_FACETS {
                    if (extracted.facet_mask & bit) == 0 {
                        continue;
                    }
                    let entry = bitmaps_by_chat.entry((cid, key));
                    let bm = match entry {
                        std::collections::hash_map::Entry::Occupied(o) => o.into_mut(),
                        std::collections::hash_map::Entry::Vacant(v) => {
                            let existing_blob: Option<Vec<u8>> = tx
                                .query_row(
                                    "SELECT bitmap_blob FROM message_facets
                                     WHERE account_id = ?1 AND chat_id = ?2 AND facet_key = ?3",
                                    params![account_id, cid, key],
                                    |r| r.get(0),
                                )
                                .optional()
                                .map_err(map_sql_err)?;
                            let loaded = match existing_blob {
                                Some(b) => {
                                    let baad = format_aad(
                                        "facet_bitmap",
                                        account_id,
                                        &format!("{cid}:{key}"),
                                    );
                                    let bp = keys.open(&b, &baad)?;
                                    deserialize_bitmap(&bp)?
                                }
                                None => RoaringBitmap::new(),
                            };
                            v.insert(loaded)
                        }
                    };
                    if bm.insert(u) {
                        dirty_chats.insert(cid, ());
                    }
                }
            }
            for fact in &extracted.facts {
                let norm_aad = format_aad("fact_norm", account_id, &format!("{cid}:{msg_id}:{}", fact.kind));
                let disp_aad = format_aad("fact_disp", account_id, &format!("{cid}:{msg_id}:{}", fact.kind));
                let norm_sealed = keys.seal(&fact.norm_blob, &norm_aad)?;
                let disp_sealed = keys.seal(fact.norm_display.as_bytes(), &disp_aad)?;
                tx.execute(
                    "INSERT INTO message_fact_rows(account_id, chat_id, msg_id, kind, norm_version, norm_blob, norm_display_blob, created_at)
                     VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)",
                    params![
                        account_id,
                        cid,
                        msg_id,
                        i64::from(fact.kind),
                        i64::from(fact.norm_version),
                        norm_sealed,
                        disp_sealed,
                        sent_micros,
                    ],
                )
                .map_err(map_sql_err)?;
            }
        }

        for cid in dirty_chats.keys() {
            for &(_, key) in ALL_FACETS {
                if let Some(bm) = bitmaps_by_chat.get(&(*cid, key)) {
                    let raw = serialize_bitmap(bm)?;
                    let aad = format_aad("facet_bitmap", account_id, &format!("{cid}:{key}"));
                    let sealed = keys.seal(&raw, &aad)?;
                    tx.execute(
                        "INSERT OR REPLACE INTO message_facets(account_id, chat_id, facet_key, bitmap_blob, updated_at)
                         VALUES (?1, ?2, ?3, ?4, ?5)",
                        params![account_id, cid, key, sealed, now_ms],
                    )
                    .map_err(map_sql_err)?;
                }
            }
        }

        tx.commit().map_err(map_sql_err)?;
        Ok(processed)
    }

    pub fn get_draft(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
    ) -> Result<Option<String>, StorageError> {
        let blob: Option<Vec<u8>> = self
            .conn
            .prepare_cached("SELECT payload_blob FROM drafts WHERE account_id = ?1 AND chat_id = ?2")
            .map_err(map_sql_err)?
            .query_row(params![account_id, chat_id], |r| r.get(0))
            .optional()
            .map_err(map_sql_err)?;
        let Some(blob) = blob else {
            return Ok(None);
        };
        let aad = format_aad("drafts", account_id, &chat_id.to_string());
        let plain = keys.open(&blob, &aad)?;
        let text = String::from_utf8(plain)
            .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 draft: {e}")))?;
        Ok(Some(text))
    }

    pub fn set_draft(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        text: &str,
        updated_ms: i64,
    ) -> Result<(), StorageError> {
        if text.trim().is_empty() {
            self.conn
                .prepare_cached("DELETE FROM drafts WHERE account_id = ?1 AND chat_id = ?2")
                .map_err(map_sql_err)?
                .execute(params![account_id, chat_id])
                .map_err(map_sql_err)?;
            return Ok(());
        }
        let aad = format_aad("drafts", account_id, &chat_id.to_string());
        let blob = keys.seal(text.as_bytes(), &aad)?;
        self.conn
            .prepare_cached(
                "INSERT OR REPLACE INTO drafts(account_id, chat_id, updated_ms, payload_blob)
                 VALUES (?1, ?2, ?3, ?4)",
            )
            .map_err(map_sql_err)?
            .execute(params![account_id, chat_id, updated_ms, blob])
            .map_err(map_sql_err)?;
        Ok(())
    }

    pub fn compare_and_set_draft(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        expected: &str,
        replacement: &str,
        updated_ms: i64,
    ) -> Result<bool, StorageError> {
        let tx = self
            .conn
            .transaction_with_behavior(TransactionBehavior::Immediate)
            .map_err(map_sql_err)?;
        let blob: Option<Vec<u8>> = tx
            .query_row(
                "SELECT payload_blob FROM drafts WHERE account_id = ?1 AND chat_id = ?2",
                params![account_id, chat_id],
                |r| r.get(0),
            )
            .optional()
            .map_err(map_sql_err)?;
        let current = match blob {
            None => String::new(),
            Some(b) => {
                let aad = format_aad("drafts", account_id, &chat_id.to_string());
                let plain = keys.open(&b, &aad)?;
                String::from_utf8(plain).map_err(|e| {
                    StorageError::InvalidInput(format!("Invalid UTF-8 draft: {e}"))
                })?
            }
        };
        if current != expected {
            return Ok(false);
        }
        if replacement.trim().is_empty() {
            tx.execute(
                "DELETE FROM drafts WHERE account_id = ?1 AND chat_id = ?2",
                params![account_id, chat_id],
            )
            .map_err(map_sql_err)?;
        } else {
            let aad = format_aad("drafts", account_id, &chat_id.to_string());
            let new_blob = keys.seal(replacement.as_bytes(), &aad)?;
            tx.execute(
                "INSERT OR REPLACE INTO drafts(account_id, chat_id, updated_ms, payload_blob)
                 VALUES (?1, ?2, ?3, ?4)",
                params![account_id, chat_id, updated_ms, new_blob],
            )
            .map_err(map_sql_err)?;
        }
        tx.commit().map_err(map_sql_err)?;
        Ok(true)
    }

    pub fn list_drafts(
        &self,
        keys: &StorageKeys,
        account_id: i64,
    ) -> Result<Vec<StorageDraftEntry>, StorageError> {
        let mut stmt = self
            .conn
            .prepare_cached(
                "SELECT chat_id, updated_ms, payload_blob FROM drafts
                 WHERE account_id = ?1 ORDER BY chat_id ASC",
            )
            .map_err(map_sql_err)?;
        let mut rows = stmt.query(params![account_id]).map_err(map_sql_err)?;
        let mut out = Vec::new();
        while let Some(r) = rows.next().map_err(map_sql_err)? {
            let chat_id: i64 = r.get(0).map_err(map_sql_err)?;
            let updated_ms: i64 = r.get(1).map_err(map_sql_err)?;
            let blob: Vec<u8> = r.get(2).map_err(map_sql_err)?;
            let aad = format_aad("drafts", account_id, &chat_id.to_string());
            let plain = keys.open(&blob, &aad)?;
            let text = String::from_utf8(plain).map_err(|e| {
                StorageError::InvalidInput(format!("Invalid UTF-8 draft: {e}"))
            })?;
            if !text.trim().is_empty() {
                out.push(StorageDraftEntry {
                    chat_id,
                    text,
                    updated_ms,
                });
            }
        }
        Ok(out)
    }

    pub fn purge_chat(&mut self, account_id: i64, chat_id: i64) -> Result<(), StorageError> {
        let tx = self
            .conn
            .transaction_with_behavior(TransactionBehavior::Immediate)
            .map_err(map_sql_err)?;
        tx.execute(
            "DELETE FROM message_search_tokens WHERE account_id = ?1 AND chat_id = ?2",
            params![account_id, chat_id],
        )
        .map_err(map_sql_err)?;
        tx.execute(
            "DELETE FROM message_fact_rows WHERE account_id = ?1 AND chat_id = ?2",
            params![account_id, chat_id],
        )
        .map_err(map_sql_err)?;
        tx.execute(
            "DELETE FROM message_facets WHERE account_id = ?1 AND chat_id = ?2",
            params![account_id, chat_id],
        )
        .map_err(map_sql_err)?;
        tx.execute(
            "DELETE FROM messages WHERE account_id = ?1 AND chat_id = ?2",
            params![account_id, chat_id],
        )
        .map_err(map_sql_err)?;
        tx.execute(
            "DELETE FROM chat_state WHERE account_id = ?1 AND chat_id = ?2",
            params![account_id, chat_id],
        )
        .map_err(map_sql_err)?;
        tx.execute(
            "DELETE FROM drafts WHERE account_id = ?1 AND chat_id = ?2",
            params![account_id, chat_id],
        )
        .map_err(map_sql_err)?;
        let sender_prefix = format!("{account_id}_{chat_id}_");
        let sender_upper = format!("{sender_prefix}\u{ffff}");
        tx.execute(
            "DELETE FROM cache_kv WHERE account_id = ?1 AND kind = ?2 AND entry_key >= ?3 AND entry_key < ?4",
            params![
                account_id,
                StorageCacheKind::SenderPlaintexts.as_str(),
                sender_prefix,
                sender_upper,
            ],
        )
        .map_err(map_sql_err)?;
        let legacy_sender_prefix = format!("0_{chat_id}_");
        let legacy_sender_upper = format!("{legacy_sender_prefix}\u{ffff}");
        tx.execute(
            "DELETE FROM cache_kv WHERE account_id = 0 AND kind = ?1 AND entry_key >= ?2 AND entry_key < ?3",
            params![
                StorageCacheKind::SenderPlaintexts.as_str(),
                legacy_sender_prefix,
                legacy_sender_upper,
            ],
        )
        .map_err(map_sql_err)?;
        let legacy_scoped_key = format!("{account_id}_{chat_id}");
        tx.execute(
            "DELETE FROM cache_kv WHERE (account_id = ?1 AND kind = ?2 AND entry_key = ?3)
                OR (account_id = 0 AND kind = ?2 AND entry_key = ?4)",
            params![
                account_id,
                StorageCacheKind::LegacyMessages.as_str(),
                legacy_scoped_key,
                chat_id.to_string(),
            ],
        )
        .map_err(map_sql_err)?;
        let media_key = format!("chat_{chat_id}");
        tx.execute(
            "DELETE FROM cache_kv WHERE (account_id = ?1 OR account_id = 0) AND kind = ?2 AND entry_key = ?3",
            params![account_id, StorageCacheKind::ChatMedia.as_str(), media_key],
        )
        .map_err(map_sql_err)?;
        tx.commit().map_err(map_sql_err)?;
        Ok(())
    }

    pub fn erase_account(&mut self, account_id: i64) -> Result<(), StorageError> {
        let tx = self
            .conn
            .transaction_with_behavior(TransactionBehavior::Immediate)
            .map_err(map_sql_err)?;
        for sql in [
            "DELETE FROM message_search_tokens WHERE account_id = ?1",
            "DELETE FROM message_fact_rows WHERE account_id = ?1",
            "DELETE FROM message_facets WHERE account_id = ?1",
            "DELETE FROM messages WHERE account_id = ?1",
            "DELETE FROM chat_state WHERE account_id = ?1",
            "DELETE FROM chats WHERE account_id = ?1",
            "DELETE FROM drafts WHERE account_id = ?1",
            "DELETE FROM cache_kv WHERE account_id = ?1",
        ] {
            tx.execute(sql, params![account_id]).map_err(map_sql_err)?;
        }
        tx.commit().map_err(map_sql_err)?;
        Ok(())
    }
}

fn map_sql_err(err: rusqlite::Error) -> StorageError {
    StorageError::Io(format!("SQLite error: {err}"))
}
