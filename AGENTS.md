# Working on Parmanu

These instructions cover the entire repository. Start with README.md and read the relevant linked specifications before changing code or examples.

## Design discipline

- Treat docs/language.md, docs/ownership.md, docs/packages.md, and docs/documentation.md as the language baseline. Follow docs/compiler.md for sequencing. Distinguish planned behavior from working features.
- Preserve angle-bracket generics, array-only square brackets, directory packages, typed checked errors, and null-free safe code. Never add a registry requirement or per-file module declarations.
- Document any proposed incompatible change and its migration impact before implementing it. Flag conflicts between specifications. Keep examples and diagnostics consistent with accepted changes.
- Preserve the user's work. Keep changes scoped to the requested phase. Do not create a compiler scaffold during a documentation-only task.

## Git workflow

- Commit every new feature separately, including its focused tests and matching documentation. Use imperative summaries. Review staged changes, exclude tools and build outputs, preserve unrelated work, and never embed credentials.
- The user chose a public GitHub repository. Review files and commit metadata for private information before publication. Use normal fast-forward pushes to the authorized origin. Never force-push or rewrite published history.

## Coding standards

- Follow [Idiomatic Parmanu](docs/style.md) and .editorconfig for all .pr code. The formatter must use literal tabs for indentation, preserve literals and comments, and be idempotent. Every formatter rule needs a regression example.

Apply the conventions of the language being edited. Preserve the Parmanu syntax and naming in docs/language.md for Parmanu examples. Keep changes focused and leave unrelated formatting alone.

- **Rust compiler** — Follow the [Rust Style Guide](https://doc.rust-lang.org/style-guide/) and let rustfmt decide layout. Use snake_case for functions and modules, UpperCamelCase for types and variants, and SCREAMING_SNAKE_CASE for constants. Return structured diagnostics for invalid source. Reserve panics for broken internal invariants. Explain each unsafe block's safety conditions and why they hold.
- **Go tools, if added** — Follow [Go Code Review Comments](https://go.dev/wiki/CodeReviewComments). Use gofmt, short descriptive package names, and MixedCaps identifiers. Document exported APIs, handle errors explicitly, and make goroutine lifetimes clear. Run `go vet ./...` and `go test ./...` from each affected module.
- **C runtime or interoperability code, if added** — Use the [Linux kernel C style guide](https://docs.kernel.org/process/coding-style.html) as a reference for new project-owned C files. Use lowercase names with underscores, tabs at eight-column stops, and braces on a new line for function definitions. Document ownership at API boundaries, check allocation and size arithmetic, and test cleanup on failure. Enable compiler warnings and run relevant tests with sanitizers where supported.
- **Review** — Favor small functions, early returns, and explicit control flow. Explain non-obvious invariants in comments. Add a regression test for each bug fix. Keep warning suppressions local and explain why they are necessary.

## Implementation workflow

- Read docs/bootstrap.md before editing the bootstrap subset. Run `.\parmanu.ps1 test` after changes to the frontend, seed, runtime, or driver. Preserve the seed-free rebuild path. Keep bootstrap limitations separate from the language specification.

- Implement compiler changes in native/*.pr. Read docs/status.md and docs/bootstrap.md first. Preserve standalone native bootstrapping and the optional Rust recovery path. Keep the assembler source and embedded runtime in sync. Run tests/standalone.ps1 as well as the native test suite. Verify recovery with .\parmanu.ps1 bootstrap -FromRust after frontend changes. Never promote an unverified binary to the pinned seed.
- Add passing and failing examples for each language rule. Include diagnostic locations, expected output, and destruction order where relevant. Never silently accept unsupported syntax or bypass a failed safety check.
- Once a Cargo workspace exists, run `cargo fmt --all -- --check`, `cargo test --workspace`, and `cargo clippy --workspace --all-targets -- -D warnings` for compiler changes. Report skipped checks and their reasons.
- For documentation changes, check links and cross-check code samples against the reference. Once available, use the compiler and ParmanuDoc to validate examples.
- Avoid performance claims without reproducible measurements. Report what changed, what was verified, and remaining limitations.
