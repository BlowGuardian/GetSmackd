# #GetSmackd — ROB RUN

**Version 4.0.7** · https://github.com/BlowGuardian/GetSmackd

External ROB RUN cheat: ESP, aim assist, loot and radar, instant reveal and a
detached camera, plus a loader that maps the driver and starts the overlay.

## What is in this repository

```
GetSmackd.exe            the loader (run this)
version.txt              update manifest the loader reads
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

1. Download the whole folder (or the release zip) and unpack it somewhere
   outside a protected location, for example `C:\GetSmackd`.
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
| Combat | Aim assist, target joints, prediction, no recoil, FOV, smoothing, bind key |
| Visuals | Boxes, skeleton, chams, ranges, marker text, vehicles, colours |
| World | Loot and containers, rarity filter, instant reveal, radar |
| Friends | Every player name in game: **Add** a friend, **Remove** a saved one |
| Camera | Freecam: enable, bind, hold/toggle, speed, look sensitivity |
| Config | Save/load `CoreRR.cfg`, named profiles, hotkeys, file names |
| About | Version and credits |

### Camera (freecam)

Tick **Enable freecam** in the Camera tab first — the bind key does nothing
until the feature is on. Then, with the menu closed and the game focused:

- `V` (or your bind) toggles the detached camera
- `W A S D` move, `Space` / `Ctrl` up and down, `Shift` boost, mouse to look
- Arrow keys are a backup look path

The current state is drawn top-left as `FREECAM …` while the feature is enabled,
and every change is appended to `loader files\status.log` as `freecam=[...]`.
Freecam releases itself when the menu opens or the game loses focus.

The hook is accepted on the two GameAssembly builds it knows (SizeOfImage
`0x08FF3000` and `0x09050000`). Before patching, the overlay re-reads the five
bytes at the push call and takes the callee from the call's own rel32, so a
build that moved or changed is refused instead of patched.

The `CameraState` fields the stub writes come from the 17.11.26 dump for build
`0x8FF3000` / `0x6AFC1686`: `RawPosition 0xFC`, `RawOrientation 0x108`,
`PositionCorrection 0x128`, `OrientationCorrection 0x134`, `Dutch 0xC0`. The
stub also copies the pushed `FieldOfView` (`0xB0`) back into its own block, so
the footer reads `freecam: detached, camera state fov <n>` — a plausible number
there means the layout is still valid on the running build.

While the camera is detached the character is held on the spot it stood on,
because the game keeps routing WASD to the player; only its transform position
is written, and the recorded spot is put back once before the follow camera
returns. Freecam never moves the player on enable or disable.

## Updates

`version.txt` is the update manifest, served from this repository:

```
https://raw.githubusercontent.com/BlowGuardian/GetSmackd/main/version.txt
```

```ini
version=4.0.7
url=https://github.com/BlowGuardian/GetSmackd/releases/tag/v4.0.7
zip=https://github.com/BlowGuardian/GetSmackd/releases/download/v4.0.7/GetSmackd-4.0.7.zip
sha256=<checksum of the archive above, also in version.txt>
```

While the releases page is empty the live manifest carries only `version=` and
`url=`, so UPDATE opens the releases page instead of installing an archive.
The version has to match what the shipped loader reports: a manifest newer than
the installed build offers an update on every start, and unless the archive
actually contains that newer build it reinstalls the same one and offers it
again.

The loader compares the manifest version with the installed build on start-up.
If the manifest is newer, **UPDATE** replaces LAUNCH. With a `zip=` line the
loader downloads that archive, verifies `sha256=` when present, unpacks it with
the system `tar.exe` (falling back to PowerShell), and swaps the files in place
after it closes; the button becomes **RESTART**, which starts the new build.
Without `zip=` it only opens `url=` and closes. Bump `version=`, and repoint
`zip=` and `sha256=` (the checksum covers the attached release archive) when
you publish. A failed or slow check falls back to LAUNCH within 8 s, and an
`update.txt` with these lines beside the exe overrides the manifest; a local
path in `zip=` is accepted, which is how the updater is tested offline.

## Settings location

`CoreRR.cfg` and `friends.txt` live in `%LOCALAPPDATA%\GetSmackd`, **not** in the
loader folder. That is what makes a version update keep your setup: unpacking a
release over the old folder, or into a brand new folder beside it, cannot touch
these files. A `CoreRR.cfg` / `friends.txt` left beside `RobRunPort.exe` by a
build before 2.4.1 is imported once, on the first start. `status.log` stays
beside the overlay.

Named profiles live next to them in `%LOCALAPPDATA%\GetSmackd\configs`, one
`.cfg` per name. The Config page saves the whole setup under a name and lists
every profile in a drop-down, so switching between a PvP and a loot setup is one
click and an update cannot take them away.

A settings file from before 2.4.1 carries its own schema line, so the old 1..10
sensitivity value is scaled to the new 1..100 slider (5 becomes 50) instead of
being read as a nearly dead slider.

## Versions

- **4.0.7** — **Omni sprint removed.** It wrote to `BattleCharacterConfig`, which is reference data the client's movement solver reads once when it is built and does not re-read, so the switch changed nothing and only put two numbers back on the way out. The module, the setting, the menu card, the build step and its offsets are all gone. The remainder of the cheat is unchanged from 4.0.6.
- **4.0.6** — **Names read from the character instead of the slot, so every map shows them.** Some maps publish a placeholder (`#3004`) in the slot nickname before the real name arrives; that string is non-empty, so it won and was drawn as the player's name. The character's own `Nickname` field (0x1C0), the one the game draws above the head, is now read first, then the replicated public data (0x50), then the slot (0x20), and a name that is only `#` and digits never beats another source. The pass also no longer gives up when the slot dictionary is missing or laid out differently: names are filled straight from the character model, which is what a map without slots offers. When nothing usable is found, `discovery.log` gets one throttled line with all three values so the working field can be identified.
- **4.0.5** — **Dead and knocked players leave the aim list, no recoil catches small kicks, and omni sprint.** The two aim filters were only reading health out of the character's private data, which the server does not publish for every character, so a corpse could keep reading full health and stay a target: both now also read the replicated common block, `BattleCharacterCommonData.IsDead` (0xE0) and `KnockoutPhase` (0x160) — a state that returns to zero on revive instead of leaving a stale deadline — with the model's own `IsDead` field as a fallback, and a read that fails reports nothing so a living player is never hidden. No recoil only judged a step as a kick when it arrived inside 12 ms, but a render pass with the ESP busy regularly takes longer, so most kicks were never seen; the window is now 45 ms and the size test drops to 1.6× the aim's own step once the kick direction is learned. While the switch is on the log now reports how many kicks were cancelled and the largest one.
- **4.0.4** — **Roulette: the switch can be turned on anywhere, and the reader only touches the driver while it is on.** The switch was locked to table presence while the reader was gated on the switch, so neither could ever be satisfied: it is now a plain switch and turning it on starts the search. With the bar off the reader thread performs no driver reads at all (the polling it did anyway was stealing time from the player snapshot), and with it on the table refreshes at 60 ms or is searched at 250 ms until found. The table lookup also falls back to a bounded, rate-limited sweep of the world's pointer fields when the known offset stops working, and caches the offset that validates against `RouletteModel`.
- **4.0.3** — **The remaining stale offsets from the game update, found by auditing every macro instead of the generated ones.** `BattleCharacterSlotData` no longer carries a nickname: it moved to `BattleCharacterSlotModel.Nickname` (0x20) and the old read returned the clan tag, so names, the friends list and clan matching were all empty — fixed, with the replicated public-data nickname (0x50) as a fallback, and `ClanTag` read from its new 0x30. Two aim-path fields were still stale: `BattleCharacterModel.BattleStanceModel` 0x1F0 → 0x1F8 and `PlayerBattleModel` 0x258 → 0x260. All 133 offset macros are now re-checked against the new dump with zero mismatches.
- **4.0.2** — **Aim: a possible hiding object no longer removes a target, and the assist now reports why it has none.** Only a confirmed hiding read blocks a player; the inferred state (2) was filtering the whole roster whenever that read regressed, which matches an assist that holds its key with players in the world and never issues a move. While the key is held with no pick, the log now writes the roster flags for the first four players once a second (`aim:  p0 valid=.. hid=.. dead=.. knock=.. bones=.. rig=..`), so one session identifies the refusing filter. The hotkey log is also capped at 4 MB and rotated to `hotkeys.log.old` instead of growing without limit.
- **4.0.1** — **Roulette no longer reads while it is off.** The table reader started on the first overlay frame and then refreshed every 60 ms for the whole session, with the bar switched off and nothing to draw. Each refresh is a driver round trip per candidate table, so it competed with the player reader and made the ESP stutter. Off now polls once every 2 s (0.6 s while a table is present, so the menu switch still unlocks); switching the bar on restores the 60 Hz read immediately.
- **4.0.0** — **Offsets rebuilt for the December game update.** The update added a TPM/EK probe runner field to `Game` at `0xD0`, which pushed `GameModel` to `0xE0`. That hop is the first step of the entry chain, so `UnityEntry` was never walked through to the world: `entry_roots=0`, `world=0`, no camera, and an overlay that drew nothing even with characters in the roster. Every managed offset was re-read from the new dump — `BattleCharacterModel.InVehicleModel` `0x1C8`→`0x1D0`, `BattleCharacterModel.StateModel` `0x1E0`→`0x1E8`, `BattleCharacterSlotData.EOSProductUserId` `0x40`→`0x38`, `Game.GameModel` `0xD0`→`0xE0` — and the other 71 verified unchanged. `UnityEntry._game` (`0x28`) and the rest of the chain (`GameModel._battleModel` `0x10`, `BattleModel.BattleEntitiesModel` `0x90`, `BattleEntitiesModel._worldEntitiesModel` `0x60`, `BattleCameraModel` `0x358`) are confirmed against the dump. This also carries the 3.0.10 fix where the world class is retried instead of being looked for once.
- **3.0.10** — **The world is looked for again instead of once.** Discovery ran a single time when the overlay attached. If the world class had not resolved by then — normal, the game is still loading — the scan worker had no class to search for, `find_world_instance` returned immediately and nothing ever retried, so the overlay stayed empty for the whole session (the log shows one `init start` per session and `world=0` throughout). The worker now retries the class every few seconds until it resolves and then searches for the world. The class is also accepted on its unique name when a build stops exposing readable field metadata, and the instance probe still only accepts a world holding a live roster with your own player in it.
- **3.0.9** — **World discovery fixed, and the overlay says why it is empty.** The world model was accepted only when its field count sat at one fixed slot in the class metadata; the game moved it, so every probe failed and the world stayed at zero. Nothing projects without it, which is why the ESP was blank and the roulette switch never unlocked — the roulette bar was never gating the ESP, both were reading a world that was not found. The slot is now discovered among the known layouts, and a candidate still has to name itself and expose its own fields before it is accepted. While the world anchor is missing the status line stays on screen instead of being hidden, so a blank overlay explains itself.
- **3.0.8** — **LAUNCH fixed.** The loader used to pass `loader files\ROB RUN.url` to the shell and let Windows validate the shortcut, which on some machines answers *"Problem with Shortcut — the target "" of this Internet Shortcut is not valid"* and never starts the game. It now reads the `URL=` line out of the shortcut itself and launches that address directly, falling back to the built-in `steam://rungameid/4262460`. The shortcut is still the place to change the launch target.
- **3.0.7** — aim and recoil rework. **No recoil** now cancels the kick where it lands instead of following the pitch at a bounded speed: a step far larger than this aim's own steps, landing inside one tick and pointing the way the first kick did, has Strength percent of it written straight back, while the mouse is followed untouched. **Prediction** gained the target's change of velocity, so a strafe that starts and a jump arc are led correctly, capped at a metre. **Lock strength** is a new grip slider (default 60): the follow tightens near the joint instead of creeping the last pixels, and sub-pixel error is carried between frames. Menu schema is 29.
- **3.0.6** — the roulette bar reads the table on its own thread and draws from a published snapshot, so a slow read can no longer freeze the heatmap, the spin tape or the countdown; the bar also survives a single missed read instead of switching itself off. Everything from 3.0.5 is unchanged.
- **3.0.5** — release build. **Ignore knocked** and **Ignore dead**, two separate switches on Targeting, both on by default. Ignore knocked leaves out a player who is down at zero health so the assist keeps its lock on whoever is still on their feet; Ignore dead leaves out bodies. Each reads the target's own state, so a standing player is never filtered out with them, and a health value that cannot be read keeps the player eligible instead of being skipped. The version is 3.0.5 everywhere it is shown — the loader, the F1 menu's About page and `version.txt` — and the menu schema is 28.
- **3.0.0** — final release. The version is now 3.0.0 everywhere it is shown: the loader, its About panel and the F1 menu report it, and `version.txt` points at this archive. The menu, the overlay and every feature are otherwise identical to 2.4.9, and the model feature is still completely absent.
- **2.4.9** — clean release: the model feature is gone completely. The `models` folder, `models.cfg` and the model files no longer ship, and nothing is left for the overlay to scan or draw over the player. The menu, the overlay and every other feature are unchanged from 2.4.8.
- **2.4.8** — the **Model** tab is removed. The custom model viewer, its page,
  the `model_*.txt` handshake between the overlay and the viewer, and the extra
  `RobRunCustomModel.exe` that shipped beside the overlay are gone from the
  menu, the overlay and `loader files`, so nothing is drawn over the player any
  more. The menu is combat, visuals, world, friends, camera, config and about
  again, and every other feature is unchanged.
