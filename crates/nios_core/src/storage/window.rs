//! Rust-owned windowed message store (`StoreWindow`) and 16 ms `DeltaCoalescer`.
//!
//! Keeps only ~100 active messages per open `(account_id, chat_id)` in memory
//! (hard cap 140, shift batch 40) and emits monotonic sequenced deltas so the
//! Flutter UI isolate never retains full chat histories or rebuilds on every WS
//! frame inside a burst.

use std::collections::{HashMap, HashSet, VecDeque};
use std::sync::{Mutex, OnceLock};

use crate::ui_vm::{
    recompute_seam, UiMessagePacket, MFLAG_IS_READ,
};

pub const WINDOW_TARGET: usize = 100;
pub const WINDOW_HARD_CAP: usize = 140;
pub const WINDOW_SHIFT_BATCH: usize = 40;
pub const WINDOW_COALESCE_MS: u64 = 16;
pub const WINDOW_MAX_COALESCE_MS: u64 = 32;

pub const INVALIDATE_REASON_ACCOUNT_ERASED: u8 = 1;
pub const INVALIDATE_REASON_STORAGE_CLOSED: u8 = 2;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum WindowDirection {
    Older,
    Newer,
}

#[derive(Debug, Clone)]
pub enum UiWindowDelta {
    ResetWindow {
        seq: u64,
        items: Vec<UiMessagePacket>,
        anchor_id: i64,
        has_before: bool,
        has_after: bool,
        following_latest: bool,
    },
    ShiftSlice {
        seq: u64,
        insert: Vec<UiMessagePacket>,
        at_start: bool,
        evicted_ids: Vec<i64>,
        has_before: bool,
        has_after: bool,
    },
    InsertBatch {
        seq: u64,
        items: Vec<UiMessagePacket>,
        at_start: bool,
    },
    ReplaceId {
        seq: u64,
        old_id: i64,
        item: UiMessagePacket,
    },
    PatchOne {
        seq: u64,
        item: UiMessagePacket,
    },
    RemoveIds {
        seq: u64,
        msg_ids: Vec<i64>,
    },
    ReadWatermark {
        seq: u64,
        reader_id: i64,
        up_to_msg_id: i64,
    },
    Invalidated {
        seq: u64,
        reason: u8,
    },
}

impl UiWindowDelta {
    pub fn seq(&self) -> u64 {
        match self {
            Self::ResetWindow { seq, .. }
            | Self::ShiftSlice { seq, .. }
            | Self::InsertBatch { seq, .. }
            | Self::ReplaceId { seq, .. }
            | Self::PatchOne { seq, .. }
            | Self::RemoveIds { seq, .. }
            | Self::ReadWatermark { seq, .. }
            | Self::Invalidated { seq, .. } => *seq,
        }
    }

    pub fn is_immediate(&self) -> bool {
        matches!(
            self,
            Self::ResetWindow { .. } | Self::ShiftSlice { .. } | Self::Invalidated { .. }
        )
    }
}

#[derive(Debug, Clone)]
pub enum WindowJumpOutcome {
    InWindow { anchor_id: i64 },
    Reset(UiWindowDelta),
    NeedRemoteFetch { before_id: i64, page_size: u32 },
}

pub struct StoreWindow {
    pub account_id: i64,
    pub chat_id: i64,
    pub account_gen: u64,
    pub seq: u64,
    pub following_latest: bool,
    pub has_before: bool,
    pub has_after: bool,
    pub highest_server_id: i64,
    pub tz_offset_minutes: i32,
    entries: VecDeque<UiMessagePacket>,
    by_msg_id: HashMap<i64, usize>,
    by_client_id: HashMap<String, i64>,
    watermarks: HashMap<i64, i64>,
}

impl StoreWindow {
    pub fn new(
        account_id: i64,
        chat_id: i64,
        account_gen: u64,
        tz_offset_minutes: i32,
    ) -> Self {
        Self {
            account_id,
            chat_id,
            account_gen,
            seq: 0,
            following_latest: true,
            has_before: false,
            has_after: false,
            highest_server_id: 0,
            tz_offset_minutes,
            entries: VecDeque::with_capacity(WINDOW_HARD_CAP),
            by_msg_id: HashMap::with_capacity(WINDOW_HARD_CAP),
            by_client_id: HashMap::new(),
            watermarks: HashMap::new(),
        }
    }

