# Build a portable, self-hosting compiler distribution from an explicit file list.
[CmdletBinding()]
param([ValidateSet('windows-x64')][string]$Target = 'windows-x64')

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/..").Path
Push-Location $root
try {
    & ./parmanu.ps1 bootstrap | Out-Host
    & ./tests/standalone.ps1 | Out-Host
    $version = & ./target/parmanu.exe version
    if ($LASTEXITCODE -or $version -cnotmatch '^Parmanu ([0-9]+\.[0-9]+\.[0-9]+(?:-[a-z0-9.]+)?) \(windows-x64\)$') {
        throw "Unexpected compiler version: $version"
    }
    $name = "parmanu-$($Matches[1])-$Target"
    $dir = "$root/target/dist"
    $stage = "$dir/$([guid]::NewGuid())"
    [void][IO.Directory]::CreateDirectory($stage)
    foreach ($file in 'target/parmanu.exe','target/compiler.pr','examples/hello.pr','docs/status.md','docs/style.md','tools/install.ps1','docs/install.md') {
        Copy-Item -LiteralPath "$root/$file" -Destination $stage
    }
    $hashes = foreach ($file in 'parmanu.exe','compiler.pr','hello.pr','status.md','style.md','install.md') {
        (Get-FileHash -LiteralPath "$stage/$file").Hash + "  $file"
    }
    Set-Content -LiteralPath "$stage/SHA256SUMS" -Value $hashes -Encoding ascii
    $zip = "$dir/$name.zip"
    Compress-Archive -Path "$stage/*" -DestinationPath $zip -Force
    $digest = (Get-FileHash -LiteralPath $zip).Hash
    Set-Content -LiteralPath "$zip.sha256" -Value "$digest  $name.zip" -Encoding ascii
    $zip
} finally {
    Pop-Location
}