- **2.4.7** — The mouse belongs to the game while the model viewer is up. The
  viewer's full-screen window was created with `WS_EX_TRANSPARENT`, which only
  changes the painting order, so it still answered every hit test; a
  `WM_NCHITTEST` that returns `HTTRANSPARENT` is only honoured between windows
  of the same program, so the game never received a click while a model was
  drawn. The window is now `WS_EX_LAYERED | WS_EX_NOREDIRECTIONBITMAP |
  WS_EX_TRANSPARENT` — the combination the ESP overlay already uses — and the
  system skips it when it decides who gets the mouse. `--selftest-click` proves
  it: a plain window is placed under the overlay and the point under the
  crosshair resolves to that window, not to the viewer.
- **2.4.6** — the aim assist keeps the player it grabbed. The lock used to last
  120 ms and then the best candidate won again, so a nearer player walking
  through the circle took the aim mid-press; a held lock is now that one player
  for the whole press, out of the circle included, and only their death,
  disappearance or a filter ends it. **Target hold** became **Reacquire delay**,
  the wait before anyone else may be picked after the target goes. Prediction
  no longer covers the follow delay, only the round's flight time past 18 m, so
  the crosshair stops sliding a little to the side of a strafing target.
  **Sensitivity 100 is a hard lock**: the whole measured error goes out every
  frame with no follow delay. The Config page also gained **named profiles** —
  save the current setup under a name, pick any of them from a drop-down, all
  kept in `%LOCALAPPDATA%\GetSmackd\configs`.
