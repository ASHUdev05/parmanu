# Installing the standalone compiler

This experimental distribution targets Windows x64. It includes the single-file compiler, the compiler's own source, a sample and a feature summary. The project wrapper and development tools remain in the source repository. Use trusted inputs only.

## Verify and install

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

## Build from a checkout

Run `.\tests\package.ps1` from the repository root. It bootstraps the compiler, runs standalone tests, creates an archive and SHA-256 sidecar under `target/dist`, then exercises the installer and rebuilds the compiler from the installed source. Run `.\tools\package.ps1` to build the archive alone with its bootstrap and standalone checks.

Only `windows-x64` is supported. Each new target needs compatible code generation, an executable format, a runtime and a verified seed. Test installation and a self-rebuild on that architecture before distributing it.
