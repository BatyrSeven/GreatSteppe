#requires -Version 7.0
# Both the build and the independent EXE audit verify the local catalog.
# Return only the interpreter path on the success stream.
[CmdletBinding()]
param([string] $Python=$env:GREAT_STEPPE_PYTHON)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$project=Split-Path -Parent $PSScriptRoot
if (-not $Python) {
    $Python=Get-Command python.exe,python3.exe -CommandType Application -All -ErrorAction SilentlyContinue |
        Where-Object { $_.Source -notlike '*\WindowsApps\*' } |
        Select-Object -First 1 -ExpandProperty Source
}
if (-not $Python) {
    $bundled=Join-Path $env:ProgramFiles 'Blender Foundation/Blender 5.3/5.3/python/bin/python.exe'
    if (Test-Path -LiteralPath $bundled) { $Python=$bundled }
}
if (-not $Python) { throw 'Provide -Python or GREAT_STEPPE_PYTHON (Python 3.10+).' }
$interpreter=(Get-Command $Python -CommandType Application -ErrorAction Stop).Source
& $interpreter -B -X utf8 (Join-Path $PSScriptRoot 'campaign_text.py') --po (Join-Path $project 'tests/fixtures/en.po') | Write-Host
if ($LASTEXITCODE -ne 0) { throw 'Text catalog or translation fixture failed' }
return $interpreter