    #[inline]
    fn next_seq(&mut self) -> u64 {
        self.seq = self.seq.saturating_add(1);
        self.seq
    }

    fn rebuild_indexes(&mut self) {
        self.by_msg_id.clear();
        self.by_client_id.clear();
        for (idx, item) in self.entries.iter().enumerate() {
            self.by_msg_id.insert(item.msg_id, idx);
            if let Some(ref cid) = item.client_msg_id {
                self.by_client_id.insert(cid.clone(), item.msg_id);
            }
            if item.msg_id > self.highest_server_id {
                self.highest_server_id = item.msg_id;
            }
        }
    }

    pub fn len(&self) -> usize {
        self.entries.len()
    }

    pub fn is_empty(&self) -> bool {
        self.entries.is_empty()
    }

    pub fn contains(&self, msg_id: i64) -> bool {
        self.by_msg_id.contains_key(&msg_id)
    }

    pub fn first_order_key(&self) -> Option<&str> {
        self.entries.front().map(|e| e.order_key.as_str())
    }

    pub fn last_order_key(&self) -> Option<&str> {
        self.entries.back().map(|e| e.order_key.as_str())
    }

    pub fn snapshot(&self) -> Vec<UiMessagePacket> {
        self.entries.iter().cloned().collect()
    }

    pub fn reset(
        &mut self,
        items: Vec<UiMessagePacket>,
        anchor_id: i64,
        has_before: bool,
        has_after: bool,
        following_latest: bool,
    ) -> UiWindowDelta {
        self.entries = items.iter().cloned().collect();
        self.has_before = has_before;
        self.has_after = has_after;
        self.following_latest = following_latest;
        self.rebuild_indexes();
        let seq = self.next_seq();
        UiWindowDelta::ResetWindow {
            seq,
            items,
            anchor_id,
            has_before,
            has_after,
            following_latest,
        }
    }

    /// Appends or prepends a page slice and trims the far edge to `WINDOW_TARGET`
    /// once length exceeds `WINDOW_HARD_CAP` (preventing boundary thrashing).
    pub fn apply_shift(
        &mut self,
        direction: WindowDirection,
        batch: Vec<UiMessagePacket>,
        more_in_direction: bool,
    ) -> UiWindowDelta {
        let mut evicted_ids = Vec::new();
        let at_start = matches!(direction, WindowDirection::Older);

        if at_start {
            self.has_before = more_in_direction;
            for item in batch.iter().rev() {
                if !self.by_msg_id.contains_key(&item.msg_id) {
                    self.entries.push_front(item.clone());
                }
            }
            if self.entries.len() > batch.len() && !batch.is_empty() {
                let seam_left = batch.len().saturating_sub(1);
                let seam_right = seam_left + 1;
                if seam_right < self.entries.len() {
                    let mut left = self.entries[seam_left].clone();
                    let mut right = self.entries[seam_right].clone();
                    recompute_seam(&mut left, &mut right, self.tz_offset_minutes);
                    self.entries[seam_left] = left;
                    self.entries[seam_right] = right;
                }
            }
            if self.entries.len() > WINDOW_HARD_CAP {
                while self.entries.len() > WINDOW_TARGET {
                    if let Some(evicted) = self.entries.pop_back() {
                        evicted_ids.push(evicted.msg_id);
                    }
                }
                self.has_after = true;
                self.following_latest = false;
            }
        } else {
            self.has_after = more_in_direction;
            if !more_in_direction {
                self.following_latest = true;
            }
            let old_len = self.entries.len();
            for item in &batch {
                if !self.by_msg_id.contains_key(&item.msg_id) {
                    self.entries.push_back(item.clone());
                }
            }
            if old_len > 0 && self.entries.len() > old_len {
                let mut left = self.entries[old_len - 1].clone();
                let mut right = self.entries[old_len].clone();
                recompute_seam(&mut left, &mut right, self.tz_offset_minutes);
                self.entries[old_len - 1] = left;
                self.entries[old_len] = right;
            }
            if self.entries.len() > WINDOW_HARD_CAP {
                while self.entries.len() > WINDOW_TARGET {
                    if let Some(evicted) = self.entries.pop_front() {
                        evicted_ids.push(evicted.msg_id);
                    }
                }
                self.has_before = true;
            }
        }

        self.rebuild_indexes();
        let seq = self.next_seq();
        UiWindowDelta::ShiftSlice {
            seq,
            insert: batch,
            at_start,
            evicted_ids,
            has_before: self.has_before,
            has_after: self.has_after,
        }
    }

