#GetSmackd loader files

Keep this folder beside GetSmackd.exe.
kd2.exe maps kernel-mode.sys; RobRunPort.exe is the overlay.
WebView2Loader.dll must stay next to RobRunPort.exe.
Rebuild the driver with 3_src_driver\build_driver.bat,
then rerun this script to copy the new image here.

After a crash run collect-crash.bat: it zips every log in this folder, the
game's own Player.log, any Windows crash dump and the matching Event Viewer
entries onto the Desktop, to send back for a fix. Run it before starting the
game again, because the game overwrites its own log on the next launch.

If the game shows its own error box, run grab-error.bat: it reads the text
straight off the games windows, so the message is saved even when the copy
button was never pressed, and it also writes the end of Player.log with any
exception lines to a txt on the Desktop.
