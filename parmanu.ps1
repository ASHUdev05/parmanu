param(
    [ValidateSet('bootstrap','rebuild','check','build','run','test','init','get','doc','fmt')]
    [string]$Command = 'bootstrap',
    [string]$Source,
    [string]$OutputPath,
    [Alias('Target')][ValidateSet('windows-x64','linux-x64','linux-arm64')][string]$OutputTarget = 'windows-x64'
)

$ErrorActionPreference = 'Stop'
if ($OutputTarget -ne 'windows-x64' -and $Command -notin 'build','bootstrap') {
    throw 'Use -Target with build or bootstrap'
}
function Invoke-ParmanuProgram([string]$Program, [string]$Arguments = '') {
    $proc = [Diagnostics.Process]::new()
    $proc.StartInfo.FileName = $Program
    $proc.StartInfo.Arguments = $Arguments
    $proc.StartInfo.UseShellExecute = $false
    $proc.StartInfo.RedirectStandardOutput = $true
    $proc.StartInfo.StandardOutputEncoding = [Text.UTF8Encoding]::new($false,$true)
    try {
        [void]$proc.Start()
        $output = $proc.StandardOutput.ReadToEnd()
        $proc.WaitForExit()
        if ($proc.ExitCode) { throw "Program exited with status $($proc.ExitCode)" }
        return $output
    } finally { $proc.Dispose() }
}

function Invoke-ParmanuCompiler([string]$CompilerPath, [string]$SourcePath, [string]$Destination) {
    $proc = [Diagnostics.Process]::new()
    $proc.StartInfo.FileName = $CompilerPath
    $proc.StartInfo.UseShellExecute = $false
    $proc.StartInfo.RedirectStandardInput = $true
    $proc.StartInfo.RedirectStandardOutput = $true
    $proc.StartInfo.RedirectStandardError = $true
    $stream = [IO.MemoryStream]::new()
    $file = [IO.File]::OpenRead($SourcePath)
    try {
        [void]$proc.Start()
        $outputTask = $proc.StandardOutput.BaseStream.CopyToAsync($stream)
        $errors = $proc.StandardError.ReadToEndAsync()
        $file.CopyTo($proc.StandardInput.BaseStream)
        $proc.StandardInput.Close()
        $proc.WaitForExit()
        $outputTask.GetAwaiter().GetResult() | Out-Null
        if ($proc.ExitCode -ne 0) { throw "$SourcePath ($($proc.ExitCode)) $($errors.Result)" }
        if ($stream.Length -lt 1024) { throw 'Missing executable output' }
        if ($Destination) { [IO.File]::WriteAllBytes($Destination, $stream.ToArray()) }
    } finally {
        $stream.Dispose()
        $file.Dispose()
        $proc.Dispose()
    }
}

. "$PSScriptRoot/tools/packages.ps1"
. "$PSScriptRoot/tools/documentation.ps1"
if ($Command -eq 'doc') {
    if (!$Source -or $Source -eq '--check') {
        if ($Source) { $OutputPath = '--check' }
        $Source = '.'
    }
    New-ParmanuDocs (Resolve-Path -LiteralPath $Source).Path $OutputPath ($OutputPath -eq '--check')
    return
}
. "$PSScriptRoot/tools/dependencies.ps1"
$target = Join-Path $PSScriptRoot 'target'
[void][IO.Directory]::CreateDirectory($target)
$compiler = "$target/parmanu.exe"
$combined = "$target/compiler.pr"
$files = [IO.Directory]::GetFiles("$PSScriptRoot/native", '*.pr')
[Array]::Sort($files, [StringComparer]::Ordinal)
$code = [IO.File]::ReadAllText("$PSScriptRoot/native/lexer.pr")
foreach ($file in $files) {
    if ([IO.Path]::GetFileName($file) -ne 'lexer.pr') { $code += [IO.File]::ReadAllText($file) }
}
$changed = !(Test-Path $combined) -or [IO.File]::ReadAllText($combined) -cne $code
if ($changed) { [IO.File]::WriteAllText($combined, $code) }

function Build-Compiler {
    $seed = "$PSScriptRoot/bootstrap/windows-x64.exe"
    if ($Command -ne 'bootstrap' -and (Test-Path $compiler)) {
        $seed = $compiler
    } elseif ((Get-FileHash $seed).Hash -ne 'B7F7FAD8CD6D63062DD64AA38BC530BA557622E4953A6A484D225C2F154A5F47') {
        throw 'Bundled seed changed. Restore the verified seed or see docs/bootstrap.md for recovery.'
    }
    Invoke-ParmanuCompiler $seed $combined "$target/first.exe"
    Invoke-ParmanuCompiler "$target/first.exe" $combined "$target/second.exe"
    Invoke-ParmanuCompiler "$target/second.exe" $combined "$target/third.exe"
    $digest = (Get-FileHash "$target/second.exe").Hash
    if ($digest -ne (Get-FileHash "$target/third.exe").Hash) { throw 'Compiler failed to converge' }
    Copy-Item -LiteralPath "$target/second.exe" -Destination $compiler -Force
    [IO.File]::WriteAllText("$target/built.sha256", (Get-FileHash $combined).Hash)
    Write-Host "Native fixed point $digest"
}

