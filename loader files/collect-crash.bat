@echo off
rem Double-click this after a crash: it collects every log, the game's own
rem Player.log, any Windows crash dump and the matching Event Viewer entries
rem into one zip on the Desktop to send back. Nothing is started or changed, and
rem it needs no administrator rights. Run it before starting the game again,
rem because the game overwrites its own log on the next launch.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0collect-crash.ps1"
if errorlevel 1 pause
