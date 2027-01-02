# The compiler child processes see no developer tools on PATH.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/..").Path
$dir = "$root/target/isolated build"
[void][IO.Directory]::CreateDirectory($dir)
$previousPath = $env:Path
$env:Path = "$env:SystemRoot/System32"
Copy-Item -LiteralPath "$root/target/parmanu.exe","$root/target/compiler.pr" -Destination $dir -Force
Push-Location $dir
try {
    $doc = "$dir/reference $([guid]::NewGuid()).html"
    & .\parmanu.exe doc "$root/examples/shop" --check
    if ($LASTEXITCODE) { throw 'Directory documentation check failed' }
    $sample = "$root/tests/doc-example.pr"
    & .\parmanu.exe doc $sample --check
    if ($LASTEXITCODE) { throw 'Generic documentation check failed' }
    & .\parmanu.exe doc $sample $doc
    if ($LASTEXITCODE) { throw 'HTML generation failed' }
    $html = [IO.File]::ReadAllText($doc)
    if (!$html.Contains('&lt;script&gt; &amp;') -or !$html.Contains('Deprecated') -or $html.Contains('ignored')) {
        throw 'Documentation escaping or filtering failed'
    }
    & .\parmanu.exe doc $sample $doc 2>$null
    if (!$LASTEXITCODE) { throw 'Documentation overwrote an existing file' }
    $invalid = "$doc.pr"
    $original = [IO.File]::ReadAllText($sample)
    foreach ($tag in '@param 値','@return','@param <T>','@throws Negative') {
        [IO.File]::WriteAllText($invalid,$original.Replace($tag,'@missing'))
        $message = & .\parmanu.exe doc $invalid --check 2>&1
        if (!$LASTEXITCODE -or ($message -join ' ') -notmatch '(identity|nonnegative) (missing|expected)') {
            throw "Missing diagnostic for $tag - $message"
        }
    }
    [IO.File]::WriteAllText($invalid,$original.Replace('@deprecated','@param 値'))
    $message = & .\parmanu.exe doc $invalid --check 2>&1
    if (!$LASTEXITCODE -or ($message -join ' ') -notmatch 'identity expected one @param') {
        throw "Duplicate parameter tag accepted - $message"
    }
    & .\parmanu.exe build compiler.pr -o 'second copy.exe'
    if ($LASTEXITCODE -or (Get-FileHash 'second copy.exe').Hash -ne (Get-FileHash parmanu.exe).Hash) {
        throw 'Standalone bootstrap mismatch'
    }
    foreach ($platform in 'windows-x64','linux-x64','linux-arm64') {
        $imports = "$dir/$platform-$([guid]::NewGuid()).obj"
        & .\parmanu.exe build "$root/examples/ffi/imports.pr" -o $imports --target "$platform-obj"
        if ($LASTEXITCODE) { throw "Could not emit external calls for $platform" }
        $mixed = "$dir/$platform-$([guid]::NewGuid()).obj"
        & .\parmanu.exe build "$root/examples/ffi/mixed.pr" -o $mixed --target "$platform-obj"
        if ($LASTEXITCODE) { throw "Could not emit mixed C calls for $platform" }
        $stackObject = "$dir/$platform-$([guid]::NewGuid()).obj"
        & .\parmanu.exe build "$root/examples/ffi/stack.pr" -o $stackObject --target "$platform-obj"
        if ($LASTEXITCODE) { throw "Could not emit stack arguments for $platform" }
        $loans = "$dir/$platform-$([guid]::NewGuid()).obj"
        & .\parmanu.exe build "$root/examples/ffi/loans.pr" -o $loans --target "$platform-obj"
        if ($LASTEXITCODE) { throw "Could not emit scalar C loans for $platform" }
        $buffers = "$dir/$platform-$([guid]::NewGuid()).obj"
        & .\parmanu.exe build "$root/examples/ffi/buffers.pr" -o $buffers --target "$platform-obj"
        if ($LASTEXITCODE) { throw "Could not emit C buffers for $platform" }
        $slices = "$dir/$platform-$([guid]::NewGuid()).obj"
        & .\parmanu.exe build "$root/examples/ffi/slices.pr" -o $slices --target "$platform-obj"
        if ($LASTEXITCODE) { throw "Could not emit dynamic C buffers for $platform" }
        $records = "$dir/$platform-$([guid]::NewGuid()).obj"
        & .\parmanu.exe build "$root/examples/ffi/records.pr" -o $records --target "$platform-obj"
        if ($LASTEXITCODE) { throw "Could not emit C struct loans for $platform" }
        $values = "$dir/$platform-$([guid]::NewGuid()).obj"
        & .\parmanu.exe build "$root/examples/ffi/values.pr" -o $values --target "$platform-obj"
        if ($LASTEXITCODE) { throw "Could not emit C struct values for $platform" }
        $results = "$dir/$platform-$([guid]::NewGuid()).obj"
        & .\parmanu.exe build "$root/examples/ffi/results.pr" -o $results --target "$platform-obj"
        if ($LASTEXITCODE) { throw "Could not emit C struct results for $platform" }
        $object = "$dir/$platform-$([guid]::NewGuid()).obj"
        & .\parmanu.exe build "$root/examples/ffi/math.pr" -o $object --target "$platform-obj"
        if ($LASTEXITCODE) { throw "Could not emit object for $platform" }
        $bytes = [IO.File]::ReadAllBytes($object)
        if ($platform -eq 'windows-x64') {
            if ([BitConverter]::ToUInt16($bytes,0) -ne 0x8664) { throw 'Expected AMD64 COFF' }
        } elseif ([BitConverter]::ToUInt16($bytes,16) -ne 1) {
            throw 'Expected ELF relocatable object'
        }
        $out = "$dir/$platform-$([guid]::NewGuid()).exe"
        & .\parmanu.exe build compiler.pr -o $out --target $platform
        if ($LASTEXITCODE) { throw "Could not emit $platform" }
        $image = [IO.File]::ReadAllBytes($out)
        if ($platform -eq 'windows-x64') {
            if ((Get-FileHash $out).Hash -ne (Get-FileHash parmanu.exe).Hash) { throw 'Explicit host mismatch' }
        } else {
            $machine = if ($platform -eq 'linux-arm64') { 183 } else { 62 }
            if ([BitConverter]::ToUInt32($image,0) -ne 0x464C457F -or [BitConverter]::ToUInt16($image,18) -ne $machine) {
                throw "Unexpected ELF target $platform"
            }
        }
    }
    $invalid = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'build compiler.pr -o invalid.exe --target linux-unknown' -RedirectStandardError "$dir/rejected.txt" -WindowStyle Hidden -Wait -PassThru
    if ($invalid.ExitCode -ne 1 -or (Test-Path invalid.exe) -or (Get-Content rejected.txt -Raw) -notmatch 'expected windows-x64') {
        throw 'Invalid target should fail before writing output'
    }
    $unicode = Get-ChildItem "$root/examples/*.pr" | Where-Object { $_.BaseName -match '[^\x00-\x7F]' } | Select-Object -First 1
    $exe = "$dir/$($unicode.BaseName) demo.exe"
    & '.\second copy.exe' build $unicode.FullName -o $exe
    if ($LASTEXITCODE) { throw 'Unicode path failed' }
    & .\parmanu.exe check $unicode.FullName
    if ($LASTEXITCODE) { throw 'Standalone check failed' }
    $prefix = [Text.Encoding]::UTF8.GetBytes("package main`n// invalid ")
    foreach ($bytes in @('C0 AF','ED A0 80','F4 90 80 80','E2 82','80')) {
        $bad = [byte[]]($bytes.Split(' ') | ForEach-Object { [Convert]::ToByte($_,16) })
        [IO.File]::WriteAllBytes("$dir/invalid.pr", [byte[]]($prefix + $bad))
        $proc = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'check invalid.pr' -RedirectStandardError "$dir/rejected.txt" -WindowStyle Hidden -Wait -PassThru
        if ($proc.ExitCode -ne 1 -or [IO.File]::ReadAllText("$dir/rejected.txt") -notmatch 'invalid (UTF-8|Unicode)') {
            throw "Failed UTF-8 case $bytes"
        }
    }
    foreach ($test in Get-ChildItem "$root/tests/trap/*.pr") {
        & .\parmanu.exe build $test.FullName -o trap.exe
        if ($LASTEXITCODE) { throw "Could not compile $test" }
        $proc = Start-Process -FilePath "$dir/trap.exe" -WindowStyle Hidden -RedirectStandardError "$dir/trap.txt" -Wait -PassThru
        $expected = if ($test.BaseName -eq 'assert') { 'assertion failed' } else { 'runtime error' }
        if ($proc.ExitCode -ne 1 -or [IO.File]::ReadAllText("$dir/trap.txt") -notmatch $expected) { throw "Expected a controlled failure for $test" }
    }
    Write-Host 'Standalone, Unicode paths, malformed UTF-8 and runtime traps passed'
    $fixture = Join-Path $dir ([guid]::NewGuid().ToString())
    [void][IO.Directory]::CreateDirectory($fixture)
    Push-Location $fixture
    try {
        $project = [IO.Directory]::CreateDirectory("$fixture/project").FullName
        Push-Location $project
        try {
            foreach ($name in '../bad','a//b','a..b','"bad name"','org/vendor/lib','bad@tag') {
                $bad = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList "init $name" -RedirectStandardError "$project/error.txt" -WindowStyle Hidden -Wait -PassThru
                if (!$bad.ExitCode -or (Test-Path parmanu.mod)) { throw "Accepted module $name" }
            }
            & "$dir/parmanu.exe" init github.com/example/संगणना
            if ($LASTEXITCODE) { throw 'Native init failed' }
            $duplicate = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'init example.org/other' -RedirectStandardError "$project/error.txt" -WindowStyle Hidden -Wait -PassThru
            if (!$duplicate.ExitCode -or [IO.File]::ReadAllText("$project/parmanu.mod") -cne "module github.com/example/संगणना`n`nparmanu 0.1.0`n") {
                throw 'Unexpected or overwritten manifest'
            }
            [void][IO.Directory]::CreateDirectory("$project/lib")
            [IO.File]::WriteAllText("$project/lib/value.pr", "package lib`npub fn answer() -> int { 42 }")
            [IO.File]::WriteAllText("$project/main.pr", 'package main
import "github.com/example/संगणना/lib"
fn main() { assert(lib.answer() == 42) }')
            & "$dir/parmanu.exe" check .
            if ($LASTEXITCODE) { throw 'New module import failed' }
            $empty = & "$dir/parmanu.exe" verify-lock .
            if ($LASTEXITCODE -or $empty -cne '[]') { throw 'Empty dependency set failed' }
        } finally { Pop-Location }
        $snapshot = [IO.Directory]::CreateDirectory("$fixture/snapshot").FullName
        $hash = & "$dir/parmanu.exe" digest $snapshot
        if ($LASTEXITCODE -or $hash -cne 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855') {
            throw 'Unexpected empty snapshot digest'
        }
        [void][IO.Directory]::CreateDirectory("$snapshot/sub")
        foreach ($n in 0,55,56,63,64,65,119,120,128) {
            [IO.File]::WriteAllBytes("$snapshot/sub/$n", [byte[]]::new($n))
        }
        foreach ($name in '𐐀','豈','.hidden') { [IO.File]::WriteAllText("$snapshot/$name", 'abc') }
        [IO.File]::WriteAllBytes("$snapshot/bin", [byte[]](0,255,128,13,10))
        $hash = & "$dir/parmanu.exe" digest $snapshot
        if ($LASTEXITCODE -or $hash -cne 'E3E1A589973BAA16ACD42413DDF78496C1FCEE0513C49FE9CB89F2A0AE4A83B4') {
            throw 'Vendor digest differs from the original Windows lock format'
        }
        Copy-Item -LiteralPath "$root/tests/locks" -Destination "$fixture/locks" -Recurse
        $lockPath = "$fixture/locks/parmanu.sum"
        $json = [IO.File]::ReadAllText($lockPath)
        $checked = & "$dir/parmanu.exe" verify-lock locks
        if ($LASTEXITCODE -or ($checked -join "`n") -cne $json.TrimEnd()) { throw 'Unexpected verified lock output' }
        $cases = @{
            'Locked version mismatch (line 10, column 16)' = $json.Replace('v1.2.3-beta','other')
            'unknown or duplicate lock field (line 5, column 15)' = $json.Replace('"digest"','"module"')
            'trailing lock data' = $json + 'x'
            'Missing lock entry' = '[]'
        }
        foreach ($message in $cases.Keys) {
            [IO.File]::WriteAllText($lockPath, $cases[$message])
            $bad = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'verify-lock locks' -RedirectStandardOutput "$fixture/verified.txt" -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
            $errorText = [IO.File]::ReadAllText("$fixture/error.txt")
            if (!$bad.ExitCode -or !$errorText.Contains('parmanu.sum: error at byte') -or !$errorText.Contains($message) -or (Get-Item "$fixture/verified.txt").Length) {
                throw "Invalid lock diagnostic for $message"
            }
        }
        [void][IO.Directory]::CreateDirectory("$fixture/locks/vendor")
        Copy-Item -LiteralPath "$root/tests/external/main.pr" -Destination "$fixture/locks"
        $net = "$fixture/locks/vendor/$('a' * 40)"
        $math = "$fixture/locks/vendor/$('b' * 40)"
        Copy-Item -LiteralPath "$root/tests/external/net" -Destination $net -Recurse
        Copy-Item -LiteralPath "$root/tests/external/math" -Destination $math -Recurse
        $netHash = & "$dir/parmanu.exe" digest $net
        $mathHash = & "$dir/parmanu.exe" digest $math
        [IO.File]::WriteAllText($lockPath, $json.Replace(('F' * 64), $netHash).Replace(('1' * 64), $mathHash))
        $answer = & "$dir/parmanu.exe" run locks
        if ($LASTEXITCODE -or $answer -ne '42') { throw 'External transitive import failed' }
        [IO.File]::AppendAllText("$math/basic/math.pr", '// changed')
        $invalid = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'check locks' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
        if (!$invalid.ExitCode -or [IO.File]::ReadAllText("$fixture/error.txt") -notmatch 'Vendor checksum mismatch') {
            throw 'Accepted modified transitive dependency'
        }
        $source = "fn main() {`n  let x=1`n}`n"
        [IO.File]::WriteAllText("$fixture/input.pr", $source)
        $stdout = & "$dir/parmanu.exe" fmt input.pr -o '新 copy.pr'
        if ($LASTEXITCODE -or $stdout) { throw 'Formatter output command failed' }
        [IO.File]::WriteAllText("$fixture/expected.pr", "fn main() {`n`tlet x = 1`n}`n")
        if ((Get-FileHash '新 copy.pr').Hash -ne (Get-FileHash expected.pr).Hash) { throw 'Unexpected formatter bytes' }
        $filter = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'fmt - -o stdin.pr' -RedirectStandardInput "$fixture/input.pr" -WindowStyle Hidden -Wait -PassThru
        if ($filter.ExitCode -or (Get-FileHash stdin.pr).Hash -ne (Get-FileHash expected.pr).Hash) { throw 'Formatting stdin changed bytes' }
        $piped = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'build - -o piped.exe' -RedirectStandardInput "$dir/compiler.pr" -WindowStyle Hidden -Wait -PassThru
        if ($piped.ExitCode -or (Get-FileHash piped.exe).Hash -ne (Get-FileHash "$dir/parmanu.exe").Hash) { throw 'Bootstrap from stdin mismatch' }
        $rejected = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'fmt expected.pr -o input.pr' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
        if (!$rejected.ExitCode -or [IO.File]::ReadAllText("$fixture/input.pr") -cne $source) { throw 'Formatter replaced existing output' }
        [IO.File]::WriteAllText("$fixture/input.pr.tmp", 'reserved')
        $blocked = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'fmt input.pr -w' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
        if (!$blocked.ExitCode -or [IO.File]::ReadAllText("$fixture/input.pr") -cne $source -or [IO.File]::ReadAllText("$fixture/input.pr.tmp") -cne 'reserved') {
            throw 'In-place formatting ignored a temporary file collision'
        }
        Move-Item -LiteralPath input.pr -Destination '新 input.pr'
        $stdout = & "$dir/parmanu.exe" fmt '新 input.pr' -w
        if ($LASTEXITCODE -or $stdout -or (Test-Path '新 input.pr.tmp') -or (Get-FileHash '新 input.pr').Hash -ne (Get-FileHash expected.pr).Hash) {
            throw 'In-place formatting did not install the expected bytes'
        }
        [IO.File]::WriteAllText("$fixture/locked.pr", $source)
        $lock = [IO.File]::OpenRead("$fixture/locked.pr")
        try {
            $blocked = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'fmt locked.pr -w' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
            if (!$blocked.ExitCode -or (Test-Path locked.pr.tmp) -or [IO.File]::ReadAllText("$fixture/locked.pr") -cne $source) {
                throw 'Failed replacement left a temporary file or changed the source'
            }
        } finally { $lock.Dispose() }
        foreach ($folder in '新 folder/sub','empty','target','vendor','.git','tests/fail') {
            [void][IO.Directory]::CreateDirectory("$fixture/sources/$folder")
        }
        foreach ($ignored in 'target/a.pr','vendor/b.pr','.git/c.pr','tests/fail/d.pr','ignored.PR','ignored.txt') {
            [IO.File]::WriteAllText("$fixture/sources/$ignored", 'fn broken() {')
        }
        $files = '新 folder/sub/first.pr','second.pr'
        foreach ($name in $files) { [IO.File]::WriteAllText("$fixture/sources/$name", $source) }
        $check = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'fmt sources --check' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
        if (!$check.ExitCode -or [IO.File]::ReadAllText("$fixture/error.txt") -notmatch 'sources.*\.pr: error at byte .*source needs formatting') {
            throw 'Directory check did not locate the file'
        }
        foreach ($name in $files) {
            if ([IO.File]::ReadAllText("$fixture/sources/$name") -cne $source) { throw 'Directory check changed a file' }
        }
        $changed = @(& "$dir/parmanu.exe" fmt sources -w)
        if ($LASTEXITCODE -or $changed.Count -ne 2) { throw 'Unexpected directory changes' }
        foreach ($name in $files) {
            if ((Get-FileHash "sources/$name").Hash -ne (Get-FileHash expected.pr).Hash) { throw "Formatting mismatch in $name" }
        }
        & "$dir/parmanu.exe" fmt sources --check
        if ($LASTEXITCODE) { throw 'Formatted directory failed check' }
        & "$dir/parmanu.exe" fmt sources/tests --check
        if ($LASTEXITCODE) { throw 'Directory check included negative fixtures' }
        $changed = & "$dir/parmanu.exe" fmt sources -w
        if ($LASTEXITCODE -or $changed) { throw 'Directory formatting was not idempotent' }
        [void][IO.Directory]::CreateDirectory("$fixture/新 package/nested")
        Copy-Item "$root/examples/answer/math.pr","$root/examples/answer/main.pr" -Destination '新 package'
        [IO.File]::WriteAllText("$fixture/新 package/nested/ignored.pr", 'fn broken() {')
        & "$dir/parmanu.exe" check '新 package'
        if ($LASTEXITCODE) { throw 'Native package check failed' }
        Copy-Item -LiteralPath "$root/examples/shop" -Destination "$fixture/shop" -Recurse
        $output = & "$dir/parmanu.exe" run shop
        if ($LASTEXITCODE -or $output -cne '42') { throw 'Standalone grouped imports failed' }
        Copy-Item -LiteralPath "$root/examples/signals" -Destination "$fixture/signals" -Recurse
        $output = & "$dir/parmanu.exe" run signals
        if ($LASTEXITCODE -or ($output -join ',') -cne 'नमस्ते,hello,done') { throw 'Imported enum payload or pattern failed' }
        [IO.File]::WriteAllText("$fixture/signals/wire/private.pr", "package wire`nenum Hidden { Secret }")
        [IO.File]::WriteAllText("$fixture/signals/other.pr", 'package main
import "example.org/signals/wire"
fn leak() { let secret = wire.Secret }')
        $hidden = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'check signals' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
        if (!$hidden.ExitCode -or [IO.File]::ReadAllText("$fixture/error.txt") -notmatch 'other\.pr: error at byte \d+: package enum is private \(line 3, column 31\)') {
            throw 'Missing private enum diagnostic'
        }
        Copy-Item -LiteralPath "$root/examples/accounts" -Destination "$fixture/accounts" -Recurse
        $output = & "$dir/parmanu.exe" run accounts
        if ($LASTEXITCODE -or $output -cne '42') { throw 'Imported class or struct failed' }
        [IO.File]::WriteAllText("$fixture/accounts/bank/other.pr", 'package bank
class Hidden {}
pub class Key { fn init() {} }
pub struct Locked { int code }
pub fn open() -> Locked { return Locked(5) }')
        $cases = @{
            'let a = bank.Account(5) let n = a.balance' = 'private field'
            'let a = bank.Locked(5)' = 'constructor requires public fields'
            'let a = bank.Hidden()' = 'package type is private'
            'let a = bank.Key()' = 'package constructor is private'
            'let a = bank.Account(5) let n = a.secret()' = 'package method is private'
            'Optional<bank.Account> a = None let n = a?.secret()' = 'package method is private'
            'let a = bank.open() let n = a.code' = 'package field is private'
        }
        foreach ($body in $cases.Keys) {
            [IO.File]::WriteAllText("$fixture/accounts/other.pr", 'package main
import "example.org/accounts/bank"
fn leak() { ' + $body + ' }')
            $hidden = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'check accounts' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
            if (!$hidden.ExitCode -or [IO.File]::ReadAllText("$fixture/error.txt") -notmatch "other\.pr: error at byte \d+: $($cases[$body]) \(line 3, column ") {
                throw "Missing access diagnostic for $body"
            }
        }
        [IO.File]::WriteAllText("$fixture/accounts/contracts/extra.pr", 'package contracts
interface Internal {}
pub struct Amount {}')
        $contracts = @{
            'class Wrong implements c.Balance { pub fn available() -> bool { true } }' = 'unsatisfied interface'
            'class Hidden implements c.Balance { fn available() -> int { 1 } }' = 'unsatisfied interface'
            'class Hidden { fn available() -> int { 1 } } fn leak() { let x = Hidden() let n = c.read(x) }' = 'object type mismatch'
            'fn leak(&dyn c.Internal x) {}' = 'package type is private'
            'fn leak(&dyn c.Amount x) {}' = 'expected interface'
        }
        foreach ($source in $contracts.Keys) {
            [IO.File]::WriteAllText("$fixture/accounts/other.pr", 'package main
import c "example.org/accounts/contracts"
' + $source)
            $invalid = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'check accounts' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
            if (!$invalid.ExitCode -or [IO.File]::ReadAllText("$fixture/error.txt") -notmatch "other\.pr: error at byte \d+: $($contracts[$source]) \(line 3, column ") {
                throw "Missing interface diagnostic for $source"
            }
        }
        Copy-Item -LiteralPath "$root/examples/meters" -Destination "$fixture/meters" -Recurse
        $output = & "$dir/parmanu.exe" run meters
        if ($LASTEXITCODE -or ($output -join ',') -cne '40,42') { throw 'Imported base dispatch failed' }
        Copy-Item -LiteralPath "$root/tests/inheritance/bases.pr" -Destination "$fixture/meters/units/bases.pr"
        foreach ($case in [IO.File]::ReadAllLines("$root/tests/inheritance/rejections.txt")) {
            $source, $diagnostic, $column = $case.Split('|')
            [IO.File]::WriteAllText("$fixture/meters/other.pr", 'package main
import u "example.org/meters/units"
' + $source)
            $invalid = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'check meters' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
            $message = [IO.File]::ReadAllText("$fixture/error.txt")
            if (!$invalid.ExitCode -or !$message.Contains('other.pr: error at byte ') -or !$message.Contains(": $diagnostic (line 3, column $column)")) {
                throw "Missing inheritance diagnostic for $source"
            }
        }
        [void][IO.Directory]::CreateDirectory("$fixture/shop/数学")
        [IO.File]::WriteAllText("$fixture/shop/数学/math.pr", 'package 数学
pub fn twice(int x) -> int { x * 2 }')
        [IO.File]::WriteAllText("$fixture/shop/services/billing/fee.pr", 'package billing
import m "github.com/nyad/shop/数学"
fn fee() -> int { m.twice(1) }')
        [IO.File]::WriteAllText("$fixture/shop/extra.pr", 'package main
fn fee() -> int { 99 }')
        $output = & "$dir/parmanu.exe" run shop
        if ($LASTEXITCODE -or $output -cne '42') { throw 'Transitive import or private helper lookup failed' }
        [IO.File]::WriteAllText("$fixture/shop/extra.pr", 'package main
import b "github.com/nyad/shop/services/billing"
fn fee() -> int { b.fee() }')
        $privateCall = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'build shop -o forbidden.exe' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
        if (!$privateCall.ExitCode -or (Test-Path forbidden.exe) -or [IO.File]::ReadAllText("$fixture/error.txt") -notmatch 'extra\.pr: error at byte \d+: package function is private \(line 3, column 21\)') {
            throw 'Missing source location for private import'
        }
        $previousTemp = $env:TMP
        $scratch = "$fixture/临时 files"
        [void][IO.Directory]::CreateDirectory($scratch)
        try {
            $env:TMP = $scratch
            $output = & "$dir/parmanu.exe" run '新 package'
            if ($LASTEXITCODE -or $output -cne '42') { throw 'Directory run failed' }
            [IO.File]::WriteAllText("$fixture/echo.pr", 'package main
import "std/io"
fn main() { io.print(io.read()) }')
            $echo = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'run echo.pr' -RedirectStandardInput "$fixture/expected.pr" -RedirectStandardOutput "$fixture/echo.txt" -WindowStyle Hidden -Wait -PassThru
            if ($echo.ExitCode -or (Get-FileHash echo.txt).Hash -ne (Get-FileHash expected.pr).Hash) { throw 'Run lost redirected input or output' }
            Copy-Item "$root/tests/trap/assert.pr" 'assert.pr'
            $trap = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'run assert.pr' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
            if ($trap.ExitCode -ne 1 -or (Get-Content error.txt -Raw) -notmatch 'assertion failed') { throw 'Run lost child status or diagnostics' }
            $invalid = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'run echo.pr --target linux-x64' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
            if (!$invalid.ExitCode -or (Get-Content error.txt -Raw) -notmatch 'usage:') { throw 'Run accepted a target' }
            if (Get-ChildItem -LiteralPath $scratch -Force) { throw 'Run left temporary files' }
        } finally { $env:TMP = $previousTemp }
        & "$dir/parmanu.exe" build '新 package' -o answer.exe
        if ($LASTEXITCODE -or (& .\answer.exe) -cne '42') { throw 'Cross-file call failed' }
        & "$dir/parmanu.exe" test '新 package' -o answer-test.exe
        if ($LASTEXITCODE -or (& .\answer-test.exe) -cne 'cross-file call') { throw 'Cross-file test failed' }
        [IO.File]::WriteAllText("$fixture/新 package/math.pr", "package main`nfn main() {}")
        $duplicate = Start-Process -FilePath "$dir/parmanu.exe" -ArgumentList 'build "新 package" -o bad-package.exe' -RedirectStandardError "$fixture/error.txt" -WindowStyle Hidden -Wait -PassThru
        if (!$duplicate.ExitCode -or (Test-Path bad-package.exe) -or [IO.File]::ReadAllText("$fixture/error.txt") -notmatch 'math\.pr: error at byte 16: duplicate function \(line 2, column 4\)') {
            throw 'Incorrect cross-file diagnostic or output created after error'
        }
        [IO.File]::WriteAllText("$fixture/नमस्ते 🌍.txt", 'नमस्ते 🌍')
        [IO.File]::WriteAllBytes("$fixture/empty.txt", [byte[]]::new(0))
        [IO.File]::WriteAllBytes("$fixture/bad.txt", [byte[]](0xC0,0xAF))
        [IO.File]::WriteAllBytes("$fixture/large.txt", [byte[]]::new(1048577))
        [IO.File]::WriteAllBytes("$fixture/exact.txt", [byte[]]::new(1048576))
        & "$dir/parmanu.exe" build "$root/tests/read_text.pr" -o read-text.exe
        if ($LASTEXITCODE) { throw 'Could not build file I/O fixture' }
        $output = & .\read-text.exe
        if ($LASTEXITCODE -or ($output -join ',') -cne 'missing,नमस्ते 🌍') { throw "File I/O failed: $output" }
        $bytes = [IO.File]::ReadAllBytes("$fixture/新 🌍.txt")
        if ([BitConverter]::ToString($bytes) -ne 'C3-A9-00-F0-9F-8C-8D') { throw 'Created file bytes changed' }
        if ((Get-Item "$fixture/zero.txt").Length -ne 0 -or (Test-Path "$fixture/nul-path")) { throw 'Unexpected file creation' }
        Write-Host 'Checked UTF-8 file creation and reads passed'
    } finally { Pop-Location }
} finally {
    Pop-Location
    $env:Path = $previousPath
}
