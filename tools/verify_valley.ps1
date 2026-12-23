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
-TimeoutSeconds applies to each suite. By default the game executable is read as data.
-Native with -Pack -View campaign -Resolution 1280x720 exercises the V9.8 executable.
-Study with -View campaign replays and checks the four concurrent relations in the participant slot.
The older ambitions, reign, farmtrial, sortie and defeattrial replays use their original campaign rules.
-View opens an actual window and checks render dimensions, new captures, errors and completion.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()][string] $Pack,
    [string] $Godot = $env:GODOT_BIN,
    [ValidateSet('campaign','sortie','farmtrial','defeattrial','wintertrial','recovery','councils','treasury','relief','language','keys','paintings','margins','skip','people','signs','guide','welcome','options','duels','refocus','reign','ambitions','stories','grievance','occupation','provisions','markets','patrol','winterlease','grazing','unions','lands','world','archive','court','rivals','clans','trade','economy','full')][string] $View,
    [ValidateSet('1280x720','1920x1080','2560x1080','3840x2160')][string] $Resolution='1920x1080',
    [switch] $Native,
    [switch] $Study,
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
$traceView=$Pack -and $View -in @('ambitions','reign','sortie','farmtrial','defeattrial') -and $Resolution -eq '1280x720'
$campaignView=$Pack -and $View -eq 'campaign' -and $Resolution -eq '1280x720'
if ($Study -and $View -ne 'campaign') { throw 'Use -Study with -View campaign' }
if ($Native -and !($traceView -or $campaignView)) {
    throw '-Native requires -Pack -View campaign, ambitions, reign, farmtrial, sortie or defeattrial -Resolution 1280x720'
}
if ($Native -or $traceView) {
    $packHash=(Get-FileHash -LiteralPath $Pack).Hash
}
$run = "verify-valley-$mode-$(Get-Date -Format yyyyMMdd-HHmmss)-$PID"
Write-Output "Editor $editor"
if ($Pack) { Write-Output "Pack $Pack" } else { Write-Output "Source $project" }

