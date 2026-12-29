function Invoke-ParmanuProgram([string]$Program) {
    $proc = [Diagnostics.Process]::new()
    $proc.StartInfo.FileName = $Program
    $proc.StartInfo.UseShellExecute = $false
    $proc.StartInfo.RedirectStandardOutput = $true
    $proc.StartInfo.StandardOutputEncoding = [Text.UTF8Encoding]::new($false,$true)
    try {
        [void]$proc.Start()
        $output = $proc.StandardOutput.ReadToEnd()
        $proc.WaitForExit()
        if ($proc.ExitCode) { throw "Program exited with status $($proc.ExitCode)" }
        return $output
    } finally { $proc.Dispose() }
}

function Invoke-ParmanuCompiler([string]$CompilerPath, [string]$SourcePath, [string]$Destination, [switch]$TextResult) {
    $proc = [Diagnostics.Process]::new()
    $proc.StartInfo.FileName = $CompilerPath
    $proc.StartInfo.UseShellExecute = $false
    $proc.StartInfo.RedirectStandardInput = $true
    $proc.StartInfo.RedirectStandardOutput = $true
    $proc.StartInfo.RedirectStandardError = $true
    $stream = [IO.MemoryStream]::new()
    $file = [IO.File]::OpenRead($SourcePath)
    try {
        [void]$proc.Start()
        $outputTask = $proc.StandardOutput.BaseStream.CopyToAsync($stream)
        $errors = $proc.StandardError.ReadToEndAsync()
        $file.CopyTo($proc.StandardInput.BaseStream)
        $proc.StandardInput.Close()
        $proc.WaitForExit()
        $outputTask.GetAwaiter().GetResult() | Out-Null
        if ($proc.ExitCode -ne 0) { throw "$SourcePath ($($proc.ExitCode)) $($errors.Result)" }
        if ($TextResult) { return [Text.UTF8Encoding]::new($false,$true).GetString($stream.ToArray()) }
        if ($stream.Length -lt 1024) { throw 'Missing executable output' }
        if ($Destination) { [IO.File]::WriteAllBytes($Destination, $stream.ToArray()) }
    } finally {
        $stream.Dispose()
        $file.Dispose()
        $proc.Dispose()
    }
}
