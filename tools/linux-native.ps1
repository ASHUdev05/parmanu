# The verified Windows compiler builds a Windows-hosted ELF emitter first.
param([ValidateSet('x64','arm64')][string]$Arch = 'x64')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/..").Path
& "$root/parmanu.ps1" bootstrap
. "$root/native/driver.ps1"
. "$root/native/sources.ps1"
$dir = "$root/target/linux-$Arch"
[void][IO.Directory]::CreateDirectory($dir)
$source = "$dir/compiler.pr"
if ($Arch -eq 'arm64') {
    $code = (Get-CompilerSource 'elf' 'runtime-arm' 'arm64') + "`n" + [IO.File]::ReadAllText("$root/native/templates-arm.pr")
} else {
    $code = Get-CompilerSource 'elf' 'runtime-linux'
}
[IO.File]::WriteAllText($source, $code)
Invoke-ParmanuCompiler "$root/target/parmanu.exe" $source "$dir/cross.exe"
Invoke-ParmanuCompiler "$dir/cross.exe" $source "$dir/parmanu"
