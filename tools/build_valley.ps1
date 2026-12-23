#requires -Version 7.0
<#
.SYNOPSIS
Build and test a self-contained Windows x64 campaign from the Valley x64 preset.
.EXAMPLE
pwsh -File tools/build_valley.ps1
.NOTES
The verified EXE and ZIP are copied out of an isolated staging folder last.
Python 3.10+ (stdlib only) checks the asset inventory. Use -Masters to recheck the authoring libraries too.
-Native includes all eleven starts, cold resume, four upgrade checkpoints and twelve Windows campaign victories (PowerShell 7.4+).
Old milestones are never deleted. A repeated build uses the same versioned names.
#>
[CmdletBinding()]
param([string] $Godot=$env:GODOT_BIN, [switch] $Profile,
      [string] $Python=$env:GREAT_STEPPE_PYTHON, [switch] $Masters, [switch] $Native)

Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$project = Split-Path -Parent $PSScriptRoot
$builds = Join-Path $project 'builds'
if (-not $Godot) {
    $Godot=Join-Path (Split-Path -Parent $project) 'Godot/Godot_v4.7.2-stable_mono_win64_console.exe'
}
$engine=(Get-Command $Godot -CommandType Application -ErrorAction Stop).Source
$Python=& (Join-Path $PSScriptRoot 'verify_catalog.ps1') -Python $Python
$preset=Get-Content (Join-Path $project 'export_presets.cfg') -Encoding utf8 -Raw
if ($preset -notmatch 'export_path="builds/GreatSteppe-Valley-(\d+(?:\.\d+)+)\.exe"') { throw 'Missing campaign export version' }
$version=$Matches[1]
$name="GreatSteppe-Valley-$version"
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$stage=Join-Path $builds "package-$version-$stamp-$PID"
$inspect=Join-Path $stage 'unpacked'
[void](New-Item -ItemType Directory -Path $stage)
$exe=Join-Path $stage "$name.exe"
$zip=Join-Path $stage "$name-Windows-x64.zip"
$report=Join-Path $stage 'checks.txt'
$readme=Join-Path $project 'docs/VALLEY.txt'
$notices=Join-Path $builds 'Godot-licenses.txt'
$credits=Join-Path $project 'docs/CREDITS.txt'
$rights=Join-Path $stage 'inventory.json'
$expectedVersion=[regex]::Escape("V$version")
if ((Get-Content $readme -Raw -Encoding utf8) -notmatch "$expectedVersion\s") { throw 'Player guide version mismatch' }

function Invoke-ValleyEngine {
    param([string] $Name, [string[]] $Arguments)
    $log=Join-Path $stage "$Name.log"
    $console=Join-Path $stage "$Name-console.txt"
    & $engine --headless --path $project --log-file $log @Arguments *> $console
    $exitCode=$LASTEXITCODE
    if ($exitCode -ne 0 -or -not (Test-Path -LiteralPath $log)) { throw "$Name exited $exitCode. See $console" }
    if (Select-String -Path $log,$console -Pattern '(?:SCRIPT ERROR|ERROR|FATAL ERROR|Parse Error|Compile Error):') {
        throw "$Name failed. See $log and $console"
    }
    Write-Output "OK $Name"
}

