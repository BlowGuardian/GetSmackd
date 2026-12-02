# #GetSmackd — ROB RUN

**Version 5.2.0** · https://github.com/BlowGuardian/GetSmackd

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

## Anti-debug

The loader will not run with a debugger attached or a known reversing tool
running. It hides its threads from debuggers, checks for hardware breakpoints,
and re-checks the state before it maps the driver and every few seconds while
it is open.

## Menu

| Tab | What is there |
| --- | --- |
| Combat | Aim assist, target joints, prediction, no recoil, FOV, smoothing, bind key |
| Visuals | Boxes, skeleton (hands and feet), head dot and circle, chams, ranges, marker text, vehicles |
| World | Base ESP (plots, safes, panels), loot and containers, rarity filter, instant reveal, radar |
| Screen | Overlay crosshair: style, length, thickness, gap, outline; label text scale; streamproof; aspect ratio width and height |
| Colors | Every swatch in one place: players, per-layer colours, role tags, status lines, labels, aim and reticle, sky, presets |
| Friends | Every player name in game: **Add** a friend, **Remove** a saved one |
| Trigger | Triggerbot: body parts, faction filter, range, hitbox scale, delay, cooldown, hit chance, hold/toggle/always, bind |
| Skin | Skin changer: body, mask, bag and keychain swaps, hide body |
| Config | Save/load `CoreRR.cfg`, named profiles, hotkeys, file names |
| About | Version and credits |

## Updates

`version.txt` is the update manifest, served from this repository:

```
https://raw.githubusercontent.com/BlowGuardian/GetSmackd/main/version.txt
```

```ini
version=4.6.0
url=https://github.com/BlowGuardian/GetSmackd/releases
zip=https://github.com/BlowGuardian/GetSmackd/releases/download/v4.6.0/GetSmackd-4.6.0.zip
sha256=1563051cfd988faf287b20a3893f63ff2ff214871b1c723953ceb1a39a19c2e2
```

The loader asks for the manifest as soon as its window opens. If it names a
newer build *and* the `zip=` archive is reachable, the update installs itself:
the status line counts the download, the archive is checked against `sha256=`,
unpacked with the system `tar.exe` (falling back to PowerShell), the loader
closes so its files can be replaced, and the new build starts again on its own.
Nothing has to be clicked. If the download or the check fails, the window stays
open, the status line says why, and the UPDATE button is still there to retry.

Without `zip=` the manifest only offers a page: the button opens `url=` and
closes. `update.txt` beside the exe overrides the manifest with the same lines,
and a local path in `zip=` is accepted, which is how the updater is tested
offline.

To publish a build: raise `SMACKD_VERSION`, rebuild, upload the archive as a
release asset named `GetSmackd-<version>.zip` on the tag, then set `version=`,
`zip=` and `sha256=` in `version.txt` to match it in the same push. The loader
downloads the asset through `releases/download` (WinHTTP follows the CDN
redirect), so no archive is stored in the repository itself.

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

