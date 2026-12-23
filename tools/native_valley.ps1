#requires -Version 7.4
<#
.SYNOPSIS
Exercise an unmodified exported Windows campaign across two local sessions.
.EXAMPLE
pwsh -File tools/native_valley.ps1 -Executable builds/GreatSteppe-Valley-8.0.exe
.NOTES
Requires the unpacked Windows game under builds. Uses only the created process
and a fresh per-run application data folder. No Steam, audio or editor required.
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string] $Executable)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$exe=Get-Item -LiteralPath $Executable
$project=Split-Path -Parent $PSScriptRoot
if ($exe.Name -notlike 'GreatSteppe-Valley-*.exe' -or !$exe.FullName.StartsWith("$project\builds\",[StringComparison]::OrdinalIgnoreCase)) { throw 'Expected a local Great Steppe build' }
$dir=(New-Item -ItemType Directory -Path (Join-Path $project "builds/native-$(Get-Date -Format 'yyyyMMdd-HHmmss')-$PID")).FullName
$profile=Join-Path $dir 'GreatSteppe'
$log=Join-Path $profile 'logs/godot.log'
Write-Output "Isolated Windows profile $dir"
# Input is addressed only to the HWND and process that this script starts.
# No global keyboard, foreground activation, cursor control or clipboard.
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class SteppeFrame {
    private delegate bool Visit(IntPtr handle,IntPtr param);
    [DllImport("user32.dll")] private static extern bool EnumWindows(Visit visitor, IntPtr p);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr handle,out uint pid);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] private static extern int GetClassName(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] private static extern int GetWindowText(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] private static extern uint MapVirtualKey(uint k,uint mode);
    [DllImport("user32.dll",CharSet=CharSet.Unicode,SetLastError=true)] private static extern bool PostMessage(IntPtr h,uint m,IntPtr w,IntPtr l);
    static bool Own(IntPtr h,uint id) {
        uint owner;
        return h!=IntPtr.Zero && GetWindowThreadProcessId(h,out owner)!=0 && id==owner;
    }
    public static IntPtr Find(uint id) {
        IntPtr result=IntPtr.Zero;
        EnumWindows((h,p)=>{
            if (!Own(h,id)) return true;
            var c=new StringBuilder(200);
            var t=new StringBuilder(200);
            GetClassName(h,c,200);
            GetWindowText(h,t,200);
            if (c.ToString()=="Engine" && t.ToString().StartsWith("Великая степь · 1465 · V")) result=h;
            return true;
        },IntPtr.Zero);
        return result;
    }
    public static void Press(IntPtr h,uint id,uint key) {
        if (!Own(h,id)) throw new Exception("Lost game window");
        long scan=MapVirtualKey(key,0);
        long data=1|(scan<<16);
        if (!PostMessage(h,0x100,(IntPtr)key,(IntPtr)data) || !PostMessage(h,0x101,(IntPtr)key,(IntPtr)(data|0xc0000000L)))
            throw new Exception("Post key failed");
    }
    public static void Close(IntPtr h,uint id) {
        if (!Own(h,id) || !PostMessage(h,0x10,IntPtr.Zero,IntPtr.Zero)) throw new Exception("Close window failed");
    }
}
'@
$sandbox=@{ APPDATA=$dir; LOCALAPPDATA=$dir }
$timeline=[Collections.Generic.List[object]]::new()
$binary=(Get-FileHash -LiteralPath $exe.FullName).Hash
$quick=Join-Path $profile 'campaigns/quick.json'
$summer=Join-Path $profile 'campaigns/auto-2.json'
$autumn=Join-Path $profile 'campaigns/auto-3.json'
$stepTime=[Diagnostics.Stopwatch]::StartNew()

function Send-CampaignKey {
    param([uint32] $VirtualKey,[int] $Settle=180)
    if ($game.HasExited) {throw "Premature exit at $phase"}
    [SteppeFrame]::Press($window,$game.Id,$VirtualKey)
    Start-Sleep -Milliseconds $Settle
}

function Read-CampaignProof {
    param([string] $Name,[string] $Path,[int] $Season,[long] $After=0)
    $limit=[datetime]::UtcNow.AddSeconds(12)
    while ([datetime]::UtcNow -lt $limit -and !$game.HasExited) {
        if (Test-Path -LiteralPath $Path -PathType Leaf) {
            $record=Get-Content -LiteralPath $Path -Encoding utf8 -Raw | ConvertFrom-Json -AsHashtable
            if ($record.time -gt $After) {
                $state=$record.body | ConvertFrom-Json -AsHashtable -Depth 100
                if ($state.core.season -ne $Season) { throw "$Name season $($state.core.season), expected $Season" }
                $timeline.Add([ordered]@{
                    event=$Name; process=$game.Id; season=$Season; schema=$record.version
                    gold=$state.centres.gold; forces=$state.core.forces.Count; guide=$state.view.advice
                    seed=$state.petitions.seed; ms=$stepTime.ElapsedMilliseconds
                    hash=(Get-FileHash -LiteralPath $Path).Hash
                })
                Write-Host "$Name season $Season, gold $($state.centres.gold), advice $($state.view.advice)"
                Copy-Item -LiteralPath $Path -Destination (Join-Path $dir "$Name.json")
                return $record
            }
        }
        Start-Sleep -Milliseconds 100
    }
    throw "No new save for $Name in $dir"
}

