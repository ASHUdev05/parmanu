# Installing the standalone compiler

Choose one archive for the system that runs the compiler. Each compiler can generate programs for all three targets. The project wrapper and development tools remain in the source repository. Use trusted inputs only.

| Compiler host | Archive suffix | Default target |
| --- | --- | --- |
| Windows x64 | `windows-x64.zip` | `windows-x64` |
| Linux x64 | `linux-x86_64.tar.gz` | `linux-x64` |
| Linux ARM64 | `linux-aarch64.tar.gz` | `linux-arm64` |

## Selecting a target

Starting with 0.1.0-dev.2, append `--target` and a target name to `build` or `test`. Omitting the flag selects the host. The original [0.1.0-dev prerelease](https://github.com/parmanu-lang/parmanu/releases/tag/v0.1.0-dev) used separate cross-compilers. To migrate, install the newer host compiler and replace calls to the Linux-to-Windows binary with the first command below.

```sh
parmanu build hello.pr -o hello.exe --target windows-x64
parmanu build hello.pr -o hello-amd64 --target linux-x64
parmanu build hello.pr -o hello-arm64 --target linux-arm64
```

Use fresh output paths. Windows requires a `.exe` suffix for Windows programs. When moving a Linux executable from Windows, set its executable bit on Linux with `chmod +x`. Run each program on a compatible system.

Programs using blocking channel operations on Windows require Windows 8 or newer for address-based waits. Rebuild the compiler and affected programs together. Programs using only nonblocking operations retain the previous Windows import requirements.

## Running a program

Run `parmanu run hello.pr` from the extracted archive or `parmanu run .`
inside a single executable package. Only run trusted source. The program
inherits the current working directory, environment and standard streams.
The compiler waits for it and returns its exit status. A failed compilation
never launches a child. Program arguments and `--target` are unsupported
with `run`.

The compiler creates an executable in the Windows temporary directory or
in `/tmp` on Linux. That directory must allow execution. The compiler removes
the file after the child exits. An interrupted compiler can leave a file
named `parmanu-run-*` there. Use `build` to choose a persistent output path.

When using user-mode QEMU, the host must also support launching the generated
architecture directly for `run` to work. Otherwise build the executable and
pass it to the emulator separately.

## Building one directory

In a new project directory, run `parmanu init github.com/owner/project` to
create `parmanu.mod`. This command refuses to overwrite an existing manifest.

Inside a directory of `package main` files, run `parmanu check .` and
`parmanu build . -o app.exe`. Use `parmanu test . -o tests.exe` to build
a test executable. Each command reads the immediate regular `.pr` files
in filename order. The standalone compiler supports `std/io` and `std/text`
imports. When the input directory contains `parmanu.mod`, the standalone
compiler also resolves local packages of functions, enums, classes, structs and interfaces. Import a package
by its full module path and use its directory name to call a public function or construct a public type or enum variant.
Use `parmanu verify-lock .` to compare `parmanu.mod` with `parmanu.sum` offline.
It prints the validated JSON entries. Run `parmanu digest DIR` on a
`vendor/COMMIT` directory to compute its checksum and compare it with the
corresponding `digest` field. Native directory builds verify and resolve locked dependencies offline.
To install a library, put Git on PATH and run
`parmanu get github.com/owner/library@v1.0.0` with the actual repository
and tag. Add a local repository path as the last argument to install
from disk. Builds need only the compiler, the lock and vendored files.
The filtered Git archive must be smaller than 1 MiB.

## Reading source from standard input

For the standalone compiler, a single `-` in the source position reads UTF-8
from standard input until EOF. This applies to `fmt`, `check`, `build`, `run`
and `test`. With `run -`, the compiler consumes stdin before the program
starts. The same size limit applies as for files (less than 1 MiB).
If you previously passed a file literally named `-`, use `./-` instead.
Names such as `-example.pr` still refer to files. Output paths are unchanged.

```sh
parmanu fmt - < main.pr
parmanu check - < main.pr
parmanu run - < main.pr
parmanu build - -o hello < main.pr
parmanu test - -o unit-tests < unit.pr
```

These examples use a Linux shell. On Windows use a byte-preserving pipe
or input redirection in cmd.exe and give Windows executables a `.exe` suffix.

## Formatting files and directories

Each archive includes the [style guide](style.md) in its checksum manifest. Windows installs the guide beside the compiler. On Linux the installer copies only the executable, so keep the extracted guide for offline use.

The installed compiler includes the formatter. Run `parmanu fmt hello.pr` to preview formatted text or `parmanu fmt hello.pr --check` to check the source without editing it. To save a separate UTF-8 copy, run `parmanu fmt hello.pr -o formatted.pr`. The destination must be new. All three commands leave the input untouched. To [update one file in place](style.md), run `parmanu fmt hello.pr -w` in a trusted directory without concurrent edits. This mode requires a file path.

Run `parmanu fmt . --check` to check a directory tree. Use
`parmanu fmt examples -w` to update its source files and list changed
paths. Read the [directory rules](style.md#formatting-directories) before
running a recursive write. The compiler stops at the first error.

## Windows

Compare the ZIP digest with a trusted release digest before executing anything inside. The bundled checksums detect damaged files. They cannot authenticate the publisher. The development archive is unsigned.

```powershell
Get-FileHash .\parmanu-0.1.0-dev.2-windows-x64.zip -Algorithm SHA256
Expand-Archive .\parmanu-0.1.0-dev.2-windows-x64.zip -DestinationPath .\parmanu-package
cd .\parmanu-package
.\install.ps1
$bin = "$env:LOCALAPPDATA\Parmanu\0.1.0-dev.2\windows-x64"
$env:Path = "$bin;$env:Path"
parmanu version
parmanu build "$bin\hello.pr" -o hello.exe
.\hello.exe
```

The PATH change lasts for this session. Use `-Destination` for a custom new directory. The installer refuses to overwrite an existing installation. To uninstall, close any running programs and remove only the installation directory you created. You can also run the compiler from the extracted folder.

## Native Linux x64 and ARM64

Verify the archive against a trusted digest and extract it in a new directory. The package contains the standalone compiler, its source and a sample. The installer places the binary in `$HOME/.local/bin` by default and refuses to overwrite an existing installation.

```sh
pkg="parmanu-0.1.0-dev.2-linux-$(uname -m).tar.gz"
sha256sum -c "$pkg.sha256"
mkdir parmanu-native
tar -xzf "$pkg" -C parmanu-native
cd parmanu-native
sh install.sh
export PATH="$HOME/.local/bin:$PATH"
parmanu build hello.pr -o hello
./hello
parmanu build compiler.pr -o rebuilt
cmp parmanu rebuilt
```

Use a new output path for each build. Remove the installed binary to uninstall. On Linux, choose a new output path for Windows targets too.

## Build from a checkout

Build both Linux compilers first to run the target comparison suite. For native Linux x64, follow the [Linux bootstrap](bootstrap.md#linux-x64), then run `sh tools/linux-package.sh` and `sh tests/linux-package.sh` at the checkout root in Linux x64. The packager verifies the compiler and creates a tarball and checksum under `target/dist`.

Run `.\tests\package.ps1` from the repository root. It bootstraps the compiler, runs standalone tests, creates an archive and SHA-256 sidecar under `target/dist`, then exercises the installer and rebuilds the compiler from the installed source. Run `.\tools\package.ps1` to build the archive alone with its bootstrap and standalone checks.

For [native Linux ARM64](bootstrap.md#linux-arm64), run `sh tools/linux-package.sh arm64` and `sh tests/linux-package.sh arm64` after bootstrapping that target. On Linux x64, prefix both commands with `QEMU=qemu-aarch64` to run the compiler, its rebuilt copies and sample programs under emulation.
