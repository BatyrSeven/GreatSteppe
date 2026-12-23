#requires -Version 7.0
<#
.SYNOPSIS
Run a real WASAPI mix in the game and retain the signals upstream of the device fader.
.EXAMPLE
pwsh -File tools/listen_valley.ps1 -Pack builds/GreatSteppe-Valley-7.0.exe
#>
[CmdletBinding()]
param(
    [string] $Pack,
    [string] $Godot = $env:GODOT_BIN,
    [ValidatePattern('^[a-zA-Z][a-zA-Z0-9_]*$')][string] $Label = "reel_$((Get-Date).ToString('yyyyMMdd_HHmmss'))_$PID",
    [ValidateSet('steps','supply','ambience','life','commands','treaties','settings','album','music','repertoire','continuous')][string] $Sequence = 'steps',
    [ValidateRange(20,240)][int] $FramesPerSecond = 75
)
$ErrorActionPreference='Stop'
$project=Split-Path -Parent $PSScriptRoot
if (-not $Godot) { $Godot=Join-Path (Split-Path -Parent $project) 'Godot/Godot_v4.7.2-stable_mono_win64_console.exe' }
$bin=(Get-Command $Godot -CommandType Application -ErrorAction Stop).Source
$dir=(New-Item -ItemType Directory -Path (Join-Path $project "builds/$Label")).FullName
$log=Join-Path $dir 'monitor.log'
$stdout=Join-Path $dir 'run.log'
$stderr=Join-Path $dir 'err.log'
$seconds=if ($Sequence -eq 'continuous') { 1350 } else { 320 }
$argsGame=@('--windowed','--resolution','1600x900','--verbose','--max-fps',$FramesPerSecond,
    '--quit-after',($seconds*$FramesPerSecond),'--log-file',$log)
$hash='source'
if ($Pack) {
    $path=(Get-Item -LiteralPath $Pack).FullName
    $hash=(Get-FileHash -LiteralPath $path).Hash
    $argsGame+=@('--main-pack',$path,'--script',(Join-Path $project 'tests/mixer.gd'))
} else {
    $argsGame+=@('--path',$project,'--script','res://tests/mixer.gd')
}
$argsGame+=@('--',$Label,$Sequence)
$params=@{
    FilePath=$bin
    WorkingDirectory=$project
    ArgumentList=($argsGame | ForEach-Object { '"'+$_+'"' }) -join ' '
    PassThru=$true
    RedirectStandardOutput=$stdout
    RedirectStandardError=$stderr
    WindowStyle='Hidden'
}
$old=$env:GREAT_STEPPE_QA_DIR
try {
    $env:GREAT_STEPPE_QA_DIR=$dir.Replace('\','/')
    $proc=Start-Process @params
} finally {
    $env:GREAT_STEPPE_QA_DIR=$old
}
try {
    $watch=[Diagnostics.Stopwatch]::StartNew()
    while (-not $proc.WaitForExit(700)) {
        if ($watch.Elapsed.TotalSeconds -gt $seconds -or
            ((Test-Path -LiteralPath $stderr) -and (Select-String -LiteralPath $stderr -Pattern 'SCRIPT ERROR:|FATAL ERROR:'))) {
            $proc.Kill($true)
            Get-Content -LiteralPath $stderr -Tail 24
            throw "Audio timeout or script failure $dir"
        }
    }
    $proc.WaitForExit()
    $raw=Get-Content -LiteralPath $stdout,$stderr -Encoding utf8
    $notes=@("Mix $Sequence $FramesPerSecond fps limit | $hash")
    $notes+=@($raw -match '^(Mixer |WARNING:|ERROR:|SCRIPT ERROR:|Leaked instance|AUDIO |OpenGL )')
    $clips=@(Get-ChildItem -LiteralPath $dir -Filter '*.wav')
    $notes+=@($clips | ForEach-Object { (Get-FileHash -LiteralPath $_.FullName).Hash+' '+$_.Name })
    $notes | Set-Content -LiteralPath (Join-Path $dir 'mix.txt') -Encoding utf8
    $notes | Where-Object { $_ -match '^(Mixer |AUDIO |WARNING:|ERROR:|SCRIPT ERROR:)' }
    Write-Output "Audio $dir"
    if ($proc.ExitCode -ne 0 -or ($raw -match 'WARNING:|ERROR:|Leaked instance') -or
        -not ($raw -match '^AUDIO Device WASAPI') -or $clips.Count -eq 0 -or
        -not ($raw -match "^Mixer [1-9]\d* checks, 0 failed, $($clips.Count) clips$")) {
        throw "Audio validation failed. See $dir"
    }
    if ($Pack -and (Get-FileHash -LiteralPath $path).Hash -ne $hash) { throw 'Pack changed during capture' }
} finally { $proc.Dispose() }
