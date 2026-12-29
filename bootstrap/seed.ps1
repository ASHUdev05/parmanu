param(
    [ValidateSet("bootstrap", "rebuild", "build", "run", "check", "test")]
    [string] $Command = "bootstrap",
    [string] $Source,
    [string] $OutputPath
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$utf8 = [Text.UTF8Encoding]::new($false)
$target = Join-Path $root "target"
$compiler = Join-Path $root "bootstrap/compiler.pr"
$runtime = Join-Path $root "bootstrap/runtime.rs"
$stage = Join-Path $target "stage2.exe"
$previousPath = $env:Path
$previousRust = $env:RUSTUP_HOME
$previousCargo = $env:CARGO_HOME

function Assert-ExitCode([string] $Step) {
    if ($LASTEXITCODE -ne 0) { throw "$Step failed with status $LASTEXITCODE" }
}

# Redirect byte streams directly to avoid PowerShell transcoding source literals.
function Invoke-Frontend([string] $Exe, [string] $File, [string] $Destination) {
    $process = [Diagnostics.Process]::new()
    $process.StartInfo.FileName = $Exe
    $process.StartInfo.UseShellExecute = $false
    $process.StartInfo.RedirectStandardInput = $true
    $process.StartInfo.RedirectStandardOutput = $true
    $process.StartInfo.StandardOutputEncoding = $utf8
    $process.StartInfo.RedirectStandardError = $true
    $inputFile = [IO.File]::OpenRead($File)
    try {
        [void] $process.Start()
        $result = $process.StandardOutput.ReadToEndAsync()
        $errors = $process.StandardError.ReadToEndAsync()
        $inputFile.CopyTo($process.StandardInput.BaseStream)
        $process.StandardInput.Close()
        $process.WaitForExit()
        if ($process.ExitCode -ne 0) { throw "Rejected $File - $($errors.GetAwaiter().GetResult())" }
        [IO.File]::WriteAllText($Destination, $result.GetAwaiter().GetResult(), $utf8)
    } finally {
        $inputFile.Dispose()
        $process.Dispose()
    }
}

function Build-Native([string] $RustFile, [string] $Binary, [switch] $CheckOnly) {
    $options = @("--edition=2021", "--crate-name", "parmanu_program", "-C", "overflow-checks=yes")
    if ($CheckOnly) { $options += "--emit=metadata" }
    $unit = [IO.File]::ReadAllText($RustFile) + [Environment]::NewLine + [IO.File]::ReadAllText($runtime)
    $unitFile = "$RustFile.unit.rs"
    [IO.File]::WriteAllText($unitFile, $unit, $utf8)
    & rustc @options $unitFile -o $Binary
    Assert-ExitCode "Native backend"
}

function Build-Bootstrap {
    & cargo build --locked --bin parmanu-seed --target-dir $target --manifest-path "$root/Cargo.toml"
    Assert-ExitCode "Seed build"
    $code = & "$target/debug/parmanu-seed.exe" $compiler
    Assert-ExitCode "Seed translation"
    [IO.File]::WriteAllLines("$target/stage1.rs", [string[]]$code, $utf8)
    Build-Native "$target/stage1.rs" "$target/stage1.exe"
    Invoke-Frontend "$target/stage1.exe" $compiler "$target/stage2.rs"
    Build-Native "$target/stage2.rs" $stage
    Invoke-Frontend $stage $compiler "$target/stage3.rs"
    if ((Get-FileHash "$target/stage2.rs").Hash -ne (Get-FileHash "$target/stage3.rs").Hash) {
        throw "Bootstrap output changed between generations"
    }
    Write-Host "Bootstrap passed. Stage 2 and 3 emitted identical Rust."
}

function Build-SelfHosted {
    if (!(Test-Path $stage)) { throw "Run bootstrap once before rebuilding" }
    Invoke-Frontend $stage $compiler "$target/rebuilt.rs"
    Build-Native "$target/rebuilt.rs" "$target/rebuilt.exe"
    Invoke-Frontend "$target/rebuilt.exe" $compiler "$target/verified.rs"
    if ((Get-FileHash "$target/rebuilt.rs").Hash -ne (Get-FileHash "$target/verified.rs").Hash) {
        throw "Rebuilt compiler did not reproduce its own translation"
    }
    Copy-Item -LiteralPath "$target/rebuilt.exe" -Destination $stage -Force
    Write-Host "Rebuilt compiler from Parmanu without the Rust seed."
}

function Test-Programs {
    foreach ($name in @("hello", "control")) {
        Invoke-Frontend $stage "$root/examples/$name.pr" "$target/$name.rs"
        Build-Native "$target/$name.rs" "$target/$name.exe"
        $actual = & "$target/$name.exe"
        Assert-ExitCode $name
        $expected = Get-Content "$root/tests/$name.txt"
        if (($actual -join "`n") -cne ($expected -join "`n")) {
            throw "Unexpected output from $name - $actual"
        }
        Write-Host "Passed $name"
    }
    foreach ($case in Get-ChildItem "$root/tests/fail/*.pr") {
        try {
            Invoke-Frontend $stage $case.FullName "$target/rejected.rs"
            throw "Unexpected success for $case"
        } catch {
            if ($_.Exception.Message -notmatch "error at byte [0-9]+:") { throw }
        }
        Write-Host "Rejected $($case.Name)"
    }
    Invoke-Frontend $stage "$root/tests/type-error.pr" "$target/type_error.rs"
    $diagnostics = "$target/type_error.log"
    $process = Start-Process rustc -ArgumentList @("--edition=2021", "--emit=metadata",
        "type_error.rs", "-o", "type_error.rmeta") -WorkingDirectory $target -WindowStyle Hidden -Wait -PassThru -RedirectStandardError $diagnostics
    if ($process.ExitCode -eq 0 -or !(Select-String -Path $diagnostics -Pattern "E0308" -Quiet)) {
        throw "Backend did not report the expected type mismatch"
    }
    Write-Host "Rejected type-error.pr"
}

try {
    if (Test-Path "$root/.cargo-home/bin/rustc.exe") {
        $env:RUSTUP_HOME = "$root/.rustup"
        $env:CARGO_HOME = "$root/.cargo-home"
        $env:Path = "$env:CARGO_HOME/bin;$previousPath"
    }
    if ($Command -eq "rebuild") { Build-SelfHosted; return }
    if ($Command -in @("bootstrap", "test") -or !(Test-Path $stage)) {
        Build-Bootstrap
    } elseif ((Get-Item $compiler).LastWriteTimeUtc -gt (Get-Item $stage).LastWriteTimeUtc -or
        (Get-Item $runtime).LastWriteTimeUtc -gt (Get-Item $stage).LastWriteTimeUtc) {
        Build-SelfHosted
    }
    if ($Command -eq "test") { Build-SelfHosted; Test-Programs }
    elseif ($Command -ne "bootstrap") {
        if (!$Source) { throw "Expected a .pr source path" }
        $file = (Resolve-Path -LiteralPath $Source).Path
        $name = [IO.Path]::GetFileNameWithoutExtension($file)
        $rustFile = "$target/program-$name.rs"
        Invoke-Frontend $stage $file $rustFile
        if ($Command -eq "check") {
            Build-Native $rustFile "$target/program-$name.rmeta" -CheckOnly
        } else {
            if (!$OutputPath) { $OutputPath = "$target/program-$name.exe" }
            Build-Native $rustFile $OutputPath
            if ($Command -eq "run") {
                & (Resolve-Path -LiteralPath $OutputPath).Path
                Assert-ExitCode "Program"
            }
        }
    }
} finally {
    $env:Path = $previousPath
    $env:RUSTUP_HOME = $previousRust
    $env:CARGO_HOME = $previousCargo
}
