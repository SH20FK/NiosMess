//! Deterministic pure-Rust fact extractor for local search facets (`f:link`, `f:amount`, `f:date`).
//!
//! No LLM, no network, no `f:unanswered`/`f:commitment` heuristics (omitted in v1 per `audit_07.md`).

use std::sync::OnceLock;

use aho_corasick::AhoCorasick;

pub const NORM_VERSION: u8 = 1;

pub const FACET_HAS_DATE: u32 = 1 << 0;
pub const FACET_HAS_AMOUNT: u32 = 1 << 1;
pub const FACET_HAS_LINK: u32 = 1 << 2;

pub const FACT_KIND_AMOUNT: u8 = 1;
pub const FACT_KIND_DATE: u8 = 2;
pub const FACT_KIND_LINK: u8 = 3;

const ALLOWED_TLDS: &[&str] = &["ru", "com", "org", "net", "io", "me", "рф"];

const CURRENCY_TRIGGERS: &[&str] = &[
    "₽",
    "руб.",
    "рублей",
    "рубля",
    "рубль",
    "руб",
    "usd",
    "$",
    "eur",
    "€",
    "евро",
];

const DATE_TRIGGERS: &[&str] = &[
    "послезавтра",
    "завтра",
    "сегодня",
    "понедельник",
    "вторник",
    "среду",
    "среда",
    "четверг",
    "пятницу",
    "пятница",
    "субботу",
    "суббота",
    "воскресенье",
    "января",
    "январе",
    "февраля",
    "феврале",
    "марта",
    "марте",
    "апреля",
    "апреле",
    "мая",
    "мае",
    "июня",
    "июне",
    "июля",
    "июле",
    "августа",
    "августе",
    "сентября",
    "сентябре",
    "октября",
    "октябре",
    "ноября",
    "ноябре",
    "декабря",
    "декабре",
];

fn currency_ac() -> &'static AhoCorasick {
    static AC: OnceLock<AhoCorasick> = OnceLock::new();
    AC.get_or_init(|| {
        AhoCorasick::builder()
            .ascii_case_insensitive(true)
            .build(CURRENCY_TRIGGERS)
            .expect("static currency triggers build")
    })
}

