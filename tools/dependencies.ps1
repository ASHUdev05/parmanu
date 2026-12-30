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

# Resolve the complete set before loading any package. A stale lock must not
# select a different version just because its vendor tree still exists.
function Get-ParmanuLockedDependencies([string]$Root) {
    $required = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    foreach ($line in [IO.File]::ReadAllLines("$Root/parmanu.mod")) {
        if ($line -cnotmatch '^\s*require\b') { continue }
        if ($line -cnotmatch '^\s*require\s+(\S+)\s+([A-Za-z0-9][A-Za-z0-9._-]*)\s*$') {
            throw "Expected require MODULE VERSION in parmanu.mod"
        }
        $name = $Matches[1]
        if ($required.ContainsKey($name)) { throw "Duplicate requirement for $name" }
        $required.Add($name, $Matches[2])
    }

    $entries = @()
    $path = Join-Path $Root 'parmanu.sum'
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        $json = [IO.File]::ReadAllText($path).Trim()
        if (!$json.StartsWith('[')) { throw 'Expected a JSON array in parmanu.sum' }
        $entries = @($json | ConvertFrom-Json -ErrorAction Stop)
    }
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($entry in $entries) {
        $name = $entry.module
        if ($name -isnot [string] -or !$required.ContainsKey($name)) { throw "Unexpected lock entry for $name" }
        if (!$seen.Add($name)) { throw "Duplicate lock entry for $name" }
        if ($entry.version -isnot [string] -or $entry.version -cne $required[$name]) {
            throw "Locked version mismatch for $name"
        }
        if ($entry.commit -isnot [string] -or $entry.commit -cnotmatch '^[a-f0-9]{40}\z') {
            throw "Invalid commit for $name"
        }
        if ($entry.version -cmatch '^[a-fA-F0-9]{40}\z' -and $entry.version -ine $entry.commit) {
            throw "Locked commit mismatch for $name"
        }
        if ($entry.digest -isnot [string] -or $entry.digest -cnotmatch '^[A-F0-9]{64}\z') {
            throw "Invalid digest for $name"
        }
    }
    foreach ($name in $required.Keys) {
        if (!$seen.Contains($name)) { throw "Missing lock entry for $name" }
    }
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
