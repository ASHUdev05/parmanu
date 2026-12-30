$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/..").Path
$driver = "$root/parmanu.ps1"
function Assert-LockRejected([string]$Manifest, [string]$Json, [string]$Diagnostic) {
    [IO.File]::WriteAllText("$PWD/parmanu.mod", $Manifest)
    [IO.File]::WriteAllText("$PWD/parmanu.sum", $Json)
    try {
        & $driver check .
        throw 'Inconsistent dependency metadata was accepted'
    } catch {
        if (!$_.Exception.Message.Contains($Diagnostic)) { throw }
    }
    if ([IO.File]::ReadAllText("$PWD/parmanu.mod") -cne $Manifest -or
        [IO.File]::ReadAllText("$PWD/parmanu.sum") -cne $Json) {
        throw 'Check rewrote dependency metadata'
    }
}

$fixture = "$root/target/modules-$([Guid]::NewGuid().ToString('N'))"
[void][IO.Directory]::CreateDirectory("$fixture/library")
[void][IO.Directory]::CreateDirectory("$fixture/app")
& $driver check "$root/examples/signals"
& $driver build "$root/examples/accounts" "$fixture/accounts.exe"
if ((& "$fixture/accounts.exe") -ne '42') { throw 'Imported interface dispatch failed' }
$readings = & $driver run "$root/examples/meters"
if (($readings -join ',') -cne '40,42') { throw 'Imported base dispatch failed' }
Write-Host 'Passed native module resolution through the wrapper'
& $driver check "$root/examples/answer"
& $driver build "$root/examples/answer" "$fixture/answer.exe"
if ((& "$fixture/answer.exe") -ne '42') { throw 'Native directory build failed' }
Push-Location "$fixture/library"
try {
    & $driver init github.com/example/math
    [IO.File]::WriteAllLines("$PWD/lib.pr",@('package math','pub fn twice(int n) -> int { n * 2 }'))
    git init --quiet
    git add lib.pr parmanu.mod
    git -c user.name=Test -c user.email=test@example.invalid -c commit.gpgSign=false commit --quiet -m fixture
    git tag v1
    if ($LASTEXITCODE) { throw 'Could not create Git fixture' }
} finally { Pop-Location }
Push-Location "$fixture/app"
try {
    & $driver init github.com/example/app
    & $driver get github.com/example/math@v1 "$fixture/library"
    [IO.File]::WriteAllLines("$PWD/main.pr",@('package main','import "std/io"','import "github.com/example/math"','fn main() { io.println(math.twice(21)) }'))
    & $driver build . "$fixture/app.exe"
    if ((& "$fixture/app.exe") -ne '42') { throw 'Unexpected result' }
    $manifest = [IO.File]::ReadAllText("$PWD/parmanu.mod")
    $json = [IO.File]::ReadAllText("$PWD/parmanu.sum")
    $pin = $json | ConvertFrom-Json
    Assert-LockRejected ($manifest.Replace(' v1',' v2')) $json 'Locked version mismatch'
    Assert-LockRejected $manifest '[]' 'Missing lock entry'
    Assert-LockRejected $manifest ($pin | ConvertTo-Json) 'Expected a JSON array'
    Assert-LockRejected $manifest (ConvertTo-Json -InputObject @($pin,$pin)) 'Duplicate lock entry'
    Assert-LockRejected ($manifest + "require github.com/example/math v1`n") $json 'Duplicate requirement'
    Assert-LockRejected ($manifest.Replace('require ', 'require ( ')) $json 'Expected require'
    Assert-LockRejected ($manifest.Replace('require ', '// require ')) $json 'Unexpected lock entry'
    Assert-LockRejected $manifest ($json.Replace($pin.commit,'short')) 'Invalid commit'
    Assert-LockRejected $manifest ($json.Replace($pin.digest,'short')) 'Invalid digest'
    $revision = '0' * 40
    Assert-LockRejected ($manifest.Replace(' v1'," $revision")) ($json.Replace('"v1"',"""$revision""")) 'Locked commit mismatch'
    $other = 'github.com/example/other'
    Assert-LockRejected ($manifest.Replace($pin.module,$other)) ($json.Replace($pin.module,$other)) 'Vendor module mismatch'
    [IO.File]::WriteAllText("$PWD/parmanu.mod", $manifest)
    [IO.File]::WriteAllText("$PWD/parmanu.sum", $json)
    & $driver check .
    Write-Host 'Passed offline lock validation and read-only rejection checks'
    $locked = Get-ChildItem vendor -Recurse -Filter lib.pr | Select-Object -First 1
    [IO.File]::AppendAllText($locked.FullName, '// changed')
    try { & $driver check .; throw 'Tampering was accepted' }
    catch { if ($_.Exception.Message -notmatch 'checksum mismatch') { throw } }
    Write-Host 'Passed local Git install, offline import and checksum rejection'
} finally { Pop-Location }