function Compare-CampaignProof {
    param([string] $Name,$Before,$After)
    if ($Before.body -ceq $After.body) { Write-Host "Identical state $Name";return }
    $a=$Before.body|ConvertFrom-Json -AsHashtable -Depth 100
    $b=$After.body|ConvertFrom-Json -AsHashtable -Depth 100
    $changed=@(foreach ($k in $a.Keys) {
        if (($a[$k] | ConvertTo-Json -Depth 100 -Compress) -cne ($b[$k]|ConvertTo-Json -Depth 100 -Compress)) { $k }
    })
    throw "Changed state $Name ($($changed -join ', '))"
}

function Advance-Campaign {
    Send-CampaignKey 0x54 450
    Send-CampaignKey 0x20 300
}

foreach ($phase in 'start','resume') {
    if (Test-Path -LiteralPath $log) { throw 'Launch log still exists' }
    $game=Start-Process -FilePath $exe.FullName -WindowStyle Hidden -ArgumentList '--windowed --resolution 1280x720 --audio-driver Dummy --max-fps 30 --disable-vsync' -PassThru -WorkingDirectory $exe.DirectoryName -Environment $sandbox
    $window=[IntPtr]::Zero
    try {
        $until=[datetime]::UtcNow.AddSeconds(60)
        while ([datetime]::UtcNow -lt $until -and !$game.HasExited) {
            if (Test-Path -LiteralPath $log -PathType Leaf) {
                $window=[SteppeFrame]::Find($game.Id)
                if ($window -ne [IntPtr]::Zero) {break}
            }
            Start-Sleep -Milliseconds 150
        }
        if ($window -eq [IntPtr]::Zero) { throw "No isolated game window at $phase" }
        Start-Sleep -Milliseconds 1250
        Send-CampaignKey 0x0d 900
        Send-CampaignKey 0x74 300
        if ($phase -eq 'start') {
            $first=Read-CampaignProof 'spring' $quick 0
            Advance-Campaign
            $auto=Read-CampaignProof 'summer' $summer 1
            if ($first.time -ge $auto.time) {throw 'No progress'}
        } else {
            $again=Read-CampaignProof 'resumed' $quick 1 $auto.time
            Compare-CampaignProof 'resume' $auto $again
            $prior=Read-CampaignProof 'backup' "$quick.bak" 0
            Compare-CampaignProof 'backup' $first $prior
            Advance-Campaign
            $next=Read-CampaignProof 'autumn' $autumn 2
            # F9, Tab to the affirmative command, Enter. Reload the summer save.
            Send-CampaignKey 0x78 400
            Send-CampaignKey 0x09
            Send-CampaignKey 0x0d 550
            Send-CampaignKey 0x74 300
            $loaded=Read-CampaignProof 'quickload' $quick 1 $next.time
            Compare-CampaignProof 'quickload' $again $loaded
            Advance-Campaign
            $repeat=Read-CampaignProof 'repeated' $autumn 2 $next.time
            Compare-CampaignProof 'replay' $next $repeat
        }
        [SteppeFrame]::Close($window,$game.Id)
        if (!$game.WaitForExit(25000)) { throw "Exit timeout at $phase" }
        $message=Get-Content -LiteralPath $log -Encoding utf8 -Raw
        if ($game.ExitCode -or $message -notmatch 'Shu valley loaded V' -or $message -notmatch 'Shutdown complete window' -or $message -match '(?m)^(?:SCRIPT ERROR|FATAL ERROR|ERROR|WARNING):') {
            throw "Invalid $phase exit or log. See $log"
        }
        $timeline.Add([ordered]@{event="$phase-exit"; process=$game.Id; code=$game.ExitCode; ms=$stepTime.ElapsedMilliseconds; output=$message.Trim()})
        Move-Item -LiteralPath $log -Destination (Join-Path $dir "$phase.log")
    } finally {
        if (!$game.HasExited) {
            if ($window -ne [IntPtr]::Zero) {
                [SteppeFrame]::Close($window,$game.Id)
                [void]$game.WaitForExit(10000)
            }
            if (!$game.HasExited) { $game.Kill($true) }
        }
        $game.Dispose()
    }
}
if ($binary -ne (Get-FileHash -LiteralPath $exe.FullName).Hash) { throw 'Binary changed during run' }
$report=Join-Path $dir 'verified.json'
[ordered]@{build=$exe.Name; sha256=$binary; resolution='1280x720'; audio='Dummy'
    checks=@('resume','backup','quickload','replay'); timeline=$timeline
} |ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding utf8
Write-Output "Native session proof $report"
