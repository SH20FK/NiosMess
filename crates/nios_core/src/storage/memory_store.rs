use std::collections::{BTreeMap, HashMap, HashSet};

use super::crypto_envelope::{format_aad, StorageKeys};
use super::fact_extractor::{extract_facts, FACET_HAS_AMOUNT, FACET_HAS_DATE, FACET_HAS_LINK};
use super::facet_index::{
    fact_kind_for_mask, msg_id_to_u32, ALL_FACETS, StorageFacetCounts, StorageFacetHit,
};
use super::order_key::{build_order_key, resolve_client_id};
use super::search_index::{
    extract_index_hashes, extract_query_hashes, extract_searchable_fields,
    extract_stem_query_hashes, verified_query_match, verified_stem_match,
};
use roaring::RoaringBitmap;
use super::types::{
    StorageCacheKind, StorageChatRecord, StorageDraftEntry, StorageHistoryPage, StorageKvEntry,
    StorageMessageRecord, StorageMessageRow, StorageScrollAnchor, StorageSearchHit,
    StorageWindowBounds,
};
use super::StorageError;

#[derive(Clone)]
struct EncChatRow {
    sort_order: i64,
    payload_blob: Vec<u8>,
}

#[derive(Clone)]
struct EncMessageRow {
    msg_id: i64,
    client_msg_id: Option<String>,
    sender_id: i64,
    order_key: String,
    is_deleted: bool,
    expires_at_ms: Option<i64>,
    payload_blob: Vec<u8>,
}

#[derive(Clone, Default)]
struct EncChatState {
    highest_server_id: i64,
    anchor_blob: Option<Vec<u8>>,
    read_watermarks_blob: Option<Vec<u8>>,
}

#[derive(Clone)]
struct EncDraftRow {
    updated_ms: i64,
    payload_blob: Vec<u8>,
}

#[derive(Clone)]
struct EncKvRow {
    updated_ms: i64,
    payload_blob: Vec<u8>,
}