function Export-ValleyCampaign {
    # Serialize import staging per checkout. The engine derives some IDs from
    # relative paths, so every run uses the same temporary resource names.
    $lock=[IO.File]::Open((Join-Path $builds 'valley-import.lock'),'OpenOrCreate','ReadWrite','None')
    $cache=Join-Path $project '.godot/imported'
    $prepared=Join-Path $builds 'valley-import'
    $original=Join-Path $stage 'before-export'
    $installed=[Collections.Generic.List[object]]::new()
    $conflicts=[Collections.Generic.List[string]]::new()
    try {
        Invoke-ValleyEngine 'scenes' @('--script','res://tools/stage_scenes.gd','--quit-after','120','--',(Split-Path -Leaf $stage))
        $modelList=Get-Content -LiteralPath (Join-Path $stage 'scenes.json') -Encoding utf8 -Raw|ConvertFrom-Json
        if (!$modelList.Count -or $modelList.Count -ne @(Get-ChildItem -LiteralPath (Join-Path $project 'valley/art/workshop') -File -Filter '*.glb').Count) {
            throw 'Incomplete scene inventory'
        }
        [void][IO.Directory]::CreateDirectory($original)
        foreach ($model in $modelList) {
            if ($model.name -cnotmatch '^[a-z0-9_]+\.glb-[a-z0-9]+\.scn$') {throw 'Unexpected cache filename'}
            $live=Join-Path $cache $model.name
            $stageFile=Join-Path $prepared $model.name
            $old=Join-Path $original $model.name
            if ((Get-FileHash -LiteralPath $live).Hash -ne $model.before -or (Get-FileHash -LiteralPath $stageFile).Hash -ne $model.after) {
                throw "Scene changed while staging $live"
            }
            # Atomic and reversible. Only the generated import cache is swapped.
            [IO.File]::Replace($stageFile,$live,$old)
            $installed.Add($model)
        }
        Invoke-ValleyEngine 'export' @('--export-release','Valley x64',$exe)
    } finally {
        try {
            foreach ($model in $installed) {
                $live=Join-Path $cache $model.name
                $old=Join-Path $original $model.name
                try {
                    if ((Get-FileHash -LiteralPath $live).Hash -ne $model.after) {
                        throw 'Editor reimported the source during export'
                    }
                    [IO.File]::Replace($old,$live,(Join-Path $prepared $model.name))
                    if ((Get-FileHash -LiteralPath $live).Hash -ne $model.before) { throw 'Cache restore failed' }
                } catch { $conflicts.Add("$live - $($_.Exception.Message)") }
            }
        } finally { $lock.Dispose() }
        if ($conflicts.Count) { throw "Changed cache, inspect $original. $($conflicts -join ', ')" }
    }
}

