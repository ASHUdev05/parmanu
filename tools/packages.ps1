# Module builds use explicit directories. Single-file builds stay independent.
function Get-ParmanuManifest([string]$Directory) {
    $manifest = Join-Path $Directory 'parmanu.mod'
    if (!(Test-Path -LiteralPath $manifest -PathType Leaf)) { throw "Missing $manifest" }
    $contents = [IO.File]::ReadAllText($manifest)
    if ($contents -cnotmatch '(?m)^module\s+([^\s]+)') { throw "Invalid module declaration in $manifest" }
    $Matches[1]
}

function Get-ParmanuTokens([string]$SourceText) {
    # Keep comments and quoted contents opaque during import resolution.
    $pattern = '(?s)//[^\r\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*''|[\p{L}_][\p{L}\p{M}\p{N}_]*|\s+|.'
    foreach ($part in [regex]::Matches($SourceText, $pattern)) {
        if ($part.Value -notmatch '^(?:\s|//|/\*)') { $part }
    }
}

function Read-ParmanuFile([string]$Path) {
    $text = [IO.File]::ReadAllText($Path, [Text.UTF8Encoding]::new($false,$true))
    $tokens = @(Get-ParmanuTokens $text)
    if ($tokens.Count -lt 2 -or $tokens[0].Value -cne 'package') { throw "Missing package in $Path" }
    $imports = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    $i = 2
    while ($tokens[$i].Value -ceq 'import') {
        $i++
        $grouped = $tokens[$i].Value -eq '('
        if ($grouped) { $i++ }
        do {
            if ($i -ge $tokens.Count) { throw "Unclosed import in $Path" }
            $aliasName = ''
            if (!$tokens[$i].Value.StartsWith('"')) { $aliasName = $tokens[$i].Value; $i++ }
            if ($tokens[$i].Value -cnotmatch '^"([\p{L}\p{M}\p{N}_-][\p{L}\p{M}\p{N}_./-]*)"$') { throw "Invalid import in $Path" }
            $key = $Matches[1]
            if ($key -match '(^|/)\.{1,2}(/|$)|//|/$') { throw "Invalid package path $key" }
            if (!$aliasName) { $aliasName = $key.Split('/')[-1] }
            $imports.Add($aliasName, $key)
            $i++
        } while ($grouped -and $tokens[$i].Value -ne ')')
        if ($grouped) { $i++ }
    }
    [pscustomobject]@{ Package=$tokens[1].Value; Imports=$imports; Text=$text; Tokens=$tokens; Start=$i; Path=$Path }
}

function Resolve-ParmanuPackage([string]$Key, [hashtable]$Graph) {
    if ($Graph.Done.ContainsKey($Key)) { return $Graph.Done[$Key] }
    if (!$Graph.Active.Add($Key)) { throw "Import cycle at $Key" }
    $root = $Graph.Root
    $moduleName = $Graph.Module
    if ($Key -cne $moduleName -and !$Key.StartsWith("$moduleName/",[StringComparison]::Ordinal)) {
        $dependency = $Graph.Locks | Where-Object { $Key -ceq $_.module -or $Key.StartsWith("$($_.module)/",[StringComparison]::Ordinal) } | Sort-Object { $_.module.Length } -Descending | Select-Object -First 1
        if (!$dependency) { throw "Unresolved dependency $Key" }
        $moduleName = $dependency.module
        if ($dependency.commit -cnotmatch '^[0-9a-f]{40}$') { throw "Invalid commit for $moduleName" }
        $root = Join-Path $Graph.Root "vendor/$($dependency.commit)"
        if ((Get-ParmanuDigest $root) -cne $dependency.digest) { throw "Vendor checksum mismatch for $moduleName" }
    }
    $relative = $Key.Substring($moduleName.Length).TrimStart('/')
    $dir = $root
    foreach ($component in $relative.Split('/')) {
        if (!$component) { continue }
        $dir = Join-Path $dir $component
        if ((Get-Item -LiteralPath $dir).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked directory $dir" }
    }
    $files = @(Get-ChildItem -LiteralPath $dir -Filter '*.pr' -File | Sort-Object Name)
    if (!$files.Count) { throw "No .pr files in $dir" }
    $symbols = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    $exports = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    $units = foreach ($file in $files) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked file $file" }
        $unit = Read-ParmanuFile $file.FullName
        $expected = if ($Key -ceq $Graph.Module) { 'main' } else { $Key.Split('/')[-1] }
        if ($unit.Package -cne $expected) { throw "Expected package $expected in $file" }
        $unit
    }
    $prefix = if ($Key -ceq $Graph.Module) { '' } else { "__pkg$($Graph.Serial)_" }
    $Graph.Serial++
    foreach ($unit in $units) {
        $depth = 0
        $tokens = $unit.Tokens
        for ($i=$unit.Start; $i -lt $tokens.Count; $i++) {
            $word = $tokens[$i].Value
            if ($word -eq '{') { $depth++ }
            if ($word -eq '}') { $depth-- }
            if ($depth -eq 0 -and $word -cin 'fn','class','struct','interface') {
                $symbol = $tokens[$i+1].Value
                $symbols.Add($symbol, "$prefix$symbol")
                if ($tokens[$i-1].Value -ceq 'pub') { $exports.Add($symbol, "$prefix$symbol") }
            }
        }
    }
    foreach ($unit in $units) {
        $aliases = [Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
        foreach ($entry in $unit.Imports.GetEnumerator()) {
            if ($entry.Value -cin 'std/io','std/text') { continue }
            $aliases.Add($entry.Key, (Resolve-ParmanuPackage $entry.Value $Graph))
        }
        $tokens = $unit.Tokens
        if ($unit.Start -ge $tokens.Count) { continue }
        $cursor = $tokens[$unit.Start].Index
        for ($i=$unit.Start; $i -lt $tokens.Count; $i++) {
            $word = $tokens[$i].Value
            $first = $tokens[$i].Index
            if ($word.StartsWith('__pkg')) { throw 'Reserved compiler name' }
            if ($aliases.ContainsKey($word) -and $tokens[$i+1].Value -eq '.') {
                $i += 2
                $symbol = $tokens[$i].Value
                if (!$aliases[$word].ContainsKey($symbol)) { throw "Unknown or private symbol $word.$symbol" }
                $replacement = $aliases[$word][$symbol]
            } elseif ($symbols.ContainsKey($word) -and $tokens[$i-1].Value -ne '.') {
                $replacement = $symbols[$word]
            } else { continue }
            [void]$Graph.Code.Append($unit.Text.Substring($cursor,$first-$cursor)).Append($replacement)
            $cursor = $tokens[$i].Index + $tokens[$i].Length
        }
        [void]$Graph.Code.AppendLine($unit.Text.Substring($cursor))
    }
    [void]$Graph.Active.Remove($Key)
    $Graph.Done.Add($Key,$exports)
    return $exports
}

function Join-ParmanuModule([string]$Root, [string]$File) {
    $graph = @{
        Root=$Root; Module=(Get-ParmanuManifest $Root); Serial=0
        Active=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        Done=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
        Code=[Text.StringBuilder]::new(); Locks=@()
    }
    if (Test-Path -LiteralPath "$Root/parmanu.sum") {
        $graph.Locks = @(Get-Content -Encoding UTF8 -Raw "$Root/parmanu.sum" | ConvertFrom-Json)
    }
    [void]$graph.Code.AppendLine('package main').AppendLine('import "std/io"').AppendLine('import "std/text"')
    [void](Resolve-ParmanuPackage $graph.Module $graph)
    [IO.File]::WriteAllText($File,$graph.Code.ToString())
}
