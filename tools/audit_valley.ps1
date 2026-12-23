#requires -Version 7.0
<#
.SYNOPSIS
Read the contents of an exported Great Steppe game and check them against source and rights records.
.EXAMPLE
pwsh -File tools/audit_valley.ps1 -Pack builds/GreatSteppe-Valley-9.2.exe -Masters
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Pack,
    [string] $Directory,
    [string] $Godot=$env:GODOT_BIN,
    [string] $Python=$env:GREAT_STEPPE_PYTHON,
    [switch] $Masters
)

Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$project=Split-Path -Parent $PSScriptRoot
$exe=(Get-Item -LiteralPath $Pack -ErrorAction Stop).FullName
if (-not $Directory) { $Directory=Join-Path $project "builds/audit-$((Get-Date).ToString('yyyyMMdd-HHmmss'))-$PID" }
$folder=(New-Item -ItemType Directory -Path $Directory -Force).FullName
if (-not $Godot) { $Godot=Join-Path (Split-Path -Parent $project) 'Godot/Godot_v4.7.2-stable_mono_win64_console.exe' }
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
$engine=(Get-Command $Godot -CommandType Application).Source
$interpreter=(Get-Command $Python -CommandType Application).Source
$receipt=Join-Path $folder 'resources.json'
$proof=Join-Path $folder 'inventory.json'
$log=Join-Path $folder 'resources.log'
$console=Join-Path $folder 'resources-console.txt'
$hash=(Get-FileHash -LiteralPath $exe).Hash
Push-Location $project
try {
    & $engine --headless --main-pack $exe --script (Join-Path $PSScriptRoot 'payload.gd') --log-file $log --quit-after 120 -- $receipt *> $console
    if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $log,$console -Pattern 'ERROR:|WARNING:|Leaked instance') -or
        -not (Select-String -LiteralPath $console -Pattern '^Inspected \d+ resources, 0 errors$')) {
        throw "Could not read package. See $console and $log"
    }
    & $interpreter -B -X utf8 (Join-Path $PSScriptRoot 'campaign_text.py') --po (Join-Path $project 'tests/fixtures/en.po')
    if ($LASTEXITCODE -ne 0) { throw 'Text catalog or translation fixture failed' }
    $parameters=@('-B','-X','utf8',(Join-Path $PSScriptRoot 'check_assets.py'),'--pack',$receipt,'--report',$proof)
    if ($Masters) { $parameters+='--masters' }
    # Independently re-derive the compressed scenes from the restored imports.
    # Check all three links, source import -> deterministic scene -> pack bytes.
    $auditName="package-audit-$((Get-Date).ToString('yyyyMMdd-HHmmss-fff'))-$PID"
    $audit=(New-Item -ItemType Directory -Path (Join-Path $project "builds/$auditName")).FullName
    $sceneLog=Join-Path $audit 'stage.log'
    $sceneConsole=Join-Path $audit 'stage.txt'
    $lock=[IO.File]::Open((Join-Path $project 'builds/valley-import.lock'),'OpenOrCreate','ReadWrite','None')
    try {
        & $engine --headless --path $project --log-file $sceneLog --script res://tools/stage_scenes.gd --quit-after 120 -- $auditName *> $sceneConsole
        if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $sceneLog,$sceneConsole -Pattern 'ERROR:|WARNING:|Leaked instance') -or
            -not (Select-String -LiteralPath $sceneConsole -Pattern '^Verified imported scenes \d+$')) {
            throw "Independent scene verification failed. See $sceneConsole"
        }
        $parameters+=@('--scenes',(Join-Path $audit 'scenes.json'))
        & $interpreter @parameters
        if ($LASTEXITCODE -ne 0) { throw "Asset audit failed. See $receipt" }
    } finally { $lock.Dispose() }
    if ((Get-FileHash -LiteralPath $exe).Hash -ne $hash) { throw 'Game changed during inventory' }
    $inventory=Get-Content -LiteralPath $proof -Encoding utf8 -Raw | ConvertFrom-Json
    $inventory | Add-Member -NotePropertyName game_sha256 -NotePropertyValue $hash
    $inventory | Add-Member -NotePropertyName resources_sha256 -NotePropertyValue (Get-FileHash -LiteralPath $receipt).Hash
    $inventory | ConvertTo-Json -Depth 9 | Set-Content -LiteralPath $proof -Encoding utf8
    Write-Output "Audit $proof"
} finally { Pop-Location }