- **2.4.5** — The viewer has no window of its own left to click. Its control
  panel is gone: the Model page owns every switch (draw, hide body, scale,
  rotate, reload, reset, launch, stop) and hands them to the viewer in
  `model_ctl.txt`, reading `model_state.txt` back for the status line, so
  nothing but the model itself appears over the game. The model overlay also
  stopped eating the mouse: it was a full-screen topmost window that answered
  hit tests like a normal window, so the desktop was unclickable until it was
  closed; it is transparent to input now. The status line names the step that
  failed instead of only "no local player", and the viewer exits with the
  overlay or the game and puts your original body back.
- **2.4.4** — The custom model viewer attaches again. It was stopping at
  `cannot resolve the game module base`: the game refuses its module list to a
  normal process (`CreateToolhelp32Snapshot(TH32CS_SNAPMODULE)` answers
  `ERROR_ACCESS_DENIED`), so `GameAssembly.dll` was never found and the viewer
  exited before it drew anything. The menu then blamed "no game window found",
  which was only the line printed after the real failure. Launch now hands the
  viewer the module base the overlay is already reading from through its driver
  (`--base`), the viewer falls back to walking the PEB when it has to resolve
  the base on its own, and it asks for `PROCESS_QUERY_LIMITED_INFORMATION`
  instead of the `QUERY_INFORMATION` right this game denies. The toast now
  reports the `[source]` line from `model_viewer.log`, so a failed attach shows
  its cause instead of a missing window.
