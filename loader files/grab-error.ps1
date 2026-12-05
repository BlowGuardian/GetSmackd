<#
    grab-error.ps1 - catch the text of ROB RUN's own error dialog.

    Run it before the game errors (double-click grab-error.bat). It watches every
    window the game owns, and the moment a dialog appears or its text changes it
    writes that text to a txt file on the Desktop. No administrator rights, no
    clipboard needed - it reads the window controls directly, so the message is
    captured even though the dialog's own "copy" button was never pressed.

    Options:
      -Minutes N     how long to watch (default 15)
      -Once          take one snapshot now and exit
      -OutFile path  write there instead of the Desktop
      -ProcessName   process to watch (default "ROB RUN")
    Leave the error dialog open. Ctrl+C stops it when you have had enough.
#>
[CmdletBinding()]
param(
    [string]$ProcessName = 'ROB RUN',
    [string]$OutFile,
    [int]$Minutes = 60,
    [switch]$Once,
    [switch]$Quiet
)

$ErrorActionPreference = 'Continue'

Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class WinText
{
    delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr lParam);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr hWnd, StringBuilder text, int max);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr hWnd, StringBuilder text, int max);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hWnd);

    public class WinInfo
    {
        public long Handle;
        public uint Pid;
        public string Class = "";
        public string Title = "";
        public bool Visible;
        public List<string> Children = new List<string>();
    }

    static string Text(IntPtr h)
    {
        StringBuilder sb = new StringBuilder(8192);
        GetWindowTextW(h, sb, sb.Capacity);
        return sb.ToString();
    }

    static string Cls(IntPtr h)
    {
        StringBuilder sb = new StringBuilder(256);
        GetClassNameW(h, sb, sb.Capacity);
        return sb.ToString();
    }

    public static List<WinInfo> All()
    {
        List<WinInfo> list = new List<WinInfo>();
        EnumWindows(delegate(IntPtr h, IntPtr l)
        {
            uint pid;
            GetWindowThreadProcessId(h, out pid);
            WinInfo w = new WinInfo();
            w.Handle = h.ToInt64();
            w.Pid = pid;
            w.Class = Cls(h);
            w.Title = Text(h);
            w.Visible = IsWindowVisible(h);
            EnumChildWindows(h, delegate(IntPtr c, IntPtr l2)
            {
                string t = Text(c);
                string k = Cls(c);
                if (t.Length > 0)
                {
                    if (w.Children.Count < 300) w.Children.Add(k + " : " + t);
                }
                return true;
            }, IntPtr.Zero);
            list.Add(w);
            return true;
        }, IntPtr.Zero);
        return list;
    }
}
"@

