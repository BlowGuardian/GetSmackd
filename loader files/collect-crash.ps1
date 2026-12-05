<#
  collect-crash.ps1 - one zip with everything needed to diagnose a GetSmackd crash.

  Run it after something crashes, before relaunching the game: the game's own
  Player.log is overwritten the next time it starts. It collects every log from
  the cheat folder, the game's Unity log, Windows crash dumps and the Event Viewer
  entries around the crash, plus a short machine summary, and writes
  smackd-crash-<date>.zip to the Desktop.

  Double-click collect-crash.bat to run this; it needs no administrator rights.
#>
[CmdletBinding()]
param(
    [string]$OutDir = [Environment]::GetFolderPath('Desktop'),
    [int]$Days = 2,
    [switch]$Quiet
)

$ErrorActionPreference = 'SilentlyContinue'

$here = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$cut  = (Get-Date).AddDays(-[math]::Abs($Days))

$stamp     = Get-Date -Format 'yyyyMMdd-HHmmss'
$stage     = Join-Path $env:TEMP "smackd-crash-$stamp"
$logsDir   = Join-Path $stage 'logs'
$gameDir   = Join-Path $stage 'game'
$systemDir = Join-Path $stage 'system'
New-Item -ItemType Directory -Force -Path $logsDir, $gameDir, $systemDir | Out-Null

# --------------------------------------------------------- where the cheat lives
# This ships inside "loader files" with the loader one level up, but it is often
# copied out of the zip on its own and run from the Desktop or Downloads. Look for
# the install the way a person would - here, next to here, and the usual user
# folders - so the logs are still found when the script is not in the cheat folder.
$roots  = @()
$looked = @()

function Add-Root([string]$dir) {
    if (-not $dir) { return }
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) { return }
    $full = (Resolve-Path -LiteralPath $dir).Path.TrimEnd('\')
    # Build stages and unpacked copies under %TEMP% are not somebody's install.
    if ($full.StartsWith($env:TEMP, [StringComparison]::OrdinalIgnoreCase)) { return }
    if ((Split-Path -Leaf $full) -eq 'loader files') { $full = Split-Path -Parent $full }
    foreach ($known in $script:roots) { if ($known.dir -eq $full) { return } }
    $loaderDir = Join-Path $full 'loader files'
    $hasExe = (Test-Path -LiteralPath (Join-Path $full 'GetSmackd.exe')) -or
              (Test-Path -LiteralPath (Join-Path $full 'RobRunPort.exe')) -or
              (Test-Path -LiteralPath (Join-Path $loaderDir 'GetSmackd.exe')) -or
              (Test-Path -LiteralPath (Join-Path $loaderDir 'RobRunPort.exe'))
    $logs = @()
    $logs += @(Get-ChildItem -LiteralPath $full -File -Filter '*.log')
    $logs += @(Get-ChildItem -LiteralPath $loaderDir -File -Filter '*.log')
    if (-not $hasExe -and $logs.Count -eq 0 -and -not (Test-Path -LiteralPath (Join-Path $full 'version.txt'))) { return }
    $newest = ($logs | Sort-Object LastWriteTime -Descending | Select-Object -First 1).LastWriteTime
    $script:roots += [pscustomobject]@{
        dir    = $full
        hasExe = [bool]$hasExe
        logs   = $logs.Count
        newest = $newest
    }
}

$seeds = @($here, (Split-Path -Parent $here))
foreach ($name in 'Desktop', 'Downloads', 'Documents', 'OneDrive\Desktop', 'OneDrive\Downloads') {
    $seeds += (Join-Path $env:USERPROFILE $name)
}
foreach ($seed in $seeds | Select-Object -Unique) {
    if (-not (Test-Path -LiteralPath $seed -PathType Container)) { continue }
    $looked += $seed
    Add-Root $seed
    Add-Root (Join-Path $seed 'loader files')
    Get-ChildItem -LiteralPath $seed -Recurse -Depth 3 -File -Filter '*.exe' |
        Where-Object { $_.Name -eq 'GetSmackd.exe' -or $_.Name -eq 'RobRunPort.exe' } |
        ForEach-Object { Add-Root $_.DirectoryName }
}

# An install that has the loader exe, logs and freshly written logs beats an old
# unpacked copy; two at most, so a stray download does not bloat the report.
$installDirs = @($roots |
    Sort-Object @{ Expression = { if ($_.hasExe) { 0 } else { 1 } } },
                @{ Expression = { $_.logs }; Descending = $true },
                @{ Expression = { $_.newest }; Descending = $true } |
    Select-Object -First 2 |
    ForEach-Object { $_.dir })