- **2.4.3** — Launch no longer flashes and dies silently. The viewer is a GUI
  program, but its output went nowhere useful and a failed start left nothing on
  screen, so the click looked like an empty console that opened and closed. It
  is now created without a console window, its stdout and stderr are written to
  `model_viewer.log` beside the overlay, and if the process is gone after a
  second the menu shows the last failure line it printed — for example that the
  game process could not be opened, or that no game window was found yet. When
  the failure is a permission one, the viewer is offered once through the normal
  Windows elevation prompt. The viewer also attaches with the documented
  `--process "ROB RUN"` instead of a shortened name, and its windows are raised
  after start so the control panel is not left hidden behind the game. The
  panel, not the keyboard, is the way to drive it: enable, body hide, scale,
  rotation, reset, file choice, reload and quit are all buttons there, and the
  Model page now says so instead of listing hotkeys.
- **2.4.2** — the Model tab's buttons work. **Open**, **Refresh** and **Launch**
  sent `model:folder:`, `model:scan:` and `model:run:` to the overlay, which
  compared the body against `folder` / `scan` / `run` exactly, so the click did
  nothing and the list stayed empty; the trailing colon is gone and the host
  ignores it either way. Open also creates the models folder when it is missing
  and falls back to `explorer.exe` if the shell refuses, and Refresh rescans
  immediately instead of keeping the list from startup. The folder is no longer
  a single fixed path: `loader files\models` beside `RobRunPort.exe`, the same
  folder one level up and `%LOCALAPPDATA%\GetSmackd\models` are all listed, with
  duplicates by name dropped.
