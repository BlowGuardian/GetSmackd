# #GetSmackd — ROB RUN

**Version 2.3.3** · https://github.com/BlowGuardian/GetSmackd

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
| Config | Save/load `CoreRR.cfg`, hotkeys, file names |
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
version=2.3.3
url=https://github.com/BlowGuardian/GetSmackd/releases
zip=https://github.com/BlowGuardian/GetSmackd/releases/download/v2.3.3/GetSmackd-2.3.3.zip
sha256=<sha256 of the attached zip>
```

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

## Versions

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