$dirs = @()
$i = 0
foreach ($root in $installDirs) {
    $i++
    $dirs += [pscustomobject]@{ dir = $root; tag = "r$i" }
    foreach ($sub in 'loader files', 'logs') {
        $path = Join-Path $root $sub
        if (Test-Path -LiteralPath $path -PathType Container) {
            $dirs += [pscustomobject]@{ dir = $path; tag = "r$i-$($sub -replace '\\', '-')" }
            if ($sub -eq 'loader files') {
                $deep = Join-Path $path 'logs'
                if (Test-Path -LiteralPath $deep -PathType Container) {
                    $dirs += [pscustomobject]@{ dir = $deep; tag = "r$i-loaderfiles-logs" }
                }
            }
        }
    }
}
if (-not $dirs) { $dirs = @([pscustomobject]@{ dir = $here; tag = 'here' }) }

if (-not $Quiet) {
    Write-Host ''
    Write-Host ' GetSmackd crash collector'
    Write-Host ' -------------------------'
    if ($installDirs) { foreach ($d in $installDirs) { Write-Host " Install folder: $d" } }
    else { Write-Host ' Install folder: not found on this PC - the overlay logs will be missing' }
    Write-Host ''
}

# ---------------------------------------------------------------- overlay logs
# Every log the overlay and the loader write, and anything else ending in .log in
# the install and its "loader files"/"logs" folders, so a log that was renamed or
# added later is still collected instead of only a fixed list of names.
$copied  = 0
$sources = @()
foreach ($entry in $dirs) {
    Get-ChildItem -LiteralPath $entry.dir -File -Filter '*.log' |
        Where-Object { $_.Length -lt 200MB } |
        ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $logsDir "$($entry.tag)-$($_.Name)") -Force
            $script:copied++
            $script:sources += $_.FullName
        }
    foreach ($name in 'version.txt', 'CoreRR.cfg', 'robrun_runtime.txt') {
        $path = Join-Path $entry.dir $name
        if (Test-Path -LiteralPath $path) {
            Copy-Item -LiteralPath $path -Destination (Join-Path $logsDir "$($entry.tag)-$name") -Force
            $script:copied++
            $script:sources += $path
        }
    }
}

# The folders themselves, so a missing file is visible as missing rather than
# absent from a list nobody kept.
$listing = @()
foreach ($entry in $dirs) {
    $listing += "== $($entry.dir)"
    $listing += (Get-ChildItem -LiteralPath $entry.dir -File |
        Select-Object Name, Length, LastWriteTime |
        Format-Table -AutoSize | Out-String -Width 300)
    $subs = Get-ChildItem -LiteralPath $entry.dir -Directory | Select-Object -ExpandProperty Name
    $listing += "   folders: $($subs -join ', ')"
}
$listing | Set-Content -LiteralPath (Join-Path $systemDir 'loader-files.txt')

# What was searched and what came of it: a report with no logs has to say so.
$where = @()
$where += "script folder: $here"
if ($installDirs) { foreach ($d in $installDirs) { $where += "install found: $d" } }
else { $where += 'install found: none - no GetSmackd.exe, RobRunPort.exe or overlay log was found' }
$where += ''
$where += 'searched:'
foreach ($p in $looked | Select-Object -Unique) { $where += "  $p" }
$where += ''
$where += 'log folders read:'
foreach ($entry in $dirs) { $where += "  $($entry.dir)" }
$where += ''
$where += "log files copied: $copied"
foreach ($p in $sources) { $where += "  $p" }
$where | Set-Content -LiteralPath (Join-Path $systemDir 'install-dirs.txt')

# Custom models are not copied (some are large); their names still say which one
# was loaded when the game went down.
foreach ($entry in $dirs) {
    $modelDir = Join-Path $entry.dir 'models'
    if (-not (Test-Path -LiteralPath $modelDir)) { continue }
    Get-ChildItem -LiteralPath $modelDir -Recurse -File |
        Select-Object FullName, Length, LastWriteTime |
        Format-Table -AutoSize | Out-String -Width 300 |
        Add-Content -LiteralPath (Join-Path $stage 'models.txt')
}

