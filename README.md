# #GetSmackd — ROB RUN

**Version 2.0.0** · https://github.com/BlowGuardian/GetSmackd

External ROB RUN cheat: ESP, aim assist, loot and radar, instant reveal and a
detached camera, plus a loader that maps the driver and starts the overlay.

## What is in this folder

```
GetSmackd.exe            the loader (run this)
loader files/
  RobRunPort.exe         the overlay and its F1 menu
  WebView2Loader.dll     required next to RobRunPort.exe
  kd2.exe                driver mapper
  kernel-mode.sys        the driver image
  kd2.cfg                mapper switches
  ROB RUN.url            Steam shortcut the loader opens
```

`GetSmackd.exe` and `loader files` must stay together. Move the whole folder,
not the exe on its own.

## Install

1. Extract the folder somewhere outside a protected location (for example
   `C:\GetSmackd`). Do not run it from inside a zip.
2. Start `GetSmackd.exe` and accept the administrator prompt.
3. Press **LAUNCH**. The loader maps the driver, opens ROB RUN through Steam and
   starts the overlay once the game owns its window.
4. In game: **Ctrl+F1** menu, **Ctrl+Insert** overlay on/off, **Ctrl+End** exit.

The log is hidden until you press **LOG**. While hidden the panel shows the
version and the credits; both credit rows open their UnknownCheats thread.

Requirements: Windows 10/11 64-bit, administrator rights, the WebView2 Runtime
(bundled with Windows 11) and ROB RUN installed through Steam.

Memory Integrity / HVCI and Hyper-V block the mapper. The loader refuses to
start in that state instead of failing halfway through.

## Menu

| Tab | What is there |
| --- | --- |
| Combat | Aim assist, target joint, FOV, smoothing, bind key |
| Visuals | Boxes, skeleton, chams, ranges, marker text, vehicles, colours |
| World | Loot and containers, rarity filter, instant reveal, radar |
| Camera | Freecam: bind, hold/toggle, speed, look sensitivity |
| Config | Save/load `CoreRR.cfg`, hotkeys, file names |
| About | Version and credits |

### Camera (freecam)

`W A S D` move, `Space`/`Ctrl` up and down, `Shift` boost, mouse to look.
Freecam releases itself when the menu opens or the game loses focus.

The camera hook is tied to one GameAssembly build (SizeOfImage `0x08FF3000`).
On a different build the overlay refuses to patch, logs the reason in
`status.log` and leaves the game untouched.

## Updates

The loader reads this manifest at start-up:

```
https://raw.githubusercontent.com/BlowGuardian/GetSmackd/main/version.txt
```

with the contents `version=2.0.1` and `url=<release page>`. If the manifest is
newer than the installed build, **UPDATE** replaces LAUNCH; pressing it opens the
download and closes the loader. The check fails quietly when offline, and an
`update.txt` with the same two lines beside the exe overrides the URL.

## Versions

- **2.0.0** — menu rebuilt around the #GetSmackd pink/blue identity and split
  into Combat / Visuals / World / Camera / Config / About. Freecam added.
  Skin changer and custom model support removed. Loader: version, credits,
  log hidden behind the LOG button, required-update check.
- **1.x** — earlier overlay builds (ESP, aim, loot, radar).

## Credits

- **TheKnowticer** — original external ROB RUN cheat and source write-up:
  https://www.unknowncheats.me/forum/rob-run/780973-external-robrun-cheat.html
- **maincpp** — ROB RUN shared-memory driver:
  https://www.unknowncheats.me/forum/rob-run/784250-rob-run-shared-memory-driver.html

All offsets are build-specific. Regenerate `robrun_offsets.h` after every game
patch instead of editing it by hand.
