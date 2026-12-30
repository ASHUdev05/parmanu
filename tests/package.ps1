$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/..").Path
$zip = & "$root/tools/package.ps1"
$hash = (Get-FileHash -LiteralPath $zip).Hash
if ((Get-Content -LiteralPath "$zip.sha256") -cne "$hash  $(Split-Path -Leaf $zip)") {
    throw 'Archive checksum mismatch'
}
$dir = "$root/target/package test $([guid]::NewGuid())"
$source = "$dir/unpacked"
$bin = "$dir/installed compiler"
Expand-Archive -LiteralPath $zip -DestinationPath $source
& "$source/install.ps1" -Destination $bin
if ((Get-FileHash "$bin/style.md").Hash -ne (Get-FileHash "$root/docs/style.md").Hash) { throw 'Installed style guide mismatch' }
& "$bin/parmanu.exe" fmt "$bin/hello.pr" --check
if ($LASTEXITCODE) { throw 'Installed formatter failed' }
$sample = & "$bin/parmanu.exe" run "$bin/hello.pr"
if ($LASTEXITCODE -or $sample -cne 'Answer: 42') { throw 'Installed run command failed' }
& "$bin/parmanu.exe" build "$bin/compiler.pr" -o "$dir/rebuilt.exe"
if ($LASTEXITCODE -or (Get-FileHash "$dir/rebuilt.exe").Hash -ne (Get-FileHash "$bin/parmanu.exe").Hash) {
    throw 'Installed compiler did not reproduce itself'
}
& "$bin/parmanu.exe" build "$bin/hello.pr" -o "$dir/hello.exe"
if ($LASTEXITCODE -or (& "$dir/hello.exe") -ne 'Answer: 42') { throw 'Installed sample failed' }
try {
    & "$source/install.ps1" -Destination $bin
    throw 'Installer accepted existing directory'
} catch {
    if ($_.Exception.Message -notlike 'Destination already exists:*') { throw }
}
Add-Content -LiteralPath "$source/compiler.pr" -Value '// altered'
try {
    & "$source/install.ps1" -Destination "$dir/damaged"
    throw 'Installer accepted damaged archive'
} catch {
    if ($_.Exception.Message -ne 'Checksum mismatch for compiler.pr') { throw }
}
if (Test-Path -LiteralPath "$dir/damaged") { throw 'Partial installation exposed' }
Write-Output "Package checks passed for $zip"