    pub fn apply_optimistic(&mut self, mut item: UiMessagePacket) -> Option<UiWindowDelta> {
        if !self.following_latest {
            return None;
        }
        if let Some(back) = self.entries.back_mut() {
            recompute_seam(back, &mut item, self.tz_offset_minutes);
        }
        self.entries.push_back(item.clone());
        self.rebuild_indexes();
        let seq = self.next_seq();
        Some(UiWindowDelta::InsertBatch {
            seq,
            items: vec![item],
            at_start: false,
        })
    }

    /// Replaces a temporary pending message (`old_id < 0`) matched by
    /// `client_msg_id` with its confirmed server echo without flickering.
    pub fn apply_confirmed_echo(&mut self, mut item: UiMessagePacket) -> UiWindowDelta {
        if let Some(cid) = item.client_msg_id.clone() {
            if let Some(&old_id) = self.by_client_id.get(&cid) {
                if let Some(&idx) = self.by_msg_id.get(&old_id) {
                    if idx > 0 {
                        let mut prev = self.entries[idx - 1].clone();
                        recompute_seam(&mut prev, &mut item, self.tz_offset_minutes);
                        self.entries[idx - 1] = prev;
                    }
                    if idx + 1 < self.entries.len() {
                        let mut next = self.entries[idx + 1].clone();
                        recompute_seam(&mut item, &mut next, self.tz_offset_minutes);
                        self.entries[idx + 1] = next;
                    }
                    self.entries[idx] = item.clone();
                    self.rebuild_indexes();
                    let seq = self.next_seq();
                    return UiWindowDelta::ReplaceId { seq, old_id, item };
                }
            }
        }
        if let Some(back) = self.entries.back_mut() {
            recompute_seam(back, &mut item, self.tz_offset_minutes);
        }
        self.entries.push_back(item.clone());
        self.rebuild_indexes();
        let seq = self.next_seq();
        UiWindowDelta::InsertBatch {
            seq,
            items: vec![item],
            at_start: false,
        }
    }

    pub fn apply_edit(&mut self, item: UiMessagePacket) -> Option<UiWindowDelta> {
        let &idx = self.by_msg_id.get(&item.msg_id)?;
        let existing_group = self.entries[idx].group_flags;
        let mut updated = item;
        updated.group_flags = existing_group;
        self.entries[idx] = updated.clone();
        let seq = self.next_seq();
        Some(UiWindowDelta::PatchOne { seq, item: updated })
    }

    pub fn apply_delete(&mut self, msg_ids: &[i64]) -> Option<UiWindowDelta> {
        let remove_set: HashSet<i64> = msg_ids.iter().copied().collect();
        let before_len = self.entries.len();
        self.entries.retain(|e| !remove_set.contains(&e.msg_id));
        if self.entries.len() == before_len {
            return None;
        }
        // Reconcile group flags across the list in O(N) (N <= 140).
        for i in 1..self.entries.len() {
            let mut prev = self.entries[i - 1].clone();
            let mut next = self.entries[i].clone();
            recompute_seam(&mut prev, &mut next, self.tz_offset_minutes);
            self.entries[i - 1] = prev;
            self.entries[i] = next;
        }
        self.rebuild_indexes();
        let seq = self.next_seq();
        Some(UiWindowDelta::RemoveIds {
            seq,
            msg_ids: msg_ids.to_vec(),
        })
    }

    pub fn apply_watermark(
        &mut self,
        reader_id: i64,
        up_to_msg_id: i64,
    ) -> Option<UiWindowDelta> {
        let prev = self.watermarks.get(&reader_id).copied().unwrap_or(0);
        if up_to_msg_id <= prev {
            return None;
        }
        self.watermarks.insert(reader_id, up_to_msg_id);
        for entry in &mut self.entries {
            if entry.msg_id > 0 && entry.sender_id != reader_id && entry.msg_id <= up_to_msg_id {
                entry.msg_flags |= MFLAG_IS_READ;
            }
        }
        let seq = self.next_seq();
        Some(UiWindowDelta::ReadWatermark {
            seq,
            reader_id,
            up_to_msg_id,
        })
    }