- **5.2.0** - **Discovery can no longer spend the whole match walking the heap.** Two 5.1.9 launches in `discovery.log` show the remaining cost: `entry attempt 0 took 7797 ms`, then `6469 ms`, then `33859 ms` and `21906 ms`, with `entry_class=0x0` after every one and `status.log` at `world=0 characters=0` for two minutes. Each attempt re-read the whole process through the driver, and the worker asked for an entry once a second while the game loaded, so the driver never rested and the game's own loading slowed down with it. Five changes. A sweep pass now gets 800 ms and stops, remembering the region it reached, so the next pass carries on from there instead of restarting at the head of the heap. Passes run at most once every three seconds, so loading a match costs a fraction of the old driver traffic. The `UnityEntry` candidate classes are cached for the launch, because those pointers do not move while the process lives, instead of paying a two-second name scan on every probe. The native `GameObjectManager` is asked before any sweep, and a component it hands over is used directly; when its chain has no world yet the overlay waits on that object rather than searching for a second copy of it. Nothing now depends on how large or fragmented the heap is, which is why the same build came up in a couple of seconds on a machine with a smaller heap and crawled on this one.
- **5.1.9** - **Discovery no longer scans a game that has not loaded, and sweeps in parallel when it has to.** `discovery.log` shows both halves of the problem: `entry_gom=0x…` resolves the scene in a handful of reads when the game is already up, but an attach during a load runs `resolve_named UnityEntry` and pays `entry attempt 0 took 55750 ms`, six attempts deep, because every miss walked the whole heap for a pointer to the class that the game had not created yet. Four changes. The entry sweep is held off until the native `GameObjectManager` actually holds objects, and the overlay polls instead, so the first pass after the game registers resolves through the manager and the ESP appears within one poll of the world existing; a manager that never appears still gets the sweep after 25 s. A managed component the manager hands over is kept and re-validated while its chain has no world yet, instead of searching the heap for a second copy. The character class is taken from the roster in one dictionary read rather than by sweeping the process for the class name (~6 s in the log); that scan is now only the fallback, at most once every three seconds and only when a world exists. And the entry sweep itself runs on eight threads with the first validated hit winning, so the last whole-heap walk costs a fraction of what it did. Initialization also stops resolving the entry chain twice, and a load state now returns immediately instead of blocking the reader.
- **5.1.8** - **The role tags now follow the ESP range.** The box, the name, the distance line and the skeleton all ran to **ESP range**, but the POLICE / ROBBER chip had its own fixed cutoff of 120 m hard-coded in the draw loop, with no slider anywhere that mentions it, so on a long-range setup the roles disappeared about 100 m out and it read as the whole ESP cutting off. The tag now runs to the same range as everything else, and its own text floor keeps it readable at that distance. `status.log` also carries `far=`, the distance to the furthest marker in the snapshot for that pass (`characters=21 far=812m camera=model ex=6`), so how far the ESP is actually seeing is one look instead of another guess.
- **5.1.7** - **A full skeleton appears before the game spawns the character's view.** `status.log` from a match shows `characters=8 camera=model bones=sk8/msh0/rig0`: the roster and the camera are right, but no character has a rig, because a rig is only readable through that character's `BattleCharacterEntityView` and the game creates that view when it spawns the character into the world. Until it does, every marker fell back to a bare spine chain or a two-line torso. The no-rig path now draws a body instead: spine, head, shoulders, arms and legs placed in world space from the replicated feet and head plus the body yaw, around the animated `SkeletonModel` root when it has been read, and projected through the same camera as the full rig. A span too short to be standing is treated as a downed body lying along its facing rather than stood upright, and a crouched body keeps its own height. The 94-joint palette still takes over the frame the view exists, through the same code path.
- **5.1.6** - **The ESP draws again.** The last `status.log` pairs `battle scan … updater=0x27405F27180` with `camera=local`: 5.1.5 found the rig, but the scene camera was refused because that step still used the strict class-name check the updater had just failed, so every world-space marker was projected through the wrong view (which is also what puts boxes well off for distant players). The camera, the time model and the keep-across-join path now accept the same pointer signature the pose cache accepts. Separately, all 184 `RR_OFF_*` definitions across `robrun_offsets.h` and `robrun_sdk_offsets.h` were audited field by field against the new `dump.cs`: every class, field and offset matches, so no offset in the table moved with this update.
- **5.1.5** - **The character rig resolves again.** `battle scan world=… battle=0x1D74CC3D690 updater=0x0 aim=0x0` on every attempt of the last session means the scene scan never saw a single `BattleEntitiesUpdater`, so `status.log` reported `bones=sk8/msh0/rig0` and the skeleton fell back to the eight-joint SkeletonModel chain. Three causes are now covered: the scan refreshed its heap-region list only in rarely-taken branches, so arenas allocated while the match loaded were never searched (the list is now refreshed before each scan); a class-name read that fails transiently rejected a correct object (the updater is now accepted on its cross-links, and the reader no longer clears it every tick); and an updater that references a different `BattleEntitiesModel` instance than `BattleModel` does is found by a second search keyed on the BattleModel link. `discovery.log` adds `scene kind=… matches=… first=… cls='…' struct=… regions=…`, which distinguishes "never searched" from "layout moved".
- **5.1.4** - **A cold attach no longer spends a minute in discovery.** The last `status.log` from a live session shows `char=… after 57266 ms` and `entry_roots=… after 71328 ms`, and `discovery.log` shows every one of those attempts re-walking the process: `collect_hits` plus a whole-address-space candidate sweep (~6 s each), repeated six times per class, with a whole-heap instance scan per candidate class on top. Three changes: the instance search now looks for every candidate class in one pass over the heap instead of one pass per candidate; the candidate walk searches the metadata window around the name hits first (the class structs sit in the same cluster as the name strings) and only falls back to the whole process when that finds nothing; and the hit list is sorted once so the per-qword test is a binary search instead of a 64-entry linear scan. The native GameObjectManager is also retried between attempts, since it can come up while the match is still loading and needs no scan at all. Expected effect: the same cold attach that took 71 s finishes its discovery in seconds, but that is measured from the scan design and the logged timings, not from a run yet.
- **5.1.4** - **A scene rig that has not appeared yet no longer eats the update rate.** While `BattleEntitiesUpdater`/`AimTargetUpdater` were missing, the scene search re-ran a whole-process sweep every 5 s; the same session shows `hz=64`-`hz=68` during play with `bones=sk…/msh0/rig0`, i.e. the mesh rig never resolved and the sweeps kept competing with the reader. The retry now backs off 5, 10, 20 and 40 s, and `discovery.log` records `battle scan world=… battle=… updater=… aim=…` for every attempt so the next log says whether the updater was found and rejected or never found at all. `entry attempt N took … ms` is logged too.
- **5.1.3** - **The sky changer runs again, now with sky and lighting controls.** The changer had no switch anywhere in the menu and nothing in the reader ticked it, so the three sky swatches were inert. It is ticked once a second from the reader now and lives on **Visuals → Sky** with its own enable switch. It also writes the rest of the map's `Utils.SkySystem.SkySettings`: `SkyboxRotation` 0x34 (with `FogSkyboxRotation` 0x2C4 kept at the same angle), `WindSpeed` 0x2C and `SkyboxScrollDistance` 0x38, `SkyboxSunScale` 0x80, `SkyboxSunGlowSize` 0x88 and `SkyboxSunGlowIntensity` 0x98, `AmbientIntensity` 0x154, `ReflectionIntensityMultiplier` 0x208 and `FogNearSunFactor` 0x2A8. Each strength is a percentage of the map's own value, so 100% leaves that part alone and 0% turns it off; the originals are captured per object and written back on switch-off, map change or exit. **Remove the sun** zeroes the disc, the glow and the yellow haze (`FogColorNearSun` 0x278 and `FogColorNearSunObjects` 0x288 pointed at the fog colour, factor 0) and leaves `EnableAdditionalGlowAroundSun` 0x84 on with everything at zero, because the game only pushes glow values to the shader while that flag is set. The sky card reports Off / Searching / Not found / Scanning / Applied to N assets. The directional light's intensity, colour and angle are native engine properties an external writer cannot set, so the lighting here is the sky asset's ambient and reflection strength.
- **5.1.2** - **Skeletons arrive with the boxes instead of after the scene rig.** The bone buffer used to build a skeleton from each character's own `SkeletonModel` held 128 floats, while a character skeleton is about 90 bones at a 12-16 float stride, so every one of those reads was rejected and bones could only appear once the skinned-mesh rig had been resolved through `BattleEntitiesUpdater` - a whole-heap search. The buffer now holds the full skeleton, and each character's bones are rebuilt at the replication rate (50 ms) and reused in between, so sampling them does not add a per-frame read per player. `status.log` now reports `bones=sk/msh/rig` (bones from the character model, bones from the mesh rig, markers with a rig), which says which path is supplying the skeleton.
- **5.1.1** - **Joining a server no longer re-discovers the whole process, and the ESP keeps its update rate while it loads.** A new world cleared the roster and then ran a heap-region walk plus a whole-process sweep for the new scene, and re-ran both while the roster was empty; the classes and the arena layout survive a server change, so the new roster is now read from the new world's dictionary through the already-resolved managed chain, and the sweep is a rate-limited last resort. Every empty-roster pass also re-enumerated the target's committed regions - that walk is now throttled (30 s, 10 s with no world at all), so the first roster arrives as soon as the world exists. The reader's own discovery retries are spaced to one every few seconds instead of every 160 ms, since each attempt walks the target's mappings. The scene helpers (views and aim updaters) are kept across a join when they still validate, instead of starting a whole-heap search that competed with the ESP reads. The wardrobe's description walk pauses every 16 MB so it cannot queue the ESP's reads behind gigabytes of its own, and `status.log` now ends with `disc=w/s/f` (worlds adopted, heap sweeps, roster rebuilds) so a slow load can be told apart from a slow read. The resolved UnityEntry chain is also kept during a load: a chain that has no world yet used to be treated as a lost entry, which dropped the cached instance and sent every pass into the class-name scan.
- **5.1.0** - **Masks, bags and keychains equip again, and the wardrobe loads with the match.** A mask, bag or keychain pick needed the item's own description object, which only the background walk of the process could supply; when that walk had nothing for the pick the click did nothing while the body still changed through its dictionary fallback. A pick now moves the dictionary entry its slot names - the same per-item path the body has always used - so the change appears immediately, and when the walk later supplies the object the pick moves into the snapshot slot so only your character is affected. The item flags the game checks (`IsMaskVisible`, `IsBagVisible`) are written by that path too. The chain also resolves while the match is still loading: the local model is identified from the model itself (the one carrying `PlayerBattleModel`) instead of waiting for the roster to publish a local player, so the page no longer sits on "No battle" with empty tabs during a load. Separately, one pass that read the world anchor as zero was treated as a server change and blanked the ESP; only a different non-zero anchor, or one that stays unknown for over a second, clears now. The item walk is no longer requested while one is running, so it cannot take the reader's driver bandwidth from the ESP and the self box.
- **5.0.9** - **The old server's roster no longer follows you into the next match.** Changing server tears down the world and builds a new one, but the cached roster (and the heap-scan fallback's pre-spawned characters) could outlive it: those entries still read back valid positions, so the boxes stayed frozen over the new match. The cached roster is now tagged with the world it was read from, and the snapshot reader drops any roster that does not belong to the world it is reading. A pass that crosses a world change is discarded. The empty frame published on the change is no longer immediately overwritten by the sample just collected from the previous world, and if no snapshot arrives for half a second the overlay stops drawing the last roster instead of leaving it painted over the loading screen.
- **5.0.8** - **The roster stops spending the frame on driver reads.** Health, the downed flags, reload, firing, cargo and the knockout line were re-read for every character on every frame, each behind its own multi-step pointer chain, and the party map was rebuilt every frame with a class probe per entry. With a full lobby that traffic was most of the snapshot's driver round trips, so the reader fell to roughly 40 Hz: the ESP stepped and the aim assist corrected in jumps instead of tracking. Each character now refreshes that state a few times a second, the party map is rebuilt once a second and only while the aim assist needs it, and its entry table is read in one request instead of one per entry. No field offsets changed - the same values are read, just on a schedule. `loader files/status.log` now carries `calls=`, the running driver call count, so a slow frame can be traced to read traffic instead of guessed at.
- **5.0.7** - **Entry discovery stops trusting the field table.** The 2026-12-02 patch brought Unity 6 (UnityPlayer 6000.3.29). Class names still resolve, but the field table moved with the engine, so every UnityEntry candidate was rejected and the chain never started: `entry_class=0x0`, `world=0x0`, zero characters, and the overlay sat on "discovering world". A candidate is now accepted only when the instance it leads to walks the real chain - UnityEntry -> Game -> GameModel -> BattleModel -> BattleEntitiesModel -> WorldEntitiesModel - so no metadata check can veto a good class. The native GameObjectManager walk resolves its global by structure and matches the component by managed class too, because Unity 6 moved both the global and the GameObject name it used to read.
- **5.0.6** - **The world is found again: the class scan follows the live process.** 5.0.5 corrected an offset, but discovery still looked for class names inside a hard-coded address span (`0x13800000000` - `0x13A00000000`), which the 2026-12-02 build no longer uses: `resolve_world hits=0`, `entry_class=0x0`, and the overlay sat on "discovering world" with zero characters. The name scan now walks the process's own enumerated memory regions, and the old span remains only as a fallback. `loader files/status.log` is the place to confirm it: `characters=N` instead of `characters=0`.
- **5.0.5** - **Works again on the 2026-12-02 ROB RUN build.** The patch moved one field on the root chain (`Game.GameModel`, `0xE0` -> `0xD8`), so the UnityEntry -> Game -> GameModel -> BattleModel walk validated against the field after GameModel and failed: the world was never found and the roster stayed at zero, which is why ESP, aim, triggerbot and the roulette bar loaded nothing at all. Every other field offset was re-checked against the new dump and had not moved. The runtime cache is also no longer trusted across pids: it stores class pointers and the narrowed scan ranges, and after a patch or a restart those addresses belong to a process that no longer exists, which left discovery reporting name hits it could not validate. Freecam and the FOV hook follow the new camera call site (`CinemachineBrain.PushStateToUnityCamera` at `0xDD84C0`, its call in `ProcessActiveCamera` at `0xDD8438`).
- **5.0.4 (test, not released)** — **The aim stops bouncing off a target, and tracers sit on the shooter.** A steering correction is capped at the error that is left to close, so the crosshair reaches the joint and stops on it instead of overshooting and being pulled back on the next frame, which is what read as bouncing; the measured error is lightly filtered as well, so a joint that moves a pixel with the run animation no longer turns into a trembling crosshair while a steady error still passes through unchanged and settles exactly on the joint. The grip starts further out and lock strength defaults to 80%. Shot tracers no longer draw above the player: the replicated shot origin is capped just under the head joint, and an origin further out than a muzzle is pulled back to the body.
- **5.0.3 (test, not released)** — **The body skin pick works again.** 5.0.2 wrote the item dictionary's view object into the local body slot, but that slot holds an item object of its own class, so the renderer had nothing it could read and an outfit pick did nothing at all. The body pick now takes an item object of the class the game itself put in the slot, collected by the same background walk the masks, bags and keychains use, and the walk is told that class before it starts so the first pass already carries the body items. Until that object is found the pick falls back to the dictionary entry it used before 5.0.2, so a pick is never lost, and it is moved into the local slot — and the dictionary entry put back — as soon as the object exists.
- **5.0.2 (test, not released)** — **The skin changer only changes your character, and the roulette stops dragging the ESP.** The body pick repointed the client's item dictionary, which is the catalogue every character of that kind reads, so a pick could appear on other players as well; every pick now writes only the local snapshot's own appearance slot. A mask, bag or keychain whose description object the item scan does not hold re-runs the scan (at most every 20 s) instead of writing nothing, so a pick applies when it is made rather than after the next server, and the local character chain is cached instead of walking the whole roster four times a second. On the roulette side the table model is kept once it is found instead of re-walking the world's dictionary on every refresh, and the winning number, phase and phase deadline are read in a single batched driver request. A single dropped read no longer blanks the page or records the same spin twice, and a round is re-armed by the rolling phase as well, so a spin whose opening was missed is no longer skipped.
- **5.0.1 (test, not released)** — **Police and robber skeletons draw in their role colour.** The skeleton layer was drawn from its own swatch for every player, so a rig was green whatever the player was; police and robbers now take the Police and Robber swatches from the Colors page, so a cop's skeleton reads blue and a robber's red, and the skeleton swatch still colours every other role. Friends still override every layer, and a downed player is still dimmed. The Colors page's Players card says so.
- **5.0.0 (test, not released)** — **Clear roulette history.** A Clear history button on the roulette page drops the tracked spins and the heat grid for this session and leaves the table reading alone, so the next session starts from zero. The clear is queued to the module's reader thread and applied between readings, so it cannot race a spin being recorded. The menu and the roulette page keep the loader's pink and blue from 4.6.8.
- **4.6.8 (test, not released)** — **The menu is coloured like the loader.** Every violet accent is gone: the window carries a pink-to-blue strip along the top with soft glows in the same pair, the mark and the title are gradient, primary buttons and switches are gradient, sliders fill pink and finish blue, and the selected page gets a pink-blue edge instead of a violet one. The roulette page follows: phase pill, countdown bar and heat grid are pink and blue, with the heat cells now blue rather than violet. Text, borders and dark panels keep their contrast; the role and ESP colour swatches are untouched.
- **4.6.7 (test, not released)** — **Roulette is a page in the menu, Save and Load are gone, and the aspect override works.** The panel that drew over the game is removed; the table is read in the background and laid out on its own page: phase pills and countdown, the spins seen this session, a session-fit breakdown (colour, parity, range, dozen, column — frequency, not a prediction), the full 0-36 heat grid and the wheel order with each number's count. The header Save/Load buttons and the Config page's Save now / Load now are removed; settings still write on exit and named profiles are unchanged. The aspect ratio sliders now drive every projection path, including the batched one behind chams, meshes and skeletons (it previously moved only the boxes), and the value is applied on the frame it changes instead of the next 250-tick status pass. The Screen card shows the ratio that is actually live next to the one typed.
- **4.6.6 (test, not released)**  **A new menu.** The whole interface is rebuilt on one flat dark layout: a grouped sidebar (Aiming, Players, World, Interface, System), in-page tabs that put related settings together (Assist / Response / Target filter, Players / Marker text / Extra markers, Loot / Map / Radar, Marker / Label / Role colours / Sky / Presets, Setup / Info, Build / Credits), and a search box in the header that narrows the page you are on. Every page, switch, slider, colour, bind and file is the same one as before  only the layout changed.
- **4.6.5 (test, not released)**  **Players are known by their entity number, because names are not networked on every map.** The ESP identity line now draws `#id` for every remote player and appends the nickname when the map publishes one, so Looty Bay reads the same as Lenny's Motel. The Friends page lists players by number and saves `#id` entries to `friends.txt`; the aim assist, the triggerbot skip and the friend colour all match that number, and a nickname from an older list is still honoured when the map networks it. The downed marker reads `KnockoutModel.KillerId` (0x28) and leads with `BY #id`, falling back to the clan tag, then the nickname.
- **4.6.4 (test, not released)** — **Fun labels for the three roles.** A new **Fun labels** switch on the Marker text card draws the role tag as `MONKEY` for a robber, `PIG` for police and `NERD` for a civilian or citizen. It only changes the tag text: the role swatches, the civilian switch and the aim assist and triggerbot filters still read the real role, so nothing about targeting or colour follows the joke names.
- **4.6.3 (test, not released)** — **Roulette fixes, role colours that follow the swatches, and a tag that clears the vehicle line.** The winning number is read only from an `IntData`, so a stale word can no longer be mistaken for a result; a spin is recorded at the dolly or payout, and where the phase is unknown only after the same number survives three reads and is not the one already on the tape — that is what used to fill the heat strip with every number. The phase is now also read from the description's own name when the phase statics do not resolve, so the pill stops sitting on WAITING. Player boxes, chams and markers take the Police / Robber / Civilian / Citizen swatches from the Colors page instead of fixed RGB values, and the civilian default is green; the role tag is drawn above the `IN VEHICLE` line when a player is seated.
- **4.6.2 (test, not released)** — **Party members are skipped by the aim assist, and names come from more places.** The party is read from the game's own party map (`BattleModel.PartyMemberAccessModel` → `Parties._partiesByEntity`, with the local party at `GlobalModel.PartyModel`), so two characters count as mates when the game puts them in the same party — a clan tag is not needed. A new **Ignore party members** switch on the Target filter card (on by default) refuses them before the FOV and lock tests, so a held lock cannot keep aiming at someone who joins the party. The ESP also reads a missing name from the character's own `Nickname`, then the replicated public nickname, then the character-slot model's nickname at either dictionary root, and logs the slot dictionary's shape once per map when it cannot be walked — which is what a map that only shows entity numbers looks like.
- **4.6.1 (test, not released)** — **Bags and masks change now.** The changer rewrote the view-dictionary entry of the item the slot already held. That is enough for the body, which the character rebuilds on every version bump, but not for a bag or a mask: those are accessories the character keeps until the item *object* changes, and a slot that held nothing had no dictionary entry to rewrite at all, which is why bags and masks never moved while bodies and keychains did. A pick is written into the snapshot's own slot through the item's description object, found once per battle by scanning for `CharacterBagDescription`, `CharacterMaskDescription` and `CharacterKeychainDescription` instances and matching their `Id`; the dictionary path stays as the fallback for an item the scan did not find. The Skin page gained a **Worn now** row with the ids the mask, bag and keychain slots hold and the number of item objects the scan kept, so a pick that changes nothing can be told apart from an empty slot. Default writes the original item back, and a respawn or a map change still restores it.

