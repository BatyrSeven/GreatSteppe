#requires -Version 5.1
<#
.SYNOPSIS
Runs the headless campaign checks or one real GPU sequence on the project or an exported pack.
.EXAMPLE
.\tools\verify_valley.ps1
.EXAMPLE
.\tools\verify_valley.ps1 -Pack .\builds\GreatSteppe-Valley-3.4.exe -Godot 'C:\Godot\godot.exe'
.NOTES
-Godot overrides GODOT_BIN, the sibling Godot 4.7.2 install and PATH, in that order.
-TimeoutSeconds applies to each suite. The game executable is read as data, never launched.
-View opens an actual window and checks render dimensions, new captures, errors and completion.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()][string] $Pack,
    [string] $Godot = $env:GODOT_BIN,
    [ValidateSet('duels','ambitions','stories','grievance','occupation','provisions','markets','patrol','grazing','unions','lands','world','archive','court','rivals','clans','trade','economy','full')][string] $View,
    [ValidateSet('1280x720','1920x1080','2560x1080','3840x2160')][string] $Resolution='1920x1080',
    [ValidateRange(1, 3600)][int] $TimeoutSeconds = 180
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$builds = Join-Path $project 'builds'
[void][IO.Directory]::CreateDirectory($builds)
if (-not $Godot) {
    $Godot = Join-Path (Split-Path -Parent $project) 'Godot\Godot_v4.7.2-stable_mono_win64_console.exe'
    if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
        $Godot = (Get-Command -Name 'godot4','godot' -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1).Source
    }
}
if (-not $Godot) { throw 'Set GODOT_BIN or supply -Godot with the path to the Godot editor.' }
$editor = (Get-Command -Name $Godot -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source

$mode = 'source'
if ($Pack) {
    if (-not (Test-Path -LiteralPath $Pack -PathType Leaf)) { throw "Missing Valley pack $Pack" }
    $Pack = (Get-Item -LiteralPath $Pack).FullName
    $mode = 'pack'
}
$run = "verify-valley-$mode-$(Get-Date -Format yyyyMMdd-HHmmss)-$PID"
Write-Output "Editor $editor"
if ($Pack) { Write-Output "Pack $Pack" } else { Write-Output "Source $project" }

$suites = [ordered]@{
    clans   = '(?m)^Clans: [1-9]\d* checks, 0 failed\r?$'
    saves   = '(?m)^Saves: [1-9]\d* checks, 0 failed\r?$'
    rivals  = '(?m)^Rivals: [1-9]\d* checks, 0 failed\r?$'
    court   = '(?m)^Court: [1-9]\d* checks, 0 failed\r?$'
    world   = '(?m)^World: [1-9]\d* checks, 0 failed\r?$'
    frontier= '(?m)^Frontier: [1-9]\d* checks, 0 failed\r?$'
    unions  = '(?m)^Unions: [1-9]\d* checks, 0 failed\r?$'
    ranges  = '(?m)^Ranges: [1-9]\d* checks, 0 failed\r?$'
    patrols = '(?m)^Patrols: [1-9]\d* checks, 0 failed\r?$'
    markets = '(?m)^Markets: [1-9]\d* checks, 0 failed\r?$'
    provisions= '(?m)^Provisions: [1-9]\d* checks, 0 failed\r?$'
    occupation= '(?m)^Occupation: [1-9]\d* checks, 0 failed\r?$'
    stories = '(?m)^Stories: [1-9]\d* checks, 0 failed\r?$'
    ambitions= '(?m)^Ambitions: [1-9]\d* checks, 0 failed\r?$'
    shutdown= '(?m)^ExitTest: [1-9]\d* checks, 0 failed\r?\nShutdown complete menu\r?$'
    listening= '(?m)^Listening: [1-9]\d* checks, 0 failed\r?'(?m)^Workshop: [1-9]\d* checks, 0 failed\r?$'
    trade   = '(?m)^Trade: [1-9]\d* checks, 0 failed\r?$'
    economy = '(?m)^Economy: [1-9]\d* checks, 0 failed\r?$'
    valley  = '(?m)^Valley checks [1-9]\d*, failed 0\r?$'
}
if ($View) {
    $run = "$run-$View-$Resolution"
    $suites = [ordered]@{ valley_views = '(?m)^(?:Duels|Ambitions|Stories|Grievance|Occupation|Provisions|Markets|Patrol|Grazing|Unions|Lands|World|Archive|Court|Rivals|Clan|Silk Road|Economy|Valley) captures complete, failed false\r?$' }
    $viewArgs = @()
    if ($View -ne 'full') { $viewArgs += "--$View" }
    $sizeArg = @{'1280x720'='--720'; '2560x1080'='--wide'; '3840x2160'='--4k'}[$Resolution]
    if ($sizeArg) { $viewArgs += $sizeArg }
    $captures = Join-Path $builds $run
    [void][IO.Directory]::CreateDirectory($captures)
}
$failed = @()
$phases = if ($View -eq 'archive') { @('archive','resume') } else { @('single') }
$baseRun = $run
foreach ($phase in $phases) {
if ($phase -ne 'single') {
    $run = "$baseRun-$phase"
    $viewArgs[0] = "--$phase"
    $captures = Join-Path $builds $run
    [void][IO.Directory]::CreateDirectory($captures)
}
foreach ($suite in $suites.Keys) {
    $log = Join-Path $builds "$run-$suite.log"
    $arguments = @('--headless', '--log-file', $log, '--quit-after', '600')
    if ($View) { $arguments = @('--resolution',$Resolution,'--log-file',$log,'--quit-after','20000') }
    if ($Pack) {
        # Exported packs omit tests. Keep their res:// dependencies inside the selected pack.
        $arguments += @('--main-pack', $Pack, '--script', (Join-Path $project "tests/$suite.gd"))
    } else {
        $arguments += @('--path', $project, '--script', "res://tests/$suite.gd")
    }

    Write-Output "Running $suite -> $log"
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $editor
    $info.WorkingDirectory = $project
    $info.UseShellExecute = $false
    $info.EnvironmentVariables['GREAT_STEPPE_FIXTURES'] = Join-Path $project 'tests/fixtures'
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    if ($View) {
        $info.EnvironmentVariables['GREAT_STEPPE_QA_DIR'] = $captures
        if ($View -eq 'archive') { $info.EnvironmentVariables['GREAT_STEPPE_QA_PROFILE'] = (Join-Path $builds $baseRun).Replace('\','/') }
        $arguments += @('--') + $viewArgs
    }
    $info.Arguments = ($arguments | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $process = [Diagnostics.Process]::Start($info)
    try {
        # Drain both streams concurrently so long traces cannot fill a pipe and stall Godot.
        $outputTask = $process.StandardOutput.ReadToEndAsync()
        $errorTask = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
            # The Windows console editor is a launcher with a separate engine child.
            if ($PSVersionTable.PSVersion.Major -ge 7) { $process.Kill($true) }
            else { & "$env:SystemRoot\System32\taskkill.exe" /T /F /PID $process.Id | Out-Null }
            throw "$suite exceeded $TimeoutSeconds seconds. See $log"
        }
        $code = $process.ExitCode
        $console = $outputTask.Result + [Environment]::NewLine + $errorTask.Result
    } finally {
        $process.Dispose()
    }

    # A script exception or --quit-after can leave an exit code of zero.
    $report = [IO.File]::ReadAllText($log)
    $errorPattern = '(?im)^[ \t]*(?:(?:SCRIPT ERROR|ERROR|FATAL ERROR|Parse Error|Compile Error|Leaked instance):|WARNING: .*?(?:leak|still in use)).*$'
    $problem = [regex]::Match($report + [Environment]::NewLine + $console, $errorPattern)
    $done = [regex]::Match($report, $suites[$suite])
    if ($View) {
        $size = $Resolution.Split('x')
        $pattern = '(?m)^\S+ \(' + $size[0] + ', ' + $size[1] + '\) labels '
        $rendered = [regex]::Matches($report,$pattern).Count
        $images = @(Get-ChildItem -LiteralPath $captures -Filter '*.png' -File | Where-Object { $_.Name -notmatch '-detail\.png$' -and $_.Length -gt 1024 })
        if (!$rendered -or $rendered -ne $images.Count) { throw "Missing or unexpected GPU frames ($rendered reported, $($images.Count) images). See $log" }
        Write-Output "$rendered frames in $captures"
    }
    if ($code -ne 0 -or $problem.Success -or -not $done.Success) {
        [IO.File]::WriteAllText("$log.console.txt",$console)
        $failed += $suite
        Write-Warning "$suite failed (exit $code, success marker $($done.Success)) $($problem.Value)"
    } else {
        Write-Output $done.Value.Trim()
    }
}
}
if ($failed) { throw "Failed suites $($failed -join ', '). See $builds\$run-*.log" }

    workshop= '(?m)^Workshop: [1-9]\d* checks, 0 failed\r?$'
    trade   = '(?m)^Trade: [1-9]\d* checks, 0 failed\r?$'
    economy = '(?m)^Economy: [1-9]\d* checks, 0 failed\r?$'
    valley  = '(?m)^Valley checks [1-9]\d*, failed 0\r?$'
}
if ($View) {
    $run = "$run-$View-$Resolution"
    $suites = [ordered]@{ valley_views = '(?m)^(?:Duels|Ambitions|Stories|Grievance|Occupation|Provisions|Markets|Patrol|Grazing|Unions|Lands|World|Archive|Court|Rivals|Clan|Silk Road|Economy|Valley) captures complete, failed false\r?$' }
    $viewArgs = @()
    if ($View -ne 'full') { $viewArgs += "--$View" }
    $sizeArg = @{'1280x720'='--720'; '2560x1080'='--wide'; '3840x2160'='--4k'}[$Resolution]
    if ($sizeArg) { $viewArgs += $sizeArg }
    $captures = Join-Path $builds $run
    [void][IO.Directory]::CreateDirectory($captures)
}
$failed = @()
$phases = if ($View -eq 'archive') { @('archive','resume') } else { @('single') }
$baseRun = $run
foreach ($phase in $phases) {
if ($phase -ne 'single') {
    $run = "$baseRun-$phase"
    $viewArgs[0] = "--$phase"
    $captures = Join-Path $builds $run
    [void][IO.Directory]::CreateDirectory($captures)
}
foreach ($suite in $suites.Keys) {
    $log = Join-Path $builds "$run-$suite.log"
    $arguments = @('--headless', '--log-file', $log, '--quit-after', '600')
    if ($View) { $arguments = @('--resolution',$Resolution,'--log-file',$log,'--quit-after','20000') }
    if ($Pack) {
        # Exported packs omit tests. Keep their res:// dependencies inside the selected pack.
        $arguments += @('--main-pack', $Pack, '--script', (Join-Path $project "tests/$suite.gd"))
    } else {
        $arguments += @('--path', $project, '--script', "res://tests/$suite.gd")
    }

    Write-Output "Running $suite -> $log"
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $editor
    $info.WorkingDirectory = $project
    $info.UseShellExecute = $false
    $info.EnvironmentVariables['GREAT_STEPPE_FIXTURES'] = Join-Path $project 'tests/fixtures'
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    if ($View) {
        $info.EnvironmentVariables['GREAT_STEPPE_QA_DIR'] = $captures
        if ($View -eq 'archive') { $info.EnvironmentVariables['GREAT_STEPPE_QA_PROFILE'] = (Join-Path $builds $baseRun).Replace('\','/') }
        $arguments += @('--') + $viewArgs
    }
    $info.Arguments = ($arguments | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $process = [Diagnostics.Process]::Start($info)
    try {
        # Drain both streams concurrently so long traces cannot fill a pipe and stall Godot.
        $outputTask = $process.StandardOutput.ReadToEndAsync()
        $errorTask = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
            # The Windows console editor is a launcher with a separate engine child.
            if ($PSVersionTable.PSVersion.Major -ge 7) { $process.Kill($true) }
            else { & "$env:SystemRoot\System32\taskkill.exe" /T /F /PID $process.Id | Out-Null }
            throw "$suite exceeded $TimeoutSeconds seconds. See $log"
        }
        $code = $process.ExitCode
        $console = $outputTask.Result + [Environment]::NewLine + $errorTask.Result
    } finally {
        $process.Dispose()
    }

    # A script exception or --quit-after can leave an exit code of zero.
    $report = [IO.File]::ReadAllText($log)
    $errorPattern = '(?im)^[ \t]*(?:(?:SCRIPT ERROR|ERROR|FATAL ERROR|Parse Error|Compile Error|Leaked instance):|WARNING: .*?(?:leak|still in use)).*$'
    $problem = [regex]::Match($report + [Environment]::NewLine + $console, $errorPattern)
    $done = [regex]::Match($report, $suites[$suite])
    if ($View) {
        $size = $Resolution.Split('x')
        $pattern = '(?m)^\S+ \(' + $size[0] + ', ' + $size[1] + '\) labels '
        $rendered = [regex]::Matches($report,$pattern).Count
        $images = @(Get-ChildItem -LiteralPath $captures -Filter '*.png' -File | Where-Object { $_.Name -notmatch '-detail\.png$' -and $_.Length -gt 1024 })
        if (!$rendered -or $rendered -ne $images.Count) { throw "Missing or unexpected GPU frames ($rendered reported, $($images.Count) images). See $log" }
        Write-Output "$rendered frames in $captures"
    }
    if ($code -ne 0 -or $problem.Success -or -not $done.Success) {
        [IO.File]::WriteAllText("$log.console.txt",$console)
        $failed += $suite
        Write-Warning "$suite failed (exit $code, success marker $($done.Success)) $($problem.Value)"
    } else {
        Write-Output $done.Value.Trim()
    }
}
}
if ($failed) { throw "Failed suites $($failed -join ', '). See $builds\$run-*.log" }
