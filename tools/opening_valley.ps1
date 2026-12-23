#requires -Version 7.0
<#
.SYNOPSIS
Compare opening the configured campaign in two exported packs. The script
uses Godot with graphics and isolated settings, not either EXE's own engine.
For native timing and playability use profile_valley.ps1 and native_valley.ps1.
.EXAMPLE
pwsh -File tools/opening_valley.ps1 -Control builds/GreatSteppe-Valley-9.5.exe -Trial builds/GreatSteppe-Valley-9.6.exe
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Control,
    [Parameter(Mandatory)][string] $Trial,
    [string] $Godot=$env:GODOT_BIN,
    [ValidatePattern('^[0-9]+x[0-9]+$')][string] $Resolution='1920x1080',
    [ValidateRange(1,30)][int] $Repeats=7,
    [switch] $CheckEarlyClose
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$project=Split-Path -Parent $PSScriptRoot
if (!$Godot) { $Godot=Join-Path (Split-Path -Parent $project) 'Godot/Godot_v4.7.2-stable_mono_win64_console.exe' }
$editor=(Get-Command $Godot -CommandType Application -ErrorAction Stop).Source
# The console executable is a small launcher on Windows. Observe the
# rendering process itself, including its native peak working set.
$engine=$editor -replace '_console\.exe$','.exe'
if (!(Test-Path -LiteralPath $engine -PathType Leaf)) { throw "Godot renderer is missing at $engine" }
$script=Join-Path $project 'tests/opening.gd'
$base=Join-Path $project ('builds/opening-{0}-{1}' -f (Get-Date -Format yyyyMMdd-HHmmss),$PID)
$paths=@{control=(Get-Item -LiteralPath $Control).FullName;trial=(Get-Item -LiteralPath $Trial).FullName}
$results=[ordered]@{control=(Get-FileHash -LiteralPath $paths.control).Hash;trial=(Get-FileHash -LiteralPath $paths.trial).Hash
    godot=(& $editor --version|Out-String).Trim(); audio='Dummy'; resolution=$Resolution; runs=@()}
$reference=$null
$renderer=$null
function New-OpeningProcessInfo([string] $File,[string] $Folder) {
    $launch=[Diagnostics.ProcessStartInfo]::new($File)
    $launch.WindowStyle=[Diagnostics.ProcessWindowStyle]::Hidden
    $launch.UseShellExecute=$false
    $launch.RedirectStandardOutput=$true
    $launch.RedirectStandardError=$true
    $launch.WorkingDirectory=$folder
    foreach ($key in 'APPDATA','LOCALAPPDATA') { $launch.Environment[$key]=$folder }
    return $launch
}