    pub fn invalidate(&mut self, reason: u8) -> UiWindowDelta {
        self.entries.clear();
        self.by_msg_id.clear();
        self.by_client_id.clear();
        let seq = self.next_seq();
        UiWindowDelta::Invalidated { seq, reason }
    }
}

/// Folds bursts of mutations within a 16 ms frame window:
/// - `PatchOne` folds onto a queued `InsertBatch` item with matching `msg_id`.
/// - `RemoveIds` cancels matching queued `InsertBatch` items (0 events to Dart).
/// - `ReadWatermark` collapses per `reader_id` to `max(up_to_msg_id)`.
#[derive(Default)]
pub struct DeltaCoalescer {
    pending: Vec<UiWindowDelta>,
}

impl DeltaCoalescer {
    pub fn push(&mut self, delta: UiWindowDelta) -> Vec<UiWindowDelta> {
        if delta.is_immediate() {
            let mut out = std::mem::take(&mut self.pending);
            out.push(delta);
            return out;
        }

        match delta {
            UiWindowDelta::PatchOne { seq, item } => {
                for existing in self.pending.iter_mut().rev() {
                    if let UiWindowDelta::InsertBatch { items, .. } = existing {
                        if let Some(pos) = items.iter().position(|m| m.msg_id == item.msg_id) {
                            items[pos] = item;
                            return Vec::new();
                        }
                    } else if let UiWindowDelta::PatchOne { item: prev, .. } = existing {
                        if prev.msg_id == item.msg_id {
                            *prev = item;
                            return Vec::new();
                        }
                    }
                }
                self.pending.push(UiWindowDelta::PatchOne { seq, item });
            }
            UiWindowDelta::RemoveIds { seq, msg_ids } => {
                let remove_set: HashSet<i64> = msg_ids.iter().copied().collect();
                let mut cancelled = HashSet::new();
                for existing in &mut self.pending {
                    if let UiWindowDelta::InsertBatch { items, .. } = existing {
                        items.retain(|m| {
                            if remove_set.contains(&m.msg_id) {
                                cancelled.insert(m.msg_id);
                                false
                            } else {
                                true
                            }
                        });
                    }
                }
                self.pending.retain(|d| {
                    !matches!(d, UiWindowDelta::InsertBatch { items, .. } if items.is_empty())
                });
                let remaining: Vec<i64> = msg_ids
                    .into_iter()
                    .filter(|id| !cancelled.contains(id))
                    .collect();
                if !remaining.is_empty() {
                    self.pending.push(UiWindowDelta::RemoveIds {
                        seq,
                        msg_ids: remaining,
                    });
                }
            }
            UiWindowDelta::ReadWatermark {
                seq,
                reader_id,
                up_to_msg_id,
            } => {
                for existing in self.pending.iter_mut().rev() {
                    if let UiWindowDelta::ReadWatermark {
                        reader_id: r,
                        up_to_msg_id: prev_id,
                        ..
                    } = existing
                    {
                        if *r == reader_id {
                            if up_to_msg_id > *prev_id {
                                *prev_id = up_to_msg_id;
                            }
                            return Vec::new();
                        }
                    }
                }
                self.pending.push(UiWindowDelta::ReadWatermark {
                    seq,
                    reader_id,
                    up_to_msg_id,
                });
            }
            other => self.pending.push(other),
        }

        Vec::new()
    }

    pub fn flush(&mut self) -> Vec<UiWindowDelta> {
        std::mem::take(&mut self.pending)
    }

    pub fn is_empty(&self) -> bool {
        self.pending.is_empty()
    }
}

// ============================================================================
// Active Window Registry
// ============================================================================

static WINDOWS: OnceLock<Mutex<HashMap<(i64, i64), StoreWindow>>> = OnceLock::new();

pub fn windows_registry() -> &'static Mutex<HashMap<(i64, i64), StoreWindow>> {
    WINDOWS.get_or_init(|| Mutex::new(HashMap::new()))
}

pub fn invalidate_account_windows(account_id: i64) -> Vec<UiWindowDelta> {
    let mut out = Vec::new();
    if let Ok(mut guard) = windows_registry().lock() {
        let keys: Vec<(i64, i64)> = guard
            .keys()
            .copied()
            .filter(|&(acc, _)| acc == account_id)
            .collect();
        for key in keys {
            if let Some(mut win) = guard.remove(&key) {
                out.push(win.invalidate(INVALIDATE_REASON_ACCOUNT_ERASED));
            }
        }
    }
    out
}

