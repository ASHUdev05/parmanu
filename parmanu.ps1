param(
    [ValidateSet('bootstrap','rebuild','check','build','run','test','init','get','doc','fmt')]
    [string]$Command = 'bootstrap',
    [string]$Source,
    [string]$OutputPath,
    [switch]$FromRust
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/native/driver.ps1"
. "$PSScriptRoot/tools/packages.ps1"
. "$PSScriptRoot/tools/documentation.ps1"
. "$PSScriptRoot/tools/format.ps1"
if ($Command -eq 'doc') {
    if (!$Source -or $Source -eq '--check') {
        if ($Source) { $OutputPath = '--check' }
        $Source = '.'
    }
    New-ParmanuDocs (Resolve-Path -LiteralPath $Source).Path $OutputPath ($OutputPath -eq '--check')
    return
}
. "$PSScriptRoot/tools/dependencies.ps1"
if ($Command -eq 'init') { Initialize-ParmanuProject $PWD.Path $Source; return }
if ($Command -eq 'get') { Add-ParmanuDependency $PWD.Path $Source $OutputPath; return }
$target = Join-Path $PSScriptRoot 'target'
[void][IO.Directory]::CreateDirectory($target)
$compiler = "$target/parmanu.exe"
$combined = "$target/compiler.pr"
$files = 'lexer','unicode','xid','image','runtime','symbols','types','returns','enums','arguments','constructors','objects','errors','storage','arrays','loans','iteration','lists','maps','control','constants','query','testing','floats','expressions','statements'
$parts = foreach ($name in $files) { [IO.File]::ReadAllText("$PSScriptRoot/native/$name.pr") }
$code = $parts -join "`n"
$changed = !(Test-Path $combined) -or [IO.File]::ReadAllText($combined) -cne $code
if ($changed) { [IO.File]::WriteAllText($combined, $code) }

function Build-Compiler {
    $seed = "$PSScriptRoot/bootstrap/windows-x64.exe"
    if ($FromRust) {
        & "$PSScriptRoot/bootstrap/seed.ps1" bootstrap
        $seed = "$target/cross.exe"
        & "$PSScriptRoot/bootstrap/seed.ps1" build $combined $seed
    } elseif ($Command -ne 'bootstrap' -and (Test-Path $compiler)) {
        $seed = $compiler
    } elseif ((Get-FileHash $seed).Hash -ne 'B7F7FAD8CD6D63062DD64AA38BC530BA557622E4953A6A484D225C2F154A5F47') {
        throw 'Bundled seed changed. Use bootstrap -FromRust to regenerate from source.'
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
    Join-ParmanuModule "$PSScriptRoot/examples/shop" "$target/shop.pr"
    Invoke-ParmanuCompiler $compiler "$target/shop.pr" "$target/shop.exe"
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

if ($Command -in @('bootstrap','rebuild','test') -or $FromRust -or !(Test-Path $compiler) -or
    !(Test-Path "$target/built.sha256") -or (Get-Content "$target/built.sha256") -ne (Get-FileHash $combined).Hash) {
    Build-Compiler
}
if ($Command -eq 'test' -and !$Source) { Test-Native; return }
if ($Command -eq 'fmt') {
    if (!$Source -or $Source -eq '--check') {
        if ($Source) { $OutputPath = '--check' }
        $Source = '.'
    }
    if ($OutputPath -and $OutputPath -ne '--check') { throw 'Expected fmt [path] [--check]' }
    Format-Parmanu (Resolve-Path -LiteralPath $Source).Path ($OutputPath -eq '--check')
    return
}
if ($Command -in @('bootstrap','rebuild')) { return }
if (!$Source) { throw 'Provide a .pr source file' }
$file = (Resolve-Path -LiteralPath $Source).Path
if (Test-Path -LiteralPath $file -PathType Container) {
    Join-ParmanuModule $file "$target/module.pr"
    $file = "$target/module.pr"
}
if ($Command -eq 'test') {
    & $compiler test $file -o "$target/unit-tests.exe"
    if ($LASTEXITCODE) { throw 'Could not compile tests' }
    [Console]::Write((Invoke-ParmanuProgram "$target/unit-tests.exe"))
    return
}
if ($Command -eq 'check') { Invoke-ParmanuCompiler $compiler $file ''; return }
if (!$OutputPath) { $OutputPath = "$target/program-$([IO.Path]::GetFileNameWithoutExtension($file)).exe" }
$destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)
if ([IO.Path]::GetExtension($destination) -ne '.exe') { throw 'Expected an .exe output path' }
Invoke-ParmanuCompiler $compiler $file $destination
if ($Command -eq 'run') {
    [Console]::Write((Invoke-ParmanuProgram $destination))
}