# ------------------------------------------------------------------- the build
# Size, timestamp, file version and hash, so the report is tied to one build.
$builds = @()
foreach ($file in 'GetSmackd.exe', 'RobRunPort.exe', 'RobRunAIO.exe', 'kd2.exe', 'kernel-mode.sys', 'WebView2Loader.dll') {
    foreach ($entry in $dirs) {
        $path = Join-Path $entry.dir $file
        if (-not (Test-Path -LiteralPath $path)) { continue }
        $item = Get-Item -LiteralPath $path
        $builds += [pscustomobject]@{
            file            = $item.FullName
            size            = $item.Length
            modified        = $item.LastWriteTime
            file_version    = $item.VersionInfo.FileVersion
            product_version = $item.VersionInfo.ProductVersion
            sha256          = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        }
    }
}
$builds | Format-List | Out-String -Width 300 |
    Set-Content -LiteralPath (Join-Path $systemDir 'builds.txt')

# --------------------------------------------------------------- the game side
# Unity's crash handler writes a dump and a crash report into
# <LocalLow>\<company>\<product>\Crashes, and that report names the faulting
# module. A game that vanishes without a Windows "Application Error" entry has
# usually been caught there, so it is the one place a silent close leaves a trace.
$crashCopied = 0
$crashTags   = @()
$crashSeen   = @{}
function Copy-CrashTree([string]$from, [string]$tag, [switch]$All) {
    if (-not (Test-Path -LiteralPath $from -PathType Container)) { return }
    $key = "$from|$tag"
    if ($script:crashSeen.ContainsKey($key)) { return }
    $script:crashSeen[$key] = 1
    $files = @(Get-ChildItem -LiteralPath $from -Recurse -Depth 3 -File |
        Where-Object { $_.Length -lt 200MB -and ($All -or $_.LastWriteTime -gt $cut) })
    foreach ($f in $files) {
        $rel = $f.FullName.Substring($from.Length).TrimStart('\') -replace '\\', '-'
        $target = Join-Path $gameDir "crashes-$tag-$rel"
        Copy-Item -LiteralPath $f.FullName -Destination $target -Force
        if (Test-Path -LiteralPath $target) {
            $script:crashCopied++
            $script:crashTags += "$($f.FullName)  $($f.Length) bytes  $($f.LastWriteTime)"
        }
    }
}

# Unity writes Player.log under AppData\LocalLow\<company>\<product>, and it is
# overwritten on every launch, so it is copied before the next start.
$localLow = Join-Path $env:USERPROFILE 'AppData\LocalLow'
$gameCopied = 0
if (Test-Path -LiteralPath $localLow) {
    Get-ChildItem -LiteralPath $localLow -Recurse -File -Filter 'Player*.log' |
        Where-Object { $_.LastWriteTime -gt $cut } |
        ForEach-Object {
            $tag = "$($_.Directory.Parent.Name)-$($_.Directory.Name)"
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $gameDir "$tag-$($_.Name)") -Force
            $gameCopied++
            Copy-CrashTree (Join-Path $_.Directory.FullName 'Crashes') $tag
            # The game reports through Sentry; an exited-abnormally session leaves its
            # event, breadcrumbs and any native dump here.
            Copy-CrashTree (Join-Path $_.Directory.FullName '.sentry-native') $tag -All
            Copy-CrashTree (Join-Path $_.Directory.FullName 'Sentry') $tag -All
        }
}

# The game install: build timestamps and the older output_log.txt when the game
# still writes one.
$libraries = @()
$steamPath = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -Name SteamPath).SteamPath
if ($steamPath) {
    $libraries += $steamPath
    $vdf = Join-Path $steamPath 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdf) {
        foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) {
            $libraries += ($m.Groups[1].Value -replace '\\\\', '\')
        }
    }
}
$gameRoot = $null
foreach ($library in $libraries | Select-Object -Unique) {
    $candidate = Join-Path $library 'steamapps\common\Rob Run'
    if (Test-Path -LiteralPath $candidate) { $gameRoot = $candidate; break }
}
$gameLines = @()
if ($gameRoot) {
    $gameLines += "install: $gameRoot"
    foreach ($file in 'GameAssembly.dll', 'global-metadata.dat') {
        $path = Join-Path $gameRoot $file
        if (Test-Path -LiteralPath $path) {
            $item = Get-Item -LiteralPath $path
            $gameLines += ("{0}  size={1}  modified={2}  version={3}" -f $item.Name, $item.Length, $item.LastWriteTime, $item.VersionInfo.FileVersion)
        }
    }
    # The process name is what the Event Viewer fault entry calls the game.
    $exes = Get-ChildItem -LiteralPath $gameRoot -File -Filter '*.exe' | Select-Object -ExpandProperty Name
    if ($exes) { $gameLines += "exe:         $($exes -join ', ')" }
    Get-ChildItem -LiteralPath $gameRoot -Recurse -File -Filter 'output_log.txt' |
        ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $gameDir "output_log-$($_.LastWriteTime.ToString('yyyyMMdd-HHmmss')).txt") -Force
            $gameCopied++
        }
} else {
    $gameLines += 'install: not found through Steam libraries'
}
$gameLines | Set-Content -LiteralPath (Join-Path $gameDir 'game-build.txt')

