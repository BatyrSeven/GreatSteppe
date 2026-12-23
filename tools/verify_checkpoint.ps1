# Reproduce the upgrade from the approved V9.7 pack in isolated profiles.
[CmdletBinding()]
param([string] $Godot=$env:GODOT_BIN, [string] $OldPack, [string] $Pack)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$project=Split-Path -Parent $PSScriptRoot
if (!$Godot) { $Godot=Join-Path (Split-Path -Parent $project) 'Godot/Godot_v4.7.2-stable_mono_win64_console.exe' }
$engine=(Get-Command $Godot -CommandType Application -ErrorAction Stop).Source
if (!$OldPack) { $OldPack=Join-Path $project 'builds/GreatSteppe-Valley-9.7.exe' }
if ((Get-FileHash -LiteralPath $OldPack).Hash -ne 'EE9E1E7D14707833B9934F1A150C8BB3414A871234A14DFC24576EC88E8614C7') {
    throw 'Expected the original V9.7 executable (see builds/checkpoints/v9.7/CHECKPOINT.txt)'
}
$profile=Join-Path $project ('builds/v980-upgrade-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($profile)
$script=Join-Path $project 'tests/checkpoint_campaign.gd'
$oldDirectory=$env:GREAT_STEPPE_QA_CHECKPOINT
$oldProfile=$env:GREAT_STEPPE_QA_PROFILE
$roaming=$env:APPDATA
try {
    $env:GREAT_STEPPE_QA_CHECKPOINT=$profile.Replace('\','/')
    $env:GREAT_STEPPE_QA_PROFILE=$env:GREAT_STEPPE_QA_CHECKPOINT
    $env:APPDATA=$profile
    foreach($run in 'source','upgrade') {
        $params=if($run -eq 'source') { '--main-pack', $OldPack }
                elseif ($Pack) { '--main-pack', $Pack }
                else { '--path', $project }
        $record=Join-Path $profile "$run.log"
        & $engine --headless @params --script $script --quit-after 600 2>&1 | Tee-Object -FilePath $record
        $log=Get-Content -LiteralPath $record -Raw -Encoding utf8
        if ($LASTEXITCODE -ne 0 -or $log -notmatch "(?m)^Checkpoint $run\W+ [1-9]\d* checks, ok" -or $log -match '(?m)^(SCRIPT ERROR|ERROR|WARNING):') {
            throw "V9.7 migration failed during $run. See $record"
        }
    }
    Write-Output "Checkpoint verified in $profile"
} finally {
    $env:GREAT_STEPPE_QA_CHECKPOINT=$oldDirectory
    $env:GREAT_STEPPE_QA_PROFILE=$oldProfile
    $env:APPDATA=$roaming
}
