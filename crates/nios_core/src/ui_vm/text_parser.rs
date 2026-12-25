//! Linear O(N) ASCII byte-scanner for message text runs.
//!
//! Guarantees:
//! - `#![deny(unsafe_code)]` (all ASCII delimiters are `< 0x80`, so every slice
//!   boundary is a valid UTF-8 char boundary in O(1)).
//! - Zero `Regex`, zero `chars().collect()`, zero backtracking.
//! - Monotonic `close_cursor` keeps even pathological unclosed `**a **a ...`
//!   inputs strictly linear O(N).
//! - Exact parity with `pulse_flutter/lib/widgets/chat/bubble/bubble_text_renderer.dart`
//!   and `custom_emoji.dart`.

use std::borrow::Cow;

use super::UiTextRun;

/// Parses a message string into compact [UiTextRun] items.
///
/// When `parse_spoilers` is true, `||secret||` segments are emitted as
/// `UiTextRun::Spoiler` and the surrounding text runs through the standard
/// 4-phase scanner.
pub fn parse_message_runs(input: &str, parse_spoilers: bool) -> (Vec<UiTextRun>, bool) {
    if input.is_empty() {
        return (Vec::new(), false);
    }

    let mut runs = Vec::new();
    let mut has_spoiler = false;

    if parse_spoilers && input.contains("||") {
        let bytes = input.as_bytes();
        let mut cursor = 0usize;
        while cursor < bytes.len() {
            if let Some(rel_open) = find_double_pipe(bytes, cursor) {
                let open = cursor + rel_open;
                let inner_start = open + 2;
                if let Some(rel_close) = find_double_pipe(bytes, inner_start) {
                    let close = inner_start + rel_close;
                    if close > inner_start {
                        if open > cursor {
                            parse_four_phase(&input[cursor..open], &mut runs);
                        }
                        runs.push(UiTextRun::Spoiler {
                            text: input[inner_start..close].to_owned(),
                        });
                        has_spoiler = true;
                        cursor = close + 2;
                        continue;
                    }
                }
            }
            parse_four_phase(&input[cursor..], &mut runs);
            break;
        }
    } else {
        parse_four_phase(input, &mut runs);
    }

    (runs, has_spoiler)
}

#[inline]
fn find_double_pipe(bytes: &[u8], from: usize) -> Option<usize> {
    if from >= bytes.len() {
        return None;
    }
    let slice = &bytes[from..];
    slice.windows(2).position(|w| w[0] == b'|' && w[1] == b'|')
}

/// Phase 1 (`**bold**`) -> Phase 2 (unescape) -> Phase 3 (URL & `@mention`) ->
/// Phase 4 (`:shortcode:` inside plain prefix/tail segments only).
fn parse_four_phase(text: &str, out: &mut Vec<UiTextRun>) {
    if text.is_empty() {
        return;
    }
    let bytes = text.as_bytes();
    let mut start = 0usize;
    let mut search = 0usize;
    let mut close_cursor = 0usize;

    while let Some(open) = find_double_star(bytes, search) {
        if is_escaped(bytes, open) {
            search = open + 1;
            continue;
        }
        let min_close = (open + 2).max(close_cursor);
        let mut close_opt = find_double_star(bytes, min_close);
        while let Some(c) = close_opt {
            if !is_escaped(bytes, c) {
                break;
            }
            close_opt = find_double_star(bytes, c + 1);
        }
        let Some(close) = close_opt else {
            // No unescaped closing `**` remains anywhere to the right.
            break;
        };
        close_cursor = close + 2;

        if start < open {
            let unescaped = unescape_markdown(&text[start..open]);
            scan_tokens_and_emoji(&unescaped, false, out);
        }
        if open + 2 < close {
            let unescaped = unescape_markdown(&text[open + 2..close]);
            scan_tokens_and_emoji(&unescaped, true, out);
        }
        start = close + 2;
        search = start;
    }

    if start < bytes.len() {
        let unescaped = unescape_markdown(&text[start..]);
        scan_tokens_and_emoji(&unescaped, false, out);
    }
}

