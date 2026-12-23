#requires -Version 7.4
<#
.SYNOPSIS
Play every V9.8 objective on the exported resources and repeat each last
season and the following season in a new Windows process.
.EXAMPLE
pwsh -File tools/verify_finales.ps1 -Pack builds/GreatSteppe-Valley-9.8.exe
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string] $Pack, [string] $Godot=$env:GODOT_BIN, [switch] $PrepareOnly)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$project=Split-Path -Parent $PSScriptRoot
if (!$Godot) { $Godot=Join-Path (Split-Path -Parent $project) 'Godot/Godot_v4.7.2-stable_mono_win64_console.exe' }
$engine=(Get-Command $Godot -CommandType Application -ErrorAction Stop).Source
$game=(Get-Item -LiteralPath $Pack).FullName
if (!$game.StartsWith("$project\builds\",[StringComparison]::OrdinalIgnoreCase)) {throw 'Provide a local Windows build'}
$binary=(Get-FileHash -LiteralPath $game).Hash
$root=Join-Path $project ("builds/finales-"+[guid]::NewGuid().ToString('N'))
$job=[Diagnostics.ProcessStartInfo]::new($engine)
$job.WorkingDirectory=$project
$job.UseShellExecute=$false
$job.WindowStyle='Hidden'
$job.Environment['GREAT_STEPPE_QA_ENDINGS']=$root.Replace('\','/')
$job.Environment['APPDATA']="$root-profile"
$job.Environment['LOCALAPPDATA']="$root-profile"
$log="$root.log"
foreach ($arg in '--headless','--log-file',$log,'--main-pack',$game,'--script',(Join-Path $project 'tests/mandates.gd'),'--','--collect-finales') {
    $job.ArgumentList.Add($arg)
}
$test=[Diagnostics.Process]::Start($job)
try {
    if (!$test.WaitForExit(300000)) { $test.Kill($true);throw "Timeout collecting outcomes. See $log" }
    $report=Get-Content $log -Raw -Encoding utf8
    if ($test.ExitCode -or $report -notmatch '(?m)^Mandates: [1-9]\d* checks, 0 failed\r?$' -or $report -match '(?m)^(SCRIPT ERROR|ERROR|WARNING):') {
        throw "Failed to collect verified outcomes. See $log"
    }
} finally { $test.Dispose() }
if ($binary -cne (Get-FileHash -LiteralPath $game).Hash) {throw 'Package changed while collecting outcomes'}
$entries=Get-Content -LiteralPath (Join-Path $root 'samples.json') -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
if ($entries.Count -ne 12) {throw 'Expected two Kazakh routes and ten other offices'}
[ordered]@{suite='role-outcomes';sha256=$binary;samples=$entries} | ConvertTo-Json -Depth 8 |
    Set-Content -LiteralPath (Join-Path $root 'review.json') -Encoding utf8NoBOM
Write-Output "Recorded 12 campaign endings under $root"
if (!$PrepareOnly) { & (Join-Path $PSScriptRoot 'native_valley.ps1') -Executable $game -ReviewDirectory $root }
