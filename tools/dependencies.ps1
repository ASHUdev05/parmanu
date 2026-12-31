function Get-ParmanuDigest([string]$Root) {
    $listing = [Text.StringBuilder]::new()
    $names = [Collections.Generic.List[string]]::new()
    foreach ($file in Get-ChildItem -LiteralPath $Root -Recurse -Force) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked dependency entry $file" }
        if (!$file.PSIsContainer) { $names.Add($file.FullName.Substring($Root.Length+1).Replace('\','/')) }
    }
    $names.Sort([StringComparer]::Ordinal)
    foreach ($name in $names) {
        $hash = (Get-FileHash -LiteralPath (Join-Path $Root $name) -Algorithm SHA256).Hash
        [void]$listing.Append($hash).Append(' ').Append($name).Append([char]10)
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($listing.ToString()))).Replace('-','') }
    finally { $sha.Dispose() }
}

# Consume the bytes checked by the compiler instead of reopening the lock.
function Get-ParmanuLockedDependencies([string]$Root, [string]$CompilerPath) {
    $proc = [Diagnostics.Process]::new()
    $proc.StartInfo.FileName = $CompilerPath
    $proc.StartInfo.WorkingDirectory = $Root
    $proc.StartInfo.Arguments = 'verify-lock .'
    $proc.StartInfo.UseShellExecute = $false
    $proc.StartInfo.RedirectStandardOutput = $true
    $proc.StartInfo.RedirectStandardError = $true
    $proc.StartInfo.StandardOutputEncoding = [Text.UTF8Encoding]::new($false,$true)
    try {
        [void]$proc.Start()
        $errors = $proc.StandardError.ReadToEndAsync()
        $json = $proc.StandardOutput.ReadToEnd()
        $proc.WaitForExit()
        if ($proc.ExitCode) { throw "Lock verification failed in $Root - $($errors.Result.Trim())" }
    } finally { $proc.Dispose() }
    $entries = @($json | ConvertFrom-Json -ErrorAction Stop)
    foreach ($entry in $entries) {
        $tree = Join-Path $Root "vendor/$($entry.commit)"
        if (!(Test-Path -LiteralPath $tree -PathType Container)) { throw "Missing vendor tree for $($entry.module)" }
        if ((Get-ParmanuDigest $tree) -cne $entry.digest) { throw "Vendor checksum mismatch for $($entry.module)" }
        if ((Get-ParmanuManifest $tree) -cne $entry.module) { throw "Vendor module mismatch for $($entry.module)" }
    }
    $entries
}

function Add-ParmanuDependency([string]$Root, [string]$Spec, [string]$LocalRepo) {
    [void](Get-ParmanuManifest $Root)
    if ($Spec -cnotmatch '^([A-Za-z0-9_.-]+(?:/[\p{L}\p{N}_-]+)+)@([A-Za-z0-9][A-Za-z0-9._-]*)$') {
        throw 'Use a Git module path followed by @tag or @commit'
    }
    $moduleName = $Matches[1]
    $version = $Matches[2]
    $remote = if ($LocalRepo) { (Resolve-Path -LiteralPath $LocalRepo).Path } else { "https://$moduleName.git" }
    $vendor = Join-Path $Root 'vendor'
    $temporary = Join-Path $vendor ([guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($temporary)
    $repo = Join-Path $temporary 'repo'
    $snapshot = Join-Path $temporary 'source'
    try {
        & git clone --quiet --bare --no-local -- $remote $repo
        if ($LASTEXITCODE) { throw 'Git clone failed' }
        $commit = & git -C $repo rev-parse --verify --end-of-options "$version^{commit}"
        if ($LASTEXITCODE -or $commit -cnotmatch '^[a-f0-9]{40}$') { throw "No commit for $version" }
        & git -C $repo archive --format=zip "--output=$temporary/source.zip" $commit
        if ($LASTEXITCODE) { throw 'Could not archive source' }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [IO.Compression.ZipFile]::OpenRead("$temporary/source.zip")
        try {
            foreach ($entry in $zip.Entries) {
                if ($entry.FullName -cnotmatch '^(?:[\p{L}\p{M}\p{N}_-]+/)*(?:[\p{L}\p{M}\p{N}_-]+\.pr|parmanu\.mod)$') { continue }
                $path = Join-Path $snapshot $entry.FullName
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$path)
            }
        } finally { $zip.Dispose() }
        if ((Get-ParmanuManifest $snapshot) -cne $moduleName) { throw 'Repository module name mismatch' }
        $digest = Get-ParmanuDigest $snapshot
        $dest = Join-Path $vendor $commit
        if (Test-Path -LiteralPath $dest) {
            if ((Get-ParmanuDigest $dest) -cne $digest) { throw 'Existing vendor tree differs' }
        } else { [IO.Directory]::Move($snapshot,$dest) }
        $lockPath = Join-Path $Root 'parmanu.sum'
        $locks = @()
        if (Test-Path -LiteralPath $lockPath) {
            $locks = @(Get-Content -Raw -Encoding UTF8 $lockPath | ConvertFrom-Json)
        }
        $entries = @($locks | Where-Object { $_.module -cne $moduleName })
        $entries += [ordered]@{module=$moduleName; version=$version; commit=$commit; digest=$digest}
        [IO.File]::WriteAllText($lockPath,(ConvertTo-Json -InputObject $entries))
        $modPath = Join-Path $Root 'parmanu.mod'
        $lines = @([IO.File]::ReadAllLines($modPath) | Where-Object { !$_.StartsWith("require $moduleName ") })
        [IO.File]::WriteAllLines($modPath,($lines + "require $moduleName $version"))
        Write-Host "Pinned $moduleName at $commit"
    } finally {
        $resolved = [IO.Path]::GetFullPath($temporary)
        if ([IO.Path]::GetDirectoryName($resolved) -eq [IO.Path]::GetFullPath($vendor) -and
            [IO.Path]::GetFileName($resolved) -match '^[0-9a-f]{32}$') {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
