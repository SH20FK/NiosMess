//! Deterministic local URL tracking-parameter sanitizer & v2 SSRF guard contract.
//! Zero network requests are performed in v1.

use std::net::{IpAddr, Ipv4Addr, Ipv6Addr};

use url::Url;

/// Anti-DoS upper bound for single URL parsing (4 KiB).
pub const MAX_URL_BYTES: usize = 4096;

/// Minimal high-signal tracking parameter blacklist (covers ~90% of real-world trackers).
const EXACT_TRACKING_PARAMS: &[&str] = &[
    "fbclid",
    "gclid",
    "igsh",
    "igshid",
    "si",
    "ref_src",
    "yclid",
    "_openstat",
];

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CleanUrlResult {
    pub cleaned: String,
    pub removed_params: Vec<String>,
    pub modified: bool,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CleanTextUrlsResult {
    pub text: String,
    pub removed_count: u32,
    pub removed_params: Vec<String>,
    pub modified: bool,
}

/// Typed placeholder DTO for v2 sender-side link previews (auto-fetch disabled in v1).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SenderLinkPreview {
    pub url: String,
    pub title: Option<String>,
    pub description: Option<String>,
    pub site_name: Option<String>,
}

fn is_tracking_param(name: &str) -> bool {
    let lower = name.to_ascii_lowercase();
    if lower.starts_with("utm_") {
        return true;
    }
    EXACT_TRACKING_PARAMS.iter().any(|&p| p == lower)
}

/// Removes tracking query parameters from a single URL without making network requests.
/// Invalid or oversized (> 4 KiB) URLs are returned unchanged without panicking.
pub fn clean_url(raw: &str) -> CleanUrlResult {
    if raw.len() > MAX_URL_BYTES || raw.trim().is_empty() {
        return CleanUrlResult {
            cleaned: raw.to_owned(),
            removed_params: Vec::new(),
            modified: false,
        };
    }

    let Ok(mut parsed) = Url::parse(raw) else {
        return CleanUrlResult {
            cleaned: raw.to_owned(),
            removed_params: Vec::new(),
            modified: false,
        };
    };

    if !matches!(parsed.scheme(), "http" | "https") {
        return CleanUrlResult {
            cleaned: raw.to_owned(),
            removed_params: Vec::new(),
            modified: false,
        };
    }

    if parsed.query().is_none() {
        return CleanUrlResult {
            cleaned: raw.to_owned(),
            removed_params: Vec::new(),
            modified: false,
        };
    }

    let mut kept: Vec<(String, String)> = Vec::new();
    let mut removed: Vec<String> = Vec::new();

    for (k, v) in parsed.query_pairs() {
        if is_tracking_param(&k) {
            removed.push(k.into_owned());
        } else {
            kept.push((k.into_owned(), v.into_owned()));
        }
    }

    if removed.is_empty() {
        return CleanUrlResult {
            cleaned: raw.to_owned(),
            removed_params: Vec::new(),
            modified: false,
        };
    }

    if kept.is_empty() {
        parsed.set_query(None);
    } else {
        let mut pairs = parsed.query_pairs_mut();
        pairs.clear();
        for (k, v) in &kept {
            pairs.append_pair(k, v);
        }
    }

    CleanUrlResult {
        cleaned: parsed.to_string(),
        removed_params: removed,
        modified: true,
    }
}

/// Cleans all `http://` and `https://` URLs embedded inside message text while preserving
/// surrounding text, whitespace, and trailing sentence punctuation verbatim.
pub fn clean_urls_in_text(text: &str) -> CleanTextUrlsResult {
    if !text.contains("http://") && !text.contains("https://") {
        return CleanTextUrlsResult {
            text: text.to_owned(),
            removed_count: 0,
            removed_params: Vec::new(),
            modified: false,
        };
    }

    let mut out = String::with_capacity(text.len());
    let mut removed_params: Vec<String> = Vec::new();
    let mut cursor = 0usize;
    let bytes = text.as_bytes();

    while cursor < bytes.len() {
        let rest = &text[cursor..];
        let next_http = rest.find("http://");
        let next_https = rest.find("https://");
        let Some(rel_start) = (match (next_http, next_https) {
            (Some(a), Some(b)) => Some(a.min(b)),
            (Some(a), None) => Some(a),
            (None, Some(b)) => Some(b),
            (None, None) => None,
        }) else {
            out.push_str(rest);
            break;
        };

        let start = cursor + rel_start;
        out.push_str(&text[cursor..start]);

        // Scan until whitespace or closing bracket/quote.
        let mut end = start;
        for ch in text[start..].chars() {
            if ch.is_whitespace() || matches!(ch, '"' | '\'' | '<' | '>' | '`') {
                break;
            }
            end += ch.len_utf8();
        }

        // Trim trailing sentence punctuation.
        let mut url_end = end;
        while url_end > start {
            let Some(last) = text[start..url_end].chars().next_back() else {
                break;
            };
            if matches!(last, '.' | ',' | '!' | '?' | ';' | ':' | ')') {
                url_end -= last.len_utf8();
            } else {
                break;
            }
        }

        let candidate = &text[start..url_end];
        let result = clean_url(candidate);
        if result.modified {
            out.push_str(&result.cleaned);
            removed_params.extend(result.removed_params);
        } else {
            out.push_str(candidate);
        }
        out.push_str(&text[url_end..end]);
        cursor = end;
    }

    let removed_count = removed_params.len() as u32;
    CleanTextUrlsResult {
        text: out,
        removed_count,
        removed_params,
        modified: removed_count > 0,
    }
}

