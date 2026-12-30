# Cross-build Linux hosts from the same compiler used for Rust recovery.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/..").Path
Push-Location $root
try {
    & ./parmanu.ps1 bootstrap -FromRust
    $version = & ./target/parmanu.exe version
    if ($LASTEXITCODE -or $version -cnotmatch '^Parmanu ([0-9a-z.-]+) \(windows-x64\)$') {
        throw 'Unknown compiler version'
    }
    $release = $Matches[1]
    $dist = "$root/target/dist"
    foreach ($arch in 'x86_64','aarch64') {
        $name = "parmanu-$release-linux-$arch-to-windows-x64"
        $stage = "$dist/$name"
        [void][IO.Directory]::CreateDirectory($stage)
        & rustc --edition=2021 --crate-name parmanu --cfg parmanu_host --target "$arch-unknown-linux-musl" `
            -C linker=rust-lld -C link-self-contained=yes -C overflow-checks=yes -C opt-level=2 `
            -C strip=symbols --remap-path-prefix "$root=." target/program-compiler.rs.unit.rs -o "$stage/parmanu"
        if ($LASTEXITCODE) { throw "Failed to build $arch host" }
        Copy-Item -LiteralPath examples/hello.pr,docs/install.md,target/compiler.pr -Destination $stage -Force
        $installer = [IO.File]::ReadAllText("$root/tools/install.sh").Replace("`r`n", "`n")
        [IO.File]::WriteAllText("$stage/install.sh", $installer)
        $files = 'parmanu','hello.pr','compiler.pr','install.md','install.sh'
        $hashes = foreach ($file in $files) {
            (Get-FileHash -LiteralPath "$stage/$file").Hash + "  $file"
        }
        [IO.File]::WriteAllText("$stage/SHA256SUMS", ($hashes -join "`n") + "`n")
        & tar.exe -czf "$dist/$name.tar.gz" -C $stage @files SHA256SUMS
        if ($LASTEXITCODE) { throw "Failed to archive $name" }
        $digest = (Get-FileHash "$dist/$name.tar.gz").Hash
        [IO.File]::WriteAllText("$dist/$name.tar.gz.sha256", "$digest  $name.tar.gz`n")
        Write-Output "$dist/$name.tar.gz"
    }
} finally {
    Pop-Location
}
