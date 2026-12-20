//! RoaringBitmap facet index helpers and DTOs shared across SQLite, MemoryStore, and Web IDB.

use std::io::Cursor;

use roaring::RoaringBitmap;

use super::fact_extractor::{FACET_HAS_AMOUNT, FACET_HAS_DATE, FACET_HAS_LINK};
use super::StorageError;

pub const FACET_KEY_DATE: &str = "f:date";
pub const FACET_KEY_AMOUNT: &str = "f:amount";
pub const FACET_KEY_LINK: &str = "f:link";

pub const ALL_FACETS: &[(u32, &str)] = &[
    (FACET_HAS_DATE, FACET_KEY_DATE),
    (FACET_HAS_AMOUNT, FACET_KEY_AMOUNT),
    (FACET_HAS_LINK, FACET_KEY_LINK),
];

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct StorageFacetCounts {
    pub link_count: u32,
    pub amount_count: u32,
    pub date_count: u32,
    pub total_indexed: u32,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct StorageFacetHit {
    pub chat_id: i64,
    pub msg_id: i64,
    pub sent_micros: i64,
    pub facet_mask: u32,
    pub fact_kind: u8,
    pub norm_version: u8,
    pub norm_display: String,
    pub payload_json: String,
}

/// Converts positive server `msg_id` into `u32` for compact `RoaringBitmap` storage.
/// Negative local optimistic IDs are intentionally excluded from persistent bitmaps.
#[inline]
pub fn msg_id_to_u32(msg_id: i64) -> Option<u32> {
    if msg_id >= 0 && msg_id <= i64::from(u32::MAX) {
        Some(msg_id as u32)
    } else {
        None
    }
}

pub fn serialize_bitmap(bm: &RoaringBitmap) -> Result<Vec<u8>, StorageError> {
    let mut out = Vec::with_capacity(bm.serialized_size());
    bm.serialize_into(&mut out)
        .map_err(|e| StorageError::Io(format!("Failed to serialize facet bitmap: {e}")))?;
    Ok(out)
}

pub fn deserialize_bitmap(bytes: &[u8]) -> Result<RoaringBitmap, StorageError> {
    if bytes.is_empty() {
        return Ok(RoaringBitmap::new());
    }
    RoaringBitmap::deserialize_from(&mut Cursor::new(bytes))
        .map_err(|e| StorageError::InvalidInput(format!("Corrupt facet bitmap: {e}")))
}

pub fn facet_key_for_mask(bit: u32) -> Option<&'static str> {
    match bit {
        FACET_HAS_DATE => Some(FACET_KEY_DATE),
        FACET_HAS_AMOUNT => Some(FACET_KEY_AMOUNT),
        FACET_HAS_LINK => Some(FACET_KEY_LINK),
        _ => None,
    }
}

pub fn fact_kind_for_mask(mask: u32) -> Option<u8> {
    match mask {
        FACET_HAS_AMOUNT => Some(1),
        FACET_HAS_DATE => Some(2),
        FACET_HAS_LINK => Some(3),
        _ => None,
    }
}
