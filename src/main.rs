//! Stage zero translates only the trusted, explicitly delimited bootstrap source.
use std::{env, fs, process::ExitCode};

fn tokens(mut s: &str) -> Result<Vec<&str>, String> {
    let mut words = Vec::new();
    while !s.is_empty() {
        let b = s.as_bytes();
        let n = match b[0] {
            c if c.is_ascii_whitespace() => 1,
            b'/' if s.starts_with("//") => s.find('\n').unwrap_or(s.len()),
            b'"' => {
                let mut i = 1;
                while i < b.len() && b[i] != b'"' {
                    i += if b[i] == b'\\' { 2 } else { 1 };
                }
                if i >= b.len() {
                    return Err("unclosed literal".into());
                }
                i + 1
            }
            c if c.is_ascii_alphanumeric() || c == b'_' => b
                .iter()
                .take_while(|c| c.is_ascii_alphanumeric() || **c == b'_')
                .count(),
            _ if ["->", "==", "!=", "<=", ">=", "&&", "||", "+=", "-="]
                .iter()
                .any(|op| s.starts_with(op)) =>
            {
                2
            }
            c if c.is_ascii() => 1,
            _ => return Err("expected ASCII token".into()),
        };
        let (word, rest) = s.split_at(n);
        if !word.trim().is_empty() && !word.starts_with("//") {
            words.push(word)
        }
        s = rest;
    }
    Ok(words)
}

fn translate(source: &str) -> Result<String, String> {
    let words = tokens(source)?;
    let mut it = words.into_iter();
    let mut out = String::new();
    let mut params = false;
    while let Some(w) = it.next() {
        match w {
            "package" | "import" => {
                it.next().ok_or("missing package or import")?;
                continue;
            }
            "fn" => {
                params = true;
                out.push_str("fn")
            }
            ")" => {
                params = false;
                out.push(')')
            }
            "->" => {
                out.push_str("-> ");
                out.push_str(ty(it.next().ok_or("missing result")?)?)
            }
            "int" | "string" | "bool" => {
                if !params {
                    out.push_str("let mut ")
                }
                out.push_str(it.next().ok_or("missing binding")?);
                out.push_str(": ");
                out.push_str(ty(w)?);
            }
            "io" | "text" => {
                if it.next() != Some(".") {
                    return Err("expected member".into());
                }
                out.push_str("rt::");
                out.push_str(it.next().ok_or("missing member")?);
            }
            "for" => out.push_str("while"),
            _ => out.push_str(w),
        }
        out.push(if matches!(w, ";" | "{" | "}") {
            '\n'
        } else {
            ' '
        });
    }
    Ok(out)
}

fn ty(w: &str) -> Result<&'static str, String> {
    match w {
        "string" => Ok("&'static str"),
        "int" => Ok("i64"),
        "bool" => Ok("bool"),
        _ => Err(format!("unknown type {w}")),
    }
}

fn main() -> ExitCode {
    let result = env::args()
        .nth(1)
        .ok_or("usage: parmanu-seed FILE".to_owned())
        .and_then(|p| fs::read_to_string(p).map_err(|e| e.to_string()))
        .and_then(|s| translate(&s));
    match result {
        Ok(code) => {
            print!("{code}");
            ExitCode::SUCCESS
        }
        Err(e) => {
            eprintln!("{e}");
            ExitCode::FAILURE
        }
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn strings_preserve_comments() {
        assert_eq!(tokens("\"//\" // skip\n42").unwrap(), ["\"//\"", "42"]);
        assert!(tokens("\"oops").is_err());
    }
    #[test]
    fn function() {
        assert!(translate("fn id(int a) -> int { a }")
            .unwrap()
            .contains("a: i64"));
        assert!(translate("fn id() -> bad").is_err());
    }
}
