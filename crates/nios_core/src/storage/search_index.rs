use std::collections::BTreeSet;

use rust_stemmers::{Algorithm, Stemmer};

use crate::crypto::E2EE_KEY_BYTES;

const MAX_TOKENS_PER_MESSAGE: usize = 96;
const MAX_QUERY_TOKENS: usize = 8;

fn stem_word(word: &str) -> Option<String> {
    let chars = word.chars().count();
    if chars < 4 {
        return None;
    }
    let has_cyrillic = word.chars().any(|c| ('\u{0400}'..='\u{04FF}').contains(&c));
    let has_latin = word.chars().any(|c| c.is_ascii_alphabetic());
    let algorithm = if has_cyrillic {
        Algorithm::Russian
    } else if has_latin {
        Algorithm::English
    } else {
        return None;
    };
    let stemmer = Stemmer::create(algorithm);
    let stemmed = stemmer.stem(word).into_owned();
    if stemmed.chars().count() < 2 {
        return None;
    }
    Some(stemmed)
}

/// Computes a deterministic 64-bit keyed BLAKE3 blind-index tag for a normalized feature.
/// Stored as signed `i64` to fit SQLite's native 8-byte integer B-tree index cleanly.
pub fn hash_feature(search_key: &[u8; E2EE_KEY_BYTES], feature: &str) -> i64 {
    let digest = blake3::keyed_hash(search_key, feature.as_bytes());
    let bytes = digest.as_bytes();
    let mut le = [0u8; 8];
    le.copy_from_slice(&bytes[..8]);
    i64::from_le_bytes(le)
}

fn tokenize_alnum_words(text: &str) -> Vec<String> {
    let lower = text.to_lowercase();
    let mut words = Vec::new();
    let mut current = String::new();
    for ch in lower.chars() {
        if ch.is_alphanumeric() {
            current.push(ch);
        } else if !current.is_empty() {
            words.push(std::mem::take(&mut current));
        }
    }
    if !current.is_empty() {
        words.push(current);
    }
    words
}

/// Extracts bounded keyed-BLAKE3 feature hashes (exact words, prefixes 2..=6, trigrams)
/// without exposing plaintext tokens on disk.
pub fn extract_index_hashes(search_key: &[u8; E2EE_KEY_BYTES], text: &str) -> Vec<i64> {
    let trimmed = text.trim();
    if trimmed.is_empty() {
        return Vec::new();
    }

    let mut seen = BTreeSet::new();
    let words = tokenize_alnum_words(trimmed);

    for word in &words {
        if seen.len() >= MAX_TOKENS_PER_MESSAGE {
            break;
        }
        let chars: Vec<char> = word.chars().collect();
        if chars.len() == 1 {
            seen.insert(hash_feature(search_key, &format!("c:{word}")));
        } else {
            seen.insert(hash_feature(search_key, &format!("w:{word}")));
        }
        let max_prefix = chars.len().min(6);
        for len in 2..=max_prefix {
            if seen.len() >= MAX_TOKENS_PER_MESSAGE {
                break;
            }
            let prefix: String = chars[..len].iter().collect();
            seen.insert(hash_feature(search_key, &format!("p:{prefix}")));
        }
        if chars.len() >= 3 {
            for win in chars.windows(3) {
                if seen.len() >= MAX_TOKENS_PER_MESSAGE {
                    break;
                }
                let trigram: String = win.iter().collect();
                seen.insert(hash_feature(search_key, &format!("t:{trigram}")));
            }
        }
        // Additive Snowball stemmer token (used strictly as fallback when exact search returns 0 hits).
        if seen.len() < MAX_TOKENS_PER_MESSAGE {
            if let Some(stem) = stem_word(word) {
                seen.insert(hash_feature(search_key, &format!("s:{stem}")));
            }
        }
    }

    // Fallback for single-char tokens or pure emoji/symbol searches.
    if seen.is_empty() {
        let lower = trimmed.to_lowercase();
        for ch in lower.chars().filter(|c| !c.is_whitespace()).take(16) {
            seen.insert(hash_feature(search_key, &format!("c:{ch}")));
        }
    }

    seen.into_iter().collect()
}

