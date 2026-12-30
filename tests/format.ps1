$ErrorActionPreference = 'Stop'
$base = (Resolve-Path "$PSScriptRoot/..").Path
$file = "$base/target/formatter.pr"
$sample = @'
package main
fn main() {
   // a comment with { and }
    if true {
 let s="left, right {x}"
   data:=[1,2,3]
   io.println(s)
switch n {
case 1:
if true {
io.println("nested")
}
default:
io.println("other")
}
 }
}
'@
$expected = @'
package main
fn main() {
	// a comment with { and }
	if true {
		let s = "left, right {x}"
		data := [1, 2, 3]
		io.println(s)
		switch n {
			case 1:
				if true {
					io.println("nested")
				}
			default:
				io.println("other")
		}
	}
}
'@
[IO.File]::WriteAllText($file,$sample)
$before = (Get-FileHash $file).Hash
$compiler = "$base/target/parmanu.exe"
$diagnostic = "$base/target/format-error.txt"
$result = & $compiler fmt $file --check 2> $diagnostic
if ($LASTEXITCODE -ne 1 -or $result -or (Get-Content $diagnostic -Raw) -notmatch 'source needs formatting') {
    throw 'Native check did not reject an unformatted file'
}
try { & "$base/parmanu.ps1" fmt $file --check; throw 'Expected a formatting failure' }
catch { if ($_.Exception.Message -notmatch 'Could not format') { throw } }
if ((Get-FileHash $file).Hash -ne $before) { throw 'Check mode modified input' }
& "$base/parmanu.ps1" fmt $file
if ([IO.File]::ReadAllText($file) -cne ($expected.Replace("`r`n","`n") + "`n")) { throw 'Golden output mismatch' }
& "$base/parmanu.ps1" fmt $file --check
& $compiler fmt $file --check
if ($LASTEXITCODE) { throw 'Native check rejected formatted output' }
[IO.File]::WriteAllText($file, 'fn broken() {')
$result = & $compiler fmt $file 2> $diagnostic
if ($LASTEXITCODE -ne 1 -or $result -or (Get-Content $diagnostic -Raw) -notmatch 'unclosed delimiter') {
    throw 'Native formatter emitted partial output or missed a syntax error'
}
[IO.File]::WriteAllBytes($file, [byte[]](0xC0, 0xAF))
$result = & $compiler fmt $file 2> $diagnostic
if ($LASTEXITCODE -ne 1 -or $result -or (Get-Content $diagnostic -Raw) -notmatch 'invalid UTF-8') {
    throw 'Native formatter did not reject malformed UTF-8'
}
Write-Host 'Formatter golden output, idempotence and rejection tests passed'
