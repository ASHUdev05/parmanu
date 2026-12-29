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
try { & "$base/parmanu.ps1" fmt $file --check; throw 'Expected a formatting failure' }
catch { if ($_.Exception.Message -notmatch 'need formatting') { throw } }
if ((Get-FileHash $file).Hash -ne $before) { throw 'Check mode modified input' }
& "$base/parmanu.ps1" fmt $file
if ([IO.File]::ReadAllText($file) -cne ($expected.Replace("`r`n","`n") + "`n")) { throw 'Golden output mismatch' }
& "$base/parmanu.ps1" fmt $file --check
Write-Host 'Formatter golden output and idempotence passed'