- **2.4.1** — saved settings now survive an update. `CoreRR.cfg` and
  `friends.txt` moved out of the install folder to `%LOCALAPPDATA%\GetSmackd`,
  with a one-time import of the copy an older build left beside the overlay, so
  a new release unpacked over the old folder or into a fresh one starts with
  your setup. The files carry a schema line, and the 1..10 sensitivity value is
  scaled to the new slider. **Sensitivity** now runs 1..100 with 50 as the
  neutral middle, and **Smoothing** now reaches 0: at 0 the whole error is sent
  in the frame it was measured, with no easing left, instead of easing even at
  the old minimum of 1.
- **2.4.0** — prediction is retuned to sit on the target instead of past it:
  the lead now covers exactly the follow lag plus the snapshot age (100 % is
  that, 200 % doubles it) and the round's flight time only counts past 18 m, so
  a walking player stays under the crosshair. Target choice is closeness
  weighted — screen distance from the crosshair and range both count, so the
  player beside you wins over a distant one at the centre — and the old
  closest-player switch is now **Nearest player only**. While **Multi-part aim**
  is on, the joint list is locked to one joint and clicking another asks you to
  turn the toggle off first. New **Model** tab: step-by-step guide for a custom
  character, a selector that lists `loader files\models`, and buttons to open
  the folder, refresh the list and launch the self-only FBX viewer, which now
  ships in the loader folder.
