# Parmanu

**A native programming language with explicit ownership and no garbage collector.**

[Documentation](https://parmanu-lang.github.io/docs/) · [Prerelease quickstart](https://parmanu-lang.github.io/docs/#/v0.1.0-dev/quickstart) · [Feature support](https://parmanu-lang.github.io/docs/#/main/status)

Parmanu is an experimental, self-hosted programming language for Windows x64, Linux x64 and Linux ARM64. Files use `.pr`. The native compiler writes PE or ELF executables directly. It does not invoke Rust, a C compiler, an assembler, or a linker during normal builds. The optional [C linking mode](docs/language.md#linking-a-c-program) uses Zig to combine C sources, objects and static libraries with a Parmanu or C entry point.

```parmanu
package main
import "std/io"

fn add(int a, int b) -> int {
	a + b
}

fn main() {
	let answer = add(20, 22)
	io.println("Answer: {answer}")
}
```

## Run a program

Install the compiler for your host once. From the repository root, run
either a source file or a directory with the standalone compiler.

```sh
parmanu run examples/hello.pr
parmanu run examples/answer
```

Inside a single package, `parmanu run .` builds and runs it on the current
host. The [run command](docs/install.md#running-a-program) removes its
temporary executable after the program exits. Use `build` to keep a binary
or select an output platform with `--target`.

```sh
parmanu build examples/hello.pr -o hello.exe --target windows-x64
parmanu build examples/hello.pr -o hello-linux --target linux-x64
parmanu build examples/hello.pr -o hello-arm --target linux-arm64
```

See [installation instructions](docs/install.md) for Windows x64 and Linux x64 or ARM64 hosts. See the Linux bootstrap instructions for [x64](docs/bootstrap.md#linux-x64) and [ARM64](docs/bootstrap.md#linux-arm64).

From PowerShell at the repository root, bootstrap once using the included Windows seed. The seed is a compiled program. See [bootstrap](docs/bootstrap.md) for alternative rebuild and recovery instructions.

```powershell
.\parmanu.ps1 bootstrap
.\target\parmanu.exe version
.\target\parmanu.exe check examples\hello.pr
.\target\parmanu.exe build examples\hello.pr -o target\hello.exe
.\target\hello.exe
```

The example prints `Answer: 42`. To build a [multi-file program](examples/answer)
with the standalone compiler, pass the directory as the input.

```sh
parmanu check examples/answer
parmanu build examples/answer -o answer.exe
parmanu test examples/answer -o answer-tests.exe
```

Run the first executable to print `42`, or the second to exercise the
cross-file test. Inside a package directory you can use `.` as the input.

The standalone compiler also resolves [local imports](docs/packages.md#local-imports)
from a module root. Run `parmanu run examples/shop` to call the public
`billing.total` function in a nested package. It prints `42`. Run `parmanu run examples/signals` to
match variants of an [imported enum](docs/packages.md#imported-enums). Run
`parmanu run examples/accounts` to call an [imported interface](docs/packages.md#imported-interfaces) on a class and a struct.
Run `parmanu run examples/meters` to try [cross-package inheritance](docs/packages.md#imported-base-classes).
Run `parmanu init github.com/owner/project` in a new project directory to
create [parmanu.mod](docs/packages.md#modules-and-dependencies). Run
[`parmanu verify-lock .`](docs/packages.md#checking-a-dependency-lock) to check
dependency metadata offline and print the validated JSON. Use
[`parmanu digest DIR`](docs/packages.md#vendor-checksums) to compute the checksum
of a vendored dependency directory. Native builds verify and resolve locked
packages offline.

Use [`parmanu get`](docs/packages.md#installing-git-dependencies) to install
dependencies directly with Git. From the module root, replace the example
repository and tag with a Parmanu library you trust.

```sh
parmanu get github.com/owner/library@v1.0.0
parmanu check .
```

Generate [ParmanuDoc](docs/documentation.md) with the standalone compiler. Use a fresh destination.

```sh
parmanu doc examples/shop --check
parmanu doc examples/shop shop.html
```

Development tests still use the repository scripts.

```powershell
.\parmanu.ps1 run examples\संगणना.pr
.\parmanu.ps1 run examples\shop
.\parmanu.ps1 doc examples\shop --check
.\parmanu.ps1 test
.\tests\standalone.ps1
```

## Writing Parmanu

Run [the text example](examples/text.pr) with `parmanu run examples/text.pr`. A string such as `"é🌍"` has two Unicode scalars and six UTF-8 bytes. Use `text.byte_len` for byte offsets and `text.is_empty` for empty strings. Neither operation scans the contents.

For local syntax highlighting in VS Code, [install the Parmanu TextMate grammar](https://github.com/parmanu-lang/parmanu-grammar#install-locally-in-vs-code).

Read [Idiomatic Parmanu](docs/style.md) for naming, literal tab indentation, error handling, and ownership conventions. See [the multilingual example](examples/संगणना.pr) for Unicode identifiers and scalar iteration.

Run `parmanu fmt main.pr -w` to [format a file in place](docs/style.md). Use `parmanu fmt main.pr` to print formatted source or `parmanu fmt main.pr --check` to check it without writing. On all three hosts, `parmanu fmt main.pr -o formatted.pr` saves a new copy and refuses to overwrite an existing file.

Editors can send unsaved UTF-8 source to `parmanu fmt -` or `parmanu check -` over [standard input](docs/install.md#reading-source-from-standard-input). The standalone `build` and `test` commands also accept `-` as the source.

Run `parmanu fmt examples -w` to format a directory recursively. Use
`parmanu fmt . --check` to check a tree without editing it. Both commands
work with the standalone compiler on every supported host. See the
[directory rules](docs/style.md#formatting-directories) for skipped paths.

Run a program's built-in tests with `.\parmanu.ps1 test examples/unit.pr`.

## Explore the implementation

- [Current capabilities and limits](docs/status.md) distinguish working features from the target specification.
- [Bootstrap and native architecture](docs/bootstrap.md) explains how to rebuild the compiler and reproduce the native executable.
- [Examples](examples) include [objects](examples/objects.pr), [errors](examples/errors.pr), [generics and optionals](examples/types.pr), [collections](examples/lists.pr), and [Unicode](examples/संगणना.pr).
- [Language](docs/language.md), [ownership](docs/ownership.md), [packages](docs/packages.md), and [ParmanuDoc](docs/documentation.md) describe the intended language.
- [Roadmap](docs/compiler.md) and [agent instructions](AGENTS.md) guide future changes.

Use trusted input during development. The compiler is a prototype. Its borrow analysis is incomplete and there are no benchmark results establishing performance relative to other languages.
