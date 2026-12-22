#requires -Version 5.1
<#
.SYNOPSIS
Runs the headless Shu economy and gameplay suites on a previously imported project or an export.
.EXAMPLE
.\tools\verify_valley.ps1
.EXAMPLE
.\tools\verify_valley.ps1 -Pack .\builds\GreatSteppe-Valley-3.4.exe -Godot 'C:\Godot\godot.exe'
.NOTES
-Godot overrides GODOT_BIN, the sibling Godot 4.7.2 install and PATH, in that order.
-TimeoutSeconds applies to each suite. The game executable is read as data, never launched.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()][string] $Pack,
    [string] $Godot = $env:GODOT_BIN,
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
    trade   = '(?m)^Trade: [1-9]\d* checks, 0 failed\r?$'
    economy = '(?m)^Economy: [1-9]\d* checks, 0 failed\r?$'
    valley  = '(?m)^Valley checks [1-9]\d*, failed 0\r?$'
}
$failed = @()
foreach ($suite in $suites.Keys) {
    $log = Join-Path $builds "$run-$suite.log"
    $arguments = @('--headless', '--log-file', $log, '--quit-after', '600')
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
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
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
    $errorPattern = '(?im)^[ \t]*(?:SCRIPT ERROR|ERROR|FATAL ERROR|Parse Error|Compile Error):.*$'
    $problem = [regex]::Match($report + [Environment]::NewLine + $console, $errorPattern)
    $done = [regex]::Match($report, $suites[$suite])
    if ($code -ne 0 -or $problem.Success -or -not $done.Success) {
        $failed += $suite
        Write-Warning "$suite failed (exit $code, success marker $($done.Success)) $($problem.Value)"
    } else {
        Write-Output $done.Value.Trim()
    }
}
if ($failed) { throw "Failed suites $($failed -join ', '). See $builds\$run-*.log" }
