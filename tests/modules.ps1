$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/..").Path
$driver = "$root/parmanu.ps1"
function Assert-CheckRejected([string]$Diagnostic) {
    $result = Start-Process -FilePath "$root/target/parmanu.exe" -ArgumentList 'check .' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
    $message = [IO.File]::ReadAllText("$fixture/error.txt")
    if (!$result.ExitCode -or !$message.Contains($Diagnostic)) { throw "Expected $Diagnostic, received $message" }
}

function Assert-LockRejected([string]$Manifest, [string]$Json, [string]$Diagnostic) {
    [IO.File]::WriteAllText("$PWD/parmanu.mod", $Manifest)
    [IO.File]::WriteAllText("$PWD/parmanu.sum", $Json)
    Assert-CheckRejected $Diagnostic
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
    [IO.File]::WriteAllLines("$PWD/lib.pr",@('package math','import "std/io"','fn double(int n) -> int { n * 2 }','pub fn twice(int n) -> int { double(n) }','fn log(int n) { io.println(n) }','pub fn trace(int n) { log(n) }'))
    git init --quiet
    git add lib.pr parmanu.mod
    git -c user.name=Test -c user.email=test@example.invalid -c commit.gpgSign=false commit --quiet -m fixture
    git -c user.name=Test -c user.email=test@example.invalid -c tag.gpgSign=false tag -a v1 -m release
    if ($LASTEXITCODE) { throw 'Could not create Git fixture' }
} finally { Pop-Location }
Push-Location "$fixture/app"
try {
    & $driver init github.com/example/app
    & $driver get github.com/example/math@v1 "$fixture/library"
    $imports = @('package main','import "std/io"','import "github.com/example/math"')
    [IO.File]::WriteAllLines("$PWD/main.pr", $imports + @('fn work() { math.trace(21) }','fn main() { spawn work() }'))
    Assert-CheckRejected 'operation unavailable in a scoped worker'
    [IO.File]::WriteAllLines("$PWD/main.pr", $imports + @('fn double(int n) -> int { io.println(n) n }','fn work(inout int result) { result = math.twice(21) }','fn main() { int result = 0 scope { spawn work(&result) } io.println(result) }'))
    if ((& $driver run .) -ne '42') { throw 'Imported worker helper failed' }
    [IO.File]::WriteAllLines("$PWD/main.pr",@('package main','import "std/io"','import "github.com/example/math"','fn main() { io.println(math.twice(21)) }'))
    & $driver build . "$fixture/app.exe"
    if ((& "$fixture/app.exe") -ne '42') { throw 'Unexpected result' }
    $manifest = [IO.File]::ReadAllText("$PWD/parmanu.mod")
    $json = [IO.File]::ReadAllText("$PWD/parmanu.sum")
    $pin = $json | ConvertFrom-Json
    if ($pin.commit -cne (git -C "$fixture/library" rev-parse HEAD)) { throw 'Annotated tag was not peeled' }
    & "$root/target/parmanu.exe" get github.com/example/math@v1 "$fixture/library"
    if ($LASTEXITCODE) { throw 'Cannot reuse installed dependency' }
    foreach ($bad in 'math@unknown','wrong@v1') {
        $failed = Start-Process -FilePath "$root/target/parmanu.exe" -ArgumentList "get github.com/example/$bad ../library" -RedirectStandardError "$fixture/get-error.txt" -WindowStyle Hidden -Wait -PassThru
        if (!$failed.ExitCode) { throw "Accepted $bad" }
    }
    if ((Get-ChildItem -Force vendor -Filter '.get-*') -or
        [IO.File]::ReadAllText("$PWD/parmanu.mod") -cne $manifest -or
        [IO.File]::ReadAllText("$PWD/parmanu.sum") -cne $json) { throw 'Installation left unexpected changes' }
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
    Assert-CheckRejected 'checksum mismatch'
    Write-Host 'Passed local Git install, offline import and checksum rejection'
} finally { Pop-Location }
