#requires -Version 7.0
<#
.SYNOPSIS
Measure rendered frames in the exported game, with warm-up and no frame cap.
.DESCRIPTION
-FreshProfile gives each trial an isolated profile and a byte-identical EXE
under a new name. This may miss an application-specific driver cache. It does
not clear system caches or guarantee cold disk reads.
.EXAMPLE
pwsh -File tools/profile_valley.ps1 -Executable builds/GreatSteppe-Valley-3.5.exe
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Executable,
    [ValidatePattern('^\d+x\d+$')][string] $Resolution = '1920x1080',
    [ValidateRange(1,12)][int] $Repeats = 3,
    [switch] $Motion,
    [switch] $Winter,
    [switch] $Flight,
    [switch] $Courts,
    [switch] $FreshProfile,
    [ValidateRange(1,200)][double] $BudgetMs = 16.67
)
$ErrorActionPreference='Stop'
$exe = Get-Item -LiteralPath $Executable
$hash = (Get-FileHash -LiteralPath $exe.FullName).Hash
$builds = Join-Path (Split-Path -Parent $PSScriptRoot) 'builds'
[void][IO.Directory]::CreateDirectory($builds)
$base = Join-Path $builds ("perf-{0}-{1}-{2}-{3}" -f $exe.BaseName,$Resolution,(Get-Date -Format yyyyMMdd-HHmmss),$PID)
if ($Winter) { $base += '-winter' }
$expected='valley,near,atlas,region'
if ($Motion) {
    $base += '-motion'
    $expected='orbit,ascend,survey,descend'
}
if ($Flight) {
    if ($Motion -or $Winter) { throw 'Select the spring flight test on its own' }
    $base += '-flight'
    $expected='river,eagle,talas,pass'
}
if ($Courts) {
    if ($Winter -or $Motion -or $Flight) {throw 'Profile campaign screens separately'}
    $base+='-courts'
    $expected='army-layer,trade-layer,relations,review'
}
if ($FreshProfile) { $base += '-fresh' }
$trials = @()
foreach ($i in 1..$Repeats) {
    $log = "$base-$i.log"
    $arguments = @('--windowed','--resolution',$Resolution,'--disable-vsync','--max-fps','0',
        '--quit-after','6000','--log-file',('"' + $log + '"'),'--','--benchmark',"--measure-size=$Resolution")
    if ($Flight) { $arguments += '--flight' }
    if ($Motion) { $arguments += '--motion' }
    if ($Winter) { $arguments += '--winter' }
    if ($Courts) { $arguments += '--courts' }
    $job = [Diagnostics.ProcessStartInfo]::new($exe.FullName)
    $job.UseShellExecute = $false
    $job.RedirectStandardError = $true
    $job.RedirectStandardOutput = $true
    $job.WindowStyle = [Diagnostics.ProcessWindowStyle]::Hidden
    $job.WorkingDirectory = $exe.DirectoryName
    $job.Arguments = $arguments -join ' '
    if ($FreshProfile) {
        $root = (New-Item -ItemType Directory -Path "$base-$i").FullName
        $job.FileName = Join-Path $root ("Steppe-{0}.exe" -f [Guid]::NewGuid().ToString('N'))
        Copy-Item -LiteralPath $exe.FullName -Destination $job.FileName
        if ((Get-FileHash -LiteralPath $job.FileName).Hash -ne $hash) { throw 'Different binary in fresh profile' }
        $job.WorkingDirectory = $root
        foreach ($key in 'APPDATA','LOCALAPPDATA') { $job.Environment[$key] = $root }
    }
    $p = [Diagnostics.Process]::Start($job)
    try {
        $stderr = $p.StandardError.ReadToEndAsync()
        $stdout = $p.StandardOutput.ReadToEndAsync()
        $peak = 0L
        $timer = [Diagnostics.Stopwatch]::StartNew()
        while (-not $p.WaitForExit(250)) {
            if ($timer.Elapsed.TotalSeconds -gt 180) {
                $p.Kill($true)
                throw "Benchmark timed out. See $log"
            }
            $p.Refresh()
            if (-not $p.HasExited) { $peak = [Math]::Max($peak, $p.PeakWorkingSet64) }
        }
        # Godot closes the file logger before ObjectDB reports leaks.
        $console = $stdout.GetAwaiter().GetResult() + [Environment]::NewLine + $stderr.GetAwaiter().GetResult()
        $console | Set-Content -LiteralPath "$log.console" -Encoding utf8
        if ($console -match '(?m)^(SCRIPT ERROR|ERROR|FATAL ERROR|WARNING):') { throw "Engine warning or error. See $log.console" }
        $lines = Get-Content -LiteralPath $log -Encoding utf8
        if ($p.ExitCode -ne 0 -or ($lines -match '^(SCRIPT ERROR|ERROR|FATAL ERROR|WARNING):') -or $lines -notcontains 'BENCH_DONE') {
            throw "Incomplete benchmark. See $log"
        }
        $device = ($lines -match '^BENCH ' -replace '^BENCH ','') | ConvertFrom-Json
        $samples = @(($lines -match '^FRAME ' -replace '^FRAME ','') | ConvertFrom-Json)
        if ($device.debug -or $device.vsync -ne 0 -or $device.fps_limit -ne 0 -or "$($device.width)x$($device.height)" -ne $Resolution) {
            throw "Unexpected debug mode, frame cap, VSync or resolution. See $log"
        }
        if (($samples.view -join ',') -ne $expected -or ($samples | Where-Object { $_.frames -ne 240 -or $_.p95 -le 0 -or $_.draws -le 0 })) {
            throw "Missing frames, draws or views. See $log"
        }
        if ($null -ne $device.render_scale -and ($device.render_scale -ne 1 -or ($samples | Where-Object { "$($_.width)x$($_.height)" -ne $Resolution -or $_.render_scale -ne 1 }))) {
            throw "Unexpected scaling or resize during measurement. See $log"
        }
        if ($Courts -and (!$device.courts -or ($samples | Where-Object { $_.first_draw_ms -le 0 }))) {
            throw "Missing UI activation timing. See $log"
        }
        if ($Winter -and (!$device.winter -or ($samples | Where-Object { $_.frost -ne 1 }))) {
            throw "Missing winter conditions. See $log"
        }
        if ($Flight -and ($samples | Where-Object { $_.tracked -ne $_.frames })) {
            throw "Subject left the frame. See $log"
        }
        if (($Motion -or $Flight) -and ($samples | Where-Object { $_.peaks.Count -ne 6 -or $_.peak_draws -le 0 })) {
            throw "Missing motion diagnostics. See $log"
        }
        $trial = @{ run=$i; device=$device; samples=$samples; peak_working_set=$peak }
        if ($FreshProfile) {
            $trial.fresh_exe = Split-Path $job.FileName -Leaf
            if (!(Test-Path -LiteralPath (Join-Path $root 'GreatSteppe') -PathType Container)) { throw 'Missing isolated profile' }
        }
        $trials += $trial
        $samples | Format-Table -Property view,avg,p95,p99,worst,draws,primitives,over_60
    } finally { $p.Dispose() }
}
if ((Get-FileHash -LiteralPath $exe.FullName).Hash -ne $hash) { throw 'Executable changed during measurement' }
@{sha256=$hash; name=$exe.Name; budget_ms=$BudgetMs; trials=$trials} |
    ConvertTo-Json -Depth 6 | Set-Content -LiteralPath "$base.json" -Encoding utf8
Write-Output "Summary $base.json"
if ($trials.samples | Where-Object { $_.p95 -gt $BudgetMs }) { throw "p95 exceeded $BudgetMs ms" }
