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
