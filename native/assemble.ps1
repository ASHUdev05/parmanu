# Regenerate the runtime constant only when changing runtime.s.
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
    rustc --crate-type lib --emit=obj native/assemble.rs -o target/runtime.o
    if ($LASTEXITCODE) { throw 'Could not assemble runtime' }
    $obj = [IO.File]::ReadAllBytes("$PWD/target/runtime.o")
    if ([BitConverter]::ToUInt16($obj, 0) -ne 0x8664 -or
        [Text.Encoding]::ASCII.GetString($obj,20,5) -ne '.text' -or
        [BitConverter]::ToUInt16($obj,52) -ne 0) { throw 'Expected relocation-free x64 COFF text' }
    $length = [BitConverter]::ToInt32($obj,36)
    $offset = [BitConverter]::ToInt32($obj,40)
    $hex = [BitConverter]::ToString($obj,$offset,$length).Replace('-','')
    $source = "// Generated from runtime.s by assemble.ps1`nfn runtime_code() {`n"
    for ($i=0; $i -lt $hex.Length; $i+=96) {
        $chunk = $hex.Substring($i,[Math]::Min(96,$hex.Length-$i))
        $source += "`t" + 'machine("' + $chunk + '");' + "`n"
    }
    [IO.File]::WriteAllText("$PWD/native/runtime.pr",$source + "}`n")
} finally { Pop-Location }