$suites = [ordered]@{
    sovereignty = '(?m)^Sovereignty: [1-9]\d* checks, 0 failed\r?$'
    mandates = '(?m)^Mandates: [1-9]\d* checks, 0 failed\r?$'
    embassy = '(?m)^Embassy: [1-9]\d* checks, 0 failed\r?$'
    clauses = '(?m)^Clauses: [1-9]\d* checks, 0 failed\r?$'
    clans   = '(?m)^Clans: [1-9]\d* checks, 0 failed\r?$'
    language= '(?m)^Language: [1-9]\d* checks, 0 failed\r?$'
    settings= '(?m)^Settings: [1-9]\d* checks, 0 failed\r?$'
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
    councils = '(?m)^Councils: [1-9]\d* checks, 0 failed\r?$'
    stories = '(?m)^Stories: [1-9]\d* checks, 0 failed\r?$'
    ambitions= '(?m)^Ambitions: [1-9]\d* checks, 0 failed\r?$'
    shutdown= '(?m)^ExitTest: [1-9]\d* checks, 0 failed\r?\nShutdown complete menu\r?$'
    listening= '(?m)^Listening: [1-9]\d* checks, 0 failed\r?$'
    workshop= '(?m)^Workshop: [1-9]\d* checks, 0 failed\r?$'
    trade   = '(?m)^Trade: [1-9]\d* checks, 0 failed\r?$'
    treasury= '(?m)^Treasury: [1-9]\d* checks, 0 failed\r?$'
    economy = '(?m)^Economy: [1-9]\d* checks, 0 failed\r?$'
    valley  = '(?m)^Valley checks [1-9]\d*, failed 0\r?$'
}
if ($View) {
    $run = "$run-$View-$Resolution"
    $suites = [ordered]@{ valley_views = '(?m)^(?:Duels|Sortie|Farms|Refocus|Ambitions|Stories|Grievance|Occupation|Provisions|Markets|Patrol|Winter lease|Grazing|Unions|Lands|World|Archive|Court|Rivals|Clan|Silk Road|Economy|Valley) captures complete, failed false\r?$' }
    if ($View -in @('options','defeattrial','wintertrial','recovery','councils','treasury','relief','language','keys','paintings','margins','skip','people','signs','guide','welcome')) { $suites = [ordered]@{ options_views = '(?m)^Options captures complete, failed false\r?$' } }
    if ($View -eq 'campaign') { $suites = [ordered]@{ campaign_views = '(?m)^Campaign views: [1-9]\d* checks, ok\r?$' } }
    $viewArgs = @()
    if ($Study) { $viewArgs += '--study'; $run += '-study' }
    elseif ($View -eq 'campaign') { $viewArgs += @('--all-words','--portraits') }
    elseif ($View -ne 'full') { $viewArgs += "--$View" }
    $sizeArg = @{'1280x720'='--720'; '2560x1080'='--wide'; '3840x2160'='--4k'}[$Resolution]
    if ($sizeArg) { $viewArgs += $sizeArg }
    $captures = Join-Path $builds $run
    [void][IO.Directory]::CreateDirectory($captures)
}
$failed = @()
$phases = if ($View -eq 'archive') { @('archive','resume') } elseif ($View -eq 'options') { @('options','return-options') } else { @('single') }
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
    $info.EnvironmentVariables['GREAT_STEPPE_QA_CATALOG'] = Join-Path $project 'docs/localization/GreatSteppe.pot'
    $info.EnvironmentVariables['GREAT_STEPPE_FIXTURES'] = Join-Path $project 'tests/fixtures'
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    if ($View) {
        if ($Study) { $info.EnvironmentVariables['GREAT_STEPPE_STUDY_SEED'] = (Join-Path $project 'docs/playtest/relations-1465.json').Replace('\','/') }
        $info.EnvironmentVariables['GREAT_STEPPE_QA_DIR'] = $captures
        $info.EnvironmentVariables['GREAT_STEPPE_QA_TYPE'] = Join-Path $project 'tests/typography.gd'
        if ($View -in @('archive','options')) { $info.EnvironmentVariables['GREAT_STEPPE_QA_PROFILE'] = (Join-Path $builds $baseRun).Replace('\','/') }
        if ($View -in @('campaign','defeattrial','wintertrial','recovery','councils','treasury','relief','language','keys','paintings','margins','skip','people','signs','guide','welcome')) { $info.EnvironmentVariables['GREAT_STEPPE_QA_PROFILE'] = (Join-Path $captures 'profile').Replace('\','/') }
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
    $errorPattern = '(?im)^[ \t]*(?:(?:SCRIPT ERROR|ERROR|FATAL ERROR|Parse Error|Compile Error|Leaked instance):|TYPE!|WARNING: .*?(?:leak|still in use)).*$'
    $problem = [regex]::Match($report + [Environment]::NewLine + $console, $errorPattern)
    $done = [regex]::Match($report, $suites[$suite])
    if ($View -and !$problem.Success -and $code -eq 0 -and $done.Success) {
        $size = $Resolution.Split('x')
        $pattern = '(?m)^\S+ \(' + $size[0] + ', ' + $size[1] + '\) labels '
        $rendered = [regex]::Matches($report,$pattern).Count
        $images = @(Get-ChildItem -LiteralPath $captures -Filter '*.png' -File | Where-Object { $_.Name -notmatch '-detail\.png$' -and $_.Length -gt 1024 })
        if (!$rendered -or $rendered -ne $images.Count) { throw "Missing or unexpected GPU frames ($rendered reported, $($images.Count) images). See $log" }
        $validated = [regex]::Matches($report,'(?m)^Type (\S+) checked (\d+) issues 0\r?$')
        $tags = @($validated | ForEach-Object { $_.Groups[1].Value })
        $frames = [regex]::Matches($report,$pattern)
        foreach ($frame in $frames) {
            $tag = $frame.Value.Split(' ')[0]
            if ($tag -notin $tags -and !$problem.Success) { throw "Missing text layout check for $tag. See $log" }
        }
        $n = ($validated | ForEach-Object { [int]$_.Groups[2].Value } | Measure-Object -Sum).Sum
        Write-Output "$rendered frames in $captures, $n labels and buttons in $($validated.Count) clean frames"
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
if ($Native -and $campaignView) {
    if ($packHash -cne (Get-FileHash -LiteralPath $Pack).Hash) {throw 'Pack changed during UI validation'}
    if ($Study) {
        $entries=Get-Content -LiteralPath (Join-Path $captures 'samples.json') -Raw -Encoding utf8 | ConvertFrom-Json
        if ($entries.relations.sha256 -cne (Get-FileHash -LiteralPath (Join-Path $project 'docs/playtest/relations-1465.json')).Hash) {
            throw 'Study slot has changed'
        }
        [ordered]@{suite='relations';sha256=$packHash;samples=$entries} | ConvertTo-Json -Depth 6 |
            Set-Content -LiteralPath (Join-Path $captures 'review.json') -Encoding utf8
        & (Join-Path $PSScriptRoot 'native_valley.ps1') -Executable $Pack -ReviewDirectory $captures
    } else {
        & (Join-Path $PSScriptRoot 'native_valley.ps1') -Executable $Pack
        & (Join-Path $PSScriptRoot 'verify_finales.ps1') -Pack $Pack -Godot $editor
    }
}
if ($traceView) {
    $recordings=[ordered]@{}
    $seeds=if ($View -eq 'farmtrial') {301,302,303} elseif ($View -eq 'sortie') {1465} elseif ($View -eq 'defeattrial') {192} else {1223,0}
    foreach ($seed in $seeds) {
        foreach ($leaf in 'inputs.json','quick.json') {
            $key="start-$seed/$leaf"
            $recordings[$key]=(Get-FileHash -LiteralPath (Join-Path $captures $key)).Hash
        }
    }
    if ($packHash -cne (Get-FileHash -LiteralPath $Pack).Hash) {throw 'Pack changed during recording'}
    [ordered]@{sha256=$packHash; files=$recordings} |ConvertTo-Json -Depth 4|
        Set-Content -Encoding utf8 -LiteralPath (Join-Path $captures 'campaigns.json')
    if ($Native) {
        if ($View -eq 'ambitions') { & (Join-Path $PSScriptRoot 'native_valley.ps1') -Executable $Pack }
        & (Join-Path $PSScriptRoot 'native_valley.ps1') -Executable $Pack -TraceDirectory $captures
    }
}
