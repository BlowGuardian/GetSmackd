<#
  collect-crash.ps1 - one zip with everything needed to diagnose a GetSmackd crash.

  Run it after something crashes, before relaunching the game: the game's own
  Player.log is overwritten the next time it starts. It collects the overlay and
  loader logs from this folder, the game's Unity log, Windows crash dumps and the
  Event Viewer entries around the crash, plus a short machine summary, and writes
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

# This script ships inside "loader files"; the loader and version.txt are one
# level up. If it was copied somewhere else, the folder it sits in is used.
$here = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$root = Split-Path -Parent $here
if (-not (Test-Path -LiteralPath (Join-Path $root 'GetSmackd.exe'))) { $root = $here }
$dirs = @($here, $root) | Select-Object -Unique
$cut  = (Get-Date).AddDays(-[math]::Abs($Days))

$stamp     = Get-Date -Format 'yyyyMMdd-HHmmss'
$stage     = Join-Path $env:TEMP "smackd-crash-$stamp"
$logsDir   = Join-Path $stage 'logs'
$gameDir   = Join-Path $stage 'game'
$systemDir = Join-Path $stage 'system'
New-Item -ItemType Directory -Force -Path $logsDir, $gameDir, $systemDir | Out-Null

if (-not $Quiet) {
    Write-Host ''
    Write-Host ' GetSmackd crash collector'
    Write-Host ' -------------------------'
    Write-Host " Install folder: $root"
    Write-Host ''
}

# ---------------------------------------------------------------- overlay logs
# Everything the overlay and the loader write, in both folders so a moved or
# half-updated install still reports what it has.
$names = @(
    'crash.log', 'hotkeys.log', 'status.log', 'debug.log', 'models.log',
    'wv2_error.log', 'selftest.log', 'GetSmackd.log', 'crosshair.log',
    'version.txt', 'CoreRR.cfg', 'robrun_runtime.txt'
)
$copied = 0
foreach ($name in $names) {
    foreach ($dir in $dirs) {
        $path = Join-Path $dir $name
        if (-not (Test-Path -LiteralPath $path)) { continue }
        $tag = Split-Path -Leaf $dir
        Copy-Item -LiteralPath $path -Destination (Join-Path $logsDir "$tag-$name") -Force
        $copied++
    }
}

# The folder itself, so a missing file is visible as missing rather than absent
# from a list nobody kept.
Get-ChildItem -LiteralPath $here -File |
    Select-Object Name, Length, LastWriteTime |
    Format-Table -AutoSize | Out-String -Width 300 |
    Set-Content -LiteralPath (Join-Path $systemDir 'loader-files.txt')
Get-ChildItem -LiteralPath $here -Directory |
    Select-Object Name | Format-Table -AutoSize | Out-String -Width 300 |
    Set-Content -LiteralPath (Join-Path $systemDir 'loader-folders.txt')

# Custom models are not copied (some are large); their names still say which one
# was loaded when the game went down.
$modelDir = Join-Path $here 'models'
if (Test-Path -LiteralPath $modelDir) {
    Get-ChildItem -LiteralPath $modelDir -Recurse -File |
        Select-Object FullName, Length, LastWriteTime |
        Format-Table -AutoSize | Out-String -Width 300 |
        Set-Content -LiteralPath (Join-Path $stage 'models.txt')
}

# ------------------------------------------------------------------- the build
# Size, timestamp, file version and hash, so the report is tied to one build.
$builds = @()
foreach ($file in 'GetSmackd.exe', 'RobRunPort.exe', 'RobRunAIO.exe', 'kd2.exe', 'kernel-mode.sys', 'WebView2Loader.dll') {
    foreach ($dir in $dirs) {
        $path = Join-Path $dir $file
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
    foreach ($file in 'GameAssembly.dll', 'global-metadata.dat', 'RobRun.exe') {
        $path = Join-Path $gameRoot $file
        if (Test-Path -LiteralPath $path) {
            $item = Get-Item -LiteralPath $path
            $gameLines += ("{0}  size={1}  modified={2}  version={3}" -f $item.Name, $item.Length, $item.LastWriteTime, $item.VersionInfo.FileVersion)
        }
    }
    Get-ChildItem -LiteralPath $gameRoot -Recurse -File -Filter 'output_log.txt' |
        ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $gameDir "output_log-$($_.LastWriteTime.ToString('yyyyMMdd-HHmmss')).txt") -Force
            $gameCopied++
        }
} else {
    $gameLines += 'install: not found through Steam libraries'
}
$gameLines | Set-Content -LiteralPath (Join-Path $gameDir 'game-build.txt')

# Windows Error Reporting dumps, when Windows or Unity was set to keep them.
$dumpCopied = 0
$dumpRoots = @(
    (Join-Path $env:LOCALAPPDATA 'CrashDumps'),
    (Join-Path $env:LOCALAPPDATA 'Temp')
)
foreach ($dumpRoot in $dumpRoots) {
    if (-not (Test-Path -LiteralPath $dumpRoot)) { continue }
    Get-ChildItem -LiteralPath $dumpRoot -Recurse -Depth 4 -File -Filter '*.dmp' |
        Where-Object { $_.LastWriteTime -gt $cut -and $_.Length -lt 300MB -and
                       ($_.FullName -match 'Crash' -or $_.Name -match 'RobRun|GetSmackd|Run') } |
        ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $gameDir $_.Name) -Force
            $dumpCopied++
        }
}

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
@(
    "what happened: $note"
    ''
    'Files in this report:'
    '  logs/    crash.log, hotkeys.log, status.log, debug.log, models.log, GetSmackd.log'
    '  game/    the game''s own Player.log and any Windows crash dump'
    '  system/  Event Viewer entries, build hashes, this machine'
) | Set-Content -LiteralPath (Join-Path $stage 'README.txt')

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
    Write-Host ' Send that zip back - nothing else is needed.'
} else {
    Write-Host " The zip could not be written. The folder is here: $stage"
    Write-Host ' Zip that folder by hand and send it.'
}
if (-not $Quiet) {
    Write-Host ''
    Read-Host ' Press Enter to close'
}
