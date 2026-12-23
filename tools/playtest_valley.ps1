#requires -Version 7.0
<#
.SYNOPSIS
Make a portable, offline Windows playtest kit and verify isolated launch paths.
.EXAMPLE
pwsh -File tools/playtest_valley.ps1 -Package builds/package-...
.NOTES
The .NET Framework launchers and seed save are private study tools. They are
not added to the game, its standalone ZIP or Steam depot. Play is opt-in.
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Package)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$compiler=(Get-Item -LiteralPath (Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe')).FullName
$source=(Get-Item -LiteralPath $Package).FullName
$root=Split-Path -Parent $PSScriptRoot
$tag=@(Get-ChildItem -LiteralPath $source -File -Filter 'GreatSteppe-Valley-*-build.json')
if ($tag.Count -ne 1) {throw 'Pass one Windows package directory'}
$info=Get-Content -LiteralPath $tag[0].FullName -Raw -Encoding UTF8|ConvertFrom-Json
if ($info.dirty -or $info.version -notmatch '^\d+\.\d+(\.\d+)?$') {throw 'Choose a verified build'}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$work=(New-Item -Path (Join-Path $root "builds/playtest-$($info.version)-$stamp-$PID") -ItemType Directory).FullName
$folder=(New-Item -Path (Join-Path $work 'study') -ItemType Directory).FullName
$content=(New-Item -Path (Join-Path $folder 'game') -ItemType Directory).FullName
$name="GreatSteppe-Valley-$($info.version).exe"
$files=@($name,'VALLEY.txt','CREDITS.txt','ptsans-OFL.txt','ptserif-OFL.txt','Godot-licenses.txt')
foreach ($item in $files) {
    Copy-Item -LiteralPath (Join-Path $source "unpacked/$item") -Destination $content
    if ((Get-FileHash -LiteralPath (Join-Path $content $item)).Hash -cne $info.files.$item) { throw "Changed $item" }
}
$programs=[ordered]@{start='01-Start.exe'; winter='02-Winter.exe'}
$parts=@('participant.txt','winter-1470.json')
$relationsHash=''
if ($info.version -eq '9.8') {
    $programs['relations']='03-Relations.exe'
    $parts+='relations-1465.json'
    $relationsHash=(Get-FileHash -LiteralPath (Join-Path $root 'docs/playtest/relations-1465.json')).Hash
}
foreach ($part in $parts) {
    Copy-Item -LiteralPath (Join-Path $root "docs/playtest/$part") -Destination $folder
}
$build=Join-Path $work 'Build.cs'
@"
internal static class Build {
    public const string Game = "$name";
    public const string Version = "$($info.version)";
    public const string Hash = "$($info.files.$name)";
    public const string RelationsHash = "$relationsHash";
}
"@ | Set-Content -LiteralPath $build -Encoding ascii
$code=Join-Path $PSScriptRoot 'playtest/Study.cs'
$receipts=[ordered]@{}
foreach ($mode in $programs.Keys) {
    $program=$programs[$mode]
    $app=Join-Path $folder $program
    $flag='/define:'+$mode.ToUpperInvariant()
    & $compiler /nologo /warnaserror+ /codepage:65001 /target:winexe /platform:x64 /optimize+ /reference:System.Windows.Forms.dll $flag "/out:$app" $code $build
    if ($LASTEXITCODE -or !(Test-Path -LiteralPath $app)) {throw 'Launcher compilation failed'}
    $receipts[$program]=(Get-FileHash -LiteralPath $app).Hash
}
$archive=Join-Path $work "Study-$($info.version).zip"
[IO.Compression.ZipFile]::CreateFromDirectory($folder,$archive)
$test=Join-Path $work 'check'
[IO.Compression.ZipFile]::ExtractToDirectory($archive,$test)
if (@(Get-ChildItem -LiteralPath $test -File -Recurse).Count -ne ($files.Count+$parts.Count+$programs.Count)) {throw 'Unexpected study payload'}
foreach ($program in $receipts.Keys) {
    $app=Join-Path $test $program
    if ((Get-FileHash -LiteralPath $app).Hash -cne $receipts[$program]) {throw 'Launcher differs'}
    $proc=Start-Process -FilePath $app -WorkingDirectory $test -ArgumentList '--check' -WindowStyle Hidden -Wait -PassThru
    try {
        if ($proc.ExitCode) {throw "Check failed $program in $test"}
    } finally { $proc.Dispose() }
}
$runs=@(Get-ChildItem -LiteralPath $test -Filter 'launch.json' -File -Recurse|Sort-Object FullName|
    ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw -Encoding utf8 |ConvertFrom-Json })
if ($runs.Count -ne $programs.Count -or (($runs.scenario|Sort-Object) -join ',') -cne (($programs.Keys|Sort-Object) -join ',')) {throw 'Missing profile'}
foreach ($run in $runs) {
    if ($run.sha256 -cne $info.files.$name -or $run.interactive -or !$run.loaded -or !$run.cleanLog -or $run.exitCode) {
        throw 'Study start failed'
    }
}
[ordered]@{ game=$name; commit=$info.commit; archive_sha256=(Get-FileHash -LiteralPath $archive).Hash
    relations_sha256=$relationsHash
    launcher_source=(Get-FileHash -LiteralPath $code).Hash; files=$receipts; runs=$runs
} |ConvertTo-Json -Depth 4|Set-Content -LiteralPath (Join-Path $work 'study.json') -Encoding utf8
Write-Output "Portable study $archive"
