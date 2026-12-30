function Get-CompilerSource([string]$FormatName, [string]$RuntimeName, [string]$Backend = 'x64') {
    $files = 'lexer','unicode','xid','image',$Backend,$FormatName,$RuntimeName,'symbols','types','returns','enums','arguments','constructors','objects','errors','storage','arrays','loans','iteration','lists','maps','control','constants','query','testing','floats','expressions','statements'
    $parts = foreach ($name in $files) { [IO.File]::ReadAllText("$PSScriptRoot/$name.pr") }
    $parts -join "`n"
}
