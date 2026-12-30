# Idiomatic Parmanu

This guide defines how we write `.pr` files. Formatting rules are mechanical. Naming, API design, and clarity need human review. Follow the host language's own conventions in PowerShell, shell scripts and assembly.

## Formatting contract

Run `parmanu fmt FILE.pr` to write formatted UTF-8 to standard output. The input file stays unchanged. Use `parmanu fmt FILE.pr -o NEW.pr` to save the same bytes to a new file. Existing destinations are rejected. Run `parmanu fmt FILE.pr --check` to check a file without emitting formatted text. Exit status 0 means clean. A difference reports its first byte offset and exits with status 1. Invalid UTF-8, mismatched delimiters and unterminated literals also fail before output.

Run `parmanu fmt FILE.pr -w` to update one file in place. The compiler
skips unchanged files. It finishes formatting before creating `FILE.pr.tmp`,
flushes and closes that file, then renames it over the source. An existing
temporary file blocks the update and stays untouched. A process interruption
can leave a temporary file behind. Inspect it before retrying.

Use `-w` in a trusted directory with no concurrent edits. It requires a
source path and refuses stdin, symbolic links and read-only files. Linux
also rejects multiple hard links and preserves the nine basic permission
bits. Replacement creates a new file identity. Ownership, ACLs, extended
attributes and alternate streams may change or be lost. Rename guarantees
depend on the filesystem. There is no power-loss durability guarantee.

The [formatter](../native/formatter.pr) enforces tab indentation, newline cleanup, and spacing for commas and unambiguous operators. It leaves line wrapping, declaration grouping, ambiguous operators and brace placement to the author.

### Formatting directories

Run `parmanu fmt . --check` to check a source tree without writing. The
first formatting difference stops the check with status 1 and reports the
path and source position. Run `parmanu fmt examples -w` to update files
and print each changed path. Files are processed in filesystem order.
Each replacement is independent. A later failure leaves earlier updates
in place. Preview and `-o` require a single input.

Traversal selects files with a lowercase `.pr` extension. It skips symbolic
links, Windows reparse points and directories named `.git`, `target`,
`vendor`, `.rustup` or `.cargo-home`. It also skips `tests/fail` directories
to protect intentional compiler errors. Pass an excluded directory directly
to start a walk there. The walk allows up to 64 open directories along one
path, including the root. Use UTF-8 paths on Linux.

The Windows wrapper `.\parmanu.ps1 fmt PATH` delegates the whole operation
to the standalone compiler. Its default mode is `-w`. Add `--check` to
check without editing.

- Save UTF-8 with LF line endings and one final newline. Keep blank lines empty. Avoid more than one consecutive blank line.
- Indent each block with **one literal tab** per nesting level. A tab is one indentation step regardless of display width. The repository's editor default is four columns. Reserve spaces for separation within a line.
- Put opening braces on the declaration or condition line. Put closing braces at the surrounding indentation level. Join `else` and `catch` to the preceding closing brace.
- Indent multiline arguments, array elements and grouped imports one step. Align a closing delimiter with its opener's statement. Indent leading dots in a multiline method chain by one additional tab.
- Indent `case` and `default` one step inside a switch. Indent their bodies one more step. Use blank lines between functions and between logically separate operations.
- Keep expressions short enough to scan. Prefer a line break at an argument boundary or before a chained method. A 100-column target is guidance. Do not wrap string contents or generated tables.
- Use spaces around binary operators and after commas. Omit spaces inside delimiters and around member dots and ranges. Write `List<int>`, `Optional<User>`, `int[4]`, and `values[1..3]`.
- Prefer one statement per line. Omit optional semicolons in handwritten examples. Keep semicolons where they carry meaning, including in loop headers and after discarded final expressions.
- Preserve comments, text, escapes, identifier spelling, and evaluation order. Formatting must be idempotent. Do not normalize Unicode identifiers or rewrite a literal.

```parmanu
package main

import "std/io"

fn sum_even(int limit) -> int {
	total := 0
	for i in 0..limit {
		if i % 2 == 0 {
			total += i
		}
	}
	total
}

fn main() {
	let total = sum_even(10)
	io.println("Sum: {total}")
}
```

## Naming

Use short lowercase package names that describe one responsibility. Use `UpperCamelCase` for types and enum variants, `snake_case` for functions, methods, variables and files, and `UPPER_SNAKE_CASE` for constants. Keep established standard-library spellings such as `toList()`. Prefer a verb for a function that performs work. A predicate should read naturally in an `if`.

Choose names that carry the relevant unit, such as `offset_bytes` or `timeout_ms`. Short names are useful inside small scopes. Avoid identifiers that are visually confusable, particularly across scripts. Use vocabulary familiar to the project's readers.

## APIs and ownership

- Start with a private implementation and expose the smallest useful API. Document public declarations using [ParmanuDoc](documentation.md). Describe invalid inputs, ownership transfers, errors and borrowed lifetimes.
- Use `let` when a binding will not change. Use `:=` for inferred mutable state and a type-first declaration when the type matters to the reader.
- Borrow for observation. Request `inout` for mutation, or `take` for an ownership transfer. Keep exclusive access brief. Avoid unnecessary clones.
- Use `Optional<T>` for absence. Use checked errors when the caller needs to understand a failure. Propagate with `?` or handle locally. Do not discard an error to satisfy the compiler.
- Prefer a final expression for a result and early returns for guard conditions. Use exhaustive switch arms when a new enum variant should force review.
- Reach for a direct loop when it makes state and cleanup obvious. Use `where` and `select` for straightforward transformations. Materialize with `toList()` only when the result must outlive the traversal.
- Prefer small interfaces, composition and explicit resource ownership. Use inheritance when every derived value can satisfy its base contract.
- Test ordinary inputs, boundaries, and failure paths. Include a failing compiler fixture for each rejected language construct and a regression test for each bug fix.

## Contributing

See [AGENTS.md](../AGENTS.md) for checks. Commit each new feature separately with its tests and documentation. Keep mechanical reformatting separate from semantic changes.