function Get-Stamp { (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') }

if (-not $OutFile) {
    $desk = [Environment]::GetFolderPath('Desktop')
    if (-not $desk) { $desk = $PSScriptRoot }
    $OutFile = Join-Path $desk ('smackd-in-game-error-' + (Get-Date).ToString('yyyyMMdd-HHmmss') + '.txt')
}

function Write-Block([string]$text) {
    try {
        [System.IO.File]::AppendAllText($OutFile, $text, [System.Text.Encoding]::UTF8)
    } catch {
        Write-Host "could not write $OutFile : $($_.Exception.Message)"
    }
}

function Get-GameProcesses {
    $procs = @()
    try {
        $procs = @(Get-Process -ErrorAction Stop | Where-Object { $_.ProcessName -ieq $ProcessName -or $_.ProcessName -like ($ProcessName + '*') })
    } catch { }
    return $procs
}

# signature per window, so a dialog is written once and again only when it changes
$seen = @{}
# script scope on purpose: the loop calls Capture-Snapshot, and a plain local would be
# thrown away each call, re-writing the same clipboard twenty times a second
$script:lastClip = ''
$script:lastProcSet = ''

function Capture-Snapshot([switch]$Header) {
    $procs = Get-GameProcesses
    $pids = @($procs | ForEach-Object { $_.Id })
    $windows = @( [WinText]::All() )

    if ($Header -or -not (Test-Path $OutFile)) {
        $lines = @()
        $lines += "smackd in-game error capture"
        $lines += "started : $(Get-Stamp)"
        $lines += "machine : $env:COMPUTERNAME   user: $env:USERNAME"
        $lines += "watching: $ProcessName"
        if ($procs.Count -gt 0) {
            $lines += ("process : " + (($procs | ForEach-Object { "$($_.ProcessName) pid $($_.Id)" }) -join ', '))
        } else {
            $lines += "process : not running (start the game, then leave the error dialog open)"
        }
        $lines += ""
        Write-Block (($lines -join "`r`n") + "`r`n")
    }

    $found = 0
    foreach ($w in $windows) {
        $mine = ($pids -contains [int]$w.Pid)
        # dialogs the game spawns keep the game as owner; anything else titled like an
        # error is only taken when its text actually looks like one
        $dialog = ($w.Class -eq '#32770')
        if (-not $mine -and -not $dialog) { continue }
        if (-not $mine -and $w.Title -notmatch 'ROB RUN|Unity|Error|Crash|Exception') { continue }
        # helper windows every process owns (IME, DDE, tray icons) are noise here
        if ($w.Title -match '^(Default IME|MSCTFIME UI|GDI\+ Window.*|DDE Server Window|MS_WebcheckMonitor|BluetoothNotificationAreaIconWindowClass|Program Manager|Desktop|Window)$') { continue }
        if ($w.Title -eq '' -and $w.Children.Count -le 2) { continue }

        $sig = "$($w.Handle)|$($w.Title)|" + ($w.Children -join ';')
        if ($seen.ContainsKey($sig)) { continue }
        $seen[$sig] = 1
        $found++

        $b = @()
        $b += "===== $(Get-Stamp) ====="
        $b += "window   : class=$($w.Class) title=[$($w.Title)] visible=$($w.Visible) pid=$($w.Pid)"
        if ($w.Children.Count -gt 0) {
            $b += "text inside the window:"
            foreach ($c in $w.Children) { $b += "  $c" }
        }
        $b += ""
        Write-Block (($b -join "`r`n") + "`r`n")
        if (-not $Quiet) { Write-Host "captured window: [$($w.Title)] -> $OutFile" }
    }

    # the game sometimes puts the message on the clipboard itself; harmless to check.
    # a bare path (ours, or one copied out of the console) is not the error text.
    try {
        $clip = Get-Clipboard -Raw -ErrorAction Stop
    } catch { $clip = $null }
    if ($clip) { $clip = $clip.Trim() }
    $pathOnly = ($clip -and $clip -notmatch "`n" -and $clip -match '^[A-Za-z]:\\.*$')
    if ($clip -and -not $pathOnly -and $clip -ne $script:lastClip -and $clip.Length -lt 8000) {
        $script:lastClip = $clip
        if ($clip -match 'Exception|Error|Null|Unity|ROB RUN|at ') {
            $b = @()
            $b += "===== $(Get-Stamp) clipboard ====="
            $b += $clip
            $b += ""
            Write-Block (($b -join "`r`n") + "`r`n")
            if (-not $Quiet) { Write-Host "captured clipboard text" }
        }
    }
    return $found
}

function Write-Tail {
    $dir = Join-Path $env:USERPROFILE 'AppData\LocalLow\Kefir\ROB RUN'
    foreach ($name in @('Player.log', 'Player-prev.log')) {
        $p = Join-Path $dir $name
        if (-not (Test-Path -LiteralPath $p)) { continue }
        $b = @()
        $b += "===== $(Get-Stamp) $name (last 120 lines) ====="
        $b += (Get-Content -LiteralPath $p -Tail 120 -ErrorAction SilentlyContinue)
        $b += ""

        # the in-game dialog usually comes from a managed exception, and those
        # are written to the log even when the message box is dismissed unseen.
        # the stack below the message is the part that names the game's own code,
        # so it is copied along with it instead of only the matching line.
        $all = @(Get-Content -LiteralPath $p -ErrorAction SilentlyContinue)
        $hits = @()
        for ($i = 0; $i -lt $all.Count; $i++) {
            if ($all[$i] -match 'Exception|NullReference|StackOverflow|OutOfMemory|Assertion|Fatal|error CS') { $hits += $i }
        }
        # keep the last few only, a spammy log would otherwise dwarf the dialog text
        if ($hits.Count -gt 6) { $hits = $hits[($hits.Count - 6)..($hits.Count - 1)] }

        $b += "----- $name : exception-looking lines ($($hits.Count)) -----"
        foreach ($i in $hits) {
            $b += "$($i + 1): $($all[$i])"
            $j = $i + 1
            $frames = 0
            while ($j -lt $all.Count -and $all[$j] -match '^\s+at ') {
                $b += "      $($all[$j].Trim())"
                $j++
                $frames++
                if ($frames -ge 25) { break }
            }
        }
        $b += ""
        Write-Block (($b -join "`r`n") + "`r`n")
    }
}

Capture-Snapshot -Header | Out-Null
Write-Tail

if ($Once) {
    if (-not $Quiet) { Write-Host "snapshot written to $OutFile" }
    exit 0
}

if (-not $Quiet) {
    Write-Host "watching '$ProcessName' for $Minutes minutes. Leave the error dialog open."
    Write-Host "file: $OutFile"
    Write-Host "Ctrl+C stops the watch."
}

$script:lastProcSet = ((Get-GameProcesses | ForEach-Object { $_.Id }) -join ',')
$deadline = (Get-Date).AddMinutes($Minutes)
while ((Get-Date) -lt $deadline) {
    $n = Capture-Snapshot
    $now = ((Get-GameProcesses | ForEach-Object { $_.Id }) -join ',')
    $changed = ($now -ne $script:lastProcSet)
    # the game closing is exactly when the interesting exception is written, and no
    # dialog is left to capture, so the logs get dumped again at that point
    if ($n -gt 0 -or $changed) {
        if ($changed) {
            $note = if ($now) { "process set now: $now" } else { "game process is gone" }
            Write-Block (("===== $(Get-Stamp) $note =====" + "`r`n" + "`r`n"))
            $script:lastProcSet = $now
        }
        Write-Tail
    }
    Start-Sleep -Milliseconds 400
}

if (-not $Quiet) { Write-Host "watch finished. send this file: $OutFile" }
exit 0
