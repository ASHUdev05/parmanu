# The verified Windows compiler builds a Windows-hosted ELF emitter first.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/..").Path
& "$root/parmanu.ps1" bootstrap
. "$root/native/driver.ps1"
. "$root/native/sources.ps1"
$dir = "$root/target/linux-x64"
[void][IO.Directory]::CreateDirectory($dir)
$source = "$dir/compiler.pr"
[IO.File]::WriteAllText($source, (Get-CompilerSource 'elf' 'runtime-linux'))
Invoke-ParmanuCompiler "$root/target/parmanu.exe" $source "$dir/cross.exe"
Invoke-ParmanuCompiler "$dir/cross.exe" $source "$dir/parmanu"
