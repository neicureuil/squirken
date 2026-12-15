//! Diff syntax highlighting: whole files parsed into token classes; colors come from the palette.

use std::sync::OnceLock;

use syntect::parsing::{ParseState, Scope, ScopeStack, SyntaxReference, SyntaxSet};

/// What a highlighted run of text is.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Token {
    Keyword,
    String,
    Comment,
    /// Numbers and language constants (`true`, `None`, escapes).
    Number,
    Function,
    Type,
    /// Markup attributes, decorators, macros and the like.
    Attribute,
}

/// Byte range `start..end` of a line and its class. Unclassified text has no span.
pub type Span = (u32, u32, Token);

/// One file version's spans, indexed by line number − 1.
pub type FileSpans = Vec<Vec<Span>>;

/// Both sides of a diff, highlighted (empty where absent or not highlightable).
#[derive(Debug, Clone)]
pub struct DiffHighlight {
    pub old: FileSpans,
    pub new: FileSpans,
}

/// Highlighting cost grows with size, and minified one-liners are pathological.
const MAX_BYTES: usize = 512 * 1024;
const MAX_LINE: usize = 2_000;

fn syntaxes() -> &'static SyntaxSet {
    static SET: OnceLock<SyntaxSet> = OnceLock::new();
    SET.get_or_init(two_face::syntax::extra_newlines)
}

/// Scope prefixes → class, most specific first (a token's innermost matching scope wins).
fn selectors() -> &'static [(Scope, Token)] {
    static SEL: OnceLock<Vec<(Scope, Token)>> = OnceLock::new();
    SEL.get_or_init(|| {
        [
            ("comment", Token::Comment),
            ("punctuation.definition.comment", Token::Comment),
            ("string", Token::String),
            ("constant.character.escape", Token::Number),
            ("constant", Token::Number),
            ("keyword", Token::Keyword),
            ("storage", Token::Keyword),
            ("variable.language", Token::Keyword),
            ("entity.name.function", Token::Function),
            ("support.function", Token::Function),
            ("variable.function", Token::Function),
            ("meta.function-call", Token::Function),
            ("entity.name.tag", Token::Keyword),
            ("entity.other.attribute-name", Token::Attribute),
            ("meta.annotation", Token::Attribute),
            ("meta.attribute", Token::Attribute),
            ("support.macro", Token::Attribute),
            ("entity.name", Token::Type),
            ("support.type", Token::Type),
            ("support.class", Token::Type),
            ("entity.other.inherited-class", Token::Type),
        ]
        .into_iter()
        .filter_map(|(s, t)| Scope::new(s).ok().map(|s| (s, t)))
        .collect()
    })
}

/// The grammar for `path`: by extension, file name (`Dockerfile`), then first line (shebangs).
fn syntax_for(path: &str, first_line: &str) -> Option<&'static SyntaxReference> {
    let set = syntaxes();
    let name = path.rsplit('/').next().unwrap_or(path);
    let ext = name.rsplit_once('.').map(|(_, e)| e.to_ascii_lowercase());
    ext.as_deref()
        .and_then(|e| set.find_syntax_by_extension(e))
        .or_else(|| set.find_syntax_by_extension(name))
        .or_else(|| set.find_syntax_by_first_line(first_line))
        .filter(|s| s.name != "Plain Text")
}