Push-Location $project
try {
    $engineVersion=(& $engine --version | Out-String).Trim()
    if ($engineVersion -notmatch '^4\.7\.2\.stable') { throw "Expected Godot 4.7.2. Found $engineVersion" }
    $revision=(git rev-parse HEAD | Out-String).Trim()
    $dirty=[bool](git status --porcelain --untracked-files=normal)
    Invoke-ValleyEngine 'import' @('--import')
    & (Join-Path $PSScriptRoot 'verify_valley.ps1') -Godot $engine | Tee-Object -FilePath $report
    Export-ValleyCampaign
    $exported=Get-Content (Join-Path $stage 'export.log') -Raw -Encoding utf8
    if ($exported -match 'res://(?:(?:docs|builds|tests|sim|tools|screenshots|output|data)/|ui/(?:game|atlas)\.|main\.tscn)') {
        throw 'Unexpected file in the Windows campaign. Inspect export.log'
    }
    foreach ($entry in 'valley/shu.bin','valley/road_marks.bin','valley/groves.bin','valley/landmarks.bin','valley/sites.json','valley/regions.json','valley/valley.tscn','valley/first_light.tscn') {
        if (-not $exported.Contains("res://$entry")) { throw "Missing export resource $entry" }
    }
    & (Join-Path $PSScriptRoot 'audit_valley.ps1') -Pack $exe -Directory $stage -Godot $engine -Python $Python -Masters:$Masters
    $audit=Get-Content -LiteralPath $rights -Raw -Encoding utf8 | ConvertFrom-Json
    if ($audit.game_sha256 -ne (Get-FileHash -LiteralPath $exe).Hash) { throw 'Asset inventory mismatch' }
    & (Join-Path $PSScriptRoot 'verify_valley.ps1') -Pack $exe -Godot $engine | Tee-Object -FilePath $report -Append
    Invoke-ValleyEngine 'notices' @('--script','res://tools/notices.gd')
    if ((Get-Content $notices -Raw -Encoding utf8) -notmatch 'Godot Engine 4\.7\.2-stable') { throw 'Invalid engine notices' }
    $payload=@($exe,$readme,$notices,$credits)
    foreach ($font in 'ptsans','ptserif') {
        $payload+=Join-Path $project "docs/licenses/$font-OFL.txt"
    }
    $hashes=[ordered]@{}
    $archive=[IO.Compression.ZipFile]::Open($zip,[IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in $payload) {
            $leaf=Split-Path -Leaf $file
            $hashes[$leaf]=(Get-FileHash -LiteralPath $file).Hash
            $entry=$archive.CreateEntry($leaf,[IO.Compression.CompressionLevel]::Optimal)
            $entry.LastWriteTime=[DateTimeOffset]::new(2000,1,1,0,0,0,[TimeSpan]::Zero)
            $inputStream=[IO.File]::OpenRead($file)
            try {
                $outputStream=$entry.Open()
                try { $inputStream.CopyTo($outputStream) } finally { $outputStream.Dispose() }
            } finally { $inputStream.Dispose() }
        }
    } finally { $archive.Dispose() }
    [IO.Compression.ZipFile]::ExtractToDirectory($zip,$inspect)
    if (@(Get-ChildItem -LiteralPath $inspect -Recurse -File).Count -ne $payload.Count) { throw 'Incorrect archive contents' }
    foreach ($leaf in $hashes.Keys) {
        if ((Get-FileHash -LiteralPath (Join-Path $inspect $leaf)).Hash -ne $hashes[$leaf]) { throw "Mismatched $leaf" }
    }
    $log=Join-Path $stage 'launch.log'
    $launch=[Diagnostics.ProcessStartInfo]::new((Join-Path $inspect "$name.exe"))
    $launch.UseShellExecute=$false
    $launch.WindowStyle=[Diagnostics.ProcessWindowStyle]::Hidden
    $launch.WorkingDirectory=$inspect
    $launch.Environment['APPDATA']=Join-Path $stage 'profile'
    $launch.Environment['LOCALAPPDATA']=$launch.Environment['APPDATA']
    foreach ($arg in '--windowed','--resolution','1280x720','--quit-after','120','--log-file',$log) { $launch.ArgumentList.Add($arg) }
    $game=[Diagnostics.Process]::Start($launch)
    try {
        if (-not $game.WaitForExit(90000)) { $game.Kill($true); throw 'Launch timeout' }
        $startup=Get-Content -LiteralPath $log -Raw -Encoding utf8
        if ($game.ExitCode -ne 0 -or $startup -notmatch "Shu valley loaded $expectedVersion " -or $startup -match '(?m)^(SCRIPT ERROR|FATAL ERROR|ERROR|WARNING):') {
            throw "Unexpected output from installed EXE. See $log"
        }
    } finally { $game.Dispose() }
    $paths=@()
    if ($Native) {
        $result=Join-Path $stage 'campaigns.txt'
        & (Join-Path $PSScriptRoot 'verify_valley.ps1') -Godot $engine -Pack (Join-Path $inspect "$name.exe") -View campaign -Resolution 1280x720 -TimeoutSeconds 420 -Native | Tee-Object -FilePath $result
        & (Join-Path $PSScriptRoot 'native_valley.ps1') -Executable (Join-Path $inspect "$name.exe") -Upgrade | Tee-Object -FilePath $result -Append
        $paths=@(Get-Content -LiteralPath $result|Where-Object {$_ -like 'Native session proof *'}|ForEach-Object {$_.Substring('Native session proof '.Length)})
        if ($paths.Count -ne 3) {throw 'Expected three native reports'}
        foreach ($i in 0,1,2) {
            $nativeReport=Get-Content -LiteralPath $paths[$i] -Raw -Encoding utf8|ConvertFrom-Json
            if ($nativeReport.sha256 -cne $hashes["$name.exe"]) {throw 'Mismatched native test result'}
            Copy-Item -LiteralPath $paths[$i] -Destination (Join-Path $stage "native-$i.json")
        }
    }
    if ($Profile) { & (Join-Path $PSScriptRoot 'profile_valley.ps1') -Executable $exe }
    $manifest=Join-Path $stage "$name-build.json"
    [ordered]@{ version=$version; commit=$revision; dirty=$dirty; engine=$engineVersion
        assets=$audit.summary; resources_sha256=$audit.resources_sha256
        import_sha256=(Get-FileHash -LiteralPath (Join-Path $stage 'scenes.json')).Hash
        inventory_sha256=(Get-FileHash -LiteralPath $rights).Hash
        native_reports=@($paths | ForEach-Object { (Get-FileHash -LiteralPath $_).Hash })
        files=$hashes; archive_sha256=(Get-FileHash -LiteralPath $zip).Hash
        tests=@(Get-Content $report | Where-Object {$_ -match 'checks'}); smoke=$startup.Trim()
    } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $manifest -Encoding utf8
    foreach ($file in $exe,$zip,$manifest) {
        Copy-Item -LiteralPath $file -Destination $builds -Force
        $copy=Join-Path $builds (Split-Path -Leaf $file)
        if ((Get-FileHash -LiteralPath $file).Hash -ne (Get-FileHash -LiteralPath $copy).Hash) { throw "Publication copy differs: $copy" }
    }
    Copy-Item -LiteralPath $rights -Destination (Join-Path $builds "$name-inventory.json") -Force
    Write-Output "Verified $name in $stage"
    Get-Content -LiteralPath $manifest -Encoding utf8
} finally { Pop-Location }
