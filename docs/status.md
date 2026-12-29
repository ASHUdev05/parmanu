# Implementation status

The native compiler is an experimental Windows x64 developer build. [Examples](../examples) exercise the subset below. The reference documents describe a larger target.

| Area | Working subset | Remaining work |
| --- | --- | --- |
| Native bootstrap | Direct x64 PE output, single-file build and check, byte-identical self-rebuild | Other targets, optimization pipeline, debug information |
| Values | Signed 64-bit int, bool, UTF-8 string, char, arithmetic, comparisons, simple bindings | Additional integer widths, floats, general conversions |
| Control | Conditions, condition loops, ranges, scalar switch and switch expressions, break and continue | Full patterns and exhaustive enum analysis |
| Functions | Typed arguments, final expressions, expression bodies, pairs, explicit and inferred one-parameter generic specialization | General constraints, higher-order functions, general closure capture |
| Safety | Definite initialization by syntax, immutable bindings, scalar inout, scoped object arguments and explicit consuming calls | Control-flow loan analysis, reference returns, full move paths, resource types and safety proof |
| Objects | Primary constructors, scalar fields, methods, one base with prefix forwarding, virtual overrides, interface checks and dispatch | General constructor bodies, object return values, nested owned fields, complete visibility rules |
| Errors | Optional scalar results, Some, None, if let, lazy fallback, one payload-free checked error per function, propagation and typed catches | Multiple checked variants, payloads, general error interfaces |
| Cleanup | Local list storage, reverse scope cleanup, defer and errdefer for procedure calls | General deterministic destructors and complete capture analysis |
| Collections | Fixed scalar arrays, growing scalar lists, iteration, where, select, sum, count, any, all, none, first, last and toList | Maps, sets, general iterators, sorting, grouping, joins, general array views |
| Tooling | UTF-8 PowerShell wrapper, directory modules, explicit Git installs, vendored checksum verification, basic HTML docs | Transitive solver, robust syntax-aware module compilation, integrated formatting, linting, LSP, full doc validation |
| Systems | Standalone executable and small Win32 runtime | Concurrency, native FFI, custom allocators, compile-time execution and broader standard library |

## Unicode contract

Source must be valid UTF-8. The frontend accepts a leading BOM, Unicode whitespace, underscore and Unicode 17 XID_Start and XID_Continue identifiers. Identifiers are compared by exact spelling. Canonically equivalent sequences remain distinct. A char holds one Unicode scalar. String traversal counts scalars, so combining marks count separately. Character and string literals accept Unicode escapes such as `'\u{1F680}'`. File paths in the executable command line use UTF-16 Windows APIs. Text data and emitted standard output use UTF-8. Byte-indexed slices must start and end at scalar boundaries. Grapheme segmentation, normalization and locale-aware casing are not provided.

## Operational limits

Use trusted programs. No general memory-safety guarantee has been established. The bootstrap compiler reads less than 1 MiB of input, emits images of at most 1 MiB and limits each function to 16 parameters and 3,584 bytes of frame storage. Compiler scratch operations are bootstrap primitives. Type checking is interleaved with emission, without a complete typed intermediate representation. Error locations are byte offsets in the source supplied to the executable. The package wrapper combines and qualifies files before compilation, which changes those locations. Generated programs target Windows x64 only. No speed or latency comparison has been established.