#[inline]
fn find_double_star(bytes: &[u8], from: usize) -> Option<usize> {
    if from + 1 >= bytes.len() {
        return None;
    }
    bytes[from..]
        .windows(2)
        .position(|w| w[0] == b'*' && w[1] == b'*')
        .map(|rel| from + rel)
}

#[inline]
fn is_escaped(bytes: &[u8], mut idx: usize) -> bool {
    let mut slashes = 0usize;
    while idx > 0 {
        idx -= 1;
        if bytes[idx] == b'\\' {
            slashes += 1;
        } else {
            break;
        }
    }
    slashes % 2 == 1
}

/// Mirrors `RegExp(r'\\([\\*_`\[\]])')` with zero allocation when no `\` exists.
fn unescape_markdown(segment: &str) -> Cow<'_, str> {
    if !segment.as_bytes().contains(&b'\\') {
        return Cow::Borrowed(segment);
    }
    let bytes = segment.as_bytes();
    let mut out = String::with_capacity(segment.len());
    let mut i = 0usize;
    let mut last_copy = 0usize;
    while i + 1 < bytes.len() {
        if bytes[i] == b'\\'
            && matches!(
                bytes[i + 1],
                b'\\' | b'*' | b'_' | b'`' | b'[' | b']'
            )
        {
            out.push_str(&segment[last_copy..i]);
            out.push(bytes[i + 1] as char);
            i += 2;
            last_copy = i;
        } else {
            i += 1;
        }
    }
    out.push_str(&segment[last_copy..]);
    Cow::Owned(out)
}

#[inline]
fn is_ascii_word(b: u8) -> bool {
    b.is_ascii_alphanumeric() || b == b'_'
}

#[inline]
fn is_url_stop(b: u8) -> bool {
    b.is_ascii_whitespace() || matches!(b, b'<' | b'>' | b'"' | b'\'' | b')')
}

#[inline]
fn is_trailing_punct(b: u8) -> bool {
    matches!(b, b'.' | b',' | b'!' | b'?' | b';' | b':' | b')' | b']')
}

#[inline]
fn starts_with_ignore_ascii_case(bytes: &[u8], idx: usize, needle: &[u8]) -> bool {
    bytes
        .get(idx..idx + needle.len())
        .is_some_and(|slice| slice.eq_ignore_ascii_case(needle))
}

fn match_url_prefix(bytes: &[u8], idx: usize) -> Option<usize> {
    for scheme in [
        b"https://".as_slice(),
        b"http://".as_slice(),
        b"niosmess://".as_slice(),
        b"tg://".as_slice(),
    ] {
        if starts_with_ignore_ascii_case(bytes, idx, scheme) {
            return Some(scheme.len());
        }
    }
    let at_word_boundary = idx == 0 || !is_ascii_word(bytes[idx - 1]);
    if at_word_boundary {
        for host in [
            b"telegram.me/".as_slice(),
            b"ni-os.ru/".as_slice(),
            b"t.me/".as_slice(),
        ] {
            if starts_with_ignore_ascii_case(bytes, idx, host) {
                return Some(host.len());
            }
        }
    }
    None
}