fn date_ac() -> &'static AhoCorasick {
    static AC: OnceLock<AhoCorasick> = OnceLock::new();
    AC.get_or_init(|| {
        AhoCorasick::builder()
            .ascii_case_insensitive(true)
            .build(DATE_TRIGGERS)
            .expect("static date triggers build")
    })
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ExtractedFact {
    pub kind: u8,
    pub norm_version: u8,
    pub norm_blob: Vec<u8>,
    pub norm_display: String,
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct ExtractedFacts {
    pub facet_mask: u32,
    pub facts: Vec<ExtractedFact>,
}

fn encode_amount_blob(minor_units: i64, currency: [u8; 3], flags: u8) -> Vec<u8> {
    let mut out = Vec::with_capacity(13);
    out.push(NORM_VERSION);
    out.extend_from_slice(&minor_units.to_le_bytes());
    out.extend_from_slice(&currency);
    out.push(flags);
    out
}

fn encode_date_blob(resolved_ts_ms: i64, is_relative: bool, precision: u8) -> Vec<u8> {
    let mut out = Vec::with_capacity(11);
    out.push(NORM_VERSION);
    out.extend_from_slice(&resolved_ts_ms.to_le_bytes());
    out.push(u8::from(is_relative));
    out.push(precision);
    out
}

fn encode_link_blob(domain_hash: u64, start_off: u16, len: u16) -> Vec<u8> {
    let mut out = Vec::with_capacity(13);
    out.push(NORM_VERSION);
    out.extend_from_slice(&domain_hash.to_le_bytes());
    out.extend_from_slice(&start_off.to_le_bytes());
    out.extend_from_slice(&len.to_le_bytes());
    out
}

fn format_thousands(val: i64) -> String {
    let neg = val < 0;
    let s = val.unsigned_abs().to_string();
    let mut out = String::with_capacity(s.len() + s.len() / 3 + 1);
    if neg {
        out.push('-');
    }
    for (idx, ch) in s.chars().enumerate() {
        if idx > 0 && (s.len() - idx) % 3 == 0 {
            out.push(' ');
        }
        out.push(ch);
    }
    out
}

fn currency_info(token: &str) -> Option<([u8; 3], &'static str)> {
    let lower = token.to_lowercase();
    if lower == "₽"
        || lower == "руб"
        || lower == "руб."
        || lower == "рублей"
        || lower == "рубля"
        || lower == "рубль"
    {
        Some((*b"RUB", "₽"))
    } else if lower == "$" || lower == "usd" {
        Some((*b"USD", "$"))
    } else if lower == "€" || lower == "eur" || lower == "евро" {
        Some((*b"EUR", "€"))
    } else {
        None
    }
}

fn is_word_char(ch: char) -> bool {
    ch.is_alphanumeric() || ch == '_'
}

fn extract_links(text: &str, out: &mut ExtractedFacts) {
    let mut start = 0usize;
    let bytes = text.as_bytes();
    while start < bytes.len() {
        // Skip whitespace.
        let Some(first_ch) = text[start..].chars().next() else {
            break;
        };
        if first_ch.is_whitespace() {
            start += first_ch.len_utf8();
            continue;
        }
        let mut end = start;
        for ch in text[start..].chars() {
            if ch.is_whitespace() || matches!(ch, '"' | '\'' | '<' | '>' | '`' | '(' | ')') {
                break;
            }
            end += ch.len_utf8();
        }
        let raw = &text[start..end];
        let trimmed = raw.trim_end_matches(|c: char| matches!(c, '.' | ',' | '!' | '?' | ';' | ':'));
        let candidate = trimmed.trim_start_matches(|c: char| matches!(c, '[' | '(' | '{'));

        if let Some(domain) = classify_link(candidate) {
            let hash_bytes = blake3::hash(domain.to_lowercase().as_bytes());
            let mut le = [0u8; 8];
            le.copy_from_slice(&hash_bytes.as_bytes()[..8]);
            let domain_hash = u64::from_le_bytes(le);
            let off = start.min(u16::MAX as usize) as u16;
            let len = candidate.len().min(u16::MAX as usize) as u16;
            out.facet_mask |= FACET_HAS_LINK;
            out.facts.push(ExtractedFact {
                kind: FACT_KIND_LINK,
                norm_version: NORM_VERSION,
                norm_blob: encode_link_blob(domain_hash, off, len),
                norm_display: domain,
            });
        }
        start = end.max(start + first_ch.len_utf8());
    }
}

fn classify_link(token: &str) -> Option<String> {
    if token.len() < 4 || token.contains('@') {
        return None;
    }
    let lower = token.to_lowercase();
    if lower.starts_with("http://") || lower.starts_with("https://") {
        let after = lower
            .strip_prefix("https://")
            .or_else(|| lower.strip_prefix("http://"))?;
        let host = after.split(['/', '?', '#']).next()?.split(':').next()?;
        if host.contains('.') && !host.starts_with('.') && !host.ends_with('.') {
            return Some(host.to_owned());
        }
        return None;
    }
    if lower.starts_with("t.me/") {
        return Some("t.me".to_owned());
    }
    // Reject version strings like v1.2.3 or bare numbers like 1.2.3.
    let host = lower.split(['/', '?', '#']).next()?;
    if host.contains("..") || host.starts_with('.') || host.ends_with('.') {
        return None;
    }
    let mut parts = host.rsplit('.');
    let tld = parts.next()?;
    let label = parts.next()?;
    if label.is_empty() || label.chars().all(|c| c.is_ascii_digit()) {
        return None;
    }
    if !ALLOWED_TLDS.iter().any(|&allowed| allowed == tld) {
        return None;
    }
    if !host
        .chars()
        .all(|c| c.is_alphanumeric() || c == '.' || c == '-')
    {
        return None;
    }
    // Reject leading 'v' version patterns like v2.0.io (rare, safe check).
    if parts.next().is_some() && label.chars().all(|c| c.is_ascii_digit()) {
        return None;
    }
    Some(host.to_owned())
}

fn parse_number_before(slice: &str) -> Option<(i64, u8, usize)> {
    let trimmed = slice.trim_end();
    if trimmed.is_empty() {
        return None;
    }
    // Walk backwards collecting digits, spaces (thousand sep), ',' or '.'.
    let mut start = trimmed.len();
    let mut has_digit = false;
    let mut sep_count = 0usize;
    let mut last_sep_idx: Option<usize> = None;
    for (idx, ch) in trimmed.char_indices().rev() {
        if ch.is_ascii_digit() {
            has_digit = true;
            start = idx;
        } else if ch == ' ' || ch == '\u{00A0}' {
            // Only allow space inside thousands group if preceded by digit.
            if !has_digit {
                break;
            }
            let prev = trimmed[..idx].chars().next_back();
            if prev.is_some_and(|p| p.is_ascii_digit()) {
                start = idx;
            } else {
                break;
            }
        } else if (ch == '.' || ch == ',') && has_digit && sep_count == 0 {
            sep_count += 1;
            last_sep_idx = Some(idx);
            start = idx;
        } else {
            break;
        }
    }
    if !has_digit {
        return None;
    }
    // Check leading boundary: reject if glued to a letter/version prefix (`v1500` or `id123`).
    if let Some(prev) = trimmed[..start].chars().next_back() {
        if prev.is_alphanumeric() || prev == '-' || prev == ':' {
            return None;
        }
    }
    let num_str = &trimmed[start..];
    // Reject if >1 whitespace gap between original slice end and currency.
    let gap = slice[trimmed.len()..].len();
    if gap > 2 {
        return None;
    }

    let (int_part, frac_part) = if let Some(sep_pos) = last_sep_idx {
        let rel = sep_pos - start;
        let frac = &num_str[rel + 1..];
        if frac.len() <= 2 && frac.chars().all(|c| c.is_ascii_digit()) {
            (&num_str[..rel], frac)
        } else {
            (num_str, "")
        }
    } else {
        (num_str, "")
    };

    let clean_int: String = int_part.chars().filter(|c| c.is_ascii_digit()).collect();
    if clean_int.is_empty() || clean_int.len() > 12 {
        return None;
    }
    let major: i64 = clean_int.parse().ok()?;
    let minor_frac: i64 = if frac_part.is_empty() {
        0
    } else if frac_part.len() == 1 {
        frac_part.parse::<i64>().ok()? * 10
    } else {
        frac_part.parse::<i64>().ok()?
    };
    let flags = u8::from(!frac_part.is_empty());
    let minor_units = major.saturating_mul(100).saturating_add(minor_frac);
    if minor_units <= 0 {
        return None;
    }
    Some((minor_units, flags, start))
}

fn parse_number_after(slice: &str) -> Option<(i64, u8)> {
    let trimmed_start = slice.trim_start();
    let gap = slice.len() - trimmed_start.len();
    if gap > 2 || trimmed_start.is_empty() {
        return None;
    }
    let mut end = 0usize;
    let mut has_digit = false;
    let mut sep_pos: Option<usize> = None;
    for (idx, ch) in trimmed_start.char_indices() {
        if ch.is_ascii_digit() {
            has_digit = true;
            end = idx + ch.len_utf8();
        } else if (ch == ' ' || ch == '\u{00A0}') && has_digit {
            let next = trimmed_start[idx + ch.len_utf8()..].chars().next();
            if next.is_some_and(|n| n.is_ascii_digit()) {
                // Only allow thousands separator group of 3 digits.
                let group: String = trimmed_start[idx + ch.len_utf8()..]
                    .chars()
                    .take_while(|c| c.is_ascii_digit())
                    .collect();
                if group.len() == 3 {
                    end = idx + ch.len_utf8();
                } else {
                    break;
                }
            } else {
                break;
            }
        } else if (ch == '.' || ch == ',') && has_digit && sep_pos.is_none() {
            sep_pos = Some(idx);
            end = idx + ch.len_utf8();
        } else {
            break;
        }
    }
    if !has_digit {
        return None;
    }
    let num_str = trimmed_start[..end].trim_end_matches(['.', ',']);
    let (int_part, frac_part) = if let Some(sp) = sep_pos.filter(|&p| p < num_str.len()) {
        let frac = &num_str[sp + 1..];
        if frac.len() <= 2 && frac.chars().all(|c| c.is_ascii_digit()) {
            (&num_str[..sp], frac)
        } else {
            (num_str, "")
        }
    } else {
        (num_str, "")
    };
    let clean_int: String = int_part.chars().filter(|c| c.is_ascii_digit()).collect();
    if clean_int.is_empty() || clean_int.len() > 12 {
        return None;
    }
    let major: i64 = clean_int.parse().ok()?;
    let minor_frac: i64 = if frac_part.is_empty() {
        0
    } else if frac_part.len() == 1 {
        frac_part.parse::<i64>().ok()? * 10
    } else {
        frac_part.parse::<i64>().ok()?
    };
    let flags = u8::from(!frac_part.is_empty());
    let minor_units = major.saturating_mul(100).saturating_add(minor_frac);
    if minor_units <= 0 {
        return None;
    }
    Some((minor_units, flags))
}

fn format_amount(minor_units: i64, sym: &str, flags: u8) -> String {
    let major = minor_units / 100;
    let frac = (minor_units % 100).abs();
    let num = if flags != 0 && frac != 0 {
        format!("{}.{:02}", format_thousands(major), frac)
    } else {
        format_thousands(major)
    };
    if sym == "$" {
        format!("${num}")
    } else {
        format!("{num} {sym}")
    }
}

fn extract_amounts(text: &str, out: &mut ExtractedFacts) {
    let lower = text.to_lowercase();
    let ac = currency_ac();
    let mut found_any = false;
    for mat in ac.find_iter(&lower) {
        let matched = &lower[mat.start()..mat.end()];
        // Word boundary check for alphabetic currency triggers (`руб`, `usd`, `eur`, `евро`).
        if matched.chars().any(|c| c.is_alphabetic()) {
            let before_ok = lower[..mat.start()]
                .chars()
                .next_back()
                .is_none_or(|c| !is_word_char(c));
            let after_ok = lower[mat.end()..]
                .chars()
                .next()
                .is_none_or(|c| !is_word_char(c));
            if !before_ok || !after_ok {
                continue;
            }
        }
        let Some((code, sym)) = currency_info(matched) else {
            continue;
        };

        // Check `1 500 ₽` (number before currency) first.
        if let Some((minor, flags, _)) = parse_number_before(&lower[..mat.start()]) {
            out.facet_mask |= FACET_HAS_AMOUNT;
            out.facts.push(ExtractedFact {
                kind: FACT_KIND_AMOUNT,
                norm_version: NORM_VERSION,
                norm_blob: encode_amount_blob(minor, code, flags),
                norm_display: format_amount(minor, sym, flags),
            });
            found_any = true;
            continue;
        }

        // Check `$40` / `€25` (currency before number) only for symbols/codes.
        if matches!(matched, "$" | "€" | "usd" | "eur") {
            if let Some((minor, flags)) = parse_number_after(&lower[mat.end()..]) {
                out.facet_mask |= FACET_HAS_AMOUNT;
                out.facts.push(ExtractedFact {
                    kind: FACT_KIND_AMOUNT,
                    norm_version: NORM_VERSION,
                    norm_blob: encode_amount_blob(minor, code, flags),
                    norm_display: format_amount(minor, sym, flags),
                });
                found_any = true;
            }
        }
    }
    let _ = found_any;
}

fn month_name_short(month: u32) -> &'static str {
    match month {
        1 => "янв",
        2 => "фев",
        3 => "мар",
        4 => "апр",
        5 => "мая",
        6 => "июн",
        7 => "июл",
        8 => "авг",
        9 => "сен",
        10 => "окт",
        11 => "ноя",
        12 => "дек",
        _ => "",
    }
}

