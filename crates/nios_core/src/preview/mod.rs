pub mod url_cleaner;

use pulldown_cmark::{Event, Options, Parser, Tag, TagEnd};

/// Normalizes runs of Unicode whitespace into single ASCII spaces and trims ends.
fn collapse_whitespace(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    let mut pending_space = false;
    for ch in input.chars() {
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

/// Returns true only when [source] contains Markdown constructs that may affect plain preview text.
#[inline]
fn has_markdown_hints(source: &str) -> bool {
    let bytes = source.as_bytes();
    let mut prev_hyphen = false;
    let mut line_start = true;
    let mut after_line_ws = false;

    for (idx, &b) in bytes.iter().enumerate() {
        if matches!(
            b,
            b'\n' | b'*' | b'_' | b'`' | b'[' | b']' | b'#' | b'>' | b'~' | b'\\' | b'<' | b'&'
                | b'!' | b'|'
        ) {
            return true;
        }
        if b == b'-' {
            if prev_hyphen {
                return true;
            }
            prev_hyphen = true;
        } else {
            prev_hyphen = false;
        }

        if b == b'\r' {
            line_start = true;
            after_line_ws = false;
            continue;
        }

        if line_start {
            if b == b' ' || b == b'\t' {
                after_line_ws = true;
                continue;
            }
            line_start = false;
            if matches!(b, b'-' | b'+' | b'*') {
                if bytes.get(idx + 1).is_some_and(|n| n.is_ascii_whitespace()) {
                    return true;
                }
            } else if b.is_ascii_digit() {
                let mut cursor = idx + 1;
                while cursor < bytes.len() && bytes[cursor].is_ascii_digit() {
                    cursor += 1;
                }
                if bytes.get(cursor) == Some(&b'.')
                    && bytes.get(cursor + 1).is_some_and(|n| n.is_ascii_whitespace())
                {
                    return true;
                }
            }
            let _ = after_line_ws;
        }
    }
    false
}

/// Projects Markdown message content into a single-line plain preview string.
/// Matches `pulse_flutter`'s `messagePreviewText` semantics without retaining cross-call state.
pub fn message_preview_text(source: &str) -> String {
    if !has_markdown_hints(source) {
        return collapse_whitespace(source);
    }

    let mut options = Options::empty();
    options.insert(Options::ENABLE_STRIKETHROUGH);
    options.insert(Options::ENABLE_TABLES);
    options.insert(Options::ENABLE_TASKLISTS);

    let mut out = String::with_capacity(source.len());
    let parser = Parser::new_ext(source, options);

    for event in parser {
        match event {
            Event::Text(text) | Event::Code(text) => out.push_str(&text),
            Event::SoftBreak | Event::HardBreak => out.push(' '),
            Event::InlineHtml(html) | Event::Html(html) => out.push_str(&html),
            Event::TaskListMarker(_) => {}
            Event::Rule | Event::FootnoteReference(_) => out.push(' '),
            Event::Start(tag) => {
                if let Tag::CodeBlock(_) = tag {
                    // Nothing before body; trailing space appended on TagEnd::CodeBlock.
                }
            }
            Event::End(tag_end) => {
                if matches!(
                    tag_end,
                    TagEnd::Paragraph
                        | TagEnd::Item
                        | TagEnd::CodeBlock
                        | TagEnd::BlockQuote(_)
                        | TagEnd::Heading(_)
                        | TagEnd::TableRow
                        | TagEnd::TableCell
                ) {
                    out.push(' ');
                }
            }
            Event::InlineMath(math) | Event::DisplayMath(math) => out.push_str(&math),
        }
    }

    collapse_whitespace(&out)
}

#[cfg(test)]
mod tests {
    use super::message_preview_text;

    #[test]
    fn matches_dart_message_preview_expectations() {
        assert_eq!(
            message_preview_text("**слово** и *курсив* ~~нет~~"),
            "слово и курсив нет"
        );
        assert_eq!(
            message_preview_text("[Сайт](https://example.com) и `код`"),
            "Сайт и код"
        );
        assert_eq!(
            message_preview_text("# Заголовок\n\n- Первый\n- Второй"),
            "Заголовок Первый Второй"
        );
        assert_eq!(message_preview_text("![Фото](photo.png)"), "Фото");
        assert_eq!(message_preview_text("2 * 3 = 6"), "2 * 3 = 6");
        assert_eq!(message_preview_text("Привет 👋"), "Привет 👋");
    }

    #[test]
    fn link_definitions_do_not_leak_between_calls() {
        assert_eq!(message_preview_text("[test]: https://example.com"), "");
        assert_eq!(message_preview_text("[test]"), "[test]");
    }

    #[test]
    fn handles_plain_text_fast_path_with_newlines_and_spaces() {
        assert_eq!(message_preview_text("  hello   world  "), "hello world");
        assert_eq!(message_preview_text("line 1\n\nline 2"), "line 1 line 2");
        assert_eq!(message_preview_text("1. First\n2. Second"), "First Second");
    }
}