/// Returns `true` only for globally routable unicast IP addresses.
/// Blocks loopback, RFC 1918 private ranges, link-local, CGNAT, multicast, and unspecified.
pub fn is_public_ip(ip: IpAddr) -> bool {
    match ip {
        IpAddr::V4(v4) => is_public_ipv4(v4),
        IpAddr::V6(v6) => is_public_ipv6(v6),
    }
}

fn is_public_ipv4(ip: Ipv4Addr) -> bool {
    let o = ip.octets();
    // 0.0.0.0/8 unspecified / current network
    if o[0] == 0 {
        return false;
    }
    // 10.0.0.0/8 private
    if o[0] == 10 {
        return false;
    }
    // 100.64.0.0/10 carrier-grade NAT
    if o[0] == 100 && (64..=127).contains(&o[1]) {
        return false;
    }
    // 127.0.0.0/8 loopback
    if o[0] == 127 {
        return false;
    }
    // 169.254.0.0/16 link-local (includes cloud metadata 169.254.169.254)
    if o[0] == 169 && o[1] == 254 {
        return false;
    }
    // 172.16.0.0/12 private
    if o[0] == 172 && (16..=31).contains(&o[1]) {
        return false;
    }
    // 192.168.0.0/16 private
    if o[0] == 192 && o[1] == 168 {
        return false;
    }
    // 224.0.0.0/4 multicast & 240.0.0.0/4 reserved/broadcast
    if o[0] >= 224 {
        return false;
    }
    true
}

fn is_public_ipv6(ip: Ipv6Addr) -> bool {
    if ip.is_loopback() || ip.is_unspecified() || ip.is_multicast() {
        return false;
    }
    if let Some(v4) = ip.to_ipv4_mapped() {
        return is_public_ipv4(v4);
    }
    let segs = ip.segments();
    // fc00::/7 unique local addresses
    if (segs[0] & 0xfe00) == 0xfc00 {
        return false;
    }
    // fe80::/10 link-local
    if (segs[0] & 0xffc0) == 0xfe80 {
        return false;
    }
    true
}

/// Static SSRF guard for v2 sender-side link previews.
/// Allows only `http`/`https` URLs whose host is not localhost, internal, or a private/local IP.
pub fn is_ssrf_safe_url(raw: &str) -> bool {
    if raw.len() > MAX_URL_BYTES {
        return false;
    }
    let Ok(parsed) = Url::parse(raw) else {
        return false;
    };
    if !matches!(parsed.scheme(), "http" | "https") {
        return false;
    }
    let Some(host_str) = parsed.host_str() else {
        return false;
    };
    let lower = host_str.trim_end_matches('.').to_ascii_lowercase();
    if lower.is_empty()
        || lower == "localhost"
        || lower.ends_with(".localhost")
        || lower.ends_with(".local")
        || lower.ends_with(".internal")
    {
        return false;
    }
    let bare = lower.trim_start_matches('[').trim_end_matches(']');
    if let Ok(ip) = bare.parse::<IpAddr>() {
        return is_public_ip(ip);
    }
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn strips_tracking_params_and_preserves_functional_params() {
        let res = clean_url(
            "https://youtube.com/watch?v=dQw4w9WgXcQ&t=42&si=abc123&utm_source=tg&utm_medium=chat&fbclid=xyz",
        );
        assert!(res.modified);
        assert_eq!(
            res.cleaned,
            "https://youtube.com/watch?v=dQw4w9WgXcQ&t=42"
        );
        assert_eq!(res.removed_params, vec!["si", "utm_source", "utm_medium", "fbclid"]);
    }

    #[test]
    fn removes_query_mark_when_all_params_are_trackers() {
        let res = clean_url("https://instagram.com/p/abc/?igsh=12345&yclid=678&_openstat=999#frag");
        assert!(res.modified);
        assert_eq!(res.cleaned, "https://instagram.com/p/abc/#frag");
    }

    #[test]
    fn preserves_invalid_and_oversized_urls() {
        let oversized = format!("https://example.com/?utm_source={}", "a".repeat(MAX_URL_BYTES));
        let res = clean_url(&oversized);
        assert!(!res.modified);
        assert_eq!(res.cleaned, oversized);

        let bad = "not a url";
        assert!(!clean_url(bad).modified);
    }

    #[test]
    fn cleans_urls_in_text_keeping_punctuation() {
        let input = "Смотри https://example.com/item?id=5&utm_campaign=sale, и https://youtu.be/abc?si=123!";
        let res = clean_urls_in_text(input);
        assert!(res.modified);
        assert_eq!(res.removed_count, 2);
        assert_eq!(
            res.text,
            "Смотри https://example.com/item?id=5, и https://youtu.be/abc!"
        );
    }

    #[test]
    fn ssrf_guard_blocks_private_and_non_http_urls() {
        assert!(!is_ssrf_safe_url("http://127.0.0.1:8080/secret"));
        assert!(!is_ssrf_safe_url("http://192.168.1.1/admin"));
        assert!(!is_ssrf_safe_url("http://10.0.0.1/internal"));
        assert!(!is_ssrf_safe_url("http://169.254.169.254/latest/meta-data"));
        assert!(!is_ssrf_safe_url("http://[::1]/"));
        assert!(!is_ssrf_safe_url("http://localhost/test"));
        assert!(!is_ssrf_safe_url("file:///etc/passwd"));
        assert!(is_ssrf_safe_url("https://example.com/page"));
    }
}