/// Highlight a whole file; `None` without a grammar, for non-text, or when too big.
pub fn highlight_file(path: &str, bytes: &[u8]) -> Option<FileSpans> {
    if bytes.len() > MAX_BYTES {
        return None;
    }
    let text = std::str::from_utf8(bytes).ok()?;
    if text.lines().any(|l| l.len() > MAX_LINE) {
        return None;
    }
    let syntax = syntax_for(path, text.lines().next().unwrap_or(""))?;
    let set = syntaxes();
    let sel = selectors();

    let mut state = ParseState::new(syntax);
    let mut stack = ScopeStack::new();
    let mut out: FileSpans = Vec::new();
    let mut buf = String::new();
    // Classify `from..to` by the innermost recognized scope on `stack`.
    let push = |stack: &ScopeStack, from: usize, to: usize, spans: &mut Vec<Span>| {
        if to <= from {
            return;
        }
        let class = stack.as_slice().iter().rev().find_map(|scope| {
            sel.iter()
                .find(|(s, _)| s.is_prefix_of(*scope))
                .map(|(_, t)| *t)
        });
        if let Some(t) = class {
            // Merge with the previous span when contiguous and alike.
            match spans.last_mut() {
                Some(last) if last.1 as usize == from && last.2 == t => last.1 = to as u32,
                _ => spans.push((from as u32, to as u32, t)),
            }
        }
    };
    for line in text.split_inclusive('\n') {
        // The newline-aware grammars expect every line to end in '\n'.
        let line = if line.ends_with('\n') {
            line
        } else {
            buf.clear();
            buf.push_str(line);
            buf.push('\n');
            &buf
        };
        let ops = state.parse_line(line, set).ok()?;
        let mut spans: Vec<Span> = Vec::new();
        let mut at = 0usize;
        for (pos, op) in ops {
            push(&stack, at, pos, &mut spans);
            at = pos;
            stack.apply(&op).ok()?;
        }
        push(&stack, at, line.len(), &mut spans);
        out.push(spans);
    }
    Some(out)
}

/// The spans of a whole `text`, as UTF-16 offsets into it (what text fields count in); empty when not highlightable.
pub fn utf16_spans(path: &str, text: &str) -> Vec<Span> {
    let lines = highlight_file(path, text.as_bytes()).unwrap_or_default();
    let mut out: Vec<Span> = Vec::new();
    let mut unit = 0u32;
    for (line, spans) in text.split_inclusive('\n').zip(&lines) {
        let mut byte = 0usize;
        let mut advance = |to: usize| {
            let to = to.min(line.len());
            unit += line[byte..to].encode_utf16().count() as u32;
            byte = to;
            unit
        };
        for &(start, end, token) in spans {
            let (start, end) = (advance(start as usize), advance(end as usize));
            match out.last_mut() {
                // A block comment or string is one span, not one per line.
                Some(last) if last.1 == start && last.2 == token => last.1 = end,
                _ if start < end => out.push((start, end, token)),
                _ => {}
            }
        }
        advance(line.len());
    }
    out
}

