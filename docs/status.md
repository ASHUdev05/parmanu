# Implementation status

The native compiler is experimental on Windows x64, Linux x64 and Linux ARM64. [Examples](../examples) exercise the subset below. The reference documents describe a larger target.

| Area | Working subset | Remaining work |
| --- | --- | --- |
| Native bootstrap | Direct x64 PE and x64 or ARM64 ELF output, single-file and directory builds, checks and test executables, byte-identical self-rebuild | Other targets, optimization pipeline, debug information |
| [Packages](install.md) | One self-hosting compiler per host with all three output targets selectable through `--target` | Signing and hardware validation on ARM64 |
| [Text files](../tests/read_text.pr) | `io.read_text`, exclusive `io.create_text`, `io.append_text` and in-place `io.overwrite_text` with checked `FileError`. Paths must contain 1–4095 UTF-8 bytes and no NUL. Each read accepts up to 1 MiB. Successful reads share 16 MiB per process, retained until exit. | Reclaim storage, stream larger files, distinguish failure causes |
| Values | Signed 64-bit int, basic f64, bool, UTF-8 string, char, arithmetic, comparisons, simple bindings | Additional integer widths, general conversions, full floating-point formatting |
| Control | Conditions, C-style and condition loops, ranges, scalar switch and switch expressions, break and continue | Nested patterns and multiple payload fields |
| Functions | Named scalar arguments and literal defaults, typed arguments, final expressions, expression bodies, pairs, explicit and inferred one-parameter generic specialization | General constraints, higher-order functions, general closure capture |
| Safety | Definite initialization by syntax, immutable bindings, scalar inout, [local field references](../examples/fields.pr), scoped object arguments, read-only reference returns from [functions](../examples/references.pr) and [methods](../examples/receivers.pr), [exclusive returns and nested borrows](../examples/exclusive.pr), explicit consuming calls | Control-flow loan analysis, general reference returns, full move paths, resource types and safety proof |
| Objects | Primary constructors, explicit straight-line initializers, structs, scalar fields, methods, one base with prefix forwarding, virtual overrides, interface checks and dispatch, concrete object returns | General constructor bodies, nested owned fields, complete visibility rules |
| Errors | Optional scalar and [concrete object results and read-only parameters](../examples/users.pr), Some, None, if let, [optional field and method chaining](../examples/chaining.pr), lazy fallback, multiple payload-free checked errors, propagation and typed catches | Mutable optional parameters, error payloads, general error interfaces |
| Cleanup | Local list storage, reverse scope cleanup, defer and errdefer for procedure calls | General deterministic destructors and complete capture analysis |
| Collections | Fixed scalar arrays and constant-bound slices, growing scalar lists, linear maps and sets, iteration, where, select, sum, count, any, all, none, first, last and toList | Hashed collections, general iterators, sorting, grouping, joins, general array views |
| Tooling | UTF-8 PowerShell wrapper, [standalone recursive formatter with tab indentation and in-place updates](style.md), directory modules, explicit Git installs, vendored checksum verification, basic HTML docs | Transitive solver, robust syntax-aware module compilation, full layout formatting, linting, LSP, full doc validation |
| Systems | Standalone executable, built-in tests, integer constants, limited recursive comptime functions and a small Win32 runtime | Concurrency, native FFI, custom allocators, general compile-time execution and broader standard library |

## Unicode contract

Source must be valid UTF-8. The frontend accepts a leading BOM, Unicode whitespace, underscore and Unicode 17 XID_Start and XID_Continue identifiers. Identifiers are compared by exact spelling. Canonically equivalent sequences remain distinct. A char holds one Unicode scalar. String traversal counts scalars, so combining marks count separately. Character and string literals accept Unicode escapes such as `'\u{1F680}'`. File paths in the executable command line use UTF-16 Windows APIs. Text data and emitted standard output use UTF-8. Byte-indexed slices must start and end at scalar boundaries. Grapheme segmentation, normalization and locale-aware casing are not provided.

## Operational limits

Use trusted programs. No general memory-safety guarantee has been established. The bootstrap compiler reads less than 1 MiB of input, emits images of at most 1 MiB and limits each function to 16 parameters and 3,584 bytes of frame storage. Compiler scratch operations are bootstrap primitives. Type checking is interleaved with emission, without a complete typed intermediate representation. Native directory builds preserve per-file byte offsets and source positions. The package wrapper combines and qualifies files before compilation, which changes those locations. Each compiler supports Windows x64, Linux x64 and Linux ARM64 output. ARM64 builds have been exercised under QEMU on x64. No speed or latency comparison has been established.