# ------------------------------------------------------------ was it even a crash
# Windows Error Reporting keeps a Report.wer for every crash it saw, with the
# exception code and the faulting module, even when no dump was written.
$werCopied = 0
$werNotes  = @()
$werRoots  = @(
    (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\WER\ReportArchive'),
    (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\WER\ReportQueue'),
    (Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportArchive'),
    (Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportQueue')
)
foreach ($werRoot in $werRoots) {
    if (-not (Test-Path -LiteralPath $werRoot -PathType Container)) {
        $werNotes += "not present: $werRoot"
        continue
    }
    $reports = @(Get-ChildItem -LiteralPath $werRoot -Directory | Where-Object { $_.LastWriteTime -gt $cut })
    if (-not $reports) { $werNotes += "no report newer than $Days days in $werRoot"; continue }
    $matched = 0
    foreach ($d in $reports) {
        $rep = Join-Path $d.FullName 'Report.wer'
        if (-not (Test-Path -LiteralPath $rep)) { continue }
        $text = Get-Content -LiteralPath $rep -Raw
        if ($text -notmatch 'Rob.?Run|Kefir|Unity|GetSmackd|RobRunPort') { continue }
        $matched++
        $target = Join-Path $systemDir "wer-$($d.Name).txt"
        Copy-Item -LiteralPath $rep -Destination $target -Force
        if (Test-Path -LiteralPath $target) {
            $script:werCopied++
            $werNotes += "copied: $($d.FullName)  $($d.LastWriteTime)"
        }
        Get-ChildItem -LiteralPath $d.FullName -File |
            Where-Object { $_.Name -ne 'Report.wer' -and $_.Length -lt 50MB } |
            ForEach-Object {
                Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $gameDir "wer-$($d.Name)-$($_.Name)") -Force
            }
    }
    if ($matched -eq 0) { $werNotes += "no ROB RUN report newer than $Days days in $werRoot" }
}

# EasyAntiCheat writes a log when it stops a process; a game that is closed rather
# than crashed usually says so there.
$eacNotes = @()
$eacRoots = @()
if ($gameRoot) { $eacRoots += (Join-Path $gameRoot 'EasyAntiCheat') }
$eacRoots += (Join-Path $env:LOCALAPPDATA 'EasyAntiCheat')
$eacRoots += (Join-Path $env:ProgramData 'EasyAntiCheat')
$eacRoots += 'C:\Program Files (x86)\EasyAntiCheat'
foreach ($eacRoot in $eacRoots | Select-Object -Unique) {
    if (-not (Test-Path -LiteralPath $eacRoot -PathType Container)) { $eacNotes += "not present: $eacRoot"; continue }
    $eacFiles = @(Get-ChildItem -LiteralPath $eacRoot -Recurse -Depth 2 -File |
        Where-Object { $_.LastWriteTime -gt $cut -and $_.Length -lt 20MB -and $_.Extension -in '.log', '.txt' } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 8)
    if (-not $eacFiles) { $eacNotes += "no log newer than $Days days in $eacRoot"; continue }
    foreach ($f in $eacFiles) {
        Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $gameDir "eac-$($f.Name)") -Force
        $eacNotes += "copied: $($f.FullName)  $($f.LastWriteTime)"
    }
}

$crashNotes = @()
$crashNotes += "unity crash files copied: $crashCopied"
foreach ($line in $crashTags) { $crashNotes += "  $line" }
if ($crashCopied -eq 0) { $crashNotes += "  none - no Unity crash report newer than $Days days" }
$crashNotes += ''
$crashNotes += 'windows error reporting:'
$crashNotes += $werNotes
$crashNotes += ''
$crashNotes += 'easy anti-cheat:'
$crashNotes += $eacNotes
$crashNotes | Set-Content -LiteralPath (Join-Path $systemDir 'crash-sources.txt')

# Windows Error Reporting dumps, when Windows or Unity was set to keep them, plus
# the bugcheck dump after a blue screen.
$dumpCopied = 0
$dumpNotes  = @()
$dumpRoots  = @(
    (Join-Path $env:LOCALAPPDATA 'CrashDumps'),
    (Join-Path $env:LOCALAPPDATA 'Temp'),
    'C:\Windows\Minidump'
)
foreach ($dumpRoot in $dumpRoots) {
    if (-not (Test-Path -LiteralPath $dumpRoot)) { $dumpNotes += "not present: $dumpRoot"; continue }
    # C:\Windows\Minidump is flat and often needs administrator rights just to
    # list, so it is read without recursion and its names are recorded below.
    $found = if ($dumpRoot -eq 'C:\Windows\Minidump') {
        @(Get-ChildItem -LiteralPath $dumpRoot -File -Filter '*.dmp' |
            Where-Object { $_.LastWriteTime -gt $cut -and $_.Length -lt 300MB } |
            Sort-Object LastWriteTime -Descending | Select-Object -First 3)
    } else {
        @(Get-ChildItem -LiteralPath $dumpRoot -Recurse -Depth 4 -File -Filter '*.dmp' |
            Where-Object {
                $_.LastWriteTime -gt $cut -and $_.Length -lt 300MB -and
                ($_.FullName -match 'Crash' -or $_.Name -match 'RobRun|GetSmackd|Run')
            })
    }
    if (-not $found) { $dumpNotes += "no dumps newer than $Days days in $dumpRoot"; continue }
    foreach ($d in $found) {
        $target = Join-Path $gameDir $d.Name
        Copy-Item -LiteralPath $d.FullName -Destination $target -Force
        if (Test-Path -LiteralPath $target) {
            $dumpCopied++
            $dumpNotes += "copied: $($d.FullName)  $($d.Length) bytes  $($d.LastWriteTime)"
        } else {
            $dumpNotes += "NOT readable without administrator rights: $($d.FullName)  $($d.Length) bytes  $($d.LastWriteTime)"
        }
    }
}
if (Test-Path -LiteralPath 'C:\Windows\Minidump') {
    $known = @(Get-ChildItem -LiteralPath 'C:\Windows\Minidump' -File -Filter '*.dmp' | Select-Object -ExpandProperty Name)
    if ($known) { $dumpNotes += "minidumps present: $($known -join ', ')  (only dumps newer than $Days days are copied)" }
    else { $dumpNotes += 'C:\Windows\Minidump is empty, or needs administrator rights to list' }
}
$dumpNotes | Set-Content -LiteralPath (Join-Path $systemDir 'minidumps.txt')

# ---------------------------------------------------------------- Event Viewer
# Application: an application fault names the exact module and offset, which is
# the same thing crash.log says for our own process.
$since = $cut
$events = @()
try {
    $events = Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $since } -MaxEvents 5000 -ErrorAction Stop |
        Where-Object { $_.Message -match 'RobRun|Rob Run|GetSmackd|kd2|kernel-mode|WebView2Loader' }
} catch { }
if ($events) {
    $events | Select-Object TimeCreated, Id, LevelDisplayName, ProviderName, Message |
        Format-List | Out-String -Width 400 |
        Set-Content -LiteralPath (Join-Path $systemDir 'events-application.txt')
} else {
    'No matching Application events in the window.' |
        Set-Content -LiteralPath (Join-Path $systemDir 'events-application.txt')
}

# System: a blue screen, an unexpected shutdown or a power loss.
$sysEvents = @()
try {
    $sysEvents = Get-WinEvent -FilterHashtable @{
        LogName   = 'System'
        StartTime = $since
        Id        = 41, 1001, 6008, 6005, 6006, 6009, 1074
    } -MaxEvents 1000 -ErrorAction Stop
} catch { }
if ($sysEvents) {
    $sysEvents | Select-Object TimeCreated, Id, LevelDisplayName, ProviderName, Message |
        Format-List | Out-String -Width 400 |
        Set-Content -LiteralPath (Join-Path $systemDir 'events-system.txt')
} else {
    'No shutdown or bugcheck events in the window.' |
        Set-Content -LiteralPath (Join-Path $systemDir 'events-system.txt')
}

# -------------------------------------------------------------- machine summary
$lines = @()
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
$lines += "collected:   $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
$lines += "computer:    $env:COMPUTERNAME  user: $env:USERNAME"
$lines += "windows:     $($os.Caption) $($os.Version) build $($os.BuildNumber) $($os.OSArchitecture)"
$lines += "ram:         $([math]::Round($cs.TotalPhysicalMemory / 1GB, 1)) GB"
$lines += "hypervisor:  $($cs.HypervisorPresent)  (Hyper-V or VBS active blocks the mapper)"
$lines += "powershell:  $($PSVersionTable.PSVersion)"
foreach ($gpu in Get-CimInstance Win32_VideoController) {
    $lines += "gpu:         $($gpu.Name)  driver $($gpu.DriverVersion)  $($gpu.DriverDate)"
}
foreach ($av in Get-CimInstance -Namespace 'root\SecurityCenter2' -ClassName AntiVirusProduct) {
    $lines += "av:          $($av.displayName)  state=$($av.productState)"
}
try {
    $dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard
    $lines += "deviceguard: services=$($dg.SecurityServicesRunning -join ',')  code-integrity=$($dg.CodeIntegrityPolicyEnforcementStatus)"
} catch {
    $lines += 'deviceguard: not readable without administrator rights'
}
$webview = Get-ChildItem -LiteralPath 'C:\Program Files (x86)\Microsoft\EdgeWebView\Application' -Directory |
    Where-Object { $_.Name -match '^\d+\.' } |
    Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if ($webview) { $lines += "webview2:    $($webview.Name)" }
else { $lines += 'webview2:    not found in Program Files (x86)' }
if ($installDirs) { foreach ($d in $installDirs) { $lines += "cheat:       $d" } }
else { $lines += 'cheat:       not found on this PC' }
$gameLines | ForEach-Object { $lines += "game:        $_" }
$lines | Set-Content -LiteralPath (Join-Path $systemDir 'system-info.txt')

# -------------------------------------------------------------------- the note
$note = ''
if (-not $Quiet) {
    Write-Host ''
    Write-Host ' In one line: what were you doing when it crashed?'
    Write-Host ' (menu open? spin bot / fly / FOV / a custom model? what happened?)'
    $note = Read-Host
}
$readme = @(
    "what happened: $note"
    ''
    'Files in this report:'
    '  logs/    every *.log from the cheat folder and its loader files folder'
    '  game/    the game''s own Player.log and any Windows crash dump'
    '  system/  Event Viewer entries, build hashes, minidumps.txt, install-dirs.txt, crash-sources.txt, this machine'
    ''
    "overlay log files: $copied"
    "game logs:         $gameCopied"
    "crash dumps:       $dumpCopied"
    "unity crash files: $crashCopied"
    "wer reports:       $werCopied"
    ''
)
if ($crashCopied -eq 0) {
    $readme += ''
    $readme += 'No Unity crash report was found: the game was closed without the crash'
    $readme += 'handler catching an exception, or its Crashes folder had been cleared.'
    $readme += ''
}
if ($installDirs) {
    foreach ($d in $installDirs) { $readme += "cheat folder:      $d" }
} else {
    $readme += 'cheat folder:      NOT FOUND - no GetSmackd.exe or overlay log was found on this PC'
}
if ($copied -eq 0) {
    $readme += ''
    $readme += 'No overlay logs were found. Run collect-crash.bat from inside the folder that'
    $readme += 'holds GetSmackd.exe (or the "loader files" folder next to it) and send that zip.'
}
$readme | Set-Content -LiteralPath (Join-Path $stage 'README.txt')

# ----------------------------------------------------------------------- the zip
if (-not (Test-Path -LiteralPath $OutDir)) { $OutDir = $env:TEMP }
$zip = Join-Path $OutDir "smackd-crash-$stamp.zip"
$ok = $false
try {
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
    Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip -CompressionLevel Optimal -Force -ErrorAction Stop
    $ok = Test-Path -LiteralPath $zip
} catch { $ok = $false }

Write-Host ''
if ($ok) {
    $mb = [math]::Round((Get-Item -LiteralPath $zip).Length / 1MB, 1)
    Remove-Item -LiteralPath $stage -Recurse -Force
    Write-Host " Crash report saved: $zip  ($mb MB)"
    Write-Host " Log files copied: $copied   game logs: $gameCopied   dumps: $dumpCopied"
    if ($copied -eq 0) {
        Write-Host ' No overlay logs were found: run this from the folder that has GetSmackd.exe.'
    }
    Write-Host ' Send that zip back - nothing else is needed.'
} else {
    Write-Host " The zip could not be written. The folder is here: $stage"
    Write-Host ' Zip that folder by hand and send it.'
}
if (-not $Quiet) {
    Write-Host ''
    Read-Host ' Press Enter to close'
}