foreach ($round in 1..$Repeats) {
    $order=if ($round%2) { 'control','trial' } else { 'trial','control' }
    foreach ($role in $order) {
        $folder=(New-Item -ItemType Directory -Path "$base/$round-$role").FullName
        $launch=New-OpeningProcessInfo $engine $folder
        $launch.Environment["GREAT_STEPPE_START"]=$folder
        $log=Join-Path $folder 'opening.log'
        foreach ($arg in '--windowed','--resolution',$Resolution,'--disable-vsync','--audio-driver','Dummy',
                '--main-pack',$paths[$role],'--script',$script,'--log-file',$log,'--quit-after','4100','--',"--size=$Resolution") {
            $launch.ArgumentList.Add($arg)
        }
        if ($round -eq 1) { $launch.ArgumentList.Add('--snap') }
        $run=[Diagnostics.Process]::Start($launch)
        $stdout=$run.StandardOutput.ReadToEndAsync()
        $stderr=$run.StandardError.ReadToEndAsync()
        $peak=0L
        try {
            $timer=[Diagnostics.Stopwatch]::StartNew()
            while (!$run.WaitForExit(75)) {
                if ($timer.Elapsed.TotalSeconds -gt 90) { $run.Kill($true); throw "Timeout $folder" }
                $run.Refresh()
                if (!$run.HasExited) { $peak=[Math]::Max($peak,$run.PeakWorkingSet64) }
            }
            $console=$stdout.GetAwaiter().GetResult()+[Environment]::NewLine+$stderr.GetAwaiter().GetResult()
            $console |Set-Content -LiteralPath "$folder/console.log" -Encoding utf8
            if ($console -match '(?m)^(SCRIPT ERROR|ERROR|FATAL ERROR|WARNING):') { throw "Engine error on startup or shutdown $folder" }
            $lines=Get-Content -LiteralPath $log -Encoding utf8
            $open=@($lines -match '^OPEN ')
            if ($run.ExitCode -or $peak -lt 100mb -or ($lines -match 'ERROR:|WARNING:') -or $open.Count -ne 1 -or
                $lines -notcontains 'Shutdown complete probe') { throw "Incomplete launch $folder" }
            $data=$open[0].Substring(5) |ConvertFrom-Json -AsHashtable
            if (!$reference) { $reference=$data.grid; $renderer=$data.device }
            if ($data.grid -cne $reference -or $reference -notmatch '^[0-9a-f]{64}$' -or $data.device -ne $renderer -or
                "$($data.width)x$($data.height)" -ne $Resolution -or $data.menu_ms -le 0) { throw "Map or viewport changed $folder" }
            $data.role=$role
            $data.round=$round
            $data.peak_working_set=$peak
            $results.runs+=,$data
            Write-Host "$round $role $($data.menu_ms) ms"
        } finally { $run.Dispose() }
    }
}
if ($CheckEarlyClose) {
    $results.interrupted=@()
    # The trial must have a loading scene. Exit on its first two frames,
    # before the game creates audio streams or enables the menu.
    foreach ($frame in 1,2) {
        $folder=(New-Item -ItemType Directory -Path "$base/close-$frame").FullName
        $launch=New-OpeningProcessInfo $paths.trial $folder
        $log=Join-Path $folder 'closing.log'
        foreach ($arg in '--windowed','--resolution',$Resolution,'--disable-vsync','--audio-driver','Dummy',
                '--log-file',$log,'--quit-after',"$frame") {
            $launch.ArgumentList.Add($arg)
        }
        $run=[Diagnostics.Process]::Start($launch)
        try {
            $stdout=$run.StandardOutput.ReadToEndAsync()
            $stderr=$run.StandardError.ReadToEndAsync()
            if (!$run.WaitForExit(90000)) { $run.Kill($true); throw "Timeout $folder" }
            $console=$stdout.GetAwaiter().GetResult()+[Environment]::NewLine+$stderr.GetAwaiter().GetResult()
            $console |Set-Content -LiteralPath "$folder/console.log" -Encoding utf8
            $output=(Get-Content -LiteralPath $log -Raw -Encoding utf8)+[Environment]::NewLine+$console
            if ($run.ExitCode -or $output -notmatch 'OpenGL API' -or $output -match '(?m)^(SCRIPT ERROR:|ERROR:|FATAL ERROR:|WARNING:|Shu valley loaded)') {
                throw "Early shutdown failed or campaign already running $folder"
            }
            $results.interrupted+=,[ordered]@{native=$true;quit_after=$frame;exit=$run.ExitCode
                elapsed_ms=[int]($run.ExitTime-$run.StartTime).TotalMilliseconds;warnings=0}
        } finally { $run.Dispose() }
    }
}
foreach ($role in 'control','trial') {
    if ((Get-FileHash -LiteralPath $paths[$role]).Hash -ne $results[$role]) { throw "Binary changed $role" }
    $times=@($results.runs | Where-Object role -eq $role | Select-Object -ExpandProperty menu_ms | Sort-Object)
    $results["median_ms_$role"]=($times[[Math]::Floor(($Repeats-1)/2)] + $times[[Math]::Floor($Repeats/2)])/2
}
$results |ConvertTo-Json -Depth 5 |Set-Content -LiteralPath "$base/result.json" -Encoding utf8
Write-Host "Opening results $base"
