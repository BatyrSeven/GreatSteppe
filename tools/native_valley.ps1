#requires -Version 7.4
<#
.SYNOPSIS
Exercise an unmodified exported Windows campaign across two local sessions.
.EXAMPLE
pwsh -File tools/native_valley.ps1 -Executable builds/GreatSteppe-Valley-9.8.exe
.EXAMPLE
pwsh -File tools/native_valley.ps1 -Executable builds/GreatSteppe-Valley-9.7.exe -TraceDirectory builds/verify-valley-pack-...-ambitions-1280x720
.EXAMPLE
pwsh -File tools/native_valley.ps1 -Executable builds/GreatSteppe-Valley-9.7.exe -Upgrade
.NOTES
-ReviewDirectory verifies the eight optional manual saves and plays through
both endings from isolated copies, including the election and continuation.
-Upgrade checks the V9.7 checkpoint, a V8 winter, a V9.4 levy and a V9.5 governor.
In V9.8 the default run starts all eleven offices, cancels and negotiates
one trade agreement and tests cold restart, backup, load and replay.
The review directory made by verify_finales.ps1 covers all twelve victories.
-ReplayFps sets the frame cap of a replay. Replays record input times and window responses. Battles include FPS.
-PaceSeconds leaves the real renderer running between each turn of a replay.
Eighteen seconds per turn in two 200-turn campaigns adds two hours of play.
-AutumnTrial rehearses a busy autosave and resumes an actual V9.0 checkpoint.
-WinterTrial checks the optional 1470 playtest save, losses and the fair.
-TraceDirectory replays the most recent supplied campaign recordings instead of
the two-session quicksave check. The farmtrial recording starts all three choices
from the same autumn save with raiders at Sarybulak. Other recordings start
with a clean seeded save.
Make fresh recordings after changes to the replay format. Each recorded season
requires the SHA-256 of all simulation fields, with only the view set to {}.
A sortie recording includes a real-time duel and post-battle inspection.
A defeattrial recording plays to 1497, checks two losses, restarts and rescues.
A reign recording continues through 200 seasons, including all council votes.
Requires the unpacked Windows game under builds. Uses only the created process
and a fresh per-run application data folder. No Steam, audio or editor required.
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string] $Executable,[string] $TraceDirectory,[string] $ReviewDirectory,
      [switch] $Upgrade, [switch] $AutumnTrial, [switch] $WinterTrial, [switch] $SkipDuel, [ValidateRange(0,300)][int] $PaceSeconds=0,
      [ValidateRange(4,240)][int] $ReplayFps=30)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$exe=Get-Item -LiteralPath $Executable