/// Extracts the minimal selective set of query tags for fast blind-index intersection.
pub fn extract_query_hashes(search_key: &[u8; E2EE_KEY_BYTES], query: &str) -> Vec<i64> {
    let trimmed = query.trim();
    if trimmed.is_empty() {
        return Vec::new();
    }

    let mut tags = BTreeSet::new();
    let words = tokenize_alnum_words(trimmed);
    for word in &words {
        if tags.len() >= MAX_QUERY_TOKENS {
            break;
        }
        let chars: Vec<char> = word.chars().collect();
        if chars.len() == 2 {
            tags.insert(hash_feature(search_key, &format!("p:{word}")));
        } else if chars.len() >= 3 && chars.len() <= 6 {
            // Matches both full words and prefixes up to 6 chars (e.g. searching "priv" matches "privet").
            tags.insert(hash_feature(search_key, &format!("p:{word}")));
        } else if chars.len() > 6 {
            // Long tokens look up 6-char prefix + trailing trigram for high selectivity.
            let prefix6: String = chars[..6].iter().collect();
            tags.insert(hash_feature(search_key, &format!("p:{prefix6}")));
            let tail3: String = chars[chars.len() - 3..].iter().collect();
            tags.insert(hash_feature(search_key, &format!("t:{tail3}")));
        }
    }

    if tags.is_empty() {
        // Handle 1-char or non-alphanumeric query fallback.
        let lower = trimmed.to_lowercase();
        if let Some(first_word) = words.first() {
            for ch in first_word.chars().take(4) {
                tags.insert(hash_feature(search_key, &format!("c:{ch}")));
            }
        } else {
            for ch in lower.chars().filter(|c| !c.is_whitespace()).take(4) {
                tags.insert(hash_feature(search_key, &format!("c:{ch}")));
            }
        }
    }

    tags.into_iter().collect()
}

/// Normalizes whitespace runs to single ASCII spaces and lowercases text so index extraction
/// and post-decrypt verification see identical token boundaries.
fn normalize_for_match(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    let mut pending_space = false;
    for ch in input.trim().to_lowercase().chars() {
        if ch.is_whitespace() {
            if !out.is_empty() {
                pending_space = true;
            }
        } else {
            if pending_space {
                out.push(' ');
                pending_space = false;
            }
            out.push(ch);
        }
    }
    out
}

/// Extracts normalized searchable fields (`content` preview projection, `media_name`,
/// `sender_display_name`, `sender_username`) independently so queries never match falsely across field boundaries.
pub fn extract_searchable_fields(payload_json: &str) -> Vec<String> {
    let Ok(val) = serde_json::from_str::<serde_json::Value>(payload_json) else {
        return Vec::new();
    };
    let mut fields = Vec::with_capacity(4);
    if let Some(raw_content) = val.get("content").and_then(|v| v.as_str()) {
        let preview = crate::preview::message_preview_text(raw_content);
        let normalized = normalize_for_match(&preview);
        if !normalized.is_empty() {
            fields.push(normalized);
        }
    }
    for key in ["media_name", "sender_display_name", "sender_username"] {
        if let Some(s) = val.get(key).and_then(|v| v.as_str()) {
            let normalized = normalize_for_match(s);
            if !normalized.is_empty() {
                fields.push(normalized);
            }
        }
    }
    fields
}

/// Exact case-insensitive post-decrypt verification guaranteeing zero false positives while
/// handling Markdown/newline whitespace folding and multi-word/multi-field matching identically to indexing.
pub fn verified_query_match(fields: &[String], query: &str) -> bool {
    let q_norm = normalize_for_match(query);
    if q_norm.is_empty() || fields.is_empty() {
        return false;
    }
    let words = tokenize_alnum_words(&q_norm);
    if words.is_empty() {
        return fields.iter().any(|f| f.contains(&q_norm));
    }
    words
        .iter()
        .all(|word| fields.iter().any(|field| field.contains(word.as_str())))
}

/// Extracts additive stem query tags (`s:<stem>`) used only when exact blind-index lookup yields 0 hits.
pub fn extract_stem_query_hashes(search_key: &[u8; E2EE_KEY_BYTES], query: &str) -> Vec<i64> {
    let trimmed = query.trim();
    if trimmed.is_empty() {
        return Vec::new();
    }
    let mut tags = BTreeSet::new();
    for word in tokenize_alnum_words(trimmed) {
        if tags.len() >= MAX_QUERY_TOKENS {
            break;
        }
        if let Some(stem) = stem_word(&word) {
            tags.insert(hash_feature(search_key, &format!("s:{stem}")));
        }
    }
    tags.into_iter().collect()
}

/// Post-decrypt verification for additive stemmer fallback queries.
pub fn verified_stem_match(fields: &[String], query: &str) -> bool {
    let q_norm = normalize_for_match(query);
    if q_norm.is_empty() || fields.is_empty() {
        return false;
    }
    let q_words = tokenize_alnum_words(&q_norm);
    if q_words.is_empty() {
        return false;
    }
    let field_stems: Vec<BTreeSet<String>> = fields
        .iter()
        .map(|f| {
            tokenize_alnum_words(f)
                .into_iter()
                .filter_map(|w| stem_word(&w))
                .collect()
        })
        .collect();
    q_words.iter().all(|w| {
        let Some(q_stem) = stem_word(w) else {
            return fields.iter().any(|f| f.contains(w.as_str()));
        };
        field_stems.iter().any(|stems| stems.contains(&q_stem))
    })
}
