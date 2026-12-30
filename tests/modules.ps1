$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/..").Path
$driver = "$root/parmanu.ps1"
$fixture = "$root/target/modules-$([Guid]::NewGuid().ToString('N'))"
[void][IO.Directory]::CreateDirectory("$fixture/library")
[void][IO.Directory]::CreateDirectory("$fixture/app")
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
    $locked = Get-ChildItem vendor -Recurse -Filter lib.pr | Select-Object -First 1
    [IO.File]::AppendAllText($locked.FullName, '// changed')
    try { & $driver check .; throw 'Tampering was accepted' }
    catch { if ($_.Exception.Message -notmatch 'checksum mismatch') { throw } }
    Write-Host 'Passed local Git install, offline import and checksum rejection'
} finally { Pop-Location }