- **2.3.3** — Freecam is a detached camera again. Its stub was writing a
  `CameraState` layout from a different Cinemachine build, so the pose landed in
  unrelated fields and the view stayed on the character; the offsets are now the
  ones from the 17.11.26 dump (`RawPosition 0xFC`, `RawOrientation 0x108`,
  corrections `0x128`/`0x134`, `Dutch 0xC0`) for GameAssembly `0x8FF3000`.
  While detached, the character's transform is held on the spot it stood on so
  WASD flies the camera instead of walking the player, and releasing writes that
  spot back before the follow camera returns. The footer reports the field of
  view the pushed camera state actually carries, so a moved struct is visible
  instead of silent. Combat gained a **No recoil** section (switch plus one
  Strength slider); Prediction adds the round's flight time from the target's
  distance and leads cars and helicopters instead of discarding their speed;
  the Friends tab uses **Add** and **Remove** buttons; and every page flows its
  cards in two columns so a short card no longer leaves a gap under it.
- **2.3.2** — target joints became a multi-select. Click a joint to add it, click
  again to remove it, and the assist locks one of the selected joints for the
  rest of the press: with **Closest joint to crosshair** (new, on by default) it
  takes whichever selected joint is nearest the crosshair at that moment, and
  with the switch off it takes the first selected joint in head-first order.
  Multi-part aim still overrides the selection and chooses among every body
  joint.
- **2.3.1** — aim assist gained a **Citizen** switch in Combat → Targeting, on
  by default. With it off the assist refuses any player the ESP badges as a
  citizen (no clan or police relationship, citizen role), including one it is
  already locked onto; clan members and police coworkers keep their own
  switches. Prediction now leads along the player's own travel instead of the
  animated joint, and aims further ahead, so a running target is met in front of
  the body. It is a switch plus a single **Strength** slider; the separate time
  limit is gone and Combat is regrouped into Targeting, Prediction, Response and
  Target filter. Settings now write themselves to `CoreRR.cfg` about a second
  after the last change, and the updater never replaces `CoreRR.cfg`,
  `friends.txt` or the logs, so an update no longer costs anyone their setup.
  The About page now carries this changelog inside the menu and is updated with
  every release.
- **2.3.0** — the aim keeps one joint per press: multi-part aim still picks the
  joint nearest the crosshair, but holds that joint until the bind is released
  instead of sliding to the next part as the animation moves. Prediction now has
  its own on/off switch next to the strength slider. New **Friends** tab lists
  every player name the overlay can see, each with a switch: on means the aim
  assist never locks that name, off means it is a normal target. A friend is
  refused inside the aim selection loop, before the FOV, distance and held-lock
  tests, and the list is saved to `friends.txt` beside `CoreRR.cfg`.
- **2.2.0** — aim assist upgrade: multi-part targeting (head, chest, pelvis and limbs, head-biased), three-axis prediction with adjustable strength and time limit, target hold so nearby players stop flickering, and an aim-point marker in the FOV circle. Prediction follows the picked joint instead of the body root, so running and jumping targets stay under the crosshair.
- **2.1.0** — the loader updates itself. UPDATE downloads the release zip,
  checks its SHA-256, unpacks it and swaps the files in place once the loader
  closes, then starts the new build; the button turns into RESTART. The loader
  also got an animated pass: drifting ambient light, animated dust, a sweeping
  header sheen, eased hover states, a live download bar and a fade-in, plus UI
  sounds on hover, click, success and failure with an SFX mute toggle.
- **2.0.3** — fix: the update check never fetched anything. WinHTTP was given
  the session handle where it needs a connect handle, so every check died with
  `ERROR_WINHTTP_INCORRECT_HANDLE_TYPE` (12018) before a packet was sent and the
  loader fell back to LAUNCH. The URL is now cracked and connected properly, and
  the real WinHTTP error or HTTP status is written to `GetSmackd.log`. 2.0.0-2.0.2
  therefore cannot see updates: install this build by hand once.
- **2.0.2** — fix: the update check could leave the status line stuck on
  "checking for updates..." (the result was overwritten by the start-up
  message, and a failed fetch never reset it). It now always resolves, with
  an 8 s watchdog as a backstop.
- **2.0.1** — freecam relocated for the current ROB RUN build (`0x09050000`,
  push call at `+0xDD7508`); the callee is now read from the call itself.
  Freecam state changes show on screen and in `status.log` immediately.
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