$project=Split-Path -Parent $PSScriptRoot
$isDepot=$exe.Name -eq 'GreatSteppe.exe' -and $exe.Directory.Name -eq 'content'
if ((!$isDepot -and $exe.Name -notlike 'GreatSteppe-Valley-*.exe') -or !$exe.FullName.StartsWith("$project\builds\",[StringComparison]::OrdinalIgnoreCase)) { throw 'Expected a local Great Steppe build' }
if ($isDepot) {
    $manifest=Join-Path $exe.Directory.Parent.FullName 'manifest.json'
    $depot=Get-Content -LiteralPath $manifest -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
    if ($depot.launch -cne $exe.Name -or $depot.package.exe_sha256 -cne (Get-FileHash -LiteralPath $exe.FullName).Hash) {
        throw 'Wrong executable in the local preview folder'
    }
}
$dir=(New-Item -ItemType Directory -Path (Join-Path $project "builds/native-$(Get-Date -Format 'yyyyMMdd-HHmmss')-$PID")).FullName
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
    [DllImport("user32.dll",CharSet=CharSet.Unicode)]
    private static extern IntPtr SendMessageTimeout(IntPtr h,uint msg,IntPtr w,IntPtr l,uint flags,uint ms,out IntPtr data);
    public static bool Ready(IntPtr h,uint id) {
        IntPtr result;
        // WM_NULL must pass the window's message loop, including after shader compilation.
        // Allow a full frame at the deliberately slow 4 Hz diagnostic setting.
        return Own(h,id) && SendMessageTimeout(h,0,IntPtr.Zero,IntPtr.Zero,3,375,out result)!=IntPtr.Zero;
    }
    static bool Own(IntPtr h,uint id) {
        uint owner;
        return h!=IntPtr.Zero && GetWindowThreadProcessId(h,out owner)!=0 && id==owner;
    }
    public static void BusyCopy(string path) {
        var hold = System.IO.File.Open(path,System.IO.FileMode.Open,System.IO.FileAccess.Read,System.IO.FileShare.None);
        System.Threading.Tasks.Task.Delay(660).ContinueWith(task => hold.Dispose());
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
    // A posted key pair or mouse-up can still be in the queue while the game
    // builds a panel. A synchronous WM_NULL can overtake a posted message.
    // Require two separate responses before continuing the script. Do not
    // retry gameplay commands. Only the resulting game state proves delivery.
    public static long ResponseTime(IntPtr h,uint id) {
        var elapsed=System.Diagnostics.Stopwatch.StartNew();
        int replies=0;
        do {
            System.Threading.Thread.Sleep(15);
            replies=Ready(h,id) ? replies+1 : 0;
            if (replies==2) return elapsed.ElapsedMilliseconds;
        } while (Own(h,id) && elapsed.ElapsedMilliseconds<8000);
        throw new Exception("Game stopped responding after a command");
    }
    public static void Press(IntPtr h,uint id,uint key) {
        if (!Own(h,id)) throw new Exception("Lost game window");
        long scan=MapVirtualKey(key,0);
        long data=1|(scan<<16);
        if (key==0x24) data|=1L<<24;
        if (!PostMessage(h,0x100,(IntPtr)key,(IntPtr)data) || !PostMessage(h,0x101,(IntPtr)key,(IntPtr)(data|0xc0000000L)))
            throw new Exception("Post key failed");
    }
    [StructLayout(LayoutKind.Sequential)] private struct Bounds { public int Left,Top,Right,Bottom; }
    [DllImport("user32.dll")] private static extern bool GetClientRect(IntPtr handle,out Bounds area);
    public static void Click(IntPtr h,uint id,int x,int y) {
        Click(h,id,x,y,false);
    }
    // Keep a hover, press and release distinct on a renderer running at 30 Hz.
    // Never deliver a second press if a frame takes longer than expected.
    static void Settle(IntPtr h,uint id) {
        var elapsed=System.Diagnostics.Stopwatch.StartNew();
        do {
            System.Threading.Thread.Sleep(52);
            if (Ready(h,id)) return;
        } while(Own(h,id) && elapsed.ElapsedMilliseconds<6000);
        throw new Exception("Game failed to respond during a click");
    }
    public static void Click(IntPtr h,uint id,int x,int y,bool right) {
        Bounds area;
        if (!Own(h,id) || !GetClientRect(h,out area) || area.Right!=1280 || area.Bottom!=720)
            throw new Exception("Expected a 1280 by 720 game window");
        if (x<0 || x>=1280 || y<0 || y>=720) throw new Exception("Point outside campaign");
        IntPtr point=(IntPtr)(x|(y<<16));
        if (!PostMessage(h,0x200,IntPtr.Zero,point)) throw new Exception("Post hover failed");
        Settle(h,id);
        if (!PostMessage(h,right ? 0x204u : 0x201u,(IntPtr)(right ? 2 : 1),point)) throw new Exception("Post press failed");
        Settle(h,id);
        if (!PostMessage(h,right ? 0x205u : 0x202u,IntPtr.Zero,point)) throw new Exception("Post release failed");
    }
    public static void Close(IntPtr h,uint id) {
        if (!Own(h,id) || !PostMessage(h,0x10,IntPtr.Zero,IntPtr.Zero)) throw new Exception("Close window failed");
    }
}
'@
$timeline=[Collections.Generic.List[object]]::new()
$binary=(Get-FileHash -LiteralPath $exe.FullName).Hash
$stepTime=[Diagnostics.Stopwatch]::StartNew()
$lastResponse=0L

function Send-CampaignKey {
    param([uint32] $VirtualKey,[int] $Settle=180)
    if ($game.HasExited) {throw "Premature exit at $phase"}
    [SteppeFrame]::Press($window,$game.Id,$VirtualKey)
    $script:lastResponse=[SteppeFrame]::ResponseTime($window,$game.Id)
    Start-Sleep -Milliseconds $Settle
}

function Read-CampaignProof {
    param([string] $Name,[string] $Path,[int] $Season,[long] $After=0)
    $limit=[datetime]::UtcNow.AddSeconds(12)
    $retries=0
    while ([datetime]::UtcNow -lt $limit -and !$game.HasExited) {
        if (Test-Path -LiteralPath $Path -PathType Leaf) {
            # Godot rotates the current file and its backup. A valid save can
            # briefly be held by Windows or replaced between Test-Path and Open.
            # Share both writes and renames, and parse, hash and copy one snapshot.
            try {
                $share=[IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
                $stream=[IO.File]::Open($Path,[IO.FileMode]::Open,[IO.FileAccess]::Read,$share)
                try {
                    if ($stream.Length -gt 8388608) {throw "Oversized save $Name"}
                    $data=[byte[]]::new($stream.Length)
                    $stream.ReadExactly($data,0,$data.Length)
                } finally { $stream.Dispose() }
            } catch [IO.IOException] {
                $cause=$_.Exception.GetBaseException()
                # FILE_NOT_FOUND, PATH_NOT_FOUND, SHARING_VIOLATION, LOCK_VIOLATION.
                if (($cause.HResult -band 0xffff) -notin 2,3,32,33) {throw}
                ++$retries
                Start-Sleep -Milliseconds 100
                continue
            }
            $record=[Text.Encoding]::UTF8.GetString($data) | ConvertFrom-Json -AsHashtable
            if ($record.time -gt $After) {
                $state=$record.body | ConvertFrom-Json -AsHashtable -Depth 100
                if ($state.core.season -ne $Season) { throw "$Name season $($state.core.season), expected $Season" }
                $game.Refresh()
                $timeline.Add([ordered]@{
                    event=$Name; process=$game.Id; season=$Season; schema=$record.version
                    gold=$state.centres.gold; forces=$state.core.forces.Count; guide=$state.view.advice
                    seed=$state.petitions.seed; ms=$stepTime.ElapsedMilliseconds
                    working_bytes=$game.WorkingSet64; committed_bytes=$game.PrivateMemorySize64
                    handles=$game.HandleCount; threads=$game.Threads.Count; retries=$retries
                    hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($data))
                })
                Write-Host "$Name season $Season, gold $($state.centres.gold), advice $($state.view.advice)"
                [IO.File]::WriteAllBytes((Join-Path $dir "$Name.json"),$data)
                return $record
            }
        }
        Start-Sleep -Milliseconds 100
    }
    throw "No new save for $Name in $dir after $retries sharing retries"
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

function Send-RealmClick {
    param([int] $X,[int] $Y,[int] $Pause=235)
    if ($game.HasExited) {throw "Unexpected exit during $phase"}
    [SteppeFrame]::Click($window,$game.Id,$X,$Y)
    $script:lastResponse=[SteppeFrame]::ResponseTime($window,$game.Id)
    Start-Sleep -Milliseconds $Pause
}

function Open-RealmGame {
    param([int] $Nation,[int] $Office)
    $nationX=@{100=200;101=420;102=630}
    $officeX=@{100=200;12=420;29=630;101=165;24=340;27=505;28=670;102=165;15=340;31=505;32=670}
    Send-RealmClick $nationX[$Nation] 595
    Send-RealmClick 1040 640 355
    Send-RealmClick $officeX[$Office] 595
    Send-RealmClick 1040 640 1450
    Send-CampaignKey 0x74 300
    $record=Read-CampaignProof "office-$Office" $quick 0
    $state=$record.body | ConvertFrom-Json -AsHashtable -Depth 100
    $p=$state.politics
    if ($record.version -ne 17 -or !$p.active -or $p.state -ne $Nation -or $p.office -ne $Office) {
        throw "Wrong sovereign or office. Expected $Nation/$Office, got $($p.state)/$($p.office)"
    }
    if ($Office -ne $Nation) {
        if ($p.owners["~$Office"] -ne $Nation -or $state.centres.gold -ne $p.mandate.opening -or
            $state.centres.gold -ge $p.purses["~$Nation"] -or !$state.lands.seats["~$Office"].attached) {
            throw "Missing separate household for $Office"
        }
    } elseif ($state.centres.gold -ne 145) {throw "Unexpected opening treasury $Office"}
    $timeline[-1].nation=$Nation
    $timeline[-1].office=$Office
    $timeline[-1].campaign=$state.ambitions.chosen
    return $record
}

function Invoke-RealmExchange {
    param([switch] $Sign)
    # Select Akkala and offer gold for trade and mutual defence. Trade alone
    # is acceptable to the council. Defence requires a further concession.
    Send-CampaignKey 0x71 420
    Send-RealmClick 640 390
    Send-RealmClick 1060 645
    Send-RealmClick 568 164
    Send-RealmClick 720 180
    Send-RealmClick 828 651
    Send-RealmClick 900 378
    Send-RealmClick 380 223
    Send-RealmClick 728 180
    Send-RealmClick 828 651
    Send-RealmClick 900 378
    Send-RealmClick 728 180
    Send-RealmClick 828 651
    Send-RealmClick 394 651
    Send-RealmClick 815 650
    Send-RealmClick 830 652
    if ($Sign) { Send-RealmClick 820 651 420 }
    else { Send-RealmClick 512 651 420 }
    Send-CampaignKey 0x71 400
    Send-CampaignKey 0x74 400
}

function Test-RealmExchange {
    param($Opening)
    Invoke-RealmExchange
    $cancel=Read-CampaignProof 'cancelled' $quick 0 $Opening.time
    $a=$Opening.body|ConvertFrom-Json -AsHashtable -Depth 100
    $b=$cancel.body|ConvertFrom-Json -AsHashtable -Depth 100
    # Returning from diplomacy can advance a hint. Compare every simulation field.
    [void]$a.Remove('view')
    [void]$b.Remove('view')
    Compare-CampaignProof 'cancel without effects' @{body=($a|ConvertTo-Json -Depth 100 -Compress)} @{body=($b|ConvertTo-Json -Depth 100 -Compress)}
    Invoke-RealmExchange -Sign
    $agreed=Read-CampaignProof 'signed' $quick 0 $cancel.time
    $s=$agreed.body | ConvertFrom-Json -AsHashtable -Depth 100
    $treaties=@($s.politics.ledger|Where-Object {$_.kind -eq 'trade' -and $_.giver -eq 100 -and $_.taker -eq 6})
    $price=$a.centres.gold-$s.centres.gold
    $defence=@($s.politics.ledger | Where-Object {$_.kind -eq 'defence' -and $_.giver -eq 100 -and $_.taker -eq 6})
    if ($treaties.Count -ne 1 -or $defence.Count -ne 1 -or $treaties[0].deal -ne $defence[0].deal -or
        !$s.accords.trade -or $price -le 8 -or $s.centres.city_treasury-$a.centres.city_treasury -ne $price) {
        throw "Expected trade and defence at one price. Trade $($treaties.Count), defence $($defence.Count), gold $price"
    }
    $timeline[-1].price=$price
    $timeline[-1].treaty=$treaties[0].id
    $timeline[-1].defence=$defence[0].id
    return $agreed
}

function Advance-Campaign {
    Send-CampaignKey 0x54 450
    if ($realms) {Send-CampaignKey 0x0D 330}
    Send-CampaignKey 0x20 300
}

function Invoke-LastHousehold {
    param([hashtable] $Case,[hashtable] $AtRisk)
    $slot=Join-Path $profile 'campaigns/auto-1.json'
    $before=(Get-FileHash -LiteralPath $slot).Hash
    $protected=(Get-FileHash -LiteralPath $quick).Hash
    $time=$AtRisk.time
    $stops=0
    $newCampaigns=0
    $actions=0
    $keys=@{Escape=0x1B; Space=0x20; F5=0x74; F9=0x78; T=0x54}
    foreach ($event in $Case.recovery) {
        if ($game.HasExited) { throw 'Closed during defeat and rescue' }
        if ($event.Contains('key') -and $keys.ContainsKey($event.key)) {
            Send-CampaignKey $keys[$event.key] 370
        } elseif ($event.Contains('x') -and $event.button -eq 1) {
            [SteppeFrame]::Click($window,$game.Id,$event.x,$event.y)
            Start-Sleep -Milliseconds 410
        } elseif ($event.Contains('proof') -and $event.proof -eq 'stopped') {
            if ($before -cne (Get-FileHash -LiteralPath $slot).Hash -or
                $protected -cne (Get-FileHash -LiteralPath $quick).Hash) { throw 'Defeat overwrote a usable save' }
            ++$stops
            $timeline.Add([ordered]@{event="stopped-$stops"; protected=$protected; preceding=$before})
            continue
        } elseif ($event.Contains('proof') -and $event.proof -eq 'new') {
            $fresh=Read-CampaignProof 'first-turn-after-restart' $summer 1 $time
            $time=$fresh.time
            ++$newCampaigns
            continue
        } else { throw 'Unknown command after the last full season' }
        ++$actions
    }
    if ($stops -ne 2 -or $newCampaigns -ne 1) {throw 'Missing loss or restart'}
    $later=Read-CampaignProof 'restored-and-provisioned' $slot 129 $time
    $state=$later.body|ConvertFrom-Json -AsHashtable -Depth 100
    $reference=$Case.rescued|ConvertFrom-Json -AsHashtable -Depth 100
    [void]$state.Remove('view')
    [void]$reference.Remove('view')
    Compare-CampaignProof 'rescue' @{body=($reference|ConvertTo-Json -Depth 100 -Compress)} @{body=($state|ConvertTo-Json -Depth 100 -Compress)}
    if ($state.centres.population['~9'] -ne 2 -or $state.centres.livestock['~9'] -ne 539 -or
        $state.centres.gold -ne 131 -or $protected -cne (Get-FileHash -LiteralPath $quick).Hash) { throw 'Household failed to recover' }
    $timeline.Add([ordered]@{event='rescued'; inputs=$actions; checked='all campaign data except view'
        season=$state.core.season; people=$state.centres.population['~9']; livestock=$state.centres.livestock['~9']
        gold=$state.centres.gold; quick=$protected})
    Write-Host "Last family, two stops, restart and recovery, $actions inputs"
}

function Wait-CampaignPresentation {
    param([int] $Duration)
    # Clock time alone is insufficient during a stalled animation. Only count
    # intervals for which the game window processed the responsiveness probe.
    $remaining=$Duration
    $missed=0
    $timer=[Diagnostics.Stopwatch]::StartNew()
    while ($remaining -gt 0) {
        if ($game.HasExited -or $timer.ElapsedMilliseconds -gt $Duration+15000) { throw 'Presentation timed out' }
        $slice=[math]::Min(100,$remaining)
        Start-Sleep -Milliseconds $slice
        if ([SteppeFrame]::Ready($window,$game.Id)) { $remaining-=$slice } else { ++$missed }
    }
    $timeline.Add([ordered]@{event="$phase-playback"; expected_ms=$Duration; elapsed_ms=$timer.ElapsedMilliseconds; missed=$missed})
}

function Get-CampaignFingerprint {
    param([string] $Body)
    # Exclude exactly the camera, overlays and tutorial. Preserve full precision,
    # typed keys and ordering in the save codec rather than re-encoding in .NET.
    $document=[Text.Json.JsonDocument]::Parse($Body)
    try {
        $view=$document.RootElement.GetProperty('view').GetRawText()
        $target='"view":'+$view
        if ($Body.IndexOf($target,[StringComparison]::Ordinal) -lt 0 -or
            $Body.IndexOf($target,[StringComparison]::Ordinal) -ne $Body.LastIndexOf($target,[StringComparison]::Ordinal)) {
            throw 'Unable to locate a unique view entry'
        }
        $data=[Text.Encoding]::UTF8.GetBytes($Body.Replace($target,'"view":{}'))
        return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($data))
    } finally { $document.Dispose() }
}

function Invoke-CampaignInputs {
    param([hashtable] $Case)
    $codes=@{Escape=0x1B; Home=0x24; Space=0x20; F2=0x71; F3=0x72; F6=0x75; J=0x4A; T=0x54; '2'=0x32}
    $prior=Get-Content -LiteralPath $quick -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
    $inputs=0
    $season=$startTurn
    if ($farms) {
        # The load notice can temporarily move or hide a caption near the top.
        # Match the settled camera and HUD used to record the coordinates.
        Wait-CampaignPresentation 2750
        $ledger=$prior.body|ConvertFrom-Json -AsHashtable -Depth 100
        if ($ledger.core.season -ne 14 -or $ledger.centres.livestock['~6'] -ne 2118 -or $ledger.centres.city_loyalty -ne 94 -or $ledger.centres.gold -ne 271) {
            throw 'Invalid autumn situation'
        }
    }
    foreach ($event in $Case.events) {
        if ($game.HasExited) { throw "Game closed at $phase, $inputs inputs" }
        if (!$event.Contains('turn')) {
            $step=[ordered]@{event="$phase-input";ms=$stepTime.ElapsedMilliseconds;command=$event}
            $timeline.Add($step)
        }
        if ($event.Contains('key')) {
            if (!$codes.ContainsKey($event.key)) { throw "Unknown campaign key $($event.key)" }
            $delay=switch ($event.key) { Home {1250} T {350} Space {220} default {185} }
            Send-CampaignKey $codes[$event.key] $delay
        } elseif ($event.Contains('wait') -and $event.wait -ge 0 -and $event.wait -le 10000) {
            if ($SkipDuel -and $event.Contains('duel') -and $event.duel) {
                Wait-CampaignPresentation 1200
                Send-CampaignKey 0x20 1000
                ++$inputs
            } else { Wait-CampaignPresentation $event.wait }
            $step.elapsed_ms=$stepTime.ElapsedMilliseconds-$step.ms
            continue
        } elseif ($event.Contains('x') -and $event.button -in 1,2) {
            [SteppeFrame]::Click($window,$game.Id,$event.x,$event.y,($event.button -eq 2))
            $script:lastResponse=[SteppeFrame]::ResponseTime($window,$game.Id)
            Start-Sleep -Milliseconds 190
        } elseif ($event.Contains('turn')) {
            ++$season
            if ($event.turn -ne $season) {throw 'Unexpected checkpoint order'}
            $path=Join-Path $profile ("campaigns/auto-"+(1+$season%3)+'.json')
            $prior=Read-CampaignProof "$phase-$season" $path $season $prior.time
            $line=$prior.body|ConvertFrom-Json -AsHashtable -Depth 100
            if ($line.centres.gold -ne $event.gold) { throw "Treasury differs at $phase $season. Observed $($line.centres.gold), expected $($event.gold)" }
            $actual=Get-CampaignFingerprint $prior.body
            if ($event.campaign -ne $actual) {
                throw "Campaign differs at $phase $season after $inputs inputs. Expected $($event.campaign) got $actual. Inspect $dir"
            }
            $timeline[-1].campaign=$actual
            if ($PaceSeconds) {
                Start-Sleep -Seconds $PaceSeconds
                if ($game.HasExited) {throw "Exit during season $season"}
                $game.Refresh()
                $timeline.Add([ordered]@{
                    event="$phase-rendered-$season"; season=$season; ms=$stepTime.ElapsedMilliseconds
                    working_bytes=$game.WorkingSet64; committed_bytes=$game.PrivateMemorySize64
                    cpu_ms=[math]::Round($game.TotalProcessorTime.TotalMilliseconds)
                    handles=$game.HandleCount; threads=$game.Threads.Count
                })
                # Preserve each renderer sample during multi-hour runs.
                $timeline[-1]|ConvertTo-Json -Compress|Add-Content -LiteralPath (Join-Path $dir 'samples.ndjson') -Encoding utf8
            }
            continue
        } else { throw 'Unrecognized input' }
        $step.response_ms=$lastResponse
        $step.elapsed_ms=$stepTime.ElapsedMilliseconds-$step.ms
        ++$inputs
    }
    Send-CampaignKey 0x74 300
    $record=Read-CampaignProof "$phase-result" $quick $Case.season $prior.time
    $final=$record.body|ConvertFrom-Json -AsHashtable -Depth 100
    if ($phase -eq 'last-family') {
        if ($season -ne 128 -or $final.centres.population['~9'] -ne 1 -or $final.court.decisions -ne 3 -or
            $final.centres.gold -ne 143 -or $final.centres.livestock['~9'] -ne 0) { throw 'Did not reach the last household' }
        $won=$null
    } elseif ($farms) {
        $i=$farmNames.IndexOf($phase)
        $won=[ordered]@{herd=$final.centres.livestock['~6'];support=$final.centres.city_loyalty;gold=$final.centres.gold
            troops=$final.core.previous_budget.troops; battles=$final.ambitions.battles; losses=$final.ambitions.losses}
        if ($season -ne 16 -or $i -lt 0 -or $won.herd -ne @(1897,2142,2152)[$i] -or $won.support -ne @(92,98,98)[$i] -or
            $won.troops -ne @(1400,1400,1310)[$i] -or $won.gold -ne @(305,295,311)[$i] -or
            $won.battles -ne @(0,0,1)[$i] -or $won.losses -ne @(0,0,90)[$i]) {
            throw "Wrong outcome for $phase"
        }
    } elseif ($phase -eq 'sortie') {
        if ($season -ne 1 -or $final.ambitions.battles -ne 1) {throw 'Missing first battle'}
        $won=[ordered]@{battles=$final.ambitions.battles;wins=$final.ambitions.wins
            killed=$final.ambitions.killed;losses=$final.ambitions.losses;authority=$final.centres.authority}
    } else {
        $aim=if ($phase -eq 'oath') {'~1'} else {'~2'}
        $won=$final.ambitions.earned[$aim]
        $target=if ($longRun) {200} elseif ($phase -eq 'oath') {25} else {15}
        if (!$won -or $season -ne $target -or $won.season -ge $season -or (!$longRun -and $won.season -ne ($season-1))) { throw "Win and continue $phase" }
        if ($longRun -and $final.court.decisions -lt 4) { throw "Expected at least four successions $phase" }
    }
    # Camera and viewing options may differ between a live Windows session and the editor.
    $reference=$Case.result|ConvertFrom-Json -AsHashtable -Depth 100
    [void]$final.Remove('view')
    [void]$reference.Remove('view')
    $check=($final|ConvertTo-Json -Depth 100 -Compress)
    $expected=($reference|ConvertTo-Json -Depth 100 -Compress)
    Compare-CampaignProof $phase @{body=$expected} @{body=$check}
    $timeline.Add([ordered]@{ event="$phase-end"; inputs=$inputs; autosaves=($season-$startTurn); earned=$won; compared='all campaign data except view' })
    if ($phase -eq 'last-family') { Invoke-LastHousehold $Case $record }
    elseif ($farms) {Write-Host "$phase reached spring at $season after $inputs inputs"}
    elseif ($phase -eq 'sortie') {Write-Host "Field battle and summer $season, $inputs inputs"}
    else {Write-Host "$phase victory $($won.season), continued $season, $inputs inputs"}
}

function Test-UnassignedCouncil {
    param([string] $Name,$State)
    if ($State.leaders.posts -isnot [System.Collections.IDictionary] -or $State.leaders.posts.Count) {
        throw "Invalid new governorships at $Name"
    }
    [void]$State.leaders.Remove('posts')
}

function Compare-V13WinterHarvest {
    param($Winter,$SpringV8,$SpringCurrent)
    # Both V8 saves are pinned to their original hashes. Only the replay of
    # that winter can differ. Loading either original must remain lossless.
    $start=$Winter.body | ConvertFrom-Json -AsHashtable -Depth 100
    if ($Winter.version -ne 13 -or $start.core.season -ne 15 -or $SpringV8.core.season -ne 16 -or $SpringCurrent.core.season -ne 16) {
        throw 'Invalid seasons in the V8 harvest replay'
    }
    foreach ($id in 18,24) {
        $key="~$id"
        $seat=$start.lands.seats[$key]
        $rows=@($seat.rows)
        foreach ($force in $start.core.forces.Values) {
            if ($force.source -eq $id) { $rows+=$force.rows }
        }
        $foot=($rows | Measure-Object -Property size_now -Sum).Sum
        if ($seat.attached -or $seat.occupied -or $seat.war -or ($rows | Where-Object mounted) -or $foot -ne 400) {
            throw "Expected independent town with 400 infantry at $key"
        }
        $herd=[int]$start.centres.livestock[$key]
        $limit=[int]$seat.level*1000
        $growth=[Math]::Min([Math]::Max(0,$limit-$herd),[int][Math]::Round($herd*0.02,[MidpointRounding]::AwayFromZero))
        $grain=80+8*$seat.level
        $demand=[Math]::Ceiling($start.centres.population[$key]*36/1000)+[Math]::Ceiling($foot*12/200)
        $surplus=$grain-$demand
        $expected=$herd+$growth
        if ($surplus -le 0 -or $SpringV8.centres.livestock[$key] -ne ($expected+$surplus) -or $SpringCurrent.centres.livestock[$key] -ne $expected) {
            throw "Incorrect cattle or grain accounting at $key"
        }
        $timeline.Add([ordered]@{
            event="corrected-grain-$id"; herd=$herd; growth=$growth; grain=$grain; demand=$demand
            legacy=$expected+$surplus; expected=$expected; observed=$SpringCurrent.centres.livestock[$key]
        })
        $SpringV8.centres.livestock[$key]=$expected
    }
    if ($realms) {
        # After the winter settlement both neighbouring courts get six
        # coins for their three districts, pay for one lease each and
        # exchange eight coins in the new agreement between the two.
        $p=$SpringCurrent.politics
        if ($p.ledger.Count -ne 3 -or $p.purses['~101'] -ne 152 -or $p.purses['~102'] -ne 168) {throw 'Unexpected foreign budget'}
        foreach ($entry in @(@(30,101,27,26),@(21,102,31,12))) {
            $hostId,$nation,$herd,$land=$entry
            $key="~$hostId"
            $lease=@($p.ledger|Where-Object { $_.kind -eq 'pasture' -and $_.giver -eq $hostId -and $_.taker -eq $nation })
            if ($lease.Count -ne 1 -or $lease[0].drive -ne $herd -or $lease[0].site -ne $land -or
                $lease[0].since -ne 16 -or $lease[0].until -ne 20 -or
                $SpringCurrent.lands.seats[$key].treasury -ne $SpringV8.lands.seats[$key].treasury+6) {
                throw "Missing payment for foreign herd $herd"
            }
            $SpringV8.lands.seats[$key].treasury+=6
            $timeline.Add([ordered]@{event="winter-rights-$herd"; host=$hostId; realm=$nation; pasture=$land; gold=6})
        }
        $news='Могулистан и Ханство Абулхаира · торговый договор.'
        $trade=@($p.ledger|Where-Object { $_.kind -eq 'trade' -and $_.giver -eq 101 -and $_.taker -eq 102 -and $_.since -eq 16 })
        if ($trade.Count -ne 1 -or $p.journal.Count -ne 1 -or $p.journal[0].text -cne $news) {throw 'Missing AI market agreement'}
        $SpringV8.chronicle=@($SpringV8.chronicle | Select-Object -Skip 1)+("Весна 1469   ·   "+$news)
    }
}

function Test-UpgradedOffice {
    param([string] $Name,$State,[switch] $Settled)
    if (!$realms) {return}
    $p=$State.politics
    if (!$p.active -or $p.state -ne 100 -or $p.office -ne 100 -or
        $p.goods['~100'].grain -ne 0 -or $p.goods['~100'].gear -ne 0 -or
        $State.view.theme -ne 0 -or (!$Settled -and ($p.ledger.Count -or $p.wars.Count))) {
        throw "Unexpected opening office, contracts, goods or overlay at $Name"
    }
    $timeline.Add([ordered]@{event="realm-$Name"; office=$p.office; active=$p.active; grain=$p.goods['~100'].grain; gear=$p.goods['~100'].gear})
    [void]$State.Remove('politics')
    [void]$State.view.Remove('theme')
}

function Invoke-LatestUpgrade {
    $old=Read-CampaignProof 'legacy-v16' $quick 1
    Send-CampaignKey 0x74 400
    $new=Read-CampaignProof 'summer-v17' $quick 1 $old.time
    if ($new.version -ne 17 -or $old.version -ne 16 -or (Get-FileHash -LiteralPath "$quick.bak").Hash -cne $latestHash) {
        throw 'The V9.7 checkpoint must be preserved'
    }
    $a=$old.body | ConvertFrom-Json -AsHashtable -Depth 100
    $b=$new.body | ConvertFrom-Json -AsHashtable -Depth 100
    Test-UpgradedOffice 'summer-9.7' $b
    Compare-CampaignProof 'summer-9.7' @{body=($a|ConvertTo-Json -Depth 100 -Compress)} @{body=($b|ConvertTo-Json -Depth 100 -Compress)}
    Advance-Campaign
    $after=Read-CampaignProof 'autumn-v17' $autumn 2 $new.time
    $now=$after.body | ConvertFrom-Json -AsHashtable -Depth 100
    if (!$now.politics.active -or $now.politics.office -ne 100 -or $now.centres.gold -ne 141) {throw 'Unexpected receipts after V9.7'}
    Send-CampaignKey 0x78 400
    Send-CampaignKey 0x09
    Send-CampaignKey 0x0d 550
    Advance-Campaign
    $repeat=Read-CampaignProof 'repeated-v17' $autumn 2 $after.time
    Compare-CampaignProof 'repeat V9.7 upgrade' $after $repeat
    if ((Get-FileHash -LiteralPath "$quick.bak").Hash -cne $latestHash) {throw 'Reload replaced V9.7 original'}
}

function Compare-UpgradedCampaign {
    param([string] $Name,$Old,$New,$WinterSnapshot=$null)
    if ($Old.version -ne 13 -or $New.version -ne $schema) { throw "Unexpected schema at $Name" }
    $a=$Old.body | ConvertFrom-Json -AsHashtable -Depth 100
    $b=$New.body | ConvertFrom-Json -AsHashtable -Depth 100
    if ($null -ne $WinterSnapshot) { Compare-V13WinterHarvest $WinterSnapshot $a $b }
    Test-UpgradedOffice $Name $b -Settled:($null -ne $WinterSnapshot)
    Test-UnassignedCouncil $Name $b
    $ledger=$b.centres.accounts
    $posted=$ledger.taxes+$ledger.dues+$ledger.crafts+$ledger.market+$ledger.trade+$ledger.tribute-$ledger.upkeep-$ledger.purchases+$ledger.unpaid
    if ($ledger.carry -ne 379 -or $ledger.start -ne 15 -or $ledger.carry+$posted -ne $b.centres.seasonal_gold) {
        throw "Upgrade changed historical treasury at $Name"
    }
    $expectedSupport=if ($b.core.season -eq 16) {64} else {60}
    if ($b.centres.city_loyalty -ne $expectedSupport -or $b.centres.tax_orders -isnot [System.Collections.IDictionary] -or $b.centres.tax_orders.Count) {
        throw "Upgrade assigned a new tax policy or changed initial city support at $Name"
    }
    [void]$b.centres.Remove('city_loyalty')
    [void]$b.centres.Remove('tax_orders')
    [void]$b.centres.Remove('accounts')
    Compare-CampaignProof $Name @{body=($a|ConvertTo-Json -Depth 100 -Compress)} @{body=($b|ConvertTo-Json -Depth 100 -Compress)}
    $timeline.Add([ordered]@{
        event="upgrade-$Name"; season=$b.core.season; old_schema=$Old.version; new_schema=$New.version
        carried=$ledger.carry; posted=$posted; gold=$b.centres.gold; support=$expectedSupport
        compared='all campaign and view data except new accounts, initial support, tax orders and empty posts checked separately'
    })
}

function Invoke-CampaignUpgrade {
    $old=Read-CampaignProof 'legacy' $quick 15
    Send-CampaignKey 0x74 400
    $upgraded=Read-CampaignProof 'converted' $quick 15 $old.time
    Compare-UpgradedCampaign 'continue' $old $upgraded
    $backup=Read-CampaignProof 'preserved' "$quick.bak" 15
    Compare-CampaignProof 'previous quicksave' $old $backup
    # Actual V8 trade reign inputs in 1280x720. In F3 open the fair and
    # switch from manual to uncapped emergency purchases, then settle winter.
    Send-CampaignKey 0x72 350
    foreach ($point in @( @{x=737;y=84}, @{x=430;y=258}, @{x=430;y=258} )) {
        [SteppeFrame]::Click($window,$game.Id,$point.x,$point.y)
        Start-Sleep -Milliseconds 230
    }
    Send-CampaignKey 0x1b 200
    Advance-Campaign
    $new=Read-CampaignProof 'spring' $summer 16 $upgraded.time
    $reference=Get-Content -LiteralPath $olderWinter -Encoding utf8 -Raw|ConvertFrom-Json -AsHashtable
    Compare-UpgradedCampaign 'winter-replayed' $reference $new -WinterSnapshot $old
    if ((Get-FileHash -LiteralPath "$quick.bak").Hash -cne $oldHash) { throw 'Backup must preserve original bytes' }
}

function Compare-CouncilUpgrade {
    param([string] $Name,$Old,$New,[switch] $Levy)
    if ($Old.version -ne 14 -or $New.version -ne $schema) {throw "Unexpected council migration at $Name"}
    $a=$Old.body | ConvertFrom-Json -AsHashtable -Depth 100
    $b=$New.body | ConvertFrom-Json -AsHashtable -Depth 100
    Test-UpgradedOffice $Name $b
    Test-UnassignedCouncil $Name $b
    $orders=$b.centres.tax_orders
    if ($b.centres.city_loyalty -ne 60 -or $orders -isnot [System.Collections.IDictionary] -or
        ($Levy -and ($orders.Count -ne 1 -or $orders['~6'] -ne 1)) -or (!$Levy -and $orders.Count)) {
        throw "Invalid council state at $Name"
    }
    [void]$b.centres.Remove('city_loyalty')
    [void]$b.centres.Remove('tax_orders')
    Compare-CampaignProof $Name @{body=($a|ConvertTo-Json -Depth 100 -Compress)} @{body=($b|ConvertTo-Json -Depth 100 -Compress)}
    $timeline.Add([ordered]@{event="council-$Name"; support=60; tax_orders=$orders; compared='all remaining campaign and view data'})
}

function Set-AkkalaOfficer {
    param([switch] $Recall)
    Send-CampaignKey 0x72 350
    $row=if ($Recall) {250} else {481}
    foreach ($point in @( @{x=486;y=84}, @{x=782;y=84}, @{x=991;y=$row} )) {
        [SteppeFrame]::Click($window,$game.Id,$point.x,$point.y)
        $script:lastResponse=[SteppeFrame]::ResponseTime($window,$game.Id)
        Start-Sleep -Milliseconds 250
    }
    Send-CampaignKey 0x1b 250
}

function Invoke-OfficeUpgrade {
    # Begin with V9.5's actual winter levy and issue only one additional order.
    $old=Read-CampaignProof 'legacy-v15' $quick 15
    Set-AkkalaOfficer
    Send-CampaignKey 0x74 400
    $saved=Read-CampaignProof 'governor-ordered' $quick 15 $old.time
    if ($old.version -ne 15 -or $saved.version -ne $schema -or (Get-FileHash -LiteralPath "$quick.bak").Hash -cne $levyHash) {
        throw "Original V9.5 checkpoint was not preserved in $dir"
    }
    $a=$old.body|ConvertFrom-Json -AsHashtable -Depth 100
    $b=$saved.body|ConvertFrom-Json -AsHashtable -Depth 100
    Test-UpgradedOffice 'governor' $b
    $posts=$b.leaders.posts
    if ($posts -isnot [System.Collections.IDictionary] -or $posts.Count -ne 1 -or $posts['~6'] -ne 2 -or
        $b.centres.tax_orders['~6'] -ne 1 -or $b.centres.city_loyalty -ne 60 -or $a.chronicle.Count -ne 80) {
        throw "Expected Ermek and an unpaid levy in $dir"
    }
    [void]$b.leaders.Remove('posts')
    $a.chronicle=@($a.chronicle | Select-Object -Skip 1)+'Зима 1468   ·   Аккала. Новый наместник — Ермек.'
    Compare-CampaignProof 'governor' @{body=($a|ConvertTo-Json -Depth 100 -Compress)} @{body=($b|ConvertTo-Json -Depth 100 -Compress)}
    $timeline.Add([ordered]@{event='installed'; posts=$posts; support=$b.centres.city_loyalty; compared='all data including view and the new journal entry'})
    $time=$saved.time
    foreach ($case in 'governor-spring','governor-replayed','council-restored') {
        if ($case -ne 'governor-spring') {
            Send-CampaignKey 0x78 400
            Send-CampaignKey 0x09
            Send-CampaignKey 0x0d 550
        }
        $recall=$case -eq 'council-restored'
        if ($recall) {Set-AkkalaOfficer -Recall}
        Advance-Campaign
        $spring=Read-CampaignProof $case $summer 16 $time
        $time=$spring.time
        $state=$spring.body|ConvertFrom-Json -AsHashtable -Depth 100
        $city=$state.centres
        $support=if ($recall) {50} else {53}
        if ($spring.version -ne $schema -or $city.gold -ne 352 -or $city.city_loyalty -ne $support -or
            $city.tax_orders.Count -or $city.accounts.taxes -ne 123 -or $state.core.previous_budget.taxes -ne 15 -or
            $state.leaders.posts.Count -ne [int](!$recall) -or (!$recall -and $state.leaders.posts['~6'] -ne 2)) {
            throw "Unexpected governor result $case at $dir"
        }
        $timeline.Add([ordered]@{event="$case-receipts"; support=$city.city_loyalty; posts=$state.leaders.posts
            gold=$city.gold; taxes=$state.core.previous_budget.taxes; lifetime=$city.accounts.taxes})
        if ($case -eq 'governor-spring') { $baseline=$spring }
        if ($case -eq 'governor-replayed') { Compare-CampaignProof 'identical governor spring' $baseline $spring }
    }
    if ((Get-FileHash -LiteralPath "$quick.bak").Hash -cne $levyHash) { throw 'Original winter backup was changed' }
}

function Invoke-CouncilUpgrade {
    $old=Read-CampaignProof 'legacy-v14' $quick 15
    # On the 1280x720 client, open F3, the newly visible city tab and the
    # military levy row. Save before settlement to separate orders and payments.
    Send-CampaignKey 0x72 350
    foreach ($point in @( @{x=486;y=84}, @{x=619;y=557} )) {
        [SteppeFrame]::Click($window,$game.Id,$point.x,$point.y)
        $script:lastResponse=[SteppeFrame]::ResponseTime($window,$game.Id)
        Start-Sleep -Milliseconds 250
    }
    Send-CampaignKey 0x1b 250
    Send-CampaignKey 0x74 400
    $before=Read-CampaignProof 'levy-ordered' $quick 15 $old.time
    Compare-CouncilUpgrade 'levy' $old $before -Levy
    if ((Get-FileHash -LiteralPath "$quick.bak").Hash -cne $priorHash) {throw 'Original V9.4 save missing'}
    Advance-Campaign
    $new=Read-CampaignProof 'levy-spring' $summer 16 $before.time
    $state=$new.body | ConvertFrom-Json -AsHashtable -Depth 100
    Test-UnassignedCouncil 'collected' $state
    $city=$state.centres
    if ($new.version -ne $schema -or $city.tax_orders.Count -or $city.city_loyalty -ne 50 -or
        $city.gold -ne 352 -or $state.core.previous_budget.taxes -ne 15 -or $city.accounts.taxes -ne 123) {
        throw "Unexpected receipts after the tax order in $dir"
    }
    $timeline.Add([ordered]@{event='collected'; support=$city.city_loyalty; gold=$city.gold; taxes=$state.core.previous_budget.taxes; lifetime=$city.accounts.taxes})
    Send-CampaignKey 0x78 400
    Send-CampaignKey 0x09
    Send-CampaignKey 0x0d 550
    Advance-Campaign
    $repeat=Read-CampaignProof 'levy-repeat' $summer 16 $new.time
    Compare-CampaignProof 'repeat council' $new $repeat
    Advance-Campaign
    $later=Read-CampaignProof 'ordinary' $autumn 17 $repeat.time
    $restored=$later.body | ConvertFrom-Json -AsHashtable -Depth 100
    if ($restored.core.previous_budget.taxes -ne 10 -or $restored.centres.accounts.taxes -ne 133 -or $restored.centres.tax_orders.Count) {
        throw "Military levy continued into following season in $dir"
    }
    if ((Get-FileHash -LiteralPath "$quick.bak").Hash -cne $priorHash) {throw 'Reload replaced V9.4 original'}
    $timeline.Add([ordered]@{event='normal-tax-restored'; taxes=$restored.core.previous_budget.taxes; lifetime=$restored.centres.accounts.taxes})
}

function Confirm-TrialResult {
    param([string] $Event,$Record,[int] $Gold,[int] $People,[int] $Herd,[int] $Troops,[int] $Authority,[int] $Shortage)
    $state=$Record.body|ConvertFrom-Json -AsHashtable -Depth 100
    $report=$state.core.previous_budget
    $camp=$report.sites[0]
    $house=$state.centres
    $soldiers=($state.core.reserve | Measure-Object size_now -Sum).Sum
    foreach($army in $state.core.forces.Values) {
        if (!$army.foreign) { $soldiers+=($army.rows | Measure-Object size_now -Sum).Sum }
    }
    if ($state.petitions.seed -ne 192 -or $camp.id -ne 9 -or $house.gold -ne $Gold -or
        $house.population['~9'] -ne $People -or $house.livestock['~9'] -ne $Herd -or
        $house.authority -ne $Authority -or $soldiers -ne $Troops -or $report.troops -ne $Troops -or
        $camp.shortage -ne $Shortage -or $report.crisis -ne ($Shortage -gt 0) -or
        ($Shortage -and ($camp.herd_delta -ne -139 -or $report.herd_delta -ne -139))) {
        throw "Unexpected winter result $Event. Inspect $dir"
    }
    $timeline.Add([ordered]@{ event=$Event; gold=$house.gold; people=$house.population['~9']
        herd=$house.livestock['~9']; troops=$soldiers; authority=$house.authority
        shortage=$camp.shortage; herd_delta=$report.herd_delta; crisis=$report.crisis })
}

function Invoke-WinterTrial {
    $first=Read-CampaignProof 'winter' $quick 23
    $spring=Join-Path $profile 'campaigns/auto-1.json'
    Advance-Campaign
    $loss=Read-CampaignProof 'unaided' $spring 24 $first.time
    Confirm-TrialResult 'losses' $loss 54 3367 0 720 42 109
    # Reload the exact quicksave with the F9 confirmation, use the warning
    # on the map to go straight to the fair and buy one lot at the camp.
    Send-CampaignKey 0x78 400
    Send-CampaignKey 0x09
    Send-CampaignKey 0x0d 750
    # Wait for the game window to respond after each release, including
    # when rendering slows down. A second click could buy a second lot.
    Send-RealmClick 1157 594 500
    $fairResponse=$lastResponse
    Send-RealmClick 638 385 350
    $timeline.Add([ordered]@{event='fair-input'; open_ms=$fairResponse; buy_ms=$lastResponse})
    Send-CampaignKey 0x1b 300
    Advance-Campaign
    $rescued=Read-CampaignProof 'fed' $spring 24 $loss.time
    Confirm-TrialResult 'rescue' $rescued 42 3590 351 900 50 0
    if ((Get-FileHash -LiteralPath $quick).Hash -cne $trialHash) { throw 'Winter save changed' }
}

function Invoke-ReviewSave {
    param([hashtable] $Sample)
    $turn=[int]$Sample.season
    if ($phase -eq '05-election') {
        # The saved election opens immediately. Use the candidate backed in the recording.
        [SteppeFrame]::Click($window,$game.Id,643,559)
        Start-Sleep -Milliseconds 450
        $lastStamp=0
    } else {
        # A quicksave in a distinct slot proves the game has actually opened the manual slot.
        Send-CampaignKey 0x74 350
        $reloaded=Read-CampaignProof "$phase-loaded" $quick $turn
        $lastStamp=$reloaded.time
        $current=Get-CampaignFingerprint $reloaded.body
        if ($current -cne $Sample.campaign) {throw "Different review state $phase"}
        $timeline[-1].campaign=$current
    }
    if ($phase -like 'ending-*' -or $phase -in @('05-election','06-union','07-trade')) {
        $goal=if ($phase -like 'ending-*') {$turn+1} elseif ($phase -eq '07-trade') {14} else {24}
        if ($Sample.following.Count -ne ($goal-$turn+1)) {throw "Incorrect replay length at $phase"}
        foreach ($expected in $Sample.following) {
            if ($turn -eq $goal -and $phase -like 'ending-*') {
                # The autosave is written before the victory panel is drawn.
                # Close it using the documented shortcut. A separate F5 proves
                # that the campaign resumed without spending another season.
                Wait-CampaignPresentation 900
                Send-CampaignKey 0x1B 400
                Send-CampaignKey 0x74 350
                $continued=Read-CampaignProof "$phase-continued" $quick $turn $lastStamp
                $prior='"ambitions":{"chosen":'+$score.chosen+',"pending":'+$score.pending+','
                $after='"ambitions":{"chosen":0,"pending":0,'
                if (!$next.body.Contains($prior)) {throw "Missing victory state in $phase"}
                $resumed=Get-CampaignFingerprint $continued.body
                if ($resumed -cne (Get-CampaignFingerprint $next.body.Replace($prior,$after))) {
                    throw "Unexpected changes when continuing after $phase"
                }
                $timeline[-1].campaign=$resumed
                $lastStamp=$continued.time
            } elseif ($turn -eq $goal) {
                Start-Sleep -Milliseconds 500
                [SteppeFrame]::Click($window,$game.Id,937,607)
                Start-Sleep -Milliseconds 300
            }
            Advance-Campaign
            ++$turn
            $path=Join-Path $profile ("campaigns/auto-"+(1+$turn%3)+'.json')
            $next=Read-CampaignProof "$phase-turn-$turn" $path $turn $lastStamp
            $lastStamp=$next.time
            $current=Get-CampaignFingerprint $next.body
            if ($expected -cne $current) {throw "Different campaign after $phase, turn $turn"}
            $timeline[-1].campaign=$current
            if ($turn -eq $goal) {
                $score=($next.body|ConvertFrom-Json -AsHashtable -Depth 100).ambitions
                $route=if ($phase -like 'ending-*') {$Sample.route} elseif ($goal -eq 14) {2} else {1}
                if ($score.pending -ne $route -or $score.earned["~$route"].season -ne $goal) {throw "Missing ending $phase"}
                $timeline[-1].victory=$route
            }
        }
    }
    if ((Get-FileHash -LiteralPath $manual).Hash -cne $Sample.sha256) {throw "Manual save changed $phase"}
    $timeline.Add([ordered]@{event="$phase-checked"; season=$turn; original=$Sample.sha256})
}

$realms=($exe.Name -eq 'GreatSteppe-Valley-9.8.exe' -or ($isDepot -and $depot.package['version'] -eq '9.8'))
$schema=if ($realms) {17} else {16}
$longRun=$false
$phases=@('start','resume')
$checks=@('resume','backup','quickload','replay')
if ($ReviewDirectory) {
    if ($AutumnTrial -or $WinterTrial -or $Upgrade -or $TraceDirectory) {throw 'Verify review saves separately'}
    $samples=(Get-Item -LiteralPath $ReviewDirectory).FullName
    if (!$samples.StartsWith("$project\builds\",[StringComparison]::OrdinalIgnoreCase)) {throw 'Expected a local review folder'}
    $manifest=Get-Content -LiteralPath (Join-Path $samples 'review.json') -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
    if ($manifest.sha256 -cne $binary) {throw 'Review binary mismatch'}
    if ($manifest['suite'] -eq 'relations') {
        $phases=@('relations')
        $checks=@('isolated-manual-slot','load-and-compare-except-view','preserve-manual')
        $reference=Join-Path $project 'docs/playtest/relations-1465.json'
        if (!$realms -or $manifest.samples.relations.sha256 -cne (Get-FileHash -LiteralPath $reference).Hash) {throw 'Unexpected study save'}
    } elseif ($manifest['suite'] -eq 'role-outcomes') {
        $phases=@('ending-100-1','ending-100-2')+@(foreach ($seat in 101,102,12,29,24,27,28,15,31,32) { "ending-$seat-3" })
        $checks=@('isolated-manual-slot','load-and-compare-except-view','all-twelve-victories','continue-every-mandate','compare-on-continue','preserve-manual')
        foreach ($tag in $phases) {
            $entry=$manifest.samples[$tag]
            if (!$entry -or $tag -ne "ending-$($entry.office)-$($entry.route)" -or $entry.following.Count -ne 2) {throw "Incomplete $tag"}
        }
    } else {
        if ((Get-FileHash -LiteralPath (Join-Path $samples 'REVIEW.en.txt')).Hash -ne $manifest.instructions) {throw 'Review instructions mismatch'}
        $phases=@('01-duel','02-caravan','03-clans','04-markets','05-election','06-union','07-trade','08-family')
        $checks=@('isolated-manual-slot','load-and-compare-except-view','election','oath-victory','trade-victory','continue-both','preserve-manual')
    }
    if ($manifest.samples.Count -ne $phases.Count) {throw 'Incomplete collection'}
}
if ($PaceSeconds -and !$TraceDirectory) { throw 'Pacing needs campaign inputs' }
if ($AutumnTrial) {
    if ($Upgrade -or $TraceDirectory -or $WinterTrial) {throw 'Run autumn alone'}
    $phases=@('autumn')
    $checks=@('busy-autosave','recover-v90-autosave','compare-all-data','continue')
}
if ($WinterTrial) {
    if ($Upgrade -or $TraceDirectory) { throw 'Use a separate run for the winter trial' }
    $phases=@('winter')
    $checks=@('winter-1470','stock-loss','reload','fair','avoid-losses','preserve-quick')
    $trialPath=Join-Path $project 'docs/playtest/winter-1470.json'
    $trialHash='CCAC1DEEEC2D4F124893AC42211DCFEEB3FCEFCC33EE9BD7428753D1CCAC5DA7'
    if ((Get-FileHash -LiteralPath $trialPath).Hash -cne $trialHash) { throw 'Changed winter fixture' }
}
if ($Upgrade) {
    if ($TraceDirectory) { throw 'Use a separate run for campaign replay' }
    $phases=@('upgrade','councils','governors')
    $checks=@('load-v13','validate-all-fields','preserve-v13-backup','winter-orders','compare-spring','load-v14','levy','quickload-levy','ordinary-rate',
        'load-v15','governor','governor-quickload','recall','preserve-v15-backup')
    if ($realms) {
        $phases=@('latest')+$phases
        $checks+=@('load-v16','verify-office','preserve-v16-backup','replay-v17')
        $latestSave=Join-Path $project 'tests/fixtures/valley-v16.json'
        $latestTrace=Get-Content -LiteralPath (Join-Path $project 'docs/qa/v980-origin-v97.json') -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
        $latestHash=($latestTrace.timeline | Where-Object { $_.event -eq 'summer' }).hash
        if ($latestTrace.sha256 -cne 'EE9E1E7D14707833B9934F1A150C8BB3414A871234A14DFC24576EC88E8614C7' -or
            $latestHash -cne (Get-FileHash -LiteralPath $latestSave).Hash) {throw 'Changed V9.7 checkpoint'}
        $timeline.Add([ordered]@{event='origin-v16'; build=$latestTrace.build; sha256=$latestTrace.sha256; quick=$latestHash})
    }
    $levySave=Join-Path $project 'tests/fixtures/valley-v15.json'
    $levyTrace=Get-Content -LiteralPath (Join-Path $project 'docs/qa/v950-upgrade.json') -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
    $levyHash=($levyTrace.timeline | Where-Object { $_.event -eq 'levy-ordered' }).hash
    if ($levyHash -cne (Get-FileHash -LiteralPath $levySave).Hash) {throw 'Changed V9.5 checkpoint'}
    $timeline.Add([ordered]@{event='origin-v15'; build=$levyTrace.build; sha256=$levyTrace.sha256; quick=$levyHash})
    $priorSave=Join-Path $project 'tests/fixtures/valley-v14.json'
    $priorTrace=Get-Content -LiteralPath (Join-Path $project 'docs/qa/v940-traces.json') -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
    $priorHash=($priorTrace.timeline | Where-Object { $_.event -eq 'trade-15' }).hash
    if ($priorHash -cne (Get-FileHash -LiteralPath $priorSave).Hash) {throw 'Changed V9.4 checkpoint'}
    $timeline.Add([ordered]@{event='origin-v14'; build=$priorTrace.build; sha256=$priorTrace.sha256; quick=$priorHash})
    $olderSave=Join-Path $project 'tests/fixtures/valley-v13.json'
    $olderWinter=Join-Path $project 'tests/fixtures/valley-v13-spring.json'
    $recording=Get-Content -LiteralPath (Join-Path $project 'docs/qa/v800-reign.json') -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
    $oldHash=($recording.timeline | Where-Object { $_.event -eq 'trade-15' }).hash
    if ($oldHash -cne (Get-FileHash -LiteralPath $olderSave).Hash -or
        ($recording.timeline | Where-Object { $_.event -eq 'trade-16' }).hash -cne (Get-FileHash -LiteralPath $olderWinter).Hash) {
        throw 'Legacy states differ from V8 Windows replays'
    }
    $timeline.Add([ordered]@{event='origin'; build=$recording.build; sha256=$recording.sha256; quick=$oldHash; spring=(Get-FileHash -LiteralPath $olderWinter).Hash})
}
if ($TraceDirectory) {
    $trace=(Get-Item -LiteralPath $TraceDirectory -ErrorAction Stop).FullName
    $longRun=$trace.EndsWith('-reign-1280x720')
    $defeat=$trace.EndsWith('-defeattrial-1280x720')
    $farms=$trace.EndsWith('-farmtrial-1280x720')
    $startTurn=if ($farms) {14} else {0}
    $sortie=$trace.EndsWith('-sortie-1280x720')
    if (!$trace.StartsWith("$project\builds\verify-valley-pack-",[StringComparison]::OrdinalIgnoreCase) -or (!$longRun -and !$farms -and !$sortie -and !$defeat -and !$trace.EndsWith('-ambitions-1280x720'))) {
        throw 'Expected the output folder from -Pack -View ambitions, reign, farmtrial, sortie or defeattrial in 1280x720'
    }
    $tag=Get-Content -LiteralPath (Join-Path $trace 'campaigns.json') -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
    if ($tag.sha256 -cne $binary) { throw 'Campaign recordings do not match this binary' }
    $phases=@('oath','trade')
    $checks=@('oath','trade','autosave-after-every-season','continue-after-each-victory')
    if ($farms) {
        $farmNames=@('wait','truce','counterattack')
        $phases=$farmNames
        $checks=@('one-autumn-checkpoint','hold-village','buy-peace','dispatch-two-companies','victory','three-springs')
        if ($tag.files['start-301/quick.json'] -cne $tag.files['start-302/quick.json'] -or $tag.files['start-301/quick.json'] -cne $tag.files['start-303/quick.json']) {
            throw 'Branches must all start from the same autumn save'
        }
        $timeline.Add([ordered]@{event='shared-checkpoint'; sha256=$tag.files['start-301/quick.json']; season=14})
    }
    if ($longRun) { $checks+='200-season-reigns' }
    if ($defeat) {
        $phases=@('last-family')
        $checks=@('128-seasons','three-elections','repeated-defeat','protected-quick-and-auto','cancel-restart','first-turn-after-restart','F9','stock-purchase','rescue')
    }
    if ($sortie) {
        $phases=@('sortie')
        $checks=@('diplomacy','war','commander','right-click','duel','tactics','inspect-losses','first-summer')
        if ($SkipDuel) { $checks+='skip-presentation' }
    }
}
if ($realms -and $phases[0] -eq 'start') {
    $offices=@{12=100;29=100;101=101;24=101;27=101;28=101;102=102;15=102;31=102;32=102}
    $phases+=@(foreach ($role in 12,29,101,24,27,28,102,15,31,32) { "office-$role" })
    $checks+=@('all-eleven-starts','separate-accounts','cancel-before-signature','trade-counter-price','one-payment')
}
if ($TraceDirectory) { $checks+='compare-every-autosave-except-view' }
if ($ReplayFps -ne 30 -and !$TraceDirectory) {throw 'Use -ReplayFps with a replay directory'}
if ($SkipDuel -and (!$TraceDirectory -or !$sortie)) {throw 'Use -SkipDuel with a sortie recording'}
foreach ($phase in $phases) {
    $roaming=$dir
    if ($TraceDirectory -or $ReviewDirectory -or $Upgrade -or $phase -like 'office-*') { $roaming=Join-Path $dir $phase }
    $sandbox=@{ APPDATA=$roaming; LOCALAPPDATA=$roaming }
    $profile=Join-Path $roaming 'GreatSteppe'
    $log=Join-Path $profile 'logs/godot.log'
    $quick=Join-Path $profile 'campaigns/quick.json'
    $summer=Join-Path $profile 'campaigns/auto-2.json'
    $autumn=Join-Path $profile 'campaigns/auto-3.json'
    if ($ReviewDirectory) {
        $sample=$manifest.samples[$phase]
        $manual=Join-Path $profile 'campaigns/campaign-1.json'
        [void](New-Item -ItemType Directory -Path (Split-Path -Parent $manual))
        Copy-Item -LiteralPath (Join-Path $samples "$phase/campaign-1.json") -Destination $manual
        if ((Get-FileHash -LiteralPath $manual).Hash -cne $sample.sha256) { throw "Wrong manual slot $phase" }
    }
    if ($TraceDirectory) {
        $seed=if ($farms) {301+$farmNames.IndexOf($phase)} elseif ($phase -eq 'oath') {1223} elseif ($sortie) {1465} elseif ($defeat) {192} else {0}
        $start=Join-Path $trace "start-$seed"
        foreach ($leaf in 'inputs.json','quick.json') {
            if ((Get-FileHash -LiteralPath (Join-Path $start $leaf)).Hash -cne $tag.files["start-$seed/$leaf"]) {
                throw "Changed recording $start/$leaf"
            }
        }
        $case=Get-Content -Raw -Encoding utf8 -LiteralPath (Join-Path $start 'inputs.json')|ConvertFrom-Json -AsHashtable
        $turns=@($case.events|Where-Object {$_.Contains('turn')})
        if ($turns.Count -ne ($case.season-$startTurn) -or ($turns|Where-Object {!$_.Contains('campaign') -or $_.campaign -notmatch '^[a-f0-9]{64}$'})) {
            throw 'Repeat -View to record per-season campaign checksums'
        }
        if ($case.width -ne 1280 -or $case.height -ne 720 -or !$case.events.Count) { throw "Wrong capture $start" }
        [void](New-Item -ItemType Directory -Path (Split-Path -Parent $quick))
        Copy-Item -LiteralPath (Join-Path $start 'quick.json') -Destination $quick
    }
    if ($Upgrade) {
        [void](New-Item -ItemType Directory -Path (Split-Path -Parent $quick))
        $source=if ($phase -eq 'latest') {$latestSave} elseif ($phase -eq 'governors') {$levySave} elseif ($phase -eq 'councils') {$priorSave} else {$olderSave}
        Copy-Item -LiteralPath $source -Destination $quick
    }
    if ($WinterTrial) {
        [void](New-Item -ItemType Directory -Path (Split-Path -Parent $quick))
        Copy-Item -LiteralPath $trialPath -Destination $quick
    }
    if ($AutumnTrial) {
        [void](New-Item -ItemType Directory -Path (Split-Path -Parent $quick))
        Copy-Item -LiteralPath (Join-Path $project 'tests/fixtures/autumn-1495.json') -Destination $autumn
        if ((Get-FileHash -LiteralPath $autumn).Hash -cne 'B47888E933FCBB159F1AA9586A5C008EAAB1433A21EB3F2C224E3F342C41E9BB') {
            throw 'Unexpected autumn save'
        }
    }
    if (Test-Path -LiteralPath $log) { throw 'Launch log still exists' }
    $argsForGame="--windowed --resolution 1280x720 --audio-driver Dummy --max-fps $ReplayFps --disable-vsync"
    if ($phase -eq 'sortie') { $argsForGame+=' --print-fps' }
    $outLog=Join-Path $dir "$phase.stdout"
    $errLog=Join-Path $dir "$phase.stderr"
    $game=Start-Process -RedirectStandardOutput $outLog -RedirectStandardError $errLog -FilePath $exe.FullName -WindowStyle Hidden -ArgumentList $argsForGame -PassThru -WorkingDirectory $exe.DirectoryName -Environment $sandbox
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
        # A title and a log may exist before the first menu is interactive.
        # Require a continuous interval of responses instead of assuming a startup time.
        $ready=0
        while ([datetime]::UtcNow -lt $until -and !$game.HasExited -and $ready -lt 10) {
            if ([SteppeFrame]::Ready($window,$game.Id)) { ++$ready } else { $ready=0 }
            Start-Sleep -Milliseconds 125
        }
        if ($ready -lt 10) { throw "Unresponsive game window in $phase" }
        Send-CampaignKey 0x0d 1100
        if ($ReviewDirectory) {
            Invoke-ReviewSave $sample
        } elseif ($TraceDirectory) {
            Invoke-CampaignInputs $case
        } elseif ($WinterTrial) {
            Invoke-WinterTrial
        } elseif ($Upgrade) {
            if ($phase -eq 'latest') {Invoke-LatestUpgrade}
            elseif ($phase -eq 'governors') {Invoke-OfficeUpgrade}
            elseif ($phase -eq 'councils') {Invoke-CouncilUpgrade}
            else {Invoke-CampaignUpgrade}
        } elseif ($AutumnTrial) {
            # Force a sharing violation on a private copy, never on a live game file.
            $probe=Join-Path $dir 'locked.json'
            Copy-Item -LiteralPath $autumn -Destination $probe
            [SteppeFrame]::BusyCopy($probe)
            $record=Read-CampaignProof 'blocked' $probe 122
            if (!$timeline[-1].retries) {throw 'Missed lock contention'}
            $old=Read-CampaignProof 'original' $autumn 122
            Compare-CampaignProof 'blocked copy' $record $old
            Send-CampaignKey 0x74 350
            $next=Read-CampaignProof 'resumed' $quick 122 $old.time
            Compare-CouncilUpgrade 'resumed' $old $next
            Advance-Campaign
            $then=Read-CampaignProof 'continued' (Join-Path $profile 'campaigns/auto-1.json') 123 $next.time
            if (($then.body|ConvertFrom-Json -AsHashtable).centres.gold -ne 227) { throw 'Unexpected treasury' }
        } elseif ($phase -like 'office-*') {
            $role=[int]$phase.Substring(7)
            $opening=Open-RealmGame $offices[$role] $role
            Advance-Campaign
            $second=Read-CampaignProof "summer-$role" $summer 1 $opening.time
            $effective=($second.body | ConvertFrom-Json -AsHashtable -Depth 100).politics
            if ($effective.office -ne $role -or $effective.state -ne $offices[$role]) {throw "Wrong seat after first season $role"}
        } elseif ($phase -eq 'start') {
            if ($realms) {
                $opening=Open-RealmGame 100 100
                $first=Test-RealmExchange $opening
            } else {
                Send-CampaignKey 0x74 300
                $first=Read-CampaignProof 'spring' $quick 0
            }
            Advance-Campaign
            $auto=Read-CampaignProof 'summer' $summer 1
            if ($first.time -ge $auto.time) {throw 'No progress'}
        } else {
            Send-CampaignKey 0x74 300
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
        $game.WaitForExit()
        # Resource errors can be emitted after Godot closes logs/godot.log.
        $console=(Get-Content -LiteralPath $outLog,$errLog -Raw -Encoding utf8) -join [Environment]::NewLine
        if ($console -notmatch 'Shutdown complete window' -or $console -match '(?m)^(?:SCRIPT ERROR|FATAL ERROR|ERROR|WARNING):') {
            throw "Invalid $phase console output. See $outLog and $errLog"
        }
        $message=Get-Content -LiteralPath $log -Encoding utf8 -Raw
        if ($game.ExitCode -or $message -notmatch 'Shu valley loaded V' -or $message -notmatch 'Shutdown complete window' -or $message -match '(?m)^(?:SCRIPT ERROR|FATAL ERROR|ERROR|WARNING):') {
            throw "Invalid $phase exit or log. See $log"
        }
        $timeline.Add([ordered]@{event="$phase-exit"; process=$game.Id; code=$game.ExitCode; ms=$stepTime.ElapsedMilliseconds; output=$message.Trim()})
        Move-Item -LiteralPath $log -Destination (Join-Path $dir "$phase.log")
    } catch {
        # Keep incomplete evidence separate from verified.json. The last scheduled input
        # and wait durations remain available even if no new autosave was created.
        [ordered]@{build=$exe.Name; sha256=$binary; phase=$phase; replay_fps=$ReplayFps
            ms=$stepTime.ElapsedMilliseconds; reason=$_.Exception.Message; timeline=$timeline
        }|ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $dir 'incomplete.json') -Encoding utf8
        throw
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
    checks=$checks; pace_seconds=$PaceSeconds; replay_fps=$ReplayFps; timeline=$timeline
} |ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding utf8
Write-Output "Native session proof $report"