fn extract_numeric_dates(text: &str, reference_ts_ms: i64, out: &mut ExtractedFacts) {
    // Tokenize on whitespace and punctuation except `.` so we catch `21.12`, `21.12.2026`, `v1.2.3`.
    let mut start = 0usize;
    let bytes = text.as_bytes();
    while start < bytes.len() {
        let Some(ch) = text[start..].chars().next() else {
            break;
        };
        if !ch.is_alphanumeric() {
            start += ch.len_utf8();
            continue;
        }
        let mut end = start;
        for c in text[start..].chars() {
            if c.is_alphanumeric() || c == '.' || c == ':' || c == '-' {
                end += c.len_utf8();
            } else {
                break;
            }
        }
        let token = text[start..end].trim_end_matches('.');
        start = end;

        // Reject versions (`v1.2.3`, `v2.03.2023`), times (`19:45`), scores (`3-2`).
        if token.contains(':') || token.contains('-') || token.starts_with(['v', 'V']) {
            continue;
        }
        let parts: Vec<&str> = token.split('.').collect();
        if parts.len() != 2 && parts.len() != 3 {
            continue;
        }
        if !parts.iter().all(|p| !p.is_empty() && p.chars().all(|c| c.is_ascii_digit())) {
            continue;
        }
        // Reject 3-part semantic versions like `1.2.3` or `2.13.0` (year must be 4 digits 1970..=2100).
        if parts.len() == 3 && parts[2].len() != 4 {
            continue;
        }
        // DD.MM must be 1..=2 digits each.
        if parts[0].len() > 2 || parts[1].len() != 2 {
            continue;
        }
        let Ok(day) = parts[0].parse::<u32>() else {
            continue;
        };
        let Ok(month) = parts[1].parse::<u32>() else {
            continue;
        };
        if !(1..=31).contains(&day) || !(1..=12).contains(&month) {
            continue;
        }
        if parts.len() == 3 {
            let Ok(year) = parts[2].parse::<u32>() else {
                continue;
            };
            if !(1970..=2100).contains(&year) {
                continue;
            }
            out.facet_mask |= FACET_HAS_DATE;
            out.facts.push(ExtractedFact {
                kind: FACT_KIND_DATE,
                norm_version: NORM_VERSION,
                norm_blob: encode_date_blob(reference_ts_ms, false, 3),
                norm_display: format!("{day} {} {year}", month_name_short(month)),
            });
        } else {
            // Require explicit two-digit day or month > 0; reject `0.01`, `1.00`.
            out.facet_mask |= FACET_HAS_DATE;
            out.facts.push(ExtractedFact {
                kind: FACT_KIND_DATE,
                norm_version: NORM_VERSION,
                norm_blob: encode_date_blob(reference_ts_ms, false, 2),
                norm_display: format!("{day} {}", month_name_short(month)),
            });
        }
    }
}

