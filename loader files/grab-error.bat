@echo off
rem Double-click this to capture ROB RUN's own error dialog. It reads the text
rem straight off the game's windows, so the message is saved even though the
rem dialog's copy button was never pressed, and it also writes the end of the
rem game's Player.log with any exception lines. Leave the error open and it is
rem saved within half a second. Nothing is started, changed or sent anywhere,
rem and it needs no administrator rights. Close the window or press Ctrl+C to
rem stop the watch.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0grab-error.ps1"
if errorlevel 1 pause
