#requires -Version 7.0
<#
.SYNOPSIS
Compare continuous and save/load campaigns with a full 200-season horizon.
.EXAMPLE
pwsh -File tools/soak_valley.ps1 -Pack builds/GreatSteppe-Valley-9.7.exe
.EXAMPLE
pwsh -File tools/soak_valley.ps1 -Cases 'trade-15,trade-1024,siege-20'
.EXAMPLE
pwsh -File tools/soak_valley.ps1 -Pack builds/GreatSteppe-Valley-9.8.exe -Offices
#>
[CmdletBinding()]
param(
    [string] $Pack,
    [string] $Godot=$env:GODOT_BIN,
    [ValidatePattern('^(?:[a-z]+|office[0-9]{2,3})-[0-9]{1,8}(,(?:[a-z]+|office[0-9]{2,3})-[0-9]{1,8})*$')]
    [string] $Cases='trade-0,oath-1223,border-326,siege-477,wait-192,petitions-55,relief-192,lastchance-192',
    [switch] $Offices,
    [ValidateRange(10,7200)][int] $TimeoutSeconds=1200
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$project=Split-Path -Parent $PSScriptRoot
if (!$Godot) { $Godot=Join-Path (Split-Path -Parent $project) 'Godot/Godot_v4.7.2-stable_mono_win64_console.exe' }
$editor=(Get-Command $Godot -CommandType Application -ErrorAction Stop).Source
$test=Join-Path $project 'tests/endurance.gd'
if ($Offices) { $Cases=(100,12,29,101,24,27,28,102,15,31,32 | ForEach-Object { "office$_-1465" }) -join ',' }
$selected=$Cases.Split(',')
if (($selected|Sort-Object -Unique|Measure-Object).Count -ne $selected.Count) { throw 'Duplicate scenario' }
$target='source'
$argsList=@('--headless')
$hash=''
if ($Pack) {
    $binary=(Get-Item -LiteralPath $Pack).FullName
    $hash=(Get-FileHash -LiteralPath $binary).Hash
    $target='pack'
    $argsList+=@('--main-pack',$binary,'--script',$test)
} else {
    $argsList+=@('--path',$project,'--script','res://tests/endurance.gd')
}
$run="soak-$target-$(Get-Date -Format 'yyyyMMdd-HHmmss')-$PID"
$folder=(New-Item -ItemType Directory -Path (Join-Path $project "builds/$run")).FullName
$log=Join-Path $folder 'engine.log'
$argsList+=@('--log-file',$log,'--quit-after','300','--')+$selected
$info=[Diagnostics.ProcessStartInfo]::new()
$info.FileName=$editor
$info.WorkingDirectory=$project
$info.CreateNoWindow=$true
$info.UseShellExecute=$false
$info.Environment['GREAT_STEPPE_SOAK']=$folder.Replace('\','/')
foreach ($value in $argsList) { $info.ArgumentList.Add($value) }
$info.RedirectStandardOutput=$true
$info.RedirectStandardError=$true
Write-Output "Running $Cases in $folder"
$proc=[Diagnostics.Process]::Start($info)
try {
    $out=$proc.StandardOutput.ReadToEndAsync()
    $err=$proc.StandardError.ReadToEndAsync()
    if (!$proc.WaitForExit($TimeoutSeconds*1000)) {
        $proc.Kill($true)
        throw "Campaign timeout in $folder"
    }
    $code=$proc.ExitCode
    $console=$out.Result+[Environment]::NewLine+$err.Result
    [IO.File]::WriteAllText((Join-Path $folder 'console.txt'),$console)
} finally { $proc.Dispose() }

$messages=Get-Content -LiteralPath $log -Encoding utf8 -Raw
$success=[regex]::Match($messages,'(?m)^Endurance: ([1-9]\d*) checks, 0 failed across (\d+) campaigns\r?$')
if ($code -ne 0 -or !$success.Success -or [int]$success.Groups[2].Value -ne $selected.Count -or
        $messages+$console -match '(?im)^\s*(?:SCRIPT ERROR|ERROR|WARNING|FATAL ERROR|Leaked instance):') {
    throw "Endurance check failed. Inspect $log"
}
if ($Pack -and $hash -ne (Get-FileHash -LiteralPath $binary).Hash) { throw 'Game changed during check' }
$rows=@()
foreach ($case in $selected) {
    $file=Join-Path $folder "$case/result.json"
    $result=Get-Content -LiteralPath $file -Raw -Encoding utf8 | ConvertFrom-Json
    $row=$result.summary
    if ($row.error -or "$($row.strategy)-$($row.seed)" -ne $case -or
        $row.restores -ne $result.history.Count -or (!$row.loss -and $row.restores -ne 200)) {
        throw "Incomplete history in $file"
    }
    $rows+=$row
}
if (($rows.checks|Measure-Object -Sum).Sum -ne [long]$success.Groups[1].Value) { throw 'Wrong assertion count' }
$manifest=Join-Path $folder 'summary.json'
[ordered]@{
    source=$target; sha256=$hash; test_sha256=(Get-FileHash -LiteralPath $test).Hash
    checks=[long]$success.Groups[1].Value; restores=($rows.restores|Measure-Object -Sum).Sum
    scenarios=$rows
}| ConvertTo-Json -Depth 6|Set-Content -Encoding utf8 -LiteralPath $manifest
$rows | Format-Table strategy,seed,seasons,restores,loss,battles,people,troops,gold,crises
Write-Output $success.Value.Trim()
Write-Output "Endurance summary $manifest"