fn extract_text_dates(text: &str, reference_ts_ms: i64, out: &mut ExtractedFacts) {
    let lower = text.to_lowercase();
    const DAY_MS: i64 = 86_400_000;
    for mat in date_ac().find_iter(&lower) {
        let before_ok = lower[..mat.start()]
            .chars()
            .next_back()
            .is_none_or(|c| !is_word_char(c));
        let after_ok = lower[mat.end()..]
            .chars()
            .next()
            .is_none_or(|c| !is_word_char(c));
        if !before_ok || !after_ok {
            continue;
        }
        let matched = &lower[mat.start()..mat.end()];
        let (ts, is_rel, display) = match matched {
            "сегодня" => (reference_ts_ms, true, "сегодня".to_owned()),
            "завтра" => (reference_ts_ms.saturating_add(DAY_MS), true, "завтра".to_owned()),
            "послезавтра" => (
                reference_ts_ms.saturating_add(2 * DAY_MS),
                true,
                "послезавтра".to_owned(),
            ),
            _ => {
                // If preceded by a day number (e.g. `21 декабря`), attach it to display.
                let prefix_day = lower[..mat.start()]
                    .trim_end()
                    .rsplit(|c: char| !c.is_ascii_digit())
                    .next()
                    .and_then(|s| s.parse::<u32>().ok())
                    .filter(|&d| (1..=31).contains(&d));
                let disp = if let Some(d) = prefix_day {
                    format!("{d} {matched}")
                } else {
                    matched.to_owned()
                };
                (reference_ts_ms, false, disp)
            }
        };
        out.facet_mask |= FACET_HAS_DATE;
        out.facts.push(ExtractedFact {
            kind: FACT_KIND_DATE,
            norm_version: NORM_VERSION,
            norm_blob: encode_date_blob(ts, is_rel, if is_rel { 1 } else { 2 }),
            norm_display: display,
        });
    }
}

