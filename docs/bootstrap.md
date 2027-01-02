# Bootstrapping Parmanu

## Native path

[Linked main](../native/linked_main.pr) uses the normal declaration, code generation, cleanup and worker checks. Word 1048681 selects a text section starting at file offset 512. The C startup symbol points at runtime offset 240. Offset 248 holds the byte count for mirroring inline string data in a writable, non-executable region. Instructions run from the linked text section. The adapter restores saved registers on return so the C library can flush buffered output.

[Linked array loans](../native/linked_buffers.pr) use the lowest address in the local array. Frame slots descend in source order. Once argument evaluation finishes, the compiler emits pairwise swaps for the current call’s exclusive array loans. It restores the original layout before releasing those loans, saving the C result across the swaps. The existing object ABI already uses ascending addresses and skips this conversion.

On Windows, COFF jump thunks at offset 256 supply the runtime API table. Blocking channels also link the synchronization import library. On Linux ARM64, Zig places the executable at 64 MiB. Startup requests the standalone storage range without replacing existing mappings, checks the returned address, and unmaps the guard below the value stack. If allocation fails, the adapter returns status 1 before entering Parmanu.

The optional [link driver](language.md#configuring-the-linker) uses runtime mode 27. Word 1048680 selects object emission followed by [linking](../native/link.pr). Request 10 exposes the output. Request 11 reads one argument indexed by word 1048685, bounded by the count in word 1048686. The compiler validates the complete command before staging files. The compiler stages up to 897152 object bytes and runs `zig cc` without a shell. Linux targets use musl and Windows uses the GNU ABI. Request 14 publishes a fresh executable using a non-replacing move on Windows or a hard link on Linux. With Zig on PATH, run `sh tests/link.sh target/linux-x64/parmanu` or use Git Bash with `target/parmanu.exe`. Ordinary builds and bootstrapping require no Zig installation. Directory builds keep the normal walker mode until request 5 supplies the combined source. The package index registers each file’s external declarations before resolving ordinary signatures, keeping C symbols ahead of generated functions.

The driver accepts up to twelve option pairs. Windows keeps the first 31 argument pointers below the link argument cursor. Linux builds a bounded argument vector for `execve`. A Windows target with `no-gc-sections` uses `-g0` instead of stripping because Zig 0.14.1 otherwise discards unused COMDAT sections. The private staging directory also contains any temporary PDB file. Only the executable is published.

Object targets use the scalar expression emitter with a separate C entry frame. The Linux targets write ELF64 relocatable objects and Windows writes AMD64 COFF. Windows uses the argument position to select a general register or XMM register. Linux numbers integer and floating-point registers independently. Windows reserves four home slots before stack arguments. Linux x64 uses six integer and eight floating-point argument registers. Linux ARM64 uses eight of each. Linux packs excess arguments in declaration order, with 16-byte alignment at the call site. Struct, scalar and fixed-buffer loans use integer argument locations. Exported functions check every incoming pointer for nonzero value, eight-byte alignment and non-overlapping byte ranges before entering the body. C structs omit the native type word at every nesting depth. C buffer elements ascend in memory. The object compiler encodes their local types as 1000 plus twice the element count plus one for doubles. A zero count in the type tag denotes a dynamic buffer. Its pointer is immediately followed by a hidden integer length slot. Range checks compare unsigned distances in elements to avoid overflowing a byte count. The expression stack holds the raw binary64 bits. ARM64 reserves 2 KiB below the saved frame and value stack registers for bounded expression evaluation. Relative arithmetic fault branches target the local trap at file offset 736. No executable startup code, external linker or C compiler participates in object emission. Link tests use a separate C toolchain. External declarations precede exported functions in the symbol table. Object compilation reuses the worker call table for relocation pairs. Windows uses AMD64 REL32, Linux x64 uses PLT32 and Linux ARM64 uses CALL26. The C linker resolves the undefined symbols.

By-value structs occupy one or two compiler words. Windows passes a two-word value through an aligned temporary. Linux x64 assigns each field to its own register class and rolls back the whole pair if either class is exhausted. Linux ARM64 uses floating-point registers for homogeneous double fields and general registers for mixed pairs. An ARM64 pair that spills closes its register bank to later arguments. Windows returns a two-word struct through a hidden pointer in RCX, shifting the visible arguments by one position. The callee returns the pointer in RAX. Linux x64 assigns result words independently to the integer or floating-point register bank. ARM64 returns homogeneous double structs in D0 and D1 and other structs in X0 and X1.

Scoped tasks use runtime entries 184 and 200. The parent frame holds the OS handle or stack mapping, a jump to the worker, a pointer to the argument array and the Linux thread ID. A child-side adapter loads the arguments in declaration order. The compiler emits a join as part of block cleanup. Windows uses CreateThread and WaitForSingleObject. Linux uses clone with a private 8 MiB stack and waits on the kernel-cleared thread ID before unmapping the stack. Rebuild the embedded runtime fragments after editing assembly. Runtime entry 216 reserves a channel queue for one send or receive. The first word holds a 32-bit reservation and waiter count. The low 32 bits of the second word hold the message count with bit 31 set on closure and bit 30 set on cancellation. The head index and capacity precede the circular buffer. Blocking operations compare the observed count before sleeping with WaitOnAddress on Windows or a futex on Linux. State changes wake registered waiters.

Run `.\parmanu.ps1 bootstrap` on Windows x64. The driver concatenates the ordered [native source fragments](../native) as UTF-8 into `target/compiler.pr`. The bundled `bootstrap/windows-x64.exe` is a previous native compiler. The script checks its pinned SHA-256 before use. This detects accidental changes. Trust in the seed still depends on the source of the checkout.

The seed produces a first candidate. That candidate builds a second and the second builds a third. The driver compares the second and third executable hashes and installs the second as `target/parmanu.exe` only after convergence. Rebuild uses the currently installed compiler. A fixed point demonstrates repeatability for this input, without proving compiler correctness.

The resulting pair of files can bootstrap in isolation. No shell script or developer toolchain participates in the following compile step.

```powershell
cd target
.\parmanu.exe build compiler.pr -o next.exe
Get-FileHash parmanu.exe,next.exe
```

Native commands include `version`, `init MODULE`, `get MODULE@VERSION [LOCAL_REPO]`, `verify-lock DIR`, `digest DIR`, `check FILE.pr`, `run FILE.pr`, `fmt FILE.pr [--check | -w | -o OUTPUT]`, `build FILE.pr -o OUTPUT` and `test FILE.pr -o OUTPUT`. Build and test accept a trailing `--target TARGET`. Use fresh output paths. No arguments selects the binary filter protocol, reading source from standard input and writing the executable to standard output. Use binary streams for that protocol. PowerShell text pipelines can corrupt the bytes.

The standalone commands also accept [standard input](install.md#reading-source-from-standard-input)
in place of the source path except when using `fmt -w`. A bare `-` now selects stdin. Use `./-` for
a file of that name. The no-argument binary filter protocol is unchanged.

For executable packages, `check DIR`, `run DIR`, `build DIR -o OUTPUT` and
`test DIR -o OUTPUT` use the [native directory loader](../native/packages.pr).
It sorts the files, builds a source map and reuses the symbol workspace
after staging the source. When a root manifest is present the
[module resolver](../native/modules.pr) resolves local functions, enums, classes, structs and interfaces in dependency order and
records file ownership and visibility without rewriting source tokens.
The [dependency resolver](../native/dependencies.pr) uses [the native lock verifier](../native/locks.pr)
for directory builds. For each locked snapshot it computes the [directory digest](../native/vendor.pr)
and compares the result with the locked checksum. Its [SHA-256 implementation](../native/sha256.pr)
uses the compiler's bootstrap arithmetic and scratch storage.
Local and locked packages use the same parser and source maps.
See [directory package limits](packages.md).
The compiler's own fragments still need the ordered bootstrap concatenation
because only the lexer fragment carries a package header.

For recursive formatting use `fmt DIR --check` or `fmt DIR -w`. The native compiler
chooses files in [Parmanu](../native/formatter.pr). Its runtime maintains
an enumeration stack with up to 64 frames and reuses the input and output
buffers between sources. See the [directory rules](style.md#formatting-directories).

## Linux x64

On Windows run `.\parmanu.ps1 bootstrap -Target linux-x64` and `.\parmanu.ps1 bootstrap -Target linux-arm64` to prepare all three binaries for comparison. Every compiler includes the [ELF writer](../native/elf.pr) and [Windows writer](../native/pe.pr). The same source produces each compiler by changing only the output target. Run `sh tests/linux-native.sh` at the checkout root in Linux x64 to verify two generations, compare all target binaries, run examples and exercise rejection and runtime tests.

Copy `parmanu` and `compiler.pr` from `target/linux-x64` to a Linux x64 directory. Rebuild there without Windows, Rust, an assembler or a linker.

```sh
chmod +x parmanu
./parmanu build compiler.pr -o next
cmp parmanu next
```

The Linux compiler creates a new executable and refuses existing output paths. It writes static ELF64 images with separate read-execute and read-write segments and a non-executable stack. The runtime uses Linux system calls directly. See the runtime regeneration steps below when editing the assembly.

## Linux ARM64

Run `.\parmanu.ps1 bootstrap -Target linux-arm64` on Windows x64 to generate the initial Linux AArch64 compiler. Test from the checkout root on Linux ARM64 using `sh tests/linux-native.sh arm64`, or on Linux x64 using `QEMU=qemu-aarch64 sh tests/linux-native.sh arm64` with QEMU on PATH. On the target, copy `parmanu` and `compiler.pr` from `target/linux-arm64` and use the same self-rebuild commands as Linux x64. The compiler emits static ARM64 ELF programs. Validation to date uses QEMU.

The [ARM64 emitter](../native/arm64.pr) maps shared operations identified by their x64 byte sequences to [AArch64 templates](../native/templates-arm.s). Each template line contains one or more four-byte instructions and ends with its key. Literal data is aligned before resuming instruction emission. The [runtime](../native/runtime-arm.s) uses Linux system calls and a dedicated eight MiB value stack. The stack uses register X28, separate from the kernel-provided stack. X29 addresses the current frame.

After editing assembly, commit the source and its matching generated Parmanu fragments.

The [installer](../native/get.pr) delegates transport to Git. The runtime
provides argument passing, process launch, directory operations and file
publication in [x64](../native/get-x64.s), [Windows](../native/get-windows.s)
and [ARM64](../native/get-arm.s) fragments. The compiler handles
[archive extraction](../native/archive.pr) and [lock updates](../native/pins.pr).
Test with `tests/modules.ps1` on Windows and `sh tests/git-install.sh`
on Linux. The latter accepts the same `QEMU` and `arm64` options as the
native suite. These tests use local Git fixtures.

## Rebuild from a checkout

The compiler, formatter and ParmanuDoc are written in Parmanu. The runtime contains assembly for each CPU and operating system. The remaining PowerShell and shell scripts handle repository tasks such as assembling sources, testing and packaging. The installed compiler runs independently of those scripts.

With a compatible Parmanu compiler on PATH, Linux users can rebuild directly from a checkout. Put the package header first and concatenate the remaining fragments in bytewise filename order. Use fresh output names.

```sh
export LC_ALL=C
mkdir -p target
{
    cat native/lexer.pr
    for file in native/*.pr; do
        if [ "$file" != native/lexer.pr ]; then cat "$file"; fi
    done
} > target/compiler.pr
parmanu build target/compiler.pr -o target/stage1
target/stage1 build target/compiler.pr -o target/stage2
target/stage2 build target/compiler.pr -o target/stage3
cmp target/stage2 target/stage3
```

## Recovery

The active tree has no Rust or Cargo build step. If the seed is unavailable, use a trusted compatible Parmanu binary to compile the combined source. Self-hosting still needs a starting executable. For independent historical recovery, use [the last Rust recovery revision](https://github.com/parmanu-lang/parmanu/tree/d091070d593a313a5f86ea8083f85f53d1b83f34) in a separate Windows checkout and run `.\parmanu.ps1 bootstrap -FromRust` there. That revision reproduced the same compiler as the native bootstrap before the recovery sources were retired. The current wrapper no longer accepts that switch.

## Runtime regeneration

Run `sh native/assemble.sh` on Linux x64 with GNU binutils and `binutils-aarch64-linux-gnu` after changing the runtime or template assembly. The [generator](../native/assemble.sh) checks for relocations and embeds raw instruction bytes in Parmanu source. Changes to runtime jump slots must agree with the intrinsic offsets in the compiler. Assembly regeneration is separate from routine builds.

Unicode identifier tables are committed as [xid.pr](../native/xid.pr). To regenerate, give [unicode.ps1](../native/unicode.ps1) the official [Unicode 17 DerivedCoreProperties.txt](https://www.unicode.org/Public/17.0.0/ucd/DerivedCoreProperties.txt). The script verifies a pinned digest. See the [Unicode license](../native/UNICODE-LICENSE.txt).

## Architecture

- The [lexer](../native/lexer.pr) traverses immutable UTF-8 source by byte offset. [Unicode helpers](../native/unicode.pr) validate encoded scalars and classify identifier characters.
- A signature pass collects declarations. [Symbol records](../native/symbols.pr) track stack locations, types, and parameter modes. The [expression parser](../native/expressions.pr) and [statement parser](../native/statements.pr) check types during x64 emission.
- The [Windows image writer](../native/pe.pr) builds a PE32+ image with separate executable and writable sections. The [runtime](../native/runtime.s) imports Windows kernel functions for files, standard streams, and heap storage. Ordinary arithmetic and function calls use native instructions.
- The internal call convention pushes arguments left to right. Scalar results use RAX. RDX holds a second result or presence bit. R10 carries checked errors. R15 holds the relocation delta. This is an internal convention, not a C ABI.
- A concrete object result uses caller-owned storage passed in R11. The callee saves that destination before nested calls and copies the type tag and all inline fields, including nested records, on return. For `Optional<User>`, RDX distinguishes a present result from `None`. Returning a named owned object requires `move`. Borrowed results retain the declared source's lifetime.
- Compiler storage is bounded. The first 1,048,576 words hold output bytes. State starts at word 1,048,576, signatures at 1,050,000, locals at 1,100,100, local loans at 1,140,000 and suspended loan markers at 1,141,600. Branch frames start at 1,142,100 with a depth limit of 1,024. Move masks start at 1,146,300, move stack bookkeeping at 1,146,800 and record layouts at 1,147,000.
- Call argument loans start at 1,150,000. The [conditional move stack](../native/moves.pr) starts at 1,160,000 and holds 5,000 pending owner snapshots across nested branches. Call patches start at 1,200,000 and type metadata at 2,000,000. Do not overlap these regions.

## Verification

Run `.\parmanu.ps1 test` for native examples, package resolution, negative compilation tests and the fixed point. Run `.\tests\standalone.ps1` for isolated rebuilding, Unicode paths, malformed UTF-8 and controlled runtime traps. Run `.\tests\modules.ps1` with Git installed for a local tag, offline compilation and tamper rejection. Generated files go under target. Build commands share intermediates and must run sequentially.
