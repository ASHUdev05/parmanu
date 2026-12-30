# Install into a new per-user directory without changing persistent shell settings.
[CmdletBinding()]
param([string]$Destination = "$env:LOCALAPPDATA/Parmanu/0.1.0-dev.2/windows-x64")

$ErrorActionPreference = 'Stop'
$Destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
if (Test-Path -LiteralPath $Destination) { throw "Destination already exists: $Destination" }
$files = 'parmanu.exe','compiler.pr','hello.pr','status.md','style.md','install.md'
$manifest = Get-Content -LiteralPath "$PSScriptRoot/SHA256SUMS"
if ($manifest.Count -ne $files.Count) { throw 'Invalid package manifest' }
$parent = Split-Path -Parent $Destination
$stage = Join-Path $parent ([guid]::NewGuid().ToString())
[void][IO.Directory]::CreateDirectory($stage)
foreach ($file in $files) {
    Copy-Item -LiteralPath "$PSScriptRoot/$file" -Destination $stage
    $hash = (Get-FileHash -LiteralPath "$stage/$file").Hash
    if ($manifest -cnotcontains "$hash  $file") { throw "Checksum mismatch for $file" }
}
Copy-Item -LiteralPath "$PSScriptRoot/SHA256SUMS" -Destination $stage
[IO.Directory]::Move($stage, $Destination)
Write-Output "Installed Parmanu in $Destination"