- **4.6.0 (test, not released)** — **The key gate is gone.** The loader opens straight to LAUNCH again: no key field, no HWID panel, no `license.dat`, no activation state. The `--keycheck` and `--activate` modes are removed with it, and `bcrypt` is no longer linked, so no public key or signature check is left in the binary. Anti-debug is unchanged — debugger attach, remote debugger, PEB and NtQueryInformationProcess probes, hardware breakpoints, known reversing tools by process name, threads hidden through ntdll — and it still runs before the driver is mapped and every 2.5 s while the loader is open. Automatic updates are unchanged: the manifest is read on open and a newer build downloads, verifies, unpacks and relaunches itself. `version.txt` now points at this release.
- **4.5.0 (test, not released)** — **A keyed loader that installs its own updates.** The loader is now gated on a licence: a fresh install shows the machine's HWID and a key field, and LAUNCH does nothing until a key that is signed for that HWID is accepted. Keys are ECDSA P-256 signatures over a 20-byte payload (format, flags, expiry, HWID, serial) and the loader carries only the public key, so a key cannot be faked from the binary; the accepted key is sealed with DPAPI and the HWID in `%APPDATA%\GetSmackd\license.dat`, and a clock rolled back to outlive an expiry is refused. Anti-debug runs on start, before the driver is mapped and every 2.5 s while the loader is open: debugger attach, remote debugger, PEB and NtQueryInformationProcess probes, hardware breakpoints on every thread, known reversing tools by process name, and threads hidden from debuggers through ntdll; any hit blocks the session and stops the overlay. Updates are now automatic: the manifest is read on open, and when it names a newer build the loader downloads it, verifies `sha256`, unpacks it, closes itself and the applier starts the new build with no button press. Two applier bugs are fixed on the way: a folder that holds only subfolders (`skins\loot`, `skins\wardrobe`) counted as "nothing copied" and aborted the whole file swap, so the relaunch never happened, and a failed swap was silent — the applier now logs the file and Win32 error behind a failure.
- **4.4.0 (test, not released)** — **Every wardrobe item, a Trigger page, an aspect ratio and less per-frame work.** The wardrobe lists were capped at 40 entries in three places (the walk, the config arrays and the JSON), so only the first few items of each kind could be picked — the cap is 128 now and an item without a picture still lists by name and still equips. The dictionary walk behind those lists ran four times a second and read every entry plus every item name; it is cached per dictionary and only re-runs when the dictionary itself changes. Triggerbot moved out of Combat into its own <b>Trigger</b> page. <b>Screen → Aspect ratio</b> adds Width and Height sliders that set the ratio the overlay projects with, for a stretched game resolution. Grenade markers moved to World → Sources. The per-move aim log line is gone (it appended to disk on every frame the crosshair moved) and the trigger scan runs at 125 Hz instead of 250. Fly, noclip, the FOV changer, freecam and the sky changer are removed: pages, settings and the per-tick work behind them.
- **4.3.9 (test, not released)** — **Masks equip again.** The Masks tab listed its items but clicking one did nothing: `swap_apply` looks for the dictionary entry whose key is the id read from the appearance slot, and the mask slot is not at the offset the dump named, so the id never matched an entry, `addr` stayed zero and no write happened (and an unreadable slot returned before the list was built). The slot is now resolved at runtime — the snapshot offset whose item id belongs to that item's dictionary, with the configured offset tried first — and the entry is repointed only after it is found. Both mask build flags next to the bag flag (0xB0) are set as well: 0xB2 alone changed the item without drawing it, so 0xB1 is set beside it.
- **4.3.8 (test, not released)** — **Their prediction, their knocked rule, a triggerbot, and fly plus noclip.** The two target filters became one **Skip knocked / downed**: a knocked or dead flag now only removes a player while the head is within 1.05 m of the feet, so a state the game has not cleared yet cannot take a live player away from the assist or the trigger. **Prediction** is the reference implementation's fixed look-ahead instead of the round's flight time: 70 ms of the target's smoothed movement along the ground and 35 ms vertically, no range term and no acceleration term, so the crosshair sits the same distance in front near and far and a jump is not lifted over. **Triggerbot** (Combat) casts a ray down the crosshair against a capsule per selected body part (head, neck, chest, torso, arms, legs) with a faction filter, range, hitbox scale, delay, cooldown and hit chance; hold, toggle or always-on, optionally only while aiming, skipping clan, friends, downed players and vehicle occupants. **Fly and noclip** are on Combat → Movement: both write the character's transform while the bind is held — the field the free camera already uses to hold it still — so nothing is patched and nothing needs restoring. Fly follows the look direction with Space and Ctrl for height at the speed slider; noclip keeps your height and walks through geometry at a fixed speed. Two selftests that asserted the old flight-time lead now assert the fixed lead (vertical is half the horizontal, and range does not change it).
- **4.3.7 (test, not released)** — **Every layer has its own colour, three more role tag styles, a smaller aim stub, and a roulette panel that answers the switch.** The Colors page now has a swatch per drawn layer instead of a shared player colour: boxes, skeleton, head dot, head circle, aim direction, tracers, radar dots and vehicles, plus health, crouch, reload, firing, cargo and hiding lines and one swatch per role (police, robber, civilian, citizen, clan, police coworker). A friend still overrides every player layer and a downed player is dimmed. The role tag picker gained Plate, Bar and Ghost beside Chip, Brackets and Underline, and its colours come from those role swatches. The aim direction stub is 1.1 m at 1 px instead of 2.5 m. The roulette panel used to draw only while a table was already streamed in, so turning the switch on looked like nothing happened while the table search lagged the overlay; it now always draws (phase pill says NO TABLE until one is found) and the search runs every 800 ms in ten-probe slices instead of every 250 ms in fifteen. Menu schema 39.
- **4.3.6 (test, not released)** — **Half-loaded attach fixed.** The target PEB was cached and never dropped, so after a game relaunch the image base looked healthy while every module lookup still read the old process: the overlay said attached and drew nothing. The cache is now cleared whenever the pid changes or a re-attach runs, and a watchdog hard re-attaches when `GameAssembly.dll` stays unreadable while attached (reopening the kernel device if needed). Starting the overlay before the game, or before the device is open, now waits and attaches instead of exiting with a message box, and the driver is reopened on every pass while it is not ready.
- **4.3.5 (test, not released)** — **Corner debug text is gone.** The `SELF: unavailable` probe line at the top left is no longer drawn at all, and the `ROB RUN characters=… camera=… tick=… players=…` footer now draws only with **Visuals → Rendering → Status line**, which ships off. Menu schema 38.
- **4.3.4 (test, not released)** — **Role tag rebuilt as a chip.** Police, robber, civilian and citizen tags are now a rounded role-coloured chip with a 1 px role outline and a small accent bar above the name, instead of the flat oval. Visuals → Marker text has a Role tag switch, a Role tag style picker (Chip / Brackets / Underline), a Role tag size slider (70–160%) and a Civilian role tags switch that hides only the neutral roles. Menu schema 37.
- **4.3.3 (test, not released)** — **Every picture name is the item name.** The gallery and the loot marker turn any reported name into the file stem by folding every run of anything that is not a letter or a digit to one underscore, so `bag 1 type 1 paint 1` is `bag_1_type_1_paint_1.png`. All 131 wardrobe pictures and all 46 loot pictures are already named that way, and the check finds 131/131 by name. The same rule runs in the menu (with the map lookup by either the raw or the folded name) and in `rr_draw.c`, so the name the game reports always finds its picture.
- **4.3.2 (test, not released)** — **The wardrobe is a gallery.** Body, Masks, Bags and Keychains are tabs, and each tab is a grid of the item’s own picture with its real name underneath; clicking a tile wears it and Default is the first tile. 131 pictures ship in `loader files/skins/wardrobe` (the same ids the game reports), and the overlay maps that folder onto a private `https://robrun.skins` origin for the WebView, because `about:blank` cannot read `file://`. A build without the folder just shows names. **Loot markers show the item**: `skins/loot` carries 45 item pictures (cargo, valuables, weed and the 17 weapon images) decoded through a WIC → D2D bitmap cache and drawn where the coloured dot used to be, with a new **Item pictures** switch in Loot (menu schema 36). The weapon images are gun *skins* in the source set, not wardrobe items — they are used here as loot and marker pictures.
- **4.3.1 (test, not released)** — **Wardrobe names**: every item view description carries the same `LocalizedString` the game’s own wardrobe shows (`LocalizedReference.m_TableEntryReference.m_Key`, +0x48 of that object), so the body, mask, bag and keychain pickers list real names instead of `body_24_type_1_paint_3`. **Free camera actually detaches now**: the camera-state stub was writing the pose at the brain offsets (+0xB0 / 0xFC / 0x108) into a pointer that is the `CameraState` itself, where `Lens.FieldOfView` is +0x00, `RawPosition` +0x4C and `RawOrientation` +0x58 — it wrote 0xB0 bytes past every field, never installed the call patch, and set the brain to manual update, which stopped the push entirely. It now writes the real fields, installs the call at `CinemachineBrain.PushStateToUnityCamera` (located by scanning for a direct call to that method’s RVA, so a moved call site is still found), and leaves the brain updating. **Field of view** rides the same stub, so “camera lens not found” is gone; the class-name brain lookup remains as the fallback. **No more frame drops while moving the mouse**: the overlay re-presented on the 1 ms loop, so any camera motion became ~1000 full-screen DComp presents a second, and the reader rebuilt the world 1000 times a second; presents are capped at 125 Hz and snapshots at 250 Hz.
- **4.3.0 (test, not released)** — **Base ESP** replaces the cash-pile markers: every plot (`WorldEntitiesModel._plots` 0x150 → `PlotModel.PlotDescription` 0x28 → `Position` 0x10) is drawn and named after the main building standing on it (`PlotModel.MainBuildingSlot` 0x50), beside the safes and security panels now grouped with it. Dropped loot and vehicle loot are gone, and the follow-distance card is removed. **No recoil rewritten**: the game's own `RecoilModel.RecoilOffset` (your `PlayerClientModel` 0x2A8 → model 0x10) is what the view is built from, so while the trigger is down it is scaled by (1 − Strength) and the view never climbs; the old pitch-guessing is gone. **Freecam without a code patch**: the pose is written into the camera model and the brain's own state with the brain in manual update, and the brain is found by class name, so freecam and the FOV changer no longer depend on a build-specific RVA — this is also what fixes "camera lens not found". **Hide my body works with the skin changer off** (it resolves your own character itself), and the **wardrobe lists fill**: the item dictionary was only walked when an item was already selected, which is why body, mask, bag and keychain showed nothing but Default. **Sky changer** now carries the scene's ambient light and fog as well as the skybox colours, so a preset changes the whole scene instead of barely tinting the sky. Every select in the menu is drawn by the menu itself (rounded field, gradient, own chevron, pink focus ring), and the **aim direction** line is a 2.5 m stub instead of a 12 m ray. Menu schema 35.
- **4.2.0 (test, not released)** — **Skin changer**: your own character's body, mask, bag and keychain can be swapped for any item the client already has loaded, and the body can be hidden for a first-person view. The swap re-points the description the renderer builds from (`CustomizationMaleSnapshotModel` / `CustomizationFemaleSnapshotModel`) at another entry of the game's own view dictionary and bumps the snapshot version, so the character rebuilds immediately; Default writes the real item back, and a respawn or map change restores it anyway. **Sky changer**: finds every `SkySettings` asset in memory, keeps the map's own colours and writes yours into the asset and its skybox material every second, restoring the original on switch-off, map change or exit. **Field of view changer**: holds 60-140° on `CinemachineBrain.CurrentCameraState.Lens.FieldOfView` (0xB0), re-asserted every tick, with the original read first and put back when off. Colors gained the three sky swatches. Offsets checked against the 2026-12-01 dump (`PlayerEntityModel.ClientModel` 0x18, `ServerModel` 0x20, `PublicId` 0x28, `CharacterSexModel.CustomizationModel` 0x10, `CustomizationData` 0x10/0x20, `SkySettings` 0x18/0x20/0x48/0x58/0x70, `BattleScreenContent.RevealViewDescriptions` 0x540). Menu schema 34.
- **4.1.0 (test, not released)** — **Colors page**: every swatch the overlay draws moved onto one page, grouped into players, labels and aim/reticle, with brand, neon and mono presets that write the whole palette through the same saved path. **Screen page**: a separate overlay reticle in five styles (cross, dot, circle, cross + dot, brackets) with its own length, thickness, gap and outline, a 60-200 % text scale with optional distance falloff for every label, and a streamproof switch (`WDA_EXCLUDEFROMCAPTURE`, `WDA_MONITOR` fallback). **Skeleton hands and feet** can be switched off independently, and an optional **head circle** rings the head joint. Camera distance moved to the Camera page beside freecam. Menu schema 33.
- **4.0.10 (test, not released)** — **player names fixed**: `BattleCharacterModel.Nickname` (0x1C0) is an `IPrimitiveModel<string>`, which keeps its value behind its `_data` object, so the old read stopped a hop short and every source came back empty; both wrapper shapes are now tried, and the public data (0x50) and roster slot (0x20) sources use the same reader. **Tracers redrawn**: a warm halo around a white-hot core that thins and dies out along its travel, with a muzzle bloom, stretching out of the barrel over its first frames and fading over the rest. A round that leaves the view is now shortened to the visible part instead of vanishing, and a second shot from the same spot starts a fresh streak (firing edge on `IsFiring` 0x68).
- **4.0.9 (test, not released)** — world markers for **cash piles** (`_cashLootNodes` 0x268, amount read and printed as `$4,500`), **grenades** (`_grenades` 0x1A0, replicated transform position with a fuse countdown from `TriggerTimerEndTs` 0x50), **safes** (`_safeDoors` 0x110, locked/unlocked) and **security panels** (`_securityPanels` 0xB8, hacked/secure). Downed markers now read `[TAG] Killer` from the replicated clan tag, cargo carriers show their cumulative loot points (`CharacterCargoModel` 0x2F0), and `IsFiring` 0x68 adds a firing badge.
- **4.0.8 (test, not released)** — read-only additions: **aim direction** lines from each player's yaw, **shot tracers** built from the replicated public shot position/direction (0.4 s window, no reads while the switch is off), **killer name** on downed markers from `KnockoutModel.KillerNickname` (0x38), a **reload badge** from `CommonData.ReloadState` (0x90), and a **camera distance** slider writing `BattleCameraModel.DistanceToFollowTarget` (0x60), the one field here the updater re-reads every frame.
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