function Test-Native {
    & $compiler build "$PSScriptRoot/examples/shop" -o "$target/shop.exe"
    if ($LASTEXITCODE) { throw 'Could not build directory package' }
    if ((Invoke-ParmanuProgram "$target/shop.exe").Trim() -ne '42') { throw 'Package test failed' }
    Write-Host 'Passed directory packages'
    foreach ($expected in Get-ChildItem "$PSScriptRoot/tests/*.txt") {
        $name = $expected.BaseName
        $program = "$target/test-$name.exe"
        Invoke-ParmanuCompiler $compiler "$PSScriptRoot/examples/$name.pr" $program
        $actual = Invoke-ParmanuProgram $program
        if ($actual.TrimEnd([char]10) -cne [IO.File]::ReadAllText($expected.FullName).Replace("`r`n","`n").TrimEnd([char]10)) {
            throw "Unexpected output from $name - $actual"
        }
        Write-Host "Passed $name"
    }
    foreach ($case in Get-ChildItem "$PSScriptRoot/tests/fail/*.pr","$PSScriptRoot/tests/type-error.pr") {
        try {
            Invoke-ParmanuCompiler $compiler $case.FullName ''
            throw "Unexpected success for $case"
        } catch {
            if ($_.Exception.Message -notmatch 'error at byte [0-9]+:') { throw }
        }
        Write-Host "Rejected $($case.Name)"
    }
}

if ($Command -in @('bootstrap','rebuild','test') -or !(Test-Path $compiler) -or
    !(Test-Path "$target/built.sha256") -or (Get-Content "$target/built.sha256") -ne (Get-FileHash $combined).Hash) {
    Build-Compiler
}
if ($Command -eq 'test' -and !$Source) { Test-Native; return }
if ($Command -eq 'get') {
    Add-ParmanuDependency $PWD.Path $Source $OutputPath $compiler
    return
}
if ($Command -eq 'init') {
    if (!$Source -or $OutputPath) { throw 'Expected init MODULE' }
    & $compiler init $Source
    if ($LASTEXITCODE) { throw 'Could not initialize parmanu.mod' }
    return
}
if ($Command -eq 'fmt') {
    if (!$Source -or $Source -eq '--check') {
        if ($Source) { $OutputPath = '--check' }
        $Source = '.'
    }
    if ($OutputPath -and $OutputPath -ne '--check') { throw 'Expected fmt [path] [--check]' }
    $item = Get-Item -LiteralPath $Source -Force
    if (!$item.PSIsContainer -and $item.Extension -cne '.pr') { throw "Expected a .pr source file at $item" }
    $mode = if ($OutputPath) { '--check' } else { '-w' }
    & $compiler fmt $item.FullName $mode
    if ($LASTEXITCODE) { throw "Could not format $Source" }
    return
}
if ($Command -in @('bootstrap','rebuild')) {
    if ($OutputTarget -ne 'windows-x64') {
        $dir = "$target/$OutputTarget"
        [void][IO.Directory]::CreateDirectory($dir)
        $temp = "$dir/$([guid]::NewGuid())"
        & $compiler build $combined -o $temp --target $OutputTarget
        if ($LASTEXITCODE) { throw "Failed to build $OutputTarget compiler" }
        Move-Item -LiteralPath $temp -Destination "$dir/parmanu" -Force
        Copy-Item -LiteralPath $combined -Destination "$dir/compiler.pr" -Force
    }
    return
}
if (!$Source) { throw 'Provide a .pr source file' }
$file = (Resolve-Path -LiteralPath $Source).Path
if ((Test-Path -LiteralPath $file -PathType Container) -and (Test-Path -LiteralPath (Join-Path $file 'parmanu.mod'))) {
    $file = Resolve-ParmanuModuleSource $file "$target/module.pr" $compiler
}
if ($Command -eq 'test') {
    & $compiler test $file -o "$target/unit-tests.exe"
    if ($LASTEXITCODE) { throw 'Could not compile tests' }
    [Console]::Write((Invoke-ParmanuProgram "$target/unit-tests.exe"))
    return
}
if ($Command -eq 'check') {
    & $compiler check $file
    if ($LASTEXITCODE) { throw "Could not check $file" }
    return
}
if ($Command -eq 'run' -and !$OutputPath) {
    & $compiler run $file
    if ($LASTEXITCODE) { throw "Program exited with status $LASTEXITCODE" }
    return
}
if ($OutputTarget -ne 'windows-x64') {
    if (!$OutputPath) { throw 'Provide an output path for the cross-compiled program' }
    & $compiler build $file -o $OutputPath --target $OutputTarget
    if ($LASTEXITCODE) { throw "Failed to build $OutputTarget program" }
    return
}
if (!$OutputPath) { $OutputPath = "$target/program-$([IO.Path]::GetFileNameWithoutExtension($file)).exe" }
$destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)
if ([IO.Path]::GetExtension($destination) -ne '.exe') { throw 'Expected an .exe output path' }
& $compiler build $file -o $destination
if ($LASTEXITCODE) { throw "Could not build $file" }
if ($Command -eq 'run') {
    [Console]::Write((Invoke-ParmanuProgram $destination))
}