fn scan_tokens_and_emoji(text: &str, bold: bool, out: &mut Vec<UiTextRun>) {
    let bytes = text.as_bytes();
    let mut i = 0usize;
    let mut plain_start = 0usize;

    while i < bytes.len() {
        let b = bytes[i];
        if b < 0x80 {
            if let Some(prefix_len) = match_url_prefix(bytes, i) {
                let mut end = i + prefix_len;
                while end < bytes.len() && !is_url_stop(bytes[end]) {
                    end += 1;
                }
                if end > i + prefix_len {
                    if plain_start < i {
                        scan_custom_emoji(&text[plain_start..i], bold, out);
                    }
                    let mut trim_end = end;
                    while trim_end > i && is_trailing_punct(bytes[trim_end - 1]) {
                        trim_end -= 1;
                    }
                    let tok = &text[i..trim_end];
                    let trailing = &text[trim_end..end];
                    out.push(UiTextRun::Url {
                        text: tok.to_owned(),
                        href: tok.to_owned(),
                        trailing: trailing.to_owned(),
                        bold,
                    });
                    i = end;
                    plain_start = end;
                    continue;
                }
            } else if b == b'@' {
                let mut end = i + 1;
                let max_end = (i + 1 + 32).min(bytes.len());
                while end < max_end && is_ascii_word(bytes[end]) {
                    end += 1;
                }
                if end - (i + 1) >= 3 {
                    if plain_start < i {
                        scan_custom_emoji(&text[plain_start..i], bold, out);
                    }
                    let tok = &text[i..end];
                    let handle = &text[i + 1..end];
                    out.push(UiTextRun::Mention {
                        text: tok.to_owned(),
                        handle: handle.to_owned(),
                        trailing: String::new(),
                        bold,
                    });
                    i = end;
                    plain_start = end;
                    continue;
                }
            }
        }
        i += 1;
    }

    if plain_start < bytes.len() {
        scan_custom_emoji(&text[plain_start..], bold, out);
    }
}

#[inline]
fn is_shortcode_char(b: u8) -> bool {
    b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'_'
}

fn scan_custom_emoji(text: &str, bold: bool, out: &mut Vec<UiTextRun>) {
    let bytes = text.as_bytes();
    let mut i = 0usize;
    let mut plain_start = 0usize;

    while i < bytes.len() {
        if bytes[i] == b':' {
            let start = i + 1;
            let mut j = start;
            let max_end = (start + 64).min(bytes.len());
            while j < max_end && is_shortcode_char(bytes[j]) {
                j += 1;
            }
            let len = j - start;
            if len >= 2 && j < bytes.len() && bytes[j] == b':' {
                if plain_start < i {
                    push_plain(out, &text[plain_start..i], bold);
                }
                out.push(UiTextRun::CustomEmoji {
                    shortcode: text[start..j].to_owned(),
                    bold,
                });
                i = j + 1;
                plain_start = i;
                continue;
            }
        }
        i += 1;
    }

    if plain_start < bytes.len() {
        push_plain(out, &text[plain_start..], bold);
    }
}