/// Spans of 1-based `line`, clipped to the `len` bytes displayed (line ending trimmed).
pub fn line_spans(
    side: &FileSpans,
    line: u32,
    len: usize,
) -> impl Iterator<Item = (usize, usize, Token)> + '_ {
    let spans = line
        .checked_sub(1)
        .and_then(|i| side.get(i as usize))
        .map(Vec::as_slice)
        .unwrap_or(&[]);
    spans.iter().filter_map(move |&(s, e, t)| {
        let (s, e) = (s as usize, (e as usize).min(len));
        (s < e).then_some((s, e, t))
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn classes(spans: &[Span], text: &str) -> Vec<(String, Token)> {
        spans
            .iter()
            .map(|&(s, e, t)| (text[s as usize..e as usize].to_string(), t))
            .collect()
    }

    #[test]
    fn rust_tokens() {
        let src = "fn main() {\n    let s = \"hi\"; // note\n    let n = 42;\n}\n";
        let spans = highlight_file("src/main.rs", src.as_bytes()).expect("rust grammar");
        assert_eq!(spans.len(), 4);
        let l0 = classes(&spans[0], "fn main() {\n");
        assert!(l0.contains(&("fn".into(), Token::Keyword)), "{l0:?}");
        assert!(
            l0.iter().any(|(s, t)| s == "main" && *t == Token::Function),
            "{l0:?}"
        );
        let line1 = "    let s = \"hi\"; // note\n";
        let l1 = classes(&spans[1], line1);
        assert!(
            l1.iter()
                .any(|(s, t)| s.contains("hi") && *t == Token::String),
            "{l1:?}"
        );
        assert!(
            l1.iter()
                .any(|(s, t)| s.contains("note") && *t == Token::Comment),
            "{l1:?}"
        );
        let l2 = classes(&spans[2], "    let n = 42;\n");
        assert!(l2.contains(&("42".into(), Token::Number)), "{l2:?}");
    }

    #[test]
    fn block_comment_spans_lines() {
        let src = "/* start\nstill comment\n*/ int x;\n";
        let spans = highlight_file("a.c", src.as_bytes()).expect("c grammar");
        let l1 = classes(&spans[1], "still comment\n");
        assert!(
            l1.iter().all(|(_, t)| *t == Token::Comment) && !l1.is_empty(),
            "{l1:?}"
        );
    }

    #[test]
    fn extended_grammars() {
        for (path, src, word) in [
            ("lib/main.dart", "void main() {\n  final s = 'hi';\n}\n", "final"),
            ("src/app.ts", "const x: number = 1;\n", "const"),
            ("src/view.tsx", "export const A = () => null;\n", "export"),
            ("Cargo.toml", "[package]\nname = \"x\"\n", "\"x\""),
            ("App.kt", "fun main() {}\n", "fun"),
        ] {
            let spans = highlight_file(path, src.as_bytes()).unwrap_or_else(|| panic!("{path}: no grammar"));
            let hit = spans.iter().zip(src.split_inclusive('\n')).any(|(line_spans, line)| {
                classes(line_spans, line).iter().any(|(s, _)| s.contains(word))
            });
            assert!(hit, "{path}: {word:?} not highlighted in {spans:?}");
        }
    }

    #[test]
    fn powershell_here_string() {
        let src = "$code = @'\nusing System;\n'@\n";
        let spans = highlight_file("a.ps1", src.as_bytes()).expect("powershell grammar");
        assert_eq!(classes(&spans[1], "using System;\n"), vec![("using System;\n".into(), Token::String)]);
    }

    #[test]
    fn utf16_spans_cover_the_whole_text() {
        let src = "let a = \"é😀\"; // ça\n/* one\ntwo */\nlet b = 42;";
        let units: Vec<u16> = src.encode_utf16().collect();
        let got: Vec<_> = utf16_spans("a.rs", src)
            .into_iter()
            .map(|(s, e, t)| (String::from_utf16(&units[s as usize..e as usize]).unwrap(), t))
            .collect();
        assert!(got.contains(&("\"é😀\"".into(), Token::String)), "{got:?}");
        assert!(got.iter().any(|(s, t)| s.contains("/* one\ntwo */") && *t == Token::Comment), "{got:?}");
        assert!(got.contains(&("42".into(), Token::Number)), "{got:?}");
        assert!(utf16_spans("notes.unknownext", "hello").is_empty());
    }

    #[test]
    fn unknown_or_binary_is_skipped() {
        assert!(highlight_file("notes.unknownext", b"hello").is_none());
        assert!(highlight_file("a.rs", &[0xff, 0xfe, 0x00]).is_none());
        let long = format!("let x = \"{}\";\n", "a".repeat(MAX_LINE + 1));
        assert!(highlight_file("a.js", long.as_bytes()).is_none());
    }

    #[test]
    fn line_spans_clip_to_trimmed_text() {
        let side: FileSpans = vec![vec![(0, 2, Token::Keyword), (3, 10, Token::String)]];
        let got: Vec<_> = line_spans(&side, 1, 5).collect();
        assert_eq!(got, vec![(0, 2, Token::Keyword), (3, 5, Token::String)]);
        assert_eq!(line_spans(&side, 0, 5).count(), 0);
        assert_eq!(line_spans(&side, 9, 5).count(), 0);
    }
}