pub fn close_all_windows() {
    if let Ok(mut guard) = windows_registry().lock() {
        guard.clear();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn pkt(id: i64, client_id: Option<&str>, sent_ms: i64) -> UiMessagePacket {
        UiMessagePacket {
            msg_id: id,
            chat_id: 1,
            client_msg_id: client_id.map(str::to_owned),
            sender_id: 7,
            sender_username: "u".to_owned(),
            sender_display_name: "U".to_owned(),
            sender_avatar_url: None,
            sender_badges: Vec::new(),
            hidden_badges_count: 0,
            sent_ms,
            edited_ms: None,
            expires_at_ms: None,
            msg_flags: 0,
            group_flags: 0,
            reply_to_id: None,
            comments_count: 0,
            forward_sender: None,
            runs: Vec::new(),
            media: None,
            e2ee_file_key: None,
            reactions: Vec::new(),
            order_key: format!("m:1:1:{sent_ms:021}:0:{id:021}:{id}"),
            est_lines: 1,
        }
    }

    #[test]
    fn shift_enforces_hard_cap_140_and_trims_to_100() {
        let mut win = StoreWindow::new(1, 1, 0, 0);
        let init: Vec<_> = (100..210).map(|i| pkt(i, None, i * 1_000)).collect();
        win.reset(init, 209, true, false, true);
        assert_eq!(win.len(), 110);

        let older: Vec<_> = (60..100).map(|i| pkt(i, None, i * 1_000)).collect();
        let delta = win.apply_shift(WindowDirection::Older, older, true);
        assert_eq!(win.len(), WINDOW_TARGET);
        assert!(win.has_after);
        assert!(!win.following_latest);
        match delta {
            UiWindowDelta::ShiftSlice { evicted_ids, .. } => {
                assert_eq!(evicted_ids.len(), 50);
            }
            _ => panic!("expected ShiftSlice"),
        }
    }

    #[test]
    fn confirmed_echo_replaces_pending_by_client_id() {
        let mut win = StoreWindow::new(1, 1, 0, 0);
        win.reset(vec![pkt(1, None, 1_000)], 1, false, false, true);
        let opt = win.apply_optimistic(pkt(-9, Some("cid-1"), 2_000)).unwrap();
        assert_eq!(opt.seq(), 2);
        let echo = win.apply_confirmed_echo(pkt(42, Some("cid-1"), 2_100));
        match echo {
            UiWindowDelta::ReplaceId { old_id, item, .. } => {
                assert_eq!(old_id, -9);
                assert_eq!(item.msg_id, 42);
            }
            _ => panic!("expected ReplaceId"),
        }
        assert_eq!(win.len(), 2);
        assert!(win.contains(42));
        assert!(!win.contains(-9));
    }

    #[test]
    fn coalescer_folds_edit_collapses_delete_and_takes_max_watermark() {
        let mut c = DeltaCoalescer::default();
        assert!(c
            .push(UiWindowDelta::InsertBatch {
                seq: 1,
                items: vec![pkt(10, None, 1_000)],
                at_start: false,
            })
            .is_empty());
        assert!(c
            .push(UiWindowDelta::PatchOne {
                seq: 2,
                item: pkt(10, None, 1_500),
            })
            .is_empty());
        assert!(c
            .push(UiWindowDelta::ReadWatermark {
                seq: 3,
                reader_id: 2,
                up_to_msg_id: 100,
            })
            .is_empty());
        assert!(c
            .push(UiWindowDelta::ReadWatermark {
                seq: 4,
                reader_id: 2,
                up_to_msg_id: 120,
            })
            .is_empty());
        // Delete cancels queued insert completely!
        assert!(c
            .push(UiWindowDelta::RemoveIds {
                seq: 5,
                msg_ids: vec![10],
            })
            .is_empty());
        let flushed = c.flush();
        assert_eq!(flushed.len(), 1);
        match &flushed[0] {
            UiWindowDelta::ReadWatermark {
                reader_id,
                up_to_msg_id,
                ..
            } => {
                assert_eq!(*reader_id, 2);
                assert_eq!(*up_to_msg_id, 120);
            }
            other => panic!("unexpected delta: {other:?}"),
        }
    }
}