/// Extracts high-precision structured facts (`f:link`, `f:amount`, `f:date`) from message text.
pub fn extract_facts(text: &str, reference_ts_ms: i64) -> ExtractedFacts {
    let mut out = ExtractedFacts::default();
    if text.trim().is_empty() {
        return out;
    }
    extract_links(text, &mut out);
    extract_amounts(text, &mut out);
    extract_numeric_dates(text, reference_ts_ms, &mut out);
    extract_text_dates(text, reference_ts_ms, &mut out);
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn extracts_valid_facets_and_rejects_noise() {
        let f = extract_facts("Скинь 1 500 ₽ до 21.12.2026 на https://ni-os.ru/pay?a=1", 0);
        assert_eq!(f.facet_mask, FACET_HAS_LINK | FACET_HAS_AMOUNT | FACET_HAS_DATE);
        assert!(f.facts.iter().any(|x| x.kind == FACT_KIND_AMOUNT && x.norm_display == "1 500 ₽"));
        assert!(f.facts.iter().any(|x| x.kind == FACT_KIND_LINK && x.norm_display == "ni-os.ru"));
        assert!(f.facts.iter().any(|x| x.kind == FACT_KIND_DATE && x.norm_display == "21 дек 2026"));

        let noise = extract_facts("Версия v1.2.3 и v2.03.2023 в 19:45 счёт 3-2 число 1500 почта a@b.com", 0);
        assert_eq!(noise.facet_mask, 0);
        assert!(noise.facts.is_empty());
    }
}