/// Encrypted in-memory B-tree store used as fallback when IndexedDB is unavailable and for pure-Rust tests.
#[derive(Default)]
pub struct MemoryStore {
    meta: HashMap<String, Vec<u8>>,
    chats: HashMap<i64, BTreeMap<i64, EncChatRow>>,
    messages: HashMap<(i64, i64), BTreeMap<String, EncMessageRow>>,
    msg_id_index: HashMap<(i64, i64, i64), String>,
    client_id_index: HashMap<(i64, i64, String), i64>,
    search_tokens: HashMap<(i64, i64), BTreeMap<(i64, i64, i64), ()>>,
    msg_tokens: HashMap<(i64, i64, i64), Vec<(i64, i64)>>,
    chat_states: HashMap<(i64, i64), EncChatState>,
    drafts: HashMap<(i64, i64), EncDraftRow>,
    kv: HashMap<(i64, &'static str), BTreeMap<String, EncKvRow>>,
    facet_bitmaps: HashMap<(i64, i64, &'static str), RoaringBitmap>,
    fact_rows: HashMap<(i64, i64, i64), Vec<(u8, u8, String)>>,
}

impl MemoryStore {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn set_meta_raw(&mut self, key: String, value: Vec<u8>) {
        self.meta.insert(key, value);
    }

    pub fn get_meta_raw(&self, key: &str) -> Option<&[u8]> {
        self.meta.get(key).map(Vec::as_slice)
    }

    pub fn counts(&self) -> (i64, i64, i64) {
        let msgs: usize = self.messages.values().map(BTreeMap::len).sum();
        let chats: usize = self.chats.values().map(BTreeMap::len).sum();
        let tokens: usize = self.search_tokens.values().map(BTreeMap::len).sum();
        (msgs as i64, chats as i64, tokens as i64)
    }

    pub fn save_chats(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        rows: &[StorageChatRecord],
    ) -> Result<(), StorageError> {
        let mut by_id = BTreeMap::new();
        for row in rows {
            let aad = format_aad("chats", account_id, &row.chat_id.to_string());
            let blob = keys.seal(row.payload_json.as_bytes(), &aad)?;
            by_id.insert(
                row.chat_id,
                EncChatRow {
                    sort_order: row.sort_order,
                    payload_blob: blob,
                },
            );
        }
        self.chats.insert(account_id, by_id);
        Ok(())
    }

    pub fn get_chats(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        limit: Option<u32>,
    ) -> Result<Vec<String>, StorageError> {
        let Some(by_id) = self.chats.get(&account_id) else {
            return Ok(Vec::new());
        };
        let mut sorted: Vec<(i64, i64, &Vec<u8>)> = by_id
            .iter()
            .map(|(&chat_id, row)| (row.sort_order, chat_id, &row.payload_blob))
            .collect();
        sorted.sort_by_key(|item| (item.0, item.1));
        if let Some(lim) = limit {
            sorted.truncate(lim as usize);
        }
        let mut out = Vec::with_capacity(sorted.len());
        for (_, chat_id, blob) in sorted {
            let aad = format_aad("chats", account_id, &chat_id.to_string());
            let plain = keys.open(blob, &aad)?;
            let text = String::from_utf8(plain)
                .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 chat JSON: {e}")))?;
            out.push(text);
        }
        Ok(out)
    }

    pub fn put_kv(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: &str,
        value: &str,
        updated_ms: i64,
    ) -> Result<(), StorageError> {
        let aad = format_aad(kind.as_str(), account_id, entry_key);
        let payload_blob = keys.seal(value.as_bytes(), &aad)?;
        self.kv.entry((account_id, kind.as_str())).or_default().insert(
            entry_key.to_owned(),
            EncKvRow {
                updated_ms,
                payload_blob,
            },
        );
        Ok(())
    }

    pub fn get_kv(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        kind: StorageCacheKind,
        entry_key: &str,
    ) -> Result<Option<String>, StorageError> {
        let Some(map) = self.kv.get(&(account_id, kind.as_str())) else {
            return Ok(None);
        };
        let Some(row) = map.get(entry_key) else {
            return Ok(None);
        };
        let aad = format_aad(kind.as_str(), account_id, entry_key);
        let plain = keys.open(&row.payload_blob, &aad)?;
        let text = String::from_utf8(plain)
            .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 KV value: {e}")))?;
        Ok(Some(text))
    }

    pub fn delete_kv(&mut self, account_id: i64, kind: StorageCacheKind, entry_key: &str) {
        if let Some(map) = self.kv.get_mut(&(account_id, kind.as_str())) {
            map.remove(entry_key);
        }
    }

    pub fn list_kv_prefix(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        kind: StorageCacheKind,
        prefix: &str,
    ) -> Result<Vec<StorageKvEntry>, StorageError> {
        let Some(map) = self.kv.get(&(account_id, kind.as_str())) else {
            return Ok(Vec::new());
        };
        let mut out = Vec::new();
        for (entry_key, row) in map.range(prefix.to_owned()..) {
            if !entry_key.starts_with(prefix) {
                break;
            }
            let aad = format_aad(kind.as_str(), account_id, entry_key);
            let plain = keys.open(&row.payload_blob, &aad)?;
            let value = String::from_utf8(plain)
                .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 KV value: {e}")))?;
            out.push(StorageKvEntry {
                entry_key: entry_key.clone(),
                value,
                updated_ms: row.updated_ms,
            });
        }
        Ok(out)
    }

    pub fn delete_kv_prefix(&mut self, account_id: i64, kind: StorageCacheKind, prefix: &str) {
        if let Some(map) = self.kv.get_mut(&(account_id, kind.as_str())) {
            let keys_to_remove: Vec<String> = map
                .range(prefix.to_owned()..)
                .take_while(|(k, _)| k.starts_with(prefix))
                .map(|(k, _)| k.clone())
                .collect();
            for key in keys_to_remove {
                map.remove(&key);
            }
        }
    }

    pub fn clear_kv_kind(&mut self, account_id: Option<i64>, kind: StorageCacheKind) {
        match account_id {
            Some(acc) => {
                self.kv.remove(&(acc, kind.as_str()));
            }
            None => {
                let kind_str = kind.as_str();
                self.kv.retain(|&(_, k), _| k != kind_str);
            }
        }
    }

    pub fn clear_all_chats(&mut self) {
        self.chats.clear();
    }

    fn delete_message_internal(&mut self, account_id: i64, chat_id: i64, msg_id: i64) {
        if let Some(old_key) = self.msg_id_index.remove(&(account_id, chat_id, msg_id)) {
            if let Some(chat_msgs) = self.messages.get_mut(&(account_id, chat_id)) {
                if let Some(old_row) = chat_msgs.remove(&old_key) {
                    if let Some(cid) = old_row.client_msg_id {
                        self.client_id_index.remove(&(account_id, chat_id, cid));
                    }
                }
            }
        }
        if let Some(tokens) = self.msg_tokens.remove(&(account_id, chat_id, msg_id)) {
            for (token, sent_micros) in tokens {
                if let Some(bucket) = self.search_tokens.get_mut(&(account_id, token)) {
                    bucket.remove(&(sent_micros, chat_id, msg_id));
                    if bucket.is_empty() {
                        self.search_tokens.remove(&(account_id, token));
                    }
                }
            }
        }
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
        for &id in remove_ids {
            self.delete_message_internal(account_id, chat_id, id);
        }

        let state = self.chat_states.entry((account_id, chat_id)).or_default();
        let mut highest = state.highest_server_id;
        for record in messages {
            if record.msg_id > highest {
                highest = record.msg_id;
            }
        }
        state.highest_server_id = highest;

        for record in messages {
            let client_id = resolve_client_id(
                account_id,
                chat_id,
                record.msg_id,
                record.client_msg_id.as_deref(),
            );
            if let Some(ref cid) = client_id {
                if let Some(&prev_id) = self.client_id_index.get(&(account_id, chat_id, cid.clone())) {
                    if prev_id != record.msg_id {
                        self.delete_message_internal(account_id, chat_id, prev_id);
                    }
                }
            }

            self.delete_message_internal(account_id, chat_id, record.msg_id);
            self.fact_rows.remove(&(account_id, chat_id, record.msg_id));
            if let Some(u) = msg_id_to_u32(record.msg_id) {
                for &(_, key) in ALL_FACETS {
                    if let Some(bm) = self.facet_bitmaps.get_mut(&(account_id, chat_id, key)) {
                        bm.remove(u);
                    }
                }
            }

            let order_key = build_order_key(
                account_id,
                chat_id,
                record.sent_micros,
                record.is_pending,
                record.msg_id,
            );
            let aad = format_aad("messages", account_id, &format!("{chat_id}:{}", record.msg_id));
            let payload_blob = keys.seal(record.payload_json.as_bytes(), &aad)?;

            if let Some(ref cid) = client_id {
                self.client_id_index
                    .insert((account_id, chat_id, cid.clone()), record.msg_id);
            }
            self.msg_id_index
                .insert((account_id, chat_id, record.msg_id), order_key.clone());

            let not_expired = record.expires_at_ms.is_none_or(|exp| exp > now_ms);
            if !record.is_deleted && not_expired {
                let source = if record.search_text.trim().is_empty() {
                    extract_searchable_fields(&record.payload_json).join(" ")
                } else {
                    record.search_text.clone()
                };
                let hashes = extract_index_hashes(keys.search_key(), &source);
                if !hashes.is_empty() {
                    let mut token_refs = Vec::with_capacity(hashes.len());
                    for token in hashes {
                        self.search_tokens
                            .entry((account_id, token))
                            .or_default()
                            .insert((record.sent_micros, chat_id, record.msg_id), ());
                        token_refs.push((token, record.sent_micros));
                    }
                    self.msg_tokens
                        .insert((account_id, chat_id, record.msg_id), token_refs);
                }
                let extracted = extract_facts(&source, record.sent_micros / 1000);
                if !extracted.facts.is_empty() {
                    if let Some(u) = msg_id_to_u32(record.msg_id) {
                        for &(bit, key) in ALL_FACETS {
                            if (extracted.facet_mask & bit) != 0 {
                                self.facet_bitmaps
                                    .entry((account_id, chat_id, key))
                                    .or_default()
                                    .insert(u);
                            }
                        }
                    }
                    self.fact_rows.insert(
                        (account_id, chat_id, record.msg_id),
                        extracted
                            .facts
                            .into_iter()
                            .map(|f| (f.kind, f.norm_version, f.norm_display))
                            .collect(),
                    );
                }
            }

            self.messages.entry((account_id, chat_id)).or_default().insert(
                order_key.clone(),
                EncMessageRow {
                    msg_id: record.msg_id,
                    client_msg_id: client_id,
                    sender_id: record.sender_id,
                    order_key,
                    is_deleted: record.is_deleted,
                    expires_at_ms: record.expires_at_ms,
                    payload_blob,
                },
            );
        }

        Ok(self.window_bounds(account_id, chat_id, now_ms))
    }

    pub fn window_bounds(&self, account_id: i64, chat_id: i64, now_ms: i64) -> StorageWindowBounds {
        let highest_server_id = self
            .chat_states
            .get(&(account_id, chat_id))
            .map_or(0, |s| s.highest_server_id);
        let Some(chat_msgs) = self.messages.get(&(account_id, chat_id)) else {
            return StorageWindowBounds {
                highest_server_id,
                ..Default::default()
            };
        };
        let mut count = 0i64;
        let mut first: Option<String> = None;
        let mut last: Option<String> = None;
        for (key, row) in chat_msgs {
            if is_visible(row, now_ms) {
                count += 1;
                if first.is_none() {
                    first = Some(key.clone());
                }
                last = Some(key.clone());
            }
        }
        StorageWindowBounds {
            stored_count: count,
            highest_server_id,
            first_order_key: first,
            last_order_key: last,
        }
    }

    fn load_watermarks(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
    ) -> Result<Vec<(i64, i64)>, StorageError> {
        let Some(state) = self.chat_states.get(&(account_id, chat_id)) else {
            return Ok(Vec::new());
        };
        let Some(ref blob) = state.read_watermarks_blob else {
            return Ok(Vec::new());
        };
        let aad = format_aad("watermarks", account_id, &chat_id.to_string());
        let plain = keys.open(blob, &aad)?;
        let map: HashMap<String, i64> = serde_json::from_slice(&plain)
            .map_err(|e| StorageError::InvalidInput(format!("Corrupt watermark JSON: {e}")))?;
        let mut pairs = Vec::with_capacity(map.len());
        for (reader_str, high) in map {
            if let Ok(reader_id) = reader_str.parse::<i64>() {
                pairs.push((reader_id, high));
            }
        }
        Ok(pairs)
    }

    pub fn mark_read_by(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        reader_id: i64,
        up_to_msg_id: Option<i64>,
    ) -> Result<(), StorageError> {
        let aad = format_aad("watermarks", account_id, &chat_id.to_string());
        let current_high = self
            .chat_states
            .get(&(account_id, chat_id))
            .map_or(0, |s| s.highest_server_id);
        let target_high = up_to_msg_id.unwrap_or(current_high);
        let mut map: HashMap<String, i64> = match self
            .chat_states
            .get(&(account_id, chat_id))
            .and_then(|s| s.read_watermarks_blob.as_ref())
        {
            Some(blob) => {
                let plain = keys.open(blob, &aad)?;
                serde_json::from_slice(&plain).unwrap_or_default()
            }
            None => HashMap::new(),
        };
        map.insert(reader_id.to_string(), target_high);
        let serialized = serde_json::to_vec(&map)
            .map_err(|e| StorageError::InvalidInput(format!("Serialize watermarks failed: {e}")))?;
        let sealed = keys.seal(&serialized, &aad)?;
        self.chat_states
            .entry((account_id, chat_id))
            .or_default()
            .read_watermarks_blob = Some(sealed);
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
        let bounds = self.window_bounds(account_id, chat_id, now_ms);
        let Some(chat_msgs) = self.messages.get(&(account_id, chat_id)) else {
            return Ok(StorageHistoryPage {
                messages: Vec::new(),
                bounds,
            });
        };
        let watermarks = self.load_watermarks(keys, account_id, chat_id)?;
        let cap = limit as usize;
        let mut selected: Vec<&EncMessageRow> = Vec::new();

        if after_order_key.is_none() {
            for (key, row) in chat_msgs.iter().rev() {
                if let Some(before) = before_order_key {
                    if key.as_str() >= before {
                        continue;
                    }
                }
                if !is_visible(row, now_ms) {
                    continue;
                }
                selected.push(row);
                if selected.len() >= cap {
                    break;
                }
            }
            selected.reverse();
        } else {
            let after = after_order_key.unwrap_or("");
            for (key, row) in chat_msgs.range(after.to_owned()..) {
                if key.as_str() <= after {
                    continue;
                }
                if let Some(before) = before_order_key {
                    if key.as_str() >= before {
                        break;
                    }
                }
                if !is_visible(row, now_ms) {
                    continue;
                }
                selected.push(row);
                if selected.len() >= cap {
                    break;
                }
            }
        }

        let mut messages = Vec::with_capacity(selected.len());
        for row in selected {
            messages.push(decrypt_message_row(keys, account_id, chat_id, row, &watermarks)?);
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
    ) -> (
        Option<crate::ui_vm::BoundarySentinel>,
        Option<crate::ui_vm::BoundarySentinel>,
    ) {
        let Some(chat_msgs) = self.messages.get(&(account_id, chat_id)) else {
            return (None, None);
        };
        let prev = first_order_key.and_then(|first_key| {
            chat_msgs
                .range(..first_key.to_owned())
                .rev()
                .find(|(_, row)| is_visible(row, now_ms))
                .map(|(_, row)| crate::ui_vm::BoundarySentinel {
                    sender_id: row.sender_id,
                    sent_ms: super::order_key::decode_sent_micros(&row.order_key).unwrap_or(0) / 1_000,
                    is_deleted: row.is_deleted,
                })
        });
        let next = last_order_key.and_then(|last_key| {
            chat_msgs
                .range(last_key.to_owned()..)
                .find(|(k, row)| k.as_str() > last_key && is_visible(row, now_ms))
                .map(|(_, row)| crate::ui_vm::BoundarySentinel {
                    sender_id: row.sender_id,
                    sent_ms: super::order_key::decode_sent_micros(&row.order_key).unwrap_or(0) / 1_000,
                    is_deleted: row.is_deleted,
                })
        });
        (prev, next)
    }

    pub fn get_message(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        msg_id: i64,
        now_ms: i64,
    ) -> Result<Option<StorageMessageRow>, StorageError> {
        let Some(order_key) = self.msg_id_index.get(&(account_id, chat_id, msg_id)) else {
            return Ok(None);
        };
        let Some(row) = self
            .messages
            .get(&(account_id, chat_id))
            .and_then(|m| m.get(order_key))
        else {
            return Ok(None);
        };
        if !is_visible(row, now_ms) {
            return Ok(None);
        }
        let watermarks = self.load_watermarks(keys, account_id, chat_id)?;
        Ok(Some(decrypt_message_row(
            keys,
            account_id,
            chat_id,
            row,
            &watermarks,
        )?))
    }

    pub fn contains_message(&self, account_id: i64, chat_id: i64, msg_id: i64, now_ms: i64) -> bool {
        let Some(order_key) = self.msg_id_index.get(&(account_id, chat_id, msg_id)) else {
            return false;
        };
        self.messages
            .get(&(account_id, chat_id))
            .and_then(|m| m.get(order_key))
            .is_some_and(|row| is_visible(row, now_ms))
    }

    pub fn read_scroll_anchor(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
    ) -> Result<Option<StorageScrollAnchor>, StorageError> {
        let Some(blob) = self
            .chat_states
            .get(&(account_id, chat_id))
            .and_then(|s| s.anchor_blob.as_ref())
        else {
            return Ok(None);
        };
        let aad = format_aad("anchor", account_id, &chat_id.to_string());
        let Ok(plain) = keys.open(blob, &aad) else {
            return Ok(None);
        };
        Ok(parse_anchor_json(&plain))
    }

    pub fn write_scroll_anchor(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        anchor: Option<&StorageScrollAnchor>,
    ) -> Result<(), StorageError> {
        let state = self.chat_states.entry((account_id, chat_id)).or_default();
        match anchor {
            None => state.anchor_blob = None,
            Some(a) => {
                let aad = format_aad("anchor", account_id, &chat_id.to_string());
                let json = encode_anchor_json(a);
                state.anchor_blob = Some(keys.seal(&json, &aad)?);
            }
        }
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
        let max_candidates = ((limit as usize) * 6).clamp(64, 512);
        let mut intersecting: Option<HashSet<(i64, i64, i64)>> = None;
        for &token in query_hashes {
            let Some(bucket) = self.search_tokens.get(&(account_id, token)) else {
                return Ok(Vec::new());
            };
            let matches: HashSet<(i64, i64, i64)> = bucket
                .keys()
                .rev()
                .filter(|(_, cid, _)| chat_id_filter.is_none_or(|f| f == *cid))
                .copied()
                .take(max_candidates * 4)
                .collect();
            intersecting = Some(match intersecting {
                None => matches,
                Some(prev) => prev.intersection(&matches).copied().collect(),
            });
            if intersecting.as_ref().is_some_and(HashSet::is_empty) {
                return Ok(Vec::new());
            }
        }

        let mut candidates: Vec<(i64, i64, i64)> = intersecting
            .unwrap_or_default()
            .into_iter()
            .collect();
        candidates.sort_by(|a, b| b.0.cmp(&a.0).then_with(|| b.2.cmp(&a.2)));
        candidates.truncate(max_candidates);

        let mut hits = Vec::new();
        for (sent_micros, cid, msg_id) in candidates {
            if hits.len() >= limit as usize {
                break;
            }
            if let Some(order_key) = self.msg_id_index.get(&(account_id, cid, msg_id)) {
                if let Some(row) = self.messages.get(&(account_id, cid)).and_then(|m| m.get(order_key)) {
                    if !is_visible(row, now_ms) {
                        continue;
                    }
                    let aad = format_aad("messages", account_id, &format!("{cid}:{msg_id}"));
                    let plain = keys.open(&row.payload_blob, &aad)?;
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
            }
        }
        Ok(hits)
    }

    pub fn get_facet_counts(&self, account_id: i64, chat_id: i64) -> StorageFacetCounts {
        let mut counts = StorageFacetCounts::default();
        for &(bit, key) in ALL_FACETS {
            let len = self
                .facet_bitmaps
                .get(&(account_id, chat_id, key))
                .map_or(0, |bm| bm.len() as u32);
            match bit {
                FACET_HAS_LINK => counts.link_count = len,
                FACET_HAS_AMOUNT => counts.amount_count = len,
                FACET_HAS_DATE => counts.date_count = len,
                _ => {}
            }
        }
        counts.total_indexed = self
            .messages
            .get(&(account_id, chat_id))
            .map_or(0, |m| m.values().filter(|r| !r.is_deleted).count() as u32);
        counts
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
            let Some(bm) = self.facet_bitmaps.get(&(account_id, chat_id, key)) else {
                return Ok(Vec::new());
            };
            intersection = Some(match intersection {
                None => bm.clone(),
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
            let Some(order_key) = self.msg_id_index.get(&(account_id, chat_id, msg_id)) else {
                continue;
            };
            let Some(row) = self
                .messages
                .get(&(account_id, chat_id))
                .and_then(|m| m.get(order_key))
            else {
                continue;
            };
            if !is_visible(row, now_ms) {
                continue;
            }
            let aad = format_aad("messages", account_id, &format!("{chat_id}:{msg_id}"));
            let plain = keys.open(&row.payload_blob, &aad)?;
            let payload_json = String::from_utf8(plain).map_err(|e| {
                StorageError::InvalidInput(format!("Invalid UTF-8 message JSON: {e}"))
            })?;
            let (fact_kind, norm_version, norm_display) = self
                .fact_rows
                .get(&(account_id, chat_id, msg_id))
                .and_then(|facts| {
                    if let Some(pk) = preferred_kind {
                        facts.iter().find(|f| f.0 == pk).or_else(|| facts.first())
                    } else {
                        facts.first()
                    }
                })
                .map(|(k, v, d)| (*k, *v, d.clone()))
                .unwrap_or((0u8, 1u8, String::new()));

            hits.push(StorageFacetHit {
                chat_id,
                msg_id,
                sent_micros: 0,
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

    pub fn backfill_facets_step(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id_filter: Option<i64>,
        max_batch: u32,
        now_ms: i64,
    ) -> Result<u32, StorageError> {
        let limit = max_batch.clamp(1, 64) as usize;
        let mut todo: Vec<(i64, i64, Vec<u8>)> = Vec::new();
        for (&(acc, cid), rows) in &self.messages {
            if acc != account_id || chat_id_filter.is_some_and(|f| f != cid) {
                continue;
            }
            for row in rows.values() {
                if !is_visible(row, now_ms) {
                    continue;
                }
                if self.fact_rows.contains_key(&(acc, cid, row.msg_id)) {
                    continue;
                }
                todo.push((cid, row.msg_id, row.payload_blob.clone()));
                if todo.len() >= limit {
                    break;
                }
            }
            if todo.len() >= limit {
                break;
            }
        }
        let processed = todo.len() as u32;
        for (cid, msg_id, blob) in todo {
            let aad = format_aad("messages", account_id, &format!("{cid}:{msg_id}"));
            let Ok(plain) = keys.open(&blob, &aad) else {
                continue;
            };
            let Ok(payload_json) = String::from_utf8(plain) else {
                continue;
            };
            let source = extract_searchable_fields(&payload_json).join(" ");
            let extracted = extract_facts(&source, now_ms);
            if extracted.facts.is_empty() {
                continue;
            }
            if let Some(u) = msg_id_to_u32(msg_id) {
                for &(bit, key) in ALL_FACETS {
                    if (extracted.facet_mask & bit) != 0 {
                        self.facet_bitmaps
                            .entry((account_id, cid, key))
                            .or_default()
                            .insert(u);
                    }
                }
            }
            self.fact_rows.insert(
                (account_id, cid, msg_id),
                extracted
                    .facts
                    .into_iter()
                    .map(|f| (f.kind, f.norm_version, f.norm_display))
                    .collect(),
            );
        }
        Ok(processed)
    }

    pub fn get_draft(
        &self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
    ) -> Result<Option<String>, StorageError> {
        let Some(row) = self.drafts.get(&(account_id, chat_id)) else {
            return Ok(None);
        };
        let aad = format_aad("drafts", account_id, &chat_id.to_string());
        let plain = keys.open(&row.payload_blob, &aad)?;
        let text = String::from_utf8(plain)
            .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 draft: {e}")))?;
        Ok(Some(text))
    }

    pub fn set_draft(
        &mut self,
        keys: &StorageKeys,
        account_id: i64,
        chat_id: i64,
        text: &str,
        updated_ms: i64,
    ) -> Result<(), StorageError> {
        if text.trim().is_empty() {
            self.drafts.remove(&(account_id, chat_id));
            return Ok(());
        }
        let aad = format_aad("drafts", account_id, &chat_id.to_string());
        let payload_blob = keys.seal(text.as_bytes(), &aad)?;
        self.drafts.insert(
            (account_id, chat_id),
            EncDraftRow {
                updated_ms,
                payload_blob,
            },
        );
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
        let current = self.get_draft(keys, account_id, chat_id)?.unwrap_or_default();
        if current != expected {
            return Ok(false);
        }
        self.set_draft(keys, account_id, chat_id, replacement, updated_ms)?;
        Ok(true)
    }

    pub fn list_drafts(
        &self,
        keys: &StorageKeys,
        account_id: i64,
    ) -> Result<Vec<StorageDraftEntry>, StorageError> {
        let mut out = Vec::new();
        for (&(acc, chat_id), row) in &self.drafts {
            if acc != account_id {
                continue;
            }
            let aad = format_aad("drafts", account_id, &chat_id.to_string());
            let plain = keys.open(&row.payload_blob, &aad)?;
            let text = String::from_utf8(plain)
                .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 draft: {e}")))?;
            if !text.trim().is_empty() {
                out.push(StorageDraftEntry {
                    chat_id,
                    text,
                    updated_ms: row.updated_ms,
                });
            }
        }
        out.sort_by_key(|d| d.chat_id);
        Ok(out)
    }

    pub fn purge_chat(&mut self, account_id: i64, chat_id: i64) {
        self.messages.remove(&(account_id, chat_id));
        self.msg_id_index.retain(|&(a, c, _), _| !(a == account_id && c == chat_id));
        self.client_id_index.retain(|&(a, c, _), _| !(a == account_id && c == chat_id));
        let keys_to_clean: Vec<(i64, i64, i64)> = self
            .msg_tokens
            .keys()
            .filter(|&&(a, c, _)| a == account_id && c == chat_id)
            .copied()
            .collect();
        for key in keys_to_clean {
            if let Some(tokens) = self.msg_tokens.remove(&key) {
                for (tok, sent_micros) in tokens {
                    if let Some(bucket) = self.search_tokens.get_mut(&(account_id, tok)) {
                        bucket.remove(&(sent_micros, chat_id, key.2));
                        if bucket.is_empty() {
                            self.search_tokens.remove(&(account_id, tok));
                        }
                    }
                }
            }
        }
        self.chat_states.remove(&(account_id, chat_id));
        self.drafts.remove(&(account_id, chat_id));
        self.facet_bitmaps.retain(|&(a, c, _), _| !(a == account_id && c == chat_id));
        self.fact_rows.retain(|&(a, c, _), _| !(a == account_id && c == chat_id));
        let prefix = format!("{account_id}_{chat_id}_");
        self.delete_kv_prefix(account_id, StorageCacheKind::SenderPlaintexts, &prefix);
        let legacy_prefix = format!("0_{chat_id}_");
        self.delete_kv_prefix(0, StorageCacheKind::SenderPlaintexts, &legacy_prefix);
        self.delete_kv(
            account_id,
            StorageCacheKind::LegacyMessages,
            &format!("{account_id}_{chat_id}"),
        );
        self.delete_kv(0, StorageCacheKind::LegacyMessages, &chat_id.to_string());
        self.delete_kv(account_id, StorageCacheKind::ChatMedia, &format!("chat_{chat_id}"));
        self.delete_kv(0, StorageCacheKind::ChatMedia, &format!("chat_{chat_id}"));
    }

    pub fn erase_account(&mut self, account_id: i64) {
        self.chats.remove(&account_id);
        self.messages.retain(|&(a, _), _| a != account_id);
        self.msg_id_index.retain(|&(a, _, _), _| a != account_id);
        self.client_id_index.retain(|&(a, _, _), _| a != account_id);
        self.search_tokens.retain(|&(a, _), _| a != account_id);
        self.msg_tokens.retain(|&(a, _, _), _| a != account_id);
        self.chat_states.retain(|&(a, _), _| a != account_id);
        self.drafts.retain(|&(a, _), _| a != account_id);
        self.kv.retain(|&(a, _), _| a != account_id);
        self.facet_bitmaps.retain(|&(a, _, _), _| a != account_id);
        self.fact_rows.retain(|&(a, _, _), _| a != account_id);
    }
}

fn is_visible(row: &EncMessageRow, now_ms: i64) -> bool {
    !row.is_deleted && row.expires_at_ms.is_none_or(|exp| exp > now_ms)
}

fn decrypt_message_row(
    keys: &StorageKeys,
    account_id: i64,
    chat_id: i64,
    row: &EncMessageRow,
    watermarks: &[(i64, i64)],
) -> Result<StorageMessageRow, StorageError> {
    let aad = format_aad("messages", account_id, &format!("{chat_id}:{}", row.msg_id));
    let plain = keys.open(&row.payload_blob, &aad)?;
    let payload_json = String::from_utf8(plain)
        .map_err(|e| StorageError::InvalidInput(format!("Invalid UTF-8 message JSON: {e}")))?;
    let read_by_watermark = row.msg_id > 0
        && watermarks
            .iter()
            .any(|&(reader_id, high)| row.sender_id != reader_id && row.msg_id <= high);
    Ok(StorageMessageRow {
        msg_id: row.msg_id,
        sender_id: row.sender_id,
        payload_json,
        read_by_watermark,
        order_key: row.order_key.clone(),
    })
}

pub fn encode_anchor_json(anchor: &StorageScrollAnchor) -> Vec<u8> {
    serde_json::json!({
        "version": 1,
        "message_id": anchor.message_id,
        "fraction": anchor.fraction,
        "following_latest": anchor.following_latest,
    })
    .to_string()
    .into_bytes()
}

pub fn parse_anchor_json(raw: &[u8]) -> Option<StorageScrollAnchor> {
    let val: serde_json::Value = serde_json::from_slice(raw).ok()?;
    let version = val.get("version")?.as_i64()?;
    if version != 1 {
        return None;
    }
    let message_id = val.get("message_id")?.as_i64()?;
    let fraction = val.get("fraction")?.as_f64()?;
    if !fraction.is_finite() || fraction.abs() > 1_000_000.0 {
        return None;
    }
    let following_latest = val
        .get("following_latest")
        .and_then(|v| v.as_bool())
        .unwrap_or(false);
    Some(StorageScrollAnchor {
        message_id,
        fraction,
        following_latest,
    })
}
