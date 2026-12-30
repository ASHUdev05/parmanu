# Regenerate both embedded runtimes after editing runtime.s or linux.s.
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
    foreach ($name in 'runtime','runtime-linux') {
        $options = @()
        if ($name -eq 'runtime-linux') { $options = @('--cfg','linux_runtime') }
        rustc --crate-type lib --emit=obj @options native/assemble.rs -o target/runtime.o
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
        if ($name -eq 'runtime-linux') { $source = $source.Replace('from runtime.s', 'from runtime.s and linux.s') }
        [IO.File]::WriteAllText("$PWD/native/$name.pr",$source + "}`n")
    }
} finally { Pop-Location }
