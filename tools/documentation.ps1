function Get-ParmanuDocTokens([string]$SourceText) {
    # Keep comments and quoted contents opaque when extracting documentation.
    $pattern = '(?s)//[^\r\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*''|[\p{L}_][\p{L}\p{M}\p{N}_]*|\s+|.'
    foreach ($part in [regex]::Matches($SourceText, $pattern)) {
        if ($part.Value -notmatch '^(?:\s|//|/\*)') { $part }
    }
}

function New-ParmanuDocs([string]$Path,[string]$Destination,[bool]$Check) {
    $files = if (Test-Path -LiteralPath $Path -PathType Container) {
        Get-ChildItem -LiteralPath $Path -Filter '*.pr' -File -Recurse |
            Where-Object { $_.FullName -notmatch '[\\/](target|vendor|\.git|\.rustup|\.cargo-home)[\\/]' } |
            Sort-Object FullName
    } else { Get-Item -LiteralPath $Path }
    $problems = [Collections.Generic.List[string]]::new()
    $html = [Text.StringBuilder]::new()
    [void]$html.AppendLine('<!doctype html><meta charset="utf-8"><title>ParmanuDoc</title><style>body{font:17px/1.55 system-ui;max-width:52rem;margin:3rem auto;padding:0 1rem;color:#183043}h2{color:#086450}pre{white-space:pre-wrap;background:#eef6f6;padding:1rem}article{border-bottom:1px solid #c2d4d6}</style><h1>ParmanuDoc</h1>')
    $count = 0
    foreach ($file in $files) {
        $text = [IO.File]::ReadAllText($file.FullName, [Text.UTF8Encoding]::new($false,$true))
        $tokens = @(Get-ParmanuDocTokens $text)
        if ($tokens.Count -lt 2 -or $tokens[0].Value -cne 'package') { throw "Missing package in $file" }
        $package = [Net.WebUtility]::HtmlEncode($tokens[1].Value)
        [void]$html.AppendLine("<h2>Package $package</h2>")
        for ($i = 2; $i -lt $tokens.Count; $i++) {
            if ($tokens[$i].Value -cne 'pub') { continue }
            $start = $tokens[$i].Index
            $k = $i + 1
            while ($tokens[$k].Value -cin 'mut','virtual','override') { $k++ }
            $kind = $tokens[$k].Value
            if ($kind -cnotin 'fn','class','struct','interface','enum') { continue }
            $symbol = $tokens[$k+1].Value
            $end = $k + 2
            while ($end -lt $tokens.Count -and $tokens[$end].Value -notin '{','=') { $end++ }
            $limit = if ($end -lt $tokens.Count) { $tokens[$end].Index } else { $text.Length }
            $signature = $text.Substring($start,$limit-$start).Trim()
            $line = 1 + [regex]::Matches($text.Substring(0,$start),'\n').Count
            $location = "$($file.FullName)($line) $symbol"
            $previous = $tokens[$i-1]
            $begin = $previous.Index + $previous.Length
            $gap = $text.Substring($begin,$start-$begin)
            $comment = ''
            if ($gap -match '(?s)/\*\*((?:(?!\*/).)*)\*/\s*$') {
                $comment = ($Matches[1] -replace '(?m)^[ \t]*\* ?','').Trim()
            }
            if (!$comment -or $comment.StartsWith('@')) { $problems.Add("$location missing summary") }
            if ($kind -ceq 'fn' -and $signature -cmatch '\(([^()]*)\)') {
                $parameters = $Matches[1]
                $required = [Collections.Generic.List[string]]::new()
                foreach ($paramText in ($parameters -split ',(?![^<]*>)')) {
                    if ($paramText.Trim() -and $paramText -match '([\p{L}_][\p{L}\p{M}\p{N}_]*)\s*(?:=.*)?$') { $required.Add($Matches[1]) }
                }
                if ($signature -cmatch 'fn\s+[^\s(<]+<([^>]+)>') {
                    foreach ($typeParam in $Matches[1].Split(',')) { $required.Add('<' + $typeParam.Split(':')[0].Trim() + '>') }
                }
                $given = @([regex]::Matches($comment,'(?m)^\s*@param\s+(\S+)') | ForEach-Object { $_.Groups[1].Value })
                foreach ($name in $required) {
                    if (@($given | Where-Object { $_ -ceq $name }).Count -ne 1) { $problems.Add("$location expected one @param $name") }
                }
                foreach ($name in $given) {
                    if ($name -cnotin $required) { $problems.Add("$location unknown @param $name") }
                }
                if ($signature.Contains('->') -and $comment -cnotmatch '(?m)^\s*@return\s+\S') { $problems.Add("$location missing @return") }
                if ($signature -cmatch '\bthrows\s+(.+)$') {
                    foreach ($errorName in $Matches[1].Split(',')) {
                        $pattern = '(?m)^\s*@throws\s+' + [regex]::Escape($errorName.Trim()) + '\s+'
                        if ([regex]::Matches($comment,$pattern).Count -ne 1) { $problems.Add("$location expected one @throws $errorName") }
                    }
                }
            }
            $nameHtml = [Net.WebUtility]::HtmlEncode($symbol)
            $sigHtml = [Net.WebUtility]::HtmlEncode($signature)
            $bodyHtml = [Net.WebUtility]::HtmlEncode($comment)
            [void]$html.AppendLine("<article><h3>$nameHtml</h3><pre>$sigHtml</pre><pre>$bodyHtml</pre></article>")
            $count++
        }
    }
    if ($Check) {
        if ($problems.Count) { throw ($problems -join [Environment]::NewLine) }
        Write-Host "Checked $count exported declarations"
    } else {
        if (!$Destination) { $Destination = Join-Path $PWD.Path 'parmanu-doc.html' }
        $dest = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
        if ([IO.Path]::GetExtension($dest) -ne '.html') { throw 'Expected .html destination' }
        [IO.File]::WriteAllText($dest,$html.ToString())
        Write-Host "Wrote $dest"
    }
}
