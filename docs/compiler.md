# Compiler and delivery plan

The [native bootstrap](bootstrap.md) is self-hosting on Windows x64, Linux x64 and Linux ARM64. See [current status](status.md) for tested scope. The milestones below describe the larger target and are only partly complete.

## Architecture

Keep the native backends available for independent rebuilding. A previous Parmanu compiler can rebuild the current sources. Future targets can reuse a typed intermediate representation and optionally use LLVM for optimization.

1. Tokenize UTF-8 with source spans, significant newlines, and documentation comments.
2. Parse declarations and statements by recursive descent and expressions with a Pratt parser. Recover at declaration boundaries.
3. Group files by directory. Resolve names, visibility, signatures, generic constraints, and checked errors in a typed high-level representation.
4. Lower to control-flow graphs in a mid-level representation. Track storage, moves, loans, cleanup, and exceptional edges explicitly.
5. Check ownership before inserting destruction. Specialize generics, optimize and emit native executables.
6. Share source information and semantic queries with ParmanuDoc, formatting, diagnostics, and eventual language-server tooling.

## Milestones and exit checks

| Stage | Scope | Evidence required |
| --- | --- | --- |
| 0 | Design baseline | Linked references and consistent examples |
| 1 | CLI, lexer, parser, diagnostics | Parse README, nested generics, array slices, comparisons, and doc tags. Reject malformed declarations with spans. |
| 2 | Native subset | Build and run the README example. Verify output, branches, loops, tuple returns, and type errors. |
| 3 | Ownership and cleanup | Reject dangling views, double moves, and conflicting loans. Verify cleanup on every supported exit. |
| 4 | Types and errors | Test classes, inheritance, interface dispatch, generic enums, optional exhaustiveness, and checked propagation. |
| 5 | Modules and tooling | Build multi-directory packages, reject cycles, verify locked offline Git builds, and render and check ParmanuDoc. |
| 6 | Developer preview | Exercise collections, lazy pipelines, closures, I/O, formatter, built-in tests, and benchmarks end to end. |
| 7 | Extended targets | Validate structured concurrency, C interoperability, compile-time execution, editor support, and cross-platform builds. |

The README program now runs. The next compiler work is a span-preserving syntax representation, independent name and type checking, and full stage 1 grammar coverage. Retain the self-compilation test as a regression gate.

## Decisions still requiring engineering work

The [ownership guide](ownership.md) defines the current inline and boxed field layouts, reference sources and move rules for ordinary branches, switches and loops. Extend destructor support to general temporaries and optional resource values before lifting the direct-owner restriction. Specify numeric overflow, operator precedence, newline edge cases and dependency conflict resolution. Workers check local and imported scalar helper bodies transitively and inspect inline, boxed and atomic payload fields recursively. Implicit destructors on moved payloads undergo the same checks. Worker calls check all emitted method dispatch targets. Unsupported features must produce diagnostics.

## Performance validation

Compare optimized builds against equivalent C, C++, Rust, Go, and Zig workloads. Record hardware, compiler versions, flags, input sizes, warmup, and repeated measurements. Track throughput, tail latency, peak memory, allocations, binary size, and build time. Inspect generated code for unnecessary copies, dynamic dispatch, and intermediate collections. Publish regressions as well as wins.
