function Format-Parmanu([string]$InputPath, [bool]$CheckOnly) {
    $items = if (Test-Path -LiteralPath $InputPath -PathType Container) {
        Get-ParmanuSources $InputPath
    } else { Get-Item -LiteralPath $InputPath }
    $changed = 0
    $encoding = [Text.UTF8Encoding]::new($false,$true)
    foreach ($item in $items) {
        if ($item.Extension -cne '.pr' -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Expected a .pr source file at $item"
        }
        $original = [IO.File]::ReadAllBytes($item.FullName)
        [void]$encoding.GetString($original)
        $formatted = Invoke-ParmanuProgram $compiler ('fmt "' + $item.FullName + '"')
        if ([string]::Equals($encoding.GetString($original), $formatted, [StringComparison]::Ordinal)) { continue }
        $changed++
        Write-Host $item.FullName
        if (!$CheckOnly) {
            & $compiler fmt $item.FullName -w
            if ($LASTEXITCODE) { throw "Could not format $($item.FullName)" }
        }
    }
    if ($CheckOnly -and $changed) { throw "$changed source files need formatting" }
}

function Get-ParmanuSources([string]$Directory) {
    foreach ($item in Get-ChildItem -LiteralPath $Directory -Force) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($item.PSIsContainer) {
            if ($item.Name -in 'target','vendor','.git','.rustup','.cargo-home') { continue }
            if ($item.FullName -eq (Join-Path $PSScriptRoot '../tests/fail' | Resolve-Path -ErrorAction SilentlyContinue).Path) { continue }
            Get-ParmanuSources $item.FullName
        } elseif ($item.Extension -ceq '.pr') { $item }
    }
}
