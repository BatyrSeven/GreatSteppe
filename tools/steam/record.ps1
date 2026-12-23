#requires -Version 7.4
<#
.SYNOPSIS
Capture Steam footage from a verified Windows package and two sets of input recordings.
.NOTES
Use the output of build_valley.ps1 -Native and verify_valley.ps1 -View sortie -Resolution 1280x720.
No game scripts or resources are imported from the working tree. One external SceneTree issues
input through the viewport. A new directory per take keeps the real user profile untouched.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Package,
    [Parameter(Mandatory)][string] $VictoryDirectory,
    [Parameter(Mandatory)][string] $SortieDirectory,
    [Parameter(Mandatory)][string] $Output,
    [string] $Godot=$env:GODOT_BIN,
    [ValidateSet('parade','crossing','fight','pact','inheritance','merchants','frost','title')]
    [string[]] $Take=@('parade','crossing','merchants','pact','fight','frost','inheritance','title'),
    [ValidateSet('png','avi','photos')][string] $Format='png',
    [ValidateRange(30,7200)][int] $TimeoutSeconds=2400
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$project=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (!$Godot) { $Godot=Join-Path (Split-Path -Parent $project) 'Godot/Godot_v4.7.2-stable_mono_win64.exe' }
$engine=(Get-Command $Godot -CommandType Application).Source
$director=Join-Path $PSScriptRoot 'session.gd'
$baseDir=[IO.Path]::GetFullPath($Output, (Get-Location).Path)
if(!$baseDir.StartsWith("$project\builds\",[StringComparison]::OrdinalIgnoreCase)) { throw 'Choose a new capture directory under builds' }
[void][IO.Directory]::CreateDirectory($baseDir)
$logs=@(Get-ChildItem -LiteralPath $Package -Filter 'GreatSteppe-Valley-*-build.json' -File)
if($logs.Count -ne 1) { throw 'Expected one Windows package' }
$manifest=Get-Content -LiteralPath $logs[0].FullName -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
if($manifest.dirty -or $manifest.native_reports.Count -lt 2) {throw 'Supply a clean Windows build with native records'}
$leaf="GreatSteppe-Valley-$($manifest.version).exe"
$source=Join-Path $Package "unpacked/$leaf"
$hash=$manifest.files[$leaf]
function Confirm-SteppeFile([string]$Path,[string]$Expected) {
    if (!$Expected -or (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -cne $Expected) { throw "File check failed for $Path" }
}
Confirm-SteppeFile $source $hash
$victory=Join-Path $VictoryDirectory 'verified.json'
Confirm-SteppeFile $victory $manifest.native_reports[1]
$proof=Get-Content -LiteralPath $victory -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
$sortie=Get-Content -LiteralPath (Join-Path $SortieDirectory 'campaigns.json') -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
if($proof.sha256 -cne $hash -or $sortie.sha256 -cne $hash) {throw 'Inconsistent build in battle or campaign trace'}
$initial='start-1465/quick.json'
$from=@{parade=$initial; crossing=$initial; fight=$initial; pact='oath-4'; inheritance='oath-20'; merchants='trade-9'; frost='oath-2'; title=''}
$directed=(Get-FileHash -LiteralPath $director).Hash
foreach ($name in $Take) {
    $folder=Join-Path $baseDir $name.ToLowerInvariant()
    if(Test-Path -LiteralPath $folder) { throw "Take already exists at $folder" }
    [void](New-Item -ItemType Directory -Path $folder)
    $private=Join-Path $folder 'Campaign.exe'
    Copy-Item -LiteralPath $source -Destination $private
    Confirm-SteppeFile $private $hash
    $inputSave=$from[$name]
    $saveHash=''
    if ($inputSave) {
        if($inputSave -eq $initial) {
            $origin=Join-Path $SortieDirectory $inputSave
            $saveHash=$sortie.files[$inputSave]
        } else {
            $origin=Join-Path $VictoryDirectory "$inputSave.json"
            $snap=@($proof.timeline|Where-Object {$_.event -ceq $inputSave})
            if($snap.Count -ne 1){ throw "Missing representative save $inputSave" }
            $saveHash=$snap[0].hash
        }
        $profile=[IO.Directory]::CreateDirectory((Join-Path $folder 'GreatSteppe/campaigns'))
        $quick=Join-Path $profile.FullName 'quick.json'
        Copy-Item -LiteralPath $origin -Destination $quick
        Confirm-SteppeFile $quick $saveHash
    }
    # The editor's 1360x803 override otherwise takes precedence in movie mode.
    @'
[display]

window/size/window_width_override=1920
window/size/window_height_override=1080

[editor]

movie_writer/movie_file=""
movie_writer/video_quality=0.977
'@ | Set-Content -LiteralPath (Join-Path $folder 'override.cfg') -Encoding utf8
    $log=Join-Path $folder 'studio.log'
    $movie=Join-Path $folder "film.$Format"
    Confirm-SteppeFile $director $directed
    $opt=[Diagnostics.ProcessStartInfo]::new($engine)
    $opt.WindowStyle=[Diagnostics.ProcessWindowStyle]::Hidden
    $opt.UseShellExecute=$false
    $opt.WorkingDirectory=$folder
    $opt.Environment['APPDATA']=$folder
    $opt.Environment['LOCALAPPDATA']=$folder
    $arguments=@('--path',$folder,'--main-pack',$private,'--script',$director,'--windowed','--resolution','1920x1080',
        '--disable-vsync','--fixed-fps','30','--log-file',$log,'--quit-after','2550')
    if($Format -eq 'photos') { $arguments+=@('--audio-driver','Dummy') } else { $arguments+=@('--write-movie',$movie) }
    $arguments+=@('--',$folder,$name.ToLowerInvariant())
    foreach ($arg in $arguments){ $opt.ArgumentList.Add($arg.Replace('\','/')) }
    Write-Output "Capture $name $Format from $inputSave in $folder"
    $task=[Diagnostics.Process]::Start($opt)
    try {
        if(!$task.WaitForExit(1000*$TimeoutSeconds)) { $task.Kill($true); throw "Movie timeout $name" }
        $logText=Get-Content -LiteralPath $log -Raw -Encoding utf8
        if($task.ExitCode -ne 0 -or $logText -match '(?m)^(?:SCRIPT ERROR|FATAL ERROR|ERROR|WARNING):' -or
            !$logText.Contains("REEL COMPLETE $($name.ToLowerInvariant()) ") -or !$logText.Contains('Shutdown complete window') -or
            !$logText.Contains("Shu valley loaded V$($manifest.version) ")) { throw "Bad capture. See $log" }
    } finally { $task.Dispose() }
    $labels=Join-Path $folder 'edits.json'
    $edits=Get-Content -LiteralPath $labels -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
    $frames=$edits[-1].frame
    if ($edits[-1].label -ne 'end' -or $frames -lt 1) { throw "Missing end marker $labels" }
    foreach ($mark in $edits) {
        if(!$mark.Contains('file')) {continue}
        Confirm-SteppeFile (Join-Path $folder $mark.file) $mark.sha256
        if($Format -eq 'png') {
            $picture='film{0:D8}.png' -f ($mark.frame-1)
            Confirm-SteppeFile (Join-Path $folder $picture) $mark.sha256
        }
    }
    if ($Format -eq 'png') {
        $pictures=@(Get-ChildItem -File -LiteralPath $folder -Filter 'film????????.png')
        if ($pictures.Count -lt $frames -or !(Test-Path -LiteralPath (Join-Path $folder 'film.wav'))) {throw 'Incomplete sequence'}
    }
    if ($Format -eq 'avi' -and (Get-Item -LiteralPath $movie).Length -ge 4GB) { throw 'AVI too large' }
    Confirm-SteppeFile $private $hash
    [ordered]@{name=$name.ToLowerInvariant(); format=$Format; fps=30; width=1920; height=1080; frames=$frames
        commit=$manifest.commit; version=$manifest.version; package=$hash; director=$directed
        record=$inputSave; record_sha256=$saveHash; markers_sha256=(Get-FileHash -LiteralPath $labels).Hash
        engine=($logText -split '\r?\n')[0]; log_sha256=(Get-FileHash -LiteralPath $log).Hash
    }|ConvertTo-Json | Set-Content -LiteralPath (Join-Path $folder 'capture.json') -Encoding utf8
    Write-Output "Verified $name $frames frames"
}
