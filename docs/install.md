# Installing the standalone compiler

Choose a native package to build and run programs on the same system. Choose a cross-compiler to produce Windows programs from Linux. The project wrapper and development tools remain in the source repository. Use trusted inputs only.

| Compiler host | Archive suffix | Can run the generated program directly |
| --- | --- | --- |
| Windows x64 | `windows-x64.zip` | Yes |
| Linux x64 | `linux-x86_64.tar.gz` | Yes |
| Linux ARM64 | `linux-aarch64.tar.gz` | Yes |
| Linux x64 | `linux-x86_64-to-windows-x64.tar.gz` | No |
| Linux ARM64 | `linux-aarch64-to-windows-x64.tar.gz` | No |

## Windows

Compare the ZIP digest with a trusted release digest before executing anything inside. The bundled checksums detect damaged files. They cannot authenticate the publisher. The development archive is unsigned.

```powershell
Get-FileHash .\parmanu-0.1.0-dev-windows-x64.zip -Algorithm SHA256
Expand-Archive .\parmanu-0.1.0-dev-windows-x64.zip -DestinationPath .\parmanu-package
cd .\parmanu-package
.\install.ps1
$bin = "$env:LOCALAPPDATA\Parmanu\0.1.0-dev\windows-x64"
$env:Path = "$bin;$env:Path"
parmanu version
parmanu build "$bin\hello.pr" -o hello.exe
.\hello.exe
```

The PATH change lasts for this session. Use `-Destination` for a custom new directory. The installer refuses to overwrite an existing installation. To uninstall, close any running programs and remove only the installation directory you created. You can also run the compiler from the extracted folder.

## Native Linux x64 and ARM64

Verify the archive against a trusted digest and extract it in a new directory. The package contains the standalone compiler, its source and a sample. The installer places the binary in `$HOME/.local/bin` by default and refuses to overwrite an existing installation.

```sh
pkg="parmanu-0.1.0-dev-linux-$(uname -m).tar.gz"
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

Use a new output path for each build. Remove the installed binary to uninstall. Use separate installation directories if you also install a cross-compiler.

## Linux to Windows

Choose the archive matching `uname -m` and obtain its matching SHA-256 sidecar from a trusted source. Use a new directory for extraction. The installer checks the files and installs only the compiler. It refuses to replace an existing binary.

```sh
pkg="parmanu-0.1.0-dev-linux-$(uname -m)-to-windows-x64.tar.gz"
sha256sum -c "$pkg.sha256"
mkdir parmanu-package
tar -xzf "$pkg" -C parmanu-package
cd parmanu-package
sh install.sh
export PATH="$HOME/.local/bin:$PATH"
parmanu check hello.pr
parmanu build hello.pr -o hello.exe
```

Run `hello.exe` on Windows x64. The version command identifies the output target. To uninstall the default installation, remove `$HOME/.local/bin/parmanu`. Pass a directory to `sh install.sh` to choose another location.

## Build from a checkout

For native Linux x64, follow the [Linux bootstrap](bootstrap.md#linux-x64), then run `sh tools/linux-package.sh` and `sh tests/linux-package.sh` at the checkout root in Linux x64. The packager verifies the compiler and creates a tarball and checksum under `target/dist`.

Run `.\tests\package.ps1` from the repository root. It bootstraps the compiler, runs standalone tests, creates an archive and SHA-256 sidecar under `target/dist`, then exercises the installer and rebuilds the compiler from the installed source. Run `.\tools\package.ps1` to build the archive alone with its bootstrap and standalone checks.

For [native Linux ARM64](bootstrap.md#linux-arm64), run `sh tools/linux-package.sh arm64` and `sh tests/linux-package.sh arm64` after bootstrapping that target. On Linux x64, prefix both commands with `QEMU=qemu-aarch64` to run the compiler, its rebuilt copies and sample programs under emulation.

Linux cross-compiler hosts use the [Rust recovery path](bootstrap.md) at build time. On the Windows build machine with Rust on PATH, run `rustup target add x86_64-unknown-linux-musl aarch64-unknown-linux-musl` then `.\tools\linux-hosts.ps1`. The script links the translated compiler with the Rust runtime and musl independently for each host. End users do not need Rust.

Run `sh tests/linux-hosts.sh` from the same checkout on Linux x64 with `qemu-aarch64` installed or set `QEMU` to its path. The test compares each host's generated Windows compiler with the native Windows build byte for byte. It also compares both hosts' output for single-file examples and the test harness, and checks rejection of invalid programs. ARM64 validation uses emulation.