#[inline]
fn push_plain(out: &mut Vec<UiTextRun>, text: &str, bold: bool) {
    if text.is_empty() {
        return;
    }
    if let Some(UiTextRun::Plain {
        text: prev,
        bold: prev_bold,
    }) = out.last_mut()
    {
        if *prev_bold == bold {
            prev.push_str(text);
            return;
        }
    }
    out.push(UiTextRun::Plain {
        text: text.to_owned(),
        bold,
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    fn plain(text: &str, bold: bool) -> UiTextRun {
        UiTextRun::Plain {
            text: text.to_owned(),
            bold,
        }
    }

    fn url(text: &str, trailing: &str, bold: bool) -> UiTextRun {
        UiTextRun::Url {
            text: text.to_owned(),
            href: text.to_owned(),
            trailing: trailing.to_owned(),
            bold,
        }
    }

    fn mention(text: &str, handle: &str, bold: bool) -> UiTextRun {
        UiTextRun::Mention {
            text: text.to_owned(),
            handle: handle.to_owned(),
            trailing: String::new(),
            bold,
        }
    }

    fn emoji(code: &str, bold: bool) -> UiTextRun {
        UiTextRun::CustomEmoji {
            shortcode: code.to_owned(),
            bold,
        }
    }

    #[test]
    fn parity_vectors_1_to_12() {
        // 1
        assert_eq!(
            parse_message_runs("**Привет, Елена**\nNios**Plus** ❤️", false).0,
            vec![
                plain("Привет, Елена", true),
                plain("\nNios", false),
                plain("Plus", true),
                plain(" ❤️", false),
            ]
        );
        // 2
        assert_eq!(
            parse_message_runs("**https://ni-os.ru/ai, @hello_sanlsan**", false).0,
            vec![
                url("https://ni-os.ru/ai", ",", true),
                plain(" ", true),
                mention("@hello_sanlsan", "hello_sanlsan", true),
            ]
        );
        // 3
        assert_eq!(
            parse_message_runs("**Привет, name\\*** Nios**Plus**", false).0,
            vec![
                plain("Привет, name*", true),
                plain(" Nios", false),
                plain("Plus", true),
            ]
        );
        // 4
        assert_eq!(
            parse_message_runs("\\*\\*обычный\\*\\* и **без конца", false).0,
            vec![plain("**обычный** и **без конца", false)]
        );
        // 5
        assert_eq!(
            parse_message_runs("\\***bold**", false).0,
            vec![plain("*", false), plain("bold", true)]
        );
        // 6
        assert_eq!(
            parse_message_runs("\\\\**bold**", false).0,
            vec![plain("\\", false), plain("bold", true)]
        );
        // 7
        assert_eq!(
            parse_message_runs(
                "Hi @alice! Join https://ni-os.ru/u/tester now, or see t.me/channel",
                false
            )
            .0,
            vec![
                plain("Hi ", false),
                mention("@alice", "alice", false),
                plain("! Join ", false),
                url("https://ni-os.ru/u/tester", "", false),
                plain(" now, or see ", false),
                url("t.me/channel", "", false),
            ]
        );
        // 8
        assert_eq!(
            parse_message_runs("Visit https://ni-os.ru/u/alpha! And t.me/beta.", false).0,
            vec![
                plain("Visit ", false),
                url("https://ni-os.ru/u/alpha", "!", false),
                plain(" And ", false),
                url("t.me/beta", ".", false),
            ]
        );
        // 9
        assert_eq!(
            parse_message_runs("см. (https://ni-os.ru/a_(b)). [t.me/ch]", false).0,
            vec![
                plain("см. (", false),
                url("https://ni-os.ru/a_(b", "", false),
                plain(")). [", false),
                url("t.me/ch", "]", false),
            ]
        );
        // 10
        assert_eq!(
            parse_message_runs("not.me/foo vs HTTPS://TG.ME/x vs tg://join?invite=abc", false).0,
            vec![
                plain("not.me/foo vs ", false),
                url("HTTPS://TG.ME/x", "", false),
                plain(" vs ", false),
                url("tg://join?invite=abc", "", false),
            ]
        );
        // 11
        assert_eq!(
            parse_message_runs("привет :cat_1: и :BAD: и https://ex.ru/:ok:", false).0,
            vec![
                plain("привет ", false),
                emoji("cat_1", false),
                plain(" и :BAD: и ", false),
                url("https://ex.ru/:ok", ":", false),
            ]
        );
        // 12
        assert_eq!(
            parse_message_runs("a\\*:fire:b :no:ok:", false).0,
            vec![
                plain("a*", false),
                emoji("fire", false),
                plain("b ", false),
                emoji("no", false),
                plain("ok:", false),
            ]
        );
    }

    #[test]
    fn unclosed_bold_spam_is_linear() {
        let mut s = String::new();
        for _ in 0..5_000 {
            s.push_str("**a ");
        }
        let (runs, _) = parse_message_runs(&s, false);
        assert!(!runs.is_empty());
    }

    #[test]
    fn parses_spoilers_when_enabled() {
        let (runs, has_spoiler) = parse_message_runs("hello ||secret|| world", true);
        assert!(has_spoiler);
        assert_eq!(
            runs,
            vec![
                plain("hello ", false),
                UiTextRun::Spoiler {
                    text: "secret".to_owned()
                },
                plain(" world", false),
            ]
        );
    }
}
