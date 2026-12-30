# Bootstrapping Parmanu

## Native path

Run `.\parmanu.ps1 bootstrap` on Windows x64. The driver concatenates the ordered [native source fragments](../native) as UTF-8 into `target/compiler.pr`. The bundled `bootstrap/windows-x64.exe` is a previous native compiler. The script checks its pinned SHA-256 before use. This detects accidental changes. Trust in the seed still depends on the source of the checkout.

The seed produces a first candidate. That candidate builds a second and the second builds a third. The driver compares the second and third executable hashes and installs the second as `target/parmanu.exe` only after convergence. Rebuild uses the currently installed compiler. A fixed point demonstrates repeatability for this input, without proving compiler correctness.

The resulting pair of files can bootstrap in isolation. No shell script or developer toolchain participates in the following compile step.

```powershell
cd target
.\parmanu.exe build compiler.pr -o next.exe
Get-FileHash parmanu.exe,next.exe
```

Native commands are `version`, `check FILE.pr`, and `build FILE.pr -o FILE.exe`. A build replaces the output on successful compilation. No arguments selects the binary filter protocol, reading source from standard input and writing the executable to standard output. Use binary streams for that protocol. PowerShell text pipelines can corrupt the bytes.

## Linux x64

On Windows run `.\tools\linux-native.ps1`. The verified Windows compiler builds a Windows-hosted compiler with the [ELF writer](../native/elf.pr) and [Linux runtime](../native/linux.s). That compiler produces `target/linux-x64/parmanu`. Run `sh tests/linux-native.sh` at the checkout root in Linux x64 to verify two generations, run examples and exercise rejection and runtime tests.

Copy `parmanu` and `compiler.pr` from `target/linux-x64` to a Linux x64 directory. Rebuild there without Windows, Rust, an assembler or a linker.

```sh
chmod +x parmanu
./parmanu build compiler.pr -o next
cmp parmanu next
```

The Linux compiler creates a new executable and refuses existing output paths. It writes static ELF64 images with separate read-execute and read-write segments and a non-executable stack. The runtime uses Linux system calls directly. Regenerate both embedded runtime files with `.\native\assemble.ps1` after changing either assembly source.

## Linux ARM64

Run `.\tools\linux-native.ps1 -Arch arm64` on Windows x64 to generate the initial Linux AArch64 compiler. Test from the checkout root on Linux ARM64 using `sh tests/linux-native.sh arm64`, or on Linux x64 using `QEMU=qemu-aarch64 sh tests/linux-native.sh arm64` with QEMU on PATH. On the target, copy `parmanu` and `compiler.pr` from `target/linux-arm64` and use the same self-rebuild commands as Linux x64. The compiler emits static ARM64 ELF programs. Validation to date uses QEMU.

The [ARM64 emitter](../native/arm64.pr) maps shared operations identified by their x64 byte sequences to [AArch64 templates](../native/templates-arm.s). Each template line contains one or more four-byte instructions and ends with its key. Literal data is aligned before resuming instruction emission. The [runtime](../native/runtime-arm.s) uses Linux system calls and a dedicated eight MiB value stack. The stack uses register X28, separate from the kernel-provided stack. X29 addresses the current frame.

After editing either ARM assembly file, run `.\native\assemble-arm.ps1` with the Rust `aarch64-unknown-linux-musl` target installed. Commit both assembly sources and their matching generated Parmanu fragments. Assembly is a maintainer step only.

## Recover from source

`.\parmanu.ps1 bootstrap -FromRust` uses stable Rust with Cargo on Windows x64. It can use an existing local installation in the workspace. The recovery path is independent of the bundled executable. The [Rust translator](../src/main.rs) handles only the trusted [recovery frontend](../bootstrap/compiler.pr). That frontend translates the combined current compiler to Rust. Rust builds a cross compiler which then produces the first native compiler. Keep the recovery frontend compatible with syntax used by the compiler itself.

The compiler embeds an assembled runtime in [runtime.pr](../native/runtime.pr). Run `.\native\assemble.ps1` after changing [runtime.s](../native/runtime.s) with an x64 Windows Rust toolchain on PATH and a target directory present. The helper extracts relocation-free text from a COFF object. Changes to runtime jump slots must agree with the intrinsic offsets in the compiler. Assembly regeneration is separate from routine builds.

Unicode identifier tables are committed as [xid.pr](../native/xid.pr). To regenerate, give [unicode.ps1](../native/unicode.ps1) the official [Unicode 17 DerivedCoreProperties.txt](https://www.unicode.org/Public/17.0.0/ucd/DerivedCoreProperties.txt). The script verifies a pinned digest. See the [Unicode license](../native/UNICODE-LICENSE.txt).

## Architecture

- The [lexer](../native/lexer.pr) traverses immutable UTF-8 source by byte offset. [Unicode helpers](../native/unicode.pr) validate encoded scalars and classify identifier characters.
- A signature pass collects declarations. [Symbol records](../native/symbols.pr) track stack locations, types, and parameter modes. The [expression parser](../native/expressions.pr) and [statement parser](../native/statements.pr) check types during x64 emission.
- The [Windows image writer](../native/pe.pr) builds a PE32+ image with separate executable and writable sections. The [runtime](../native/runtime.s) imports Windows kernel functions for files, standard streams, and heap storage. Ordinary arithmetic and function calls use native instructions.
- The internal call convention pushes arguments left to right. Scalar results use RAX. RDX holds a second result or presence bit. R10 carries checked errors. R15 holds the relocation delta. This is an internal convention, not a C ABI.
- A concrete object result uses caller-owned storage passed in R11. The callee saves that destination before nested calls and copies the type tag and scalar fields into it on return. For `Optional<User>`, RDX distinguishes a present result from `None`. The current implementation requires `move` when returning a named owned object. Borrowed parameters cannot escape.
- Compiler storage is bounded. The first 1,048,576 words hold output bytes. State starts at word 1,048,576, signatures at 1,050,000, locals at 1,100,100, loan records at 1,150,000, call patches at 1,200,000 and type metadata at 2,000,000. Do not overlap these regions.

## Verification

Run `.\parmanu.ps1 test` for native examples, package resolution, negative compilation tests and the fixed point. Run `.\tests\standalone.ps1` for isolated rebuilding, Unicode paths, malformed UTF-8 and controlled runtime traps. Run `.\tests\modules.ps1` with Git installed for a local tag, offline compilation and tamper rejection. Generated files go under target. Build commands share intermediates and must run sequentially.
