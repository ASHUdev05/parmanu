function Get-CompilerSource([string]$FormatName, [string]$RuntimeName) {
    $files = 'lexer','unicode','xid','image',$FormatName,$RuntimeName,'symbols','types','returns','enums','arguments','constructors','objects','errors','storage','arrays','loans','iteration','lists','maps','control','constants','query','testing','floats','expressions','statements'
    $parts = foreach ($name in $files) { [IO.File]::ReadAllText("$PSScriptRoot/$name.pr") }
    $parts -join "`n"
}
