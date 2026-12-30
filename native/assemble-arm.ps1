# Extract relocation-free AArch64 ELF text from rustc's integrated assembler.
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
    foreach ($name in 'templates','runtime') {
        $options = @()
        if ($name -eq 'templates') { $options = @('--cfg','templates') }
        rustc --target aarch64-unknown-linux-musl --crate-type lib --emit=obj @options native/assemble-arm.rs -o target/arm.o
        if ($LASTEXITCODE) { throw 'ARM64 assembly failed' }
        $obj = [IO.File]::ReadAllBytes("$PWD/target/arm.o")
        if ([BitConverter]::ToUInt16($obj,18) -ne 183) { throw 'Expected AArch64 ELF' }
        $table = [BitConverter]::ToInt64($obj,40)
        $count = [BitConverter]::ToUInt16($obj,60)
        $strings = $table + 64 * [BitConverter]::ToUInt16($obj,62)
        $base = [BitConverter]::ToInt64($obj,$strings+24)
        $hex = ''
        for ($i=1; $i -lt $count; $i++) {
            $section = $table + 64 * $i
            $start = $base + [BitConverter]::ToUInt32($obj,$section)
            $label = [Text.Encoding]::ASCII.GetString($obj,$start,[Array]::IndexOf($obj,[byte]0,[int]$start)-$start)
            if ($label -in '.rela.text','.rel.text') { throw 'Unexpected ARM64 relocation' }
            if ($label -eq '.text') {
                $offset = [BitConverter]::ToInt64($obj,$section+24)
                $length = [BitConverter]::ToInt64($obj,$section+32)
                $hex = [BitConverter]::ToString($obj,$offset,$length).Replace('-','')
            }
        }
        if (!$hex) { throw 'Missing ARM64 text' }
        $source = "// Generated from $name-arm.s by assemble-arm.ps1`n"
        if ($name -eq 'templates') {
            $source += "fn machine(string key) {`n"
            $cursor = 0
            foreach ($line in Get-Content native/templates-arm.s) {
                if ($line -notmatch '^(.+) // ([0-9A-F]+)$') { continue }
                $size = 8 * $Matches[1].Split(';').Count
                $chunk = $hex.Substring($cursor,$size)
                $cursor += $size
                $source += "`t" + 'if key == "' + $Matches[2] + '" { raw_code("' + $chunk + '"); return; }' + "`n"
            }
            if ($cursor -ne $hex.Length) { throw 'Unexpected template length' }
            $source += "`t" + 'io.fail(0, "unknown ARM64 template");' + "`n"
        } else {
            $source += "fn runtime_code() {`n"
            for ($i=0; $i -lt $hex.Length; $i+=96) {
                $source += "`t" + 'raw_code("' + $hex.Substring($i,[Math]::Min(96,$hex.Length-$i)) + '");' + "`n"
            }
        }
        [IO.File]::WriteAllText("$PWD/native/$name-arm.pr",$source + "}`n")
    }
} finally { Pop-Location }
