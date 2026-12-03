# Freddy's Fall

A browser-playable pixel metroidvania in Godot 4.7 and GDScript. The world is a set of ASCII room files, double jump is the first power-up, and the core mechanics are movement and attack (jumps, Tongue Lash, Tongue Climb). The game is played on the keyboard or a controller; the mouse is only for menus. Imprint (the mouse cursor becomes a temporary platform) is a legacy feature kept in dev tools and nothing more.

This file is the project: how it is laid out, how the code fits together, the rules the code keeps, how to run and check it, and how to change it without breaking those rules. What the game is, and why each rule exists, is in [docs/design/game-design.md](docs/design/game-design.md). How an agent works here, including turning a drawing into a room, is in [AGENTS.md](AGENTS.md) (`CLAUDE.md` points at it).

**Reading order for someone about to change the code:** this file, then the design doc's "Implementation reference" and "Decision log", then the code you are changing and its test. `docs/plans/foundation.md` is the history of how the project was set up, and `docs/plans/soft-duotone-palettes.md` is a plan for work not built yet. Neither is the current record.

## Requirements

[Godot 4.7](https://godotengine.org/) with the web export templates installed. Python 3 serves the exported page. Everything is run from the repo root.

`project.godot` asks for feature `4.7` and the GL Compatibility renderer.

## Run

Open the project in the editor and press Play. The main scene is the main menu, `res://src/ui/main_menu.tscn`, which starts the world (`res://src/world/world.tscn`). A launch with `--room`, `?room=`, `--dev` or `?dev=1` (or a longer code of `1`s, see "Launch codes") skips the menu and boots straight into the world.

- **Start in a room:** `godot --path . -- --room=3`, or `?room=3` on the web, or F4, a room ID and Enter when dev tools are available. F4 enters an isolated playtest. A game started in a chosen room neither reads nor writes the save.
- **Saving:** the game saves by itself when a room is entered, when a pickup or token is taken, when a 3TM finishes, when a save machine is used, and when the map is closed after its zoom changed. Whatever the player has done is kept, but a reload always starts at the save: the machine of the save room they last entered, or the start room's `P` before that. The file is `user://save.json` (the browser's IndexedDB on the web). A plain reload keeps the game.
- **Start over:** `--new-game`, or `?new-game=1` on the web. It deletes the save and empties the game's state before anything is placed, so even a reload before the first autosave cannot bring the old game back. While `?new-game=1` stays in the address, every reload is a new game.
- **Keys:** `move_left`, `move_right` (A/D, arrows), `jump` (Space), `look_up` (W, Up), `lash` (X; with `look_up` held it lashes up), `climb` (C; Tongue Climb, with `look_up` held it goes up to a ceiling), `climb_up` (V; Tongue Climb straight up to a ceiling, hold to hang), `look_down` (S, Down; looks down, and the view follows after a 1.15 s hold, like `look_up`), `imprint` (left mouse button; legacy, dev tools only), `map` (hold Tab or M), `map_zoom_in` (Up or W while the map is held), `map_zoom_out` (Down or S), `pause` (Esc or P; opens the pause menu), `debug` (F3). F2 opens dev tools, and F4 opens their room picker. The table with what each does is in the design doc.

## Dev playtesting

Open `http://localhost:8060/?dev=1&room=7` after building and serving, or run
`godot --path . -- --dev --room=7`. A direct launch starts fresh progression. Room 7 starts on its safe landing below the step and the moving platform; start in room 6 to test the long fall (its wall was drawn for Imprint, a legacy dev-tools feature; the solver does not cross it). Rooms 8 to 11 continue from room 7's exit 1 and come back in at its exit 2.
Editor/debug runs always offer F2 and a Dev tools item in the pause menu; exports require
`?dev=1` or `--dev`. These switches are an opt-in, not access control.

### Launch codes

A test can start with its powers and hearts already given. In the address (or as `--name=value` natively):

| Code | Starts with |
| --- | --- |
| `dev=1` | dev mode, no powers (as before) |
| `dev=11` | double jump |
| `dev=111` | double jump and Tongue Lash |
| `dev=1111` | double jump, Tongue Lash and Tongue Climb |
| `hp=N` | N full hearts (1 to 20; a bigger number is lowered to 20, anything that is not a whole number is ignored) |

Each extra `1` gives the next power on `DevCatalog.LAUNCH_POWERS` (a new power is one more line there). Any other `dev` value is not dev mode. `hp` works with `dev` and with a plain `room`, and is ignored in a normal game. For example `http://localhost:8060/?dev=1111&room=18&hp=4`. The powers and hearts are the test's starting loadout, so F2 shows them, a retry (and dying with auto retry) comes back with them, and nothing is saved; F2's panel can still change them.

- **F2 / pause menu → Dev tools:** pause and edit powers or resources. **Apply** commits; **Resume / Cancel**
  closes, discarding unapplied edits. F4 focuses the room picker. Escape closes.
  The Player tab is split into collapsible sections (Tokens & hearts, Movement, Tongue Lash,
  Tongue Climb, Imprint, Debug view); every new control names one in `section` (`DevCatalog.SECTIONS`).
- **F7 (panel shut, in a dev test only):** runs the game at a quarter speed, to watch a motion
  tick by tick (the panel's "Slow motion" switch does the same). It does nothing with the panel
  open, a pause menu or animation holding the input, or outside a dev test. A session switch
  like Classic Imprint: not saved, not in loadouts, and off after a retry, End playtest or a
  fresh boot.
- **F8 (panel shut, in a dev test only):** cycles the camera view: the room's own, one screen,
  two screens (the panel's Debug view "Camera view" buttons do the same, at once). A session
  setting like Wall strength: `DevSession.view_override`, not saved, not in loadouts, cleared by
  End playtest, the main menu and a fresh boot; normal play always uses the room's own `view`.
- **Player:** tokens (0–3), health in half hearts and max hearts (the HUD frame's length, at least 2), the Half hearts switch (on by default; off, a death empties a whole heart; a session setting, not in a loadout), Tongue Lash (on/off, cooldown, speed, snap, length, and the lash's shape: creep, creep reach, ramp, strike, return spring, stick and the sticky tip pad), Tongue Climb (on/off, hold, wiggle, pull speed, the breakable-wall, ceiling and land-before-re-stick switches, Hang while held, Jump on release, Full release jump, Keep sideways speed on ceilings, and the ceiling swing: its on/off switch, tap time, needs speed, speed, release angle, arrow push and least launch speed), air jumps (0–3; 1 is double jump), Imprint on/off, width (the size a platform
  *starts* at; it shrinks, and 3 is the default), duration, active count, and
  cooldown (0 is off, which is the default). Bounce is explicitly not implemented.
  Settings can be lowered as well as raised. Below the fields, **Classic Imprint (no
  shrinking)** keeps platforms full width with the old dash clock, to compare. It is
  a session switch like door bypass: it survives retries, is not saved, is not in
  loadouts, is not an ability, and End playtest or a fresh boot turns it off. Turning
  it on or off clears placed Imprints. Normal play always shrinks. **Wall strength**
  (lashes to break a breakable wall, 1 to 99, default 3) is also a session setting under
  it: it takes effect at once, survives retries, is not saved, is not in loadouts, is
  not an ability, and End playtest or a fresh boot resets it. **Show token marks on
  Freddy** is off by default (normal play never shows them) and is the same kind of
  session switch: it takes effect at once, survives retries, is not saved, is not in
  loadouts, and End playtest or a fresh boot turns it off. The Imprint line is never drawn on the body, and there is no switch for it.
  **Show lash input** (Debug view) is the same kind of switch: it says each lash press
  in the toast line (up or sideways, whether look-up was held, kept by the lash buffer
  and why, or dropped), to see what the browser and keyboard really sent.
- **Rooms:** the picker initially lists every implemented room, including unvisited
  rooms and save rooms, with the current room selected. Click a room or type to
  filter. Lists grow with their contents and use only the tab’s outer scrollbar.
  **Start test** uses current test progression and the selected loadout. **Start fresh test** clears progression.
  **Retry test** returns to that original room with its captured progression and the
  latest explicitly applied powers/resources, even after travelling elsewhere.
- **Overrides:** optional retry-on-death and door bypass, both initially off. Door
  bypass ignores exit requirements without marking collectibles taken. Turning it
  off is refused if a closing door would overlap the player.
- **Loadouts:** save, update, select, rename, or delete named powers/resources in
  `user://dev_loadouts.json`, separate from `save.json`. Selection stages a draft;
  Apply activates it. Rooms, overrides, flags, and machine fills are not loadouts.
- **Map:** while dev tools are available, the Tab map shows every room, not only the visited ones.
- **End playtest:** discard test progress and resume the normal save at its save
  room, or a new ordinary game if none exists. The test world is destroyed first.

Entering tools during normal play copies current progression. The session never
reads, writes, erases, or migrates the normal save. Save machines affect only the
session and show no “Game Saved” text. Closing the panel keeps isolation active;
the pause menu shows `Dev: not saving`. A fresh browser reload with `?dev=1` starts another
test. If combined with `new-game`, room/dev isolation wins and the save is not erased.

Retries rebuild the gameplay scene: clocks, Imprints, effects, velocity and movement
buffers reset. They restore flags, machines, visited rooms, map zoom, and save-room
selection. Resources consumed while playing are replenished to the selected loadout.
Editing only duration does not turn the current depleted token count into the next
attempt's starting count. With auto retry off, ordinary health/death rules apply.
The panel waits for a busy animation or the held map to close; a second F2 cancels
the request. Map/panel pause ownership and an input-release gate prevent stray input.

## Font

All text is Pixel Operator 8 by Jayvee Enaguas (CC0; `assets/fonts/LICENSE.txt`). `UiTheme.FONT` and `UiTheme.TITLE_FONT` are the only places a font is chosen.

## Web

The Web preset in `export_presets.cfg` turns thread support off, so the page does not need cross-origin isolation headers. A static server is enough.

Room files are plain text. The preset's `include_filter` is `*.txt` so those files are packed into the export. Without that, `res://data/rooms/` is missing from the web build. Its `exclude_filter` keeps `tests/`, `tools/`, `docs/` and `build/` out, so the pack holds only the game (and test fixture rooms are never shipped); `check.sh` fails if any of them gets in.

```sh
./tools/build_web.sh
./tools/serve.sh
```

`build_web.sh` imports the project, exports a release build to `build/web/index.html`, injects a listener that keeps Tab from leaving the canvas, and gives the `.pck` and `.wasm` a name that changes with the pack's hash (symlinks, `g<hash>.pck`) so a browser cannot play a cached old pack as the new game. `serve.sh` serves that directory at http://localhost:8060 and tries `open`. `build/` is gitignored.

### Publishing

The game is published as a static site on GitHub Pages: **https://kvelury.github.io/freddysfall/**. Every merge to `main` runs `.github/workflows/deploy.yml`, which runs `tools/check.sh` (a build that fails the gate is not published), stages the site with `tools/stage_site.sh`, and deploys it. To redeploy by hand: Actions, Deploy, Run workflow. Deep links work: `?room=3`, `?new-game=1`. Pull requests do not deploy.

`tools/stage_site.sh` turns `build/web` into `build/site`: it copies the cache-tagged symlinks as real files, drops the untagged `index.pck`, `index.wasm` and worklets that `index.html` never loads, and checks that nothing is a symlink or over 100 MB. `tools/serve.sh site` serves that copy locally.

One-time setting (already needed before the first deploy): repo Settings, Pages, Build and deployment, Source: **GitHub Actions**.

Limits: a 1 GB site, about 100 GB of bandwidth a month (soft), a 10-minute deploy. A first visit downloads roughly 10 to 15 MB compressed. Cloudflare Pages was ruled out because it caps each file at 25 MiB and the Godot `.wasm` is larger.

**Moving to a custom domain later**

1. Buy a domain (Cloudflare Registrar or Porkbun sell at cost).
2. Verify it in GitHub account Settings, Pages, so no one else can claim it.
3. DNS: a `CNAME` from `play.example.com` to `kvelury.github.io`. For an apex domain use the four `A` records `185.199.108.153`, `185.199.109.153`, `185.199.110.153`, `185.199.111.153` plus the matching `AAAA` records.
4. Repo Settings, Pages, Custom domain, then tick Enforce HTTPS once the certificate is issued. Actions deploys need no `CNAME` file in the repo.
5. The old `github.io` address redirects to the new one, so shared links keep working.
6. Saves live in the browser's IndexedDB, which belongs to one origin. Players who started on `github.io` start fresh on the new domain, so switch early.
7. If traffic grows, put the domain behind Cloudflare's free proxy (SSL mode Full) so most downloads never reach GitHub.

**Turning dev tools off in public builds**

`?dev=1` currently works on the live site. To remove it from public builds: in `src/dev/dev_session.gd` change `available = OS.is_debug_build() or dev` to `available = OS.is_debug_build() or (dev and not OS.has_feature("public_release"))`; add `public_release` to `custom_features` in the Web preset (or add a second "Web (public)" preset that `deploy.yml` exports); add a `dev_session_test` case for the feature tag; and update the design doc's Dev playtesting section in the same pull request.

## Checking your work

Run `tools/check.sh` before opening a pull request. It imports the project once, runs every `tests/*_test.gd` that is not a solver test in parallel (one Godot process each, `JOBS` at a time, the machine's cores unless set, found with `nproc` or `sysctl -n hw.ncpu`; each test's output is in `build/test-logs/<name>.log`, and the logs of the ones that failed are printed), loads the whole world (`tools/validate.sh --load-only`: every room parses, doors pair up, the legend and upgrades are valid; no solving), builds the release web export, and checks that the room data and cache-tagged browser files are present. CI runs the same command and takes minutes. **The solver is optional and is not part of this gate.** Playtest the rooms yourself; run the solver (`tools/check.sh --solver`, or the manual Solver workflow in GitHub Actions) when you want it, for example after a change to movement physics, before a release, or after a batch of new rooms. A test that builds a `ReachGraph` or reads the solver cache is named `tests/solver_*_test.gd` and runs only with `--solver`; `check.sh` fails if any other test uses the solver. After the gate passes, serve that build and play the affected route yourself; the automated checks do not judge movement feel, room readability or visual feedback.

```sh
tools/check.sh                 # the gate: tests, the world loads, a fresh web build. No solver.
tools/check.sh --tests-only    # just the non-solver tests, in parallel (JOBS=n to choose how many at once)
tools/check.sh --solver        # OPTIONAL: also the solver tests and the whole-world solve (reads the committed cache; a stale cache only warns)
tools/check.sh --fresh         # OPTIONAL: --solver with the solve worked out from scratch (slow: hours with rooms 18 and 19)
tools/serve.sh                 # serve that build at http://localhost:8060 for the playthrough
tools/validate.sh --load-only  # only load the world: seconds, no solve (what check.sh runs)
tools/validate.sh              # OPTIONAL: the whole world, solved (reachability)
tools/validate.sh --no-cache   # the same, without the solver's cache
tools/validate.sh --jobs 4      # work out the pieces the committed cache lacks in 4 processes, then solve from it
tools/validate.sh --jobs 4 --fresh  # the same into a fresh cache in build/
tools/validate.sh --strict-ledges  # a ledge nobody reaches is an error too, unless it is all doorway (check.sh runs it this way)
tools/solver_diff.sh <ref>     # what the solver works out at <ref> against the working tree; empty when they agree
tools/render.sh [ids]          # geometry-only PNGs of rooms and the world map in build/renders/ (*_preview.png), no solve
tools/render.sh --solve [ids]  # OPTIONAL: solve first and mark what the solver reaches
tools/level_images.sh          # redraw docs/level-images/ (a PNG per room + world.png); run it after every room change and commit the result
godot --headless --path . --script tools/make_icon.gd   # rewrite icon.svg (the favicon) from Freddy's standing picture
tools/snap.sh <id>             # a real in-game frame of a room (opens a window; run on your own machine)
tools/pixel_check.sh           # draws scenarios with a renderer: every world pixel on the grid, equal to the 320x180 baseline
godot --headless --path . --script tests/<name>.gd
```

After adding a script with a `class_name`, run `godot --headless --path . --import` once. A headless script cannot see the new class until then (`validate.sh` and `render.sh` do it for you).

| Script | What it drives |
| --- | --- |
| `tests/reach_test.gd` | `MovementSim` against the room rectangles, the world's room shapes and door links, door crossing, the camera clamp, the loader's every error (built from strings). The solver's small worlds are in `solver_reach_test.gd`. Prints `RESULT pass`. |
| `tests/physics_test.gd` | The player scene through room s1, jump by jump (past its save machine, which holds the door shut), and out its door. Prints `PHYSICS pass`. |
| `tests/parity_test.gd` | Replays input plans through the player and through the solver's simulator. They must end within 0.01 px. Prints `PARITY pass`. |
| `tests/door_test.gd` | The player walks level through the aligned door from room 2 onto room 3's entrance ledge, and goes back. Prints `DOOR pass`. |
| `tests/shaft_test.gd` | The player drops down the hole in room 3 into room 4 and climbs back up, keeping speed through the doors, then tests the shifted room 6–7 fall at three entry positions and three speeds, landing safely and walking into s2. Also samples the actual viewport camera at 60/90/120/144 FPS, including interpolation resets, room clamps, and transition ownership. Prints `SHAFT pass`. |
| `tests/hazard_test.gd` | In room 5, spikes and falling out of a room shatter the player and, with health, put them back on safe floor (it gives the player spare health, since a death on the last hit point goes to the save room). An Imprint over spikes that breaks under the player does not leave a respawn in the air, and a bad respawn spot is stepped back from. Prints `HAZARD pass`. |
| `tests/start_test.gd` | Starting in a chosen room, an unknown room, `warp_to`, and the protected F4 room picker (including `s1`). Prints `START pass`. |
| `tests/entity_test.gd` | The room header: the legend, the `exits:` rule and `trap:`, tokens, 3TMs, save machines and save rooms (ids included). A valid one loads, and each way of writing one wrong is an error with its line. Prints `ENTITY pass`. |
| `tests/save_test.gd` | `Abilities`, `GameState`, and the save file: round trip, tokens, machines, the save room, health and the map's zoom, damaged, newer, older (a version 2 file is carried over) and missing-room files, and `erase` doing nothing while saving is off. Uses its own file. Prints `SAVE pass`. |
| `tests/game_state_test.gd` | `GameState`'s progression rules with no world (a pure test): visits (`visited_changed` only for a new room), a pickup's flag, upgrade and line (its message, or its name +1), a repeat or worse upgrade changing nothing, the token cap refusing a fourth token with no flag or signal, spending stopping at zero, pips and a health 3TM lengthening the frame, a death costing half a heart (a whole one with the dev switch off) down to zero, a refill of full hearts sending nothing, a dev loadout's frame never too short for its health, and a snapshot being a copy that `restore` puts back. Each change is checked with the signals it sends. Prints `GAME STATE pass`. |
| `tests/map_test.gd` | The map's three zoom levels (what each shows, that Out always fits the whole map), the legend, the keys (Up/W, Down/S), that the map and the marker agree at every level, that Up on the map does not jump the player, and that the level is saved while a new game wipes the save and a reload keeps it. Prints `MAP pass`. |
| `tests/solver_cache_test.gd` | The solver's cache on disk: a run that reads it says exactly what a run without it says, and a room is only taken from it while the room, its doors' neighbours and the solver are unchanged. Damaged files are ignored. Prints `CACHE pass`. |
| `tests/token_test.gd` | Room 2's doors are blocked until its token is taken, the blocks stop the player and then open, tokens show on the body (2 x 1 lines, two stacked bottom to top opposite facing, one pixel inside the edge and one row apart, and the third in the middle level with the gap; no two marks touch, none is up by the eyes, and all are on the frog wherever it stands, walks, jumps or lands; landing shows two), a full pocket leaves the next token, and a game resumed from the save has the token spent. Prints `TOKEN pass`. |
| `tests/game_over_test.gd` | A death with a spare heart shows no Game Over screen; on the last half heart it blinks out, then fades to black, shows GAME OVER and waits; nothing counts in the first moments, a dev key (F2, F3), a bare modifier and a mouse click do nothing, and Escape never reaches the pause menu; any other key (A, Enter, Space, W, Up, Tab, Escape) goes on to the save room and the black fades away; a scripted screen continues by itself, and `clear` drops it. Prints `GAMEOVER pass`. |
| `tests/save_room_test.gd` | Room s1: its door is blocked until the player enters the save machine's zone, they hop in, it closes and spins and pops them out on the far side in about 1.2 s, "Game Saved" shows centred on the screen, the door opens and the save file resumes at the machine. It works once per visit and a new visit finds it open. A reload or a death with no health puts the player inside the shut machine, and it spins as it does for a save, then opens and pops them out (about 0.9 s) without saving again. Dying with a pip stays on safe floor, and dying before any save room was entered goes to the start. Prints `SAVEROOM pass`. |
| `tests/tongue_motion_test.gd` | The shape of a lash. The seven shape stats (starting values, floors, save round trip, dev controls); the pure curves in `TongueMotion` (creep, ramp and strike; distance is the area under the speed; the return runs 1 to 0 and never rises; the spring return eases in). Then two lashes through the real tongue in room 7, one tick at a time: the starting (frog) values, and the steady lash of PR #67 kept as explicit values, which must match the old lash tick for tick. For each: a miss reaches exactly the tongue length, the way out never goes back and the way in never goes forward, the creep is slower than the snap, the spring return is quickest early, a wall 30 px away is hit in no more than 9 ticks and exactly once, the stick lasts its ticks and holds the tip where it hit (even if the player steps), the pad is a whole-pixel box, a lash pressed to a wall hits at once with no stick, a tip at 20 000 px/s still stops at the wall, and a longer tongue does not delay a close hit. Prints `TONGUE MOTION pass`. |
| `tests/climb_swing_test.gd` | The ceiling swing (`SwingSim`): the pure swing against rectangles (it starts along the arc the way the arrow or his speed points, the speed floor on ropes from 30 to 140 px, a short rope waiting at the release angle, walls, a jump or a buffered one, the reel-in, the slanted tongue's pixels) and, in the climb fixture, a tap swinging, a hold hanging, a second press reeling in, and the swing ending with the power, a warp or a retry. |
| `tests/tongue_climb_test.gd` | Tongue Climb in a small world of its own (`tests/fixtures/worlds/climb`): off, a lash pulls nothing; on, a climb pulls him to the pillar, gravity is off while he hangs, the hold is 0.5 s with a 0.2 s wiggle that is a 1 px shift only then, he keeps facing the wall, a jump is a ground jump with the double jump back, he sticks again after a jump even with land-before-re-stick on, the drop from the timer needs a landing only with it on, a breakable wall takes its hit and is stuck to only with its toggle (and the hit that breaks it does not stick), a ceiling hang drops on jump with the air jump ready (and is an ordinary lash with ceilings off), an Imprint platform is never stuck to, a ledge in the way means he is pulled partway and lets go, and clearing the tongue lets go. Hang while held (on by default) hangs until the climb key is let go (no timer or wiggle, a release during the pull arrives then drops, no relock, off mid-hang drops him; those drop cases run with Jump on release off). Jump on release (on by default) jumps him off a wall or ceiling when the key is let go, full or short, and three taps climb a wall. `climb_up` (V) hangs him from a ceiling with no look-up, wins over the others, and a ceiling keeps (or, switched off, loses) his sideways speed. A ceiling release never rises past its edge, a pull cut short carries nothing, and letting go while the controls are taken drops with no jump. `lash` never climbs, a `climb` sticks at once, one that misses is a plain lash, without the power it does nothing, both on one tick climb, look-up with it hangs from a ceiling, a tap pulls him in and drops him, and X pressed while hanging from C changes nothing. Prints `TONGUE CLIMB pass`. |
| `tests/tongue_lash_test.gd` | Tongue Lash and breakable walls. Room 7 in play: nothing lashes before it is found, the tongue goes out from the mouth the way the player faces at the lash speed and snaps back faster, speeding up, one tongue at a time, the cooldown runs from its return, it goes no further than the tongue length, turning round or a busy world pulls it in, a wall takes two hits (the dev test's number when set), breaking it stops it colliding (the player loses its fifteen cells), the wall is back after the room is built again, and nothing lashes while the world is busy or a panel has the input. A string room shows a player standing on a wall while it stands and not once it breaks, and that the loaded room is untouched. Also the keys (Space lashes; jump is W and Up), and the Tongue Lash abilities and upgrades (the cooldown only lowers, speed, snap and length only raise, the snap-back's timing and how it scales with speed and snap, a save round trip, a save or named loadout from the gun keeps its power and values). Prints `TONGUE LASH pass`. |
| `tests/lash_input_test.gd` | How lenient the lash and climb keys are (`tests/lash_up_test.gd` checks look-up with each, with a direction or a jump held) (fixture `tests/fixtures/worlds/climb`): a press while the tongue is out, coming back, cooling down or hanging is kept 0.12 s and made as soon as it may (with look-up from the press or the moment it fires), and forgotten when control is lost or the tongue cleared; a kept press stays the button it was; a sideways lash turns up if look-up comes within 6 ticks; a jump off a wall or ceiling hang pulls the tongue in at once; with the real keys, jump then look-up and lash or climb in any order (and steering) go up in the air, with the up-lash picture shown while look-up is held; and the Show lash input readout (dev test only, not saved). |
| `tests/hud_test.gd` | The health and token HUD: a new game showing two full hearts and no diamonds, its layout (an 8 unit rectangle with a one unit shadow up and left, hearts 10 units apart and one unit in from its edges, the rectangle wrapping and staying on screen, a tab under it that appears with the first token and grows 4 units for each, with 3×3 diamonds filling it left to right and none drawn for a token not held), a token or pip flying in and counting only when it lands, a full pocket sending nothing, a spent token blinking its diamond out and a death blinking half a heart away, a save room refilling one heart at a time and a respawn in one not refilling, a sync showing the state at once, and a save or loadout keeping the frame at least as long as its hearts, and an old save gaining the base heart. Prints `HUD pass`. |
| `tests/machine_test.gd` | The 3TM in room 4: how full it is, tokens flying in one at a time, the third giving double jump (and not Imprint), a spent machine doing nothing, and a save keeping its fill; room 9's 3TM having `upgrade=tongue_lash` and giving Tongue Lash, a `prize=health` machine giving a pip and no ability, and a machine with both or neither of `upgrade=` and `prize=` being an error. Prints `MACHINE pass`. |
| `tests/double_jump_test.gd` | Double jump in `MovementSim`: none without the ability, an air jump at the top rising as far again (about 102 px in all), a tap cutting it short, a third press doing nothing, landing refilling it, a coyote press being a ground jump that keeps it, a press after coyote time being the air jump, a press with none left still buffering a landing jump, and the `double_jump` upgrade, its save round trip and old saves loading as 0. Prints `double jump test passed`. |
| `tests/imprint_test.gd` | Legacy Imprint. Where an Imprint platform may go (every refusal), when none may (the limit and the cooldown), whether the player can land on one, how a platform shrinks (the blocks left, the order set at the click from the player's centre with ties by facing, the nearest block lasting for widths 1 to 5, the blink of the next block, the warning cap), and, for Classic, the blink and the countdown lines. Prints `IMPRINT pass`. |
| `tests/imprint_play_test.gd` | Legacy Imprint in room 5: locked until found, placed by the action, solid under the player, never replaced by another click while one stands (the cross shows), broken by time, shrinking one block at a time toward where the player placed it from (a player who placed it from the left stands on the left block to the end, from the right the left block goes first, ties by facing, the cooldown starting at the final break and not when a block goes, the cursor's refusal following the footing), Classic only in a dev test, the cooldown starting then and refusing until it ends, the limit of two, the platforms and cooldown cleared on leaving a room and on dying, facing turning with input and resetting on a warp, and automatic cursor updates deferring reachability without weakening placement or lockout. Prints `IMPRINTPLAY pass`. |
| `tests/display_test.gd` | The 640×360 viewport and stretch settings, the camera zoom, the snapping rule, the pixel pictures, the player's corner, Freddy's pictures and marks (inside the box, whole pixels, mirrored) the pose `PlayerAnimator` gives each state with its time and distance in it, how each pose's animation picks a picture (and once through a real player), a moving platform and dust on whole world pixels, and the UI scale. Prints `DISPLAY pass`. `tests/pixel_grid.gd` (run by `tools/pixel_check.sh`, needs a renderer) checks the drawn frames. |
| `tests/menu_test.gd` | The controls file (every row's actions and keys, the rows shown with and without powers), the main menu (Start Game or Continue and New Game, the confirmation, Settings, Controls and Back, starting the world), the pause menu (Esc and P, waiting for an animation, giving way to the dev panel, back to the main menu with a clean game) and the power popup (opens on a real grant, ignores early input, closes on any key but not a click or a dev key, says "Press any key to continue", never shows for dev edits). Prints `MENU pass`. |
| `tests/input_bindings_test.gd` | Controller and keyboard bindings: the defaults (stick, D-pad, A, X / R1, Y / R2, L2, L1, Start), remapping (a clash swaps, an extra binding takes from a spare, Esc, function keys, Start / Back and a half-pushed stick are refused), reset per device, saving and loading `controls.json` (bad files leave defaults, a hand-edited clash is repaired, and a file from before the climb action keeps its bindings), the pad labels per family, `Controls.key_groups` for a controller, and that erasing the save keeps the controls. Prints `INPUT BINDINGS pass`. |
| `tests/controller_input_test.gd` | Playing with a pad: the buttons drive the actions, a slanted stick is not look-up, a half push runs as fast as a full one, Select / Back opens and closes the dev tools. Prints `CONTROLLER INPUT pass`. |
| `tests/settings_page_test.gd` | The Settings Controls page: choosing a row and slot, capturing a key or button, cancelling, the swap note, Reset on one tab, Back, and a hidden page ignoring keys. Prints `SETTINGS PAGE pass`. |
| `tests/view_test.gd` | A room's camera view: `RoomView`'s clamp (equal to `Grid`'s at one screen; rooms 18 and 19 at two, and room 16 in the data), the `world.json` `view` and its errors, the glide through the door from room 16 into 18, cuts for warps, and the dev override. Prints `VIEW pass`. |
| `tests/title_card_test.gd` | Room 7's title card: the `world.json` data and its errors, that it shows as the player drops in, lasts as long as the fall (it prints the measured fall), is gone within 6 ticks of landing, is remembered in the save, shows once, and freezes in a pause. Prints `TITLE pass`. |
| `tests/dev_catalog_test.gd` | Dev-control coverage, validation, snapshot copies, and loadout persistence/failure handling. Prints `DEV CATALOG pass`. |
| `tests/dev_session_test.gd` | Save isolation, exact editing, door collisions, cross-room retries and death, the Classic Imprint and token marks switches (off, dev test only, kept across a retry, reset on ending), and ending a session. Prints `DEV SESSION pass`. |
| `tests/dev_ui_test.gd` | Panel input/drafts, modal pause ownership, deferred opening, room selection, and a direction held through the panel not turning the player, and the token marks switch (off, reaches the session, not in the draft, shows the session's state on reopening). Native runs also render panel screenshots to `build/dev-panel-*.png`. Prints `DEV UI pass`. |
| `tests/platform_test.gd` | Moving platforms. The room format (a platform and its `-` or `\|` track, and each rule around it as an error), where a path puts it at each tick, pushing and crushing, the solver (a ledge only a ride reaches, a platform out of reach, no Imprint on a track), and room 7 in play: a rider carried exactly through a whole trip, walking on it, leaving it with only their own speed (switch off, as shipped) and with the platform's added (switch on), the real player and `simulate_jump` ending in the same place, and a death while riding coming back on real floor. Prints `PLATFORM pass`. |
| `tests/spinner_arm_test.gd` | A cross of spinners that share a pivot, with a breakable arm: the parse (a shared pivot, the rules for spinners about one point, bad `pivot=` and `breakable=` values), which way side spikes point as the bar turns, the tongue meeting an arm by id (`TongueReach.first_hit`), the solver's copy with the arm gone, and a room's arm taking hits, breaking, and growing back. Prints `SPINNER ARM pass`. |
| `tests/solver_spinner_ride_test.gd` | Safe blocks of a turning bar never kill: bodies standing and walking on every safe spot of rooms 12 and 15 at many moments of the turn are never crushed unless a spike touches them or a wall is over their head; and on a plain bar in an empty room, a rider is carried through the first 60° of the turn, walks up and down the slope, is pushed off (not crushed) once it is steeper or turned over, and is crushed in a pit. Prints `SPINNER RIDE pass`. |
| `tests/pillar_test.gd` | Breakable emitters (pillars, fixture `tests/fixtures/worlds/pillars`): the parser's rules for a tall emitter, a body broken for the rest of its trip and whole when its slot comes round again, and play: lashes break one in wall-strength hits, and one not lashed pushes the player. Prints `PILLAR pass`. |
| `tests/solver_mover_test.gd` | What the solver assumes about every mover the rooms place (platforms, emitters, spinners): each repeats exactly after its `period()`, no body ever leaves its `keep_out()`, and every body stays inside `ReachGraph.Geometry.mover_space`, the box the solver uses to run a jump once for every moment of a trip. Prints `MOVER pass`. |
| `tests/solver_test.gd` | The solver, on strings: an air jump crosses a 10-cell pit and a 24-cell one is too wide, a double jump pickup opens the way and is what the room needs (and the air edges come back from the cache); Tongue Climb (a pillar past a double jump's reach is shut without it and open with it, needs the lash, and a pickup that gives it is what the pillar's pickup needs); Tongue Lash (a pickup behind a breakable wall out of reach without it and taken with it, needing the pickup that gives it, a solid in the way keeping it shut, a plain solid box shut, and each wall state cached by its own key); a room reports the pickup it needs, nine upgrades in a row need more than eight rounds, a room that holds its doors shut waits for its token or its save machine, three tokens and a 3TM give an upgrade, a `trap: allowed` room is a warning and not an error, and a fall four screens tall lands. Prints `SOLVER pass`. |
| `tests/solver_emitter_test.gd`, `solver_platform_test.gd`, `solver_scrape_test.gd`, `solver_reach_test.gd`, `solver_content_test.gd` | The solver's half of emitters, moving platforms, scraping platforms, small worlds built to be wrong in one way each, and room 3 as drawn. Optional: run by `tools/check.sh --solver`. |
| `tests/validate.gd` | Loads the whole world (`--load-only` stops there), then, optionally, solves it: every room and door reachable from the start, nowhere to get stuck. Lists every problem and exits 1 if there is one, and says where the time went, with the slowest room keys. `--strict-ledges` makes a ledge nobody reaches an error (as `check.sh` runs it); `--dump=<path>` writes what it worked out for `tools/solver_diff.sh`. Keeps what it works out about each room in `data/solver-cache/`, which is committed (`--no-cache` skips it). Run through `tools/validate.sh`. |
| `tests/render.gd` | Draws each room and the world map as PNGs in `build/renders/`: geometry only by default (`room_<id>_preview.png`, which proves nothing about reachability); with `--solve` it marks unreachable ledges, traps, one-way ledges, sealed doors and blocked doors. Always shows 3TMs and moving platforms with their tracks. Run through `tools/render.sh`. |

Two kinds of test, and which to write:

- **Pure tests** build rooms or worlds from strings (`RoomParser.build`; the solver's are `tests/solver_*_test.gd` and optional) and never instance the world. They are fast and exact. Use them for rules, the solver, and anything with no scene.
- **Scene tests** instance `world.tscn` and set `Player.scripted` so input comes from the test and not the keyboard. Use them for things only the running game does (doors, the 3TM, saving, the map overlay).

## Code layout

| Path | Role |
| --- | --- |
| `project.godot` | Application `Freddysfall` 0.1.0, autoloads (`DevSession`, `GameState`, `Save`, `WorldData`), display (640×360 viewport, the world drawn 2× so one world pixel is 2×2 screen pixels, integer scale, nearest filter), input actions, 60 Hz physics with interpolation. |
| `data/world.json` | Start room, and each room's id and `grid_pos`, and optionally a `title` (`{"text", "hold"}`: a title card shown the first time the player enters it; `hold` is seconds between the fades), and a `view` (`2` shows 2×2 screens in that room, the camera zoomed out on whole pixels; the room must be at least that big; rooms 16, 18 and 19 have it). The room's file is `data/rooms/<id>.txt`. |
| `data/rooms/` | One ASCII file per room: an optional header, then the grid. |
| `data/hints.json` | One-time tips a collectible can show in a popup (`hint=<id>` on a token, pickup or health pip): a title and the `controls.json` rows to draw. |
| `data/controls.json` | The rows of the power popups' controls lists: an id, a label, the input actions it is drawn from and, for a power, the ability stat it `needs`. Upgrades name rows in a `controls` list. |
| `data/upgrades.json` | The upgrades a pickup or 3TM can give: a name, the ability stat it changes, a kind (`unlock`, `max`, `add`) an optional message, and dev-control metadata. |
| `src/core/` | `Grid` (cell and screen sizes), `RoomView` (how many screens the camera shows, its clamp and zoom; the camera uses this, not `Grid`'s clamp), `Display` (the render scale, the pixel snapping), `PixelArt` and `PixelShapes` (shapes drawn as pixel pictures), `Abilities` (what the player can do), `Upgrades` (reads `upgrades.json`), `Controls` (reads `controls.json` and finds the keys from the InputMap), `LaunchArgs` (`--name` / `?name` options), `Scenes` (swapping the running scene). No scene, no autoload. |
| `src/autoload/` | `WorldData` (reads the world files, keeps the rooms and `errors`), `GameState` (current room, visited set, abilities, flags, tokens, machines, map zoom, save room, `health` in half hearts and the frame's length in hearts `max_health` (the player always has at least the base heart), with `health_changed`), `Save` (reads and writes `user://save.json`). |
| `src/world/room_parser.gd` | Pure text-to-`RoomInfo`: header, glyphs and walls, legend, merging `#` into rectangles, pairing and sealing doors. |
| `src/world/room_info.gd`, `door.gd`, `entity_def.gd`, `tiles.gd` | A loaded room, one opening in its wall (and `Door.crossing`, where a body appears on the far side), one legend entry, and the glyph table. |
| `src/world/entities.gd`, `entities/` | The kinds of thing a legend can place (`pickup`, `token`, `health`, `machine`, `save`, `platform`): the registry and one script each. |
| `src/world/platform_path.gd`, `movers.gd` | A moving platform's path, where it is at each tick, and a room's platforms as a body sees them. Shared by the game and the solver. |
| `src/world/exit_rules.gd` | The conditions a room can put on leaving it. |
| `src/world/world.gd`, `world.tscn` | The scene root: places the player, builds rooms, door slides, death and respawn, collecting, the 3TM feed, autosave. |
| `src/world/room.gd` | One room as a node: solids drawn in a chunk per screen, hazards, doors (halos or blocks), the things in it, and the clock its moving platforms run on. |
| `src/world/exit_halo.gd`, `shatter.gd`, `flying_token.gd` | Effects: the glow in a doorway, a burst of shards, a token flying into a 3TM. |
| `src/world/reach_graph.gd` | The solver: ledges, the jumps and drops between them, doors, exit rules, what each room needs, traps. Used by `validate.sh` and the tests, never by the running game. |
| `src/world/solver_cache.gd` | The solver's results kept on disk between runs. |
| `src/tongue/` | `TongueLash` (the lash and climb keys, cooldown, the tongue's phases out, stuck, back and climbing (Tongue Climb), and what its tip hits; the pink line is drawn from `PlayerBody.tongue_rect`, the sticky pad from `PlayerBody.pad_rect`). `TongueMotion` (the pure curves for the creep, snap and return). Breakable walls are `src/world/entities/breakable_wall.gd`, and the room keeps them (`Room.wall_at`, `Room.hit_wall`) with `RoomInfo.variant` for a copy that has some broken. |
| `src/imprint/` | Legacy, dev tools only. `ImprintTool` (the cursor, placing, ageing, drawing), `ImprintPlatform` (one platform, its shrinking footing and its look), `ImprintRules` (where one may go), `ImprintReach` (whether the player can land on one from where they are). |
| `src/player/` | `MovementConfig` (`movement.tres`), `MovementSim` (all of the movement), `SwingSim` (the ceiling swing of Tongue Climb, pure, kept out of `MovementSim` so the solver cache stays valid), `JumpPlan` (one simulated path's settings, named), `Player` (a `Node2D` that advances a `MovementSim.State`), `FreddySprites` (Freddy the frog: the standing, eight walk, jump and landing pictures, and the table that says how each pose plays and where its marks go), `PlayerAnimator` (which pose, and the time and distance in it, from the movement; no node, tested directly), `PlayerBody` (draws that picture on its snapped corner, cached) and `InventoryMarks` (the rule for cutting tokens and the Imprint line into a picture). |
| `src/dev/` | `DevSession` (session boundary and retries), pure `DevCatalog` (generated controls, validation, coverage), `DevLoadouts` (separate named-loadout store). |
| `src/ui/` | `MapOverlay` (the map, drawn into its own viewport) and `MapView` (its zoom and legend maths), `Toast` (a line of text), `Hud` (the hearts rectangle and token tab, top left), `DebugOverlay` (F3 and load errors), `DevPanel` (F2/F4 and playtest controls), and the menus: `MainMenu` (the main scene), `PauseMenu`, `PowerPopup`, `TitleCard`, with `UiTheme` (the monochrome look the dev panel shares), `MenuList`, `KeyCap` and `ControlsView`. |
| `tests/` | The tests above. |
| `tools/` | `check.sh` (the gate; `--solver` adds the optional solver), `validate.sh`, `solver_diff.sh`, `render.sh`, `level_images.sh`, `snap.sh`, `build_web.sh`, `serve.sh`, `stage_site.sh`, `pixel_check.sh`. |
| `AGENTS.md`, `CLAUDE.md` | How an agent works here. |
| `docs/design/game-design.md` | The design record: what the game is, the rules, how each system is built, and why. |
| `docs/testing-checklist.md` | What nobody has played yet. Mark things played here, and keep it short. |
| `docs/plans/` | History and plans, not the current record. |

## How the code fits together

### Data flow

```
data/world.json + data/rooms/*.txt
   │  WorldData.ensure_loaded()  ──  RoomParser.build()  (pure; collects every error)
   ▼
RoomInfo / Door / EntityDef  (plain data, no nodes)
   │                                   │
   │ World builds a Room node          │ ReachGraph reads the same RoomInfo
   ▼                                   ▼
Room (drawn chunks, doors,        ledges → jumps → doors → rooms → "what does each room need"
things)  ◄── Player advances a    ◄── MovementSim.step / simulate_jump  ──►  ImprintReach (legacy)
MovementSim.State each tick           (one implementation of the movement, shared)

GameState (autoload) ◄──► Save (autoload, user://save.json)
```

### Boot

1. `WorldData._ready` loads `world.json`, reads each room's file, and calls `RoomParser.build`. Every problem is appended to `WorldData.errors` (never stops at the first) and pushed as an error. A debug build lists them on screen.
2. The main scene is `MainMenu`. A `--room`/`?room=`/`--dev`/`?dev=1` launch swaps straight to the world (which reads those itself). Otherwise it sets `DevSession` to normal, honours `?new-game=1` (erase, reset) and shows Start Game or Continue and New Game. Starting builds the world with `from_menu = true`: it reads no launch arguments and does not reconfigure `DevSession`.
3. `DevSession` sets the normal/room-test/dev-test boundary before any save access. `World._ready` picks the start: `--room=`/`?room=` (no save), else `--new-game`/`?new-game=1` (erase the save, reset the state, start room), else the save, else the start room. It then `_place_in`s the player.
4. `_place_in` frees the old room, builds the new `Room` from `RoomInfo` and `GameState` (flags and machine fills decide what is still in the world), puts the player on it, and calls `GameState.visit`.

### Each physics tick (`World._physics_process`)

In this order, skipped while the world is busy (its mode is a door slide, a death, the game over screen, a save machine or a 3TM feed; a second one of those cannot start until the mode is play again): die if touching a hazard or outside the room by more than 60 px; otherwise collect what the player touches, stopping at the first thing that takes the mode out of play, and then change rooms if a door is touched, else remember safe floor. The world is the parent, so this check runs before the player's movement and sees where they were at the end of the previous tick. The room's platforms move first (`process_priority` -1). During a door slide the room being left does not keep moving its platforms. The camera follows the player’s displayed position in `World._process` on every rendered frame, then rounds to whole pixels. `Player._physics_process` runs `MovementSim.step`; `ImprintTool._physics_process` ages platforms (not while busy) and refreshes cursor legality. The optional reachability search runs only when `preview_state()` is explicitly queried.

### What the code keeps true

These are the rules a change must not break. The design doc says why each exists.

1. **One implementation of the movement.** The player, the solver and `ImprintReach` (the legacy Imprint preview) all advance bodies with `MovementSim.step`/`simulate_jump`. Never copy a formula. `parity_test` holds the player and the simulator to 0.01 px.
2. **Room data is parsed purely.** `RoomParser` and everything that reads `RoomInfo` take plain values, not autoloads or nodes, so a test can build a world from strings. Rules that depend on player state take the state as an argument (`ExitRules.met(info, flags)`, `Entities.present(def, flags)`), not `GameState`.
3. **Errors are collected, not thrown.** Loading reports every problem as a sentence with the room (and line, for the header) and keeps going. Repeats are capped (`MAX_PER_KIND`) and counted.
4. **Ids are stable and global.** A pickup, token, 3TM or save machine is named by an `id` written in the room's legend, never derived from where it sits, because the save remembers it by that id. Unique across the whole world. Never rename one.
5. **Everything is on the 10 px grid and whole world pixels.** Rooms are whole screens (32×18 cells). The picture is drawn at 2 screen pixels to a world pixel, and everything in the world lands on whole world pixels (`Display.snap`, `Display.snap_rect`, pixel pictures for shapes that were polygons), so it looks as it did at 320×180. Only UI text is finer. The camera uses whole world pixels; the map is redrawn at each zoom, not stretched. `tools/pixel_check.sh` checks this.
6. **Nodes that move in `_process` turn physics interpolation off.** With 60 Hz physics and interpolation on, a node moved between physics steps glides from its old transform. The player is interpolated on purpose; the camera, effects, the door blocks, the map layer and the Imprint tool are not. A `Camera2D` inside the map's viewport lagged one zoom step behind for exactly this reason, so that layer is moved directly.
7. **The save has a version, and is replaced whole.** The file's shape changes only with `Save.VERSION` and a step in `Save._migrate`; an unreadable or newer file is set aside as `save.json.bad`, never overwritten. Anything missing in a save falls back to its starting value. A write goes to `save.json.tmp` and is renamed into place, so a write cut short never breaks the save.
8. **Behaviour changes update the design doc in the same pull request.**
9. **Dev support is part of every feature.** Abilities, upgrades, effects, resources and progression restrictions need immediate test setup, exact reset/removal, retry/loadout compatibility, tests and docs in the same PR, or an explicit unsupported reason. `dev_catalog_test` rejects missing upgrade/stat registration.
10. **If you run the solver, its cache is only as good as its fingerprint.** Anything that can change what a jump does must be in `SolverCache.SOLVER_FILES`, and the room fingerprint must cover everything about a room the solver reads. `solver_cache_test` checks the list's files exist and that they are listed.
11. **Imprint is legacy.** Do not build rooms, puzzles or power-ups on it, and a new feature need not model it (the solver does not). Where the dev-tools feature is touched it keeps its own rule: an Imprint is never replaced or refreshed by another click; while one stands, no other goes down until it has broken (plus `imprint_cooldown`). The design doc's Guardrails say why.

### Standards

What the existing code does, so new code reads the same:

- **Typed GDScript, tabs.** Declare types (`var x := ...`, typed arrays and parameters, `->` return types). Names: `snake_case` functions and variables, `PascalCase` classes, `UPPER_SNAKE` constants, a leading `_` for anything private. A named constant for any number that carries meaning (`SAFE_SPACING`, `TRANSITION_TIME`), with a line saying what it is.
- **`##` comments say what and why, in plain words,** on every class, public function, constant and field that is not obvious. They describe the behaviour, not the history. Match the density of the file you are in.
- **Put logic where a test can reach it.** Pure rules go in `RefCounted` classes with `static` functions and no autoload references (`MovementSim`, `MapView`, `ExitRules`, `ImprintRules`, `RoomParser`, `SolverCache`). Scene scripts stay thin. A test script cannot name an autoload at compile time, so it uses `root.get_node(...)` and an untyped `Node`.
- **Registries, not scattered cases.** Glyphs live in `Tiles.TABLE`, legend kinds in `Entities.TYPES`, exit rules in `ExitRules.RULES`, upgrades in `data/upgrades.json`. Add to the registry, then to its one `match`.
- **Tests extend `TestCase` (`tests/lib/test_case.gd`),** which prints `ok   label` / `FAIL label` through `check(cond, label)` and counts the failures, so the final `NAME pass|fail` line (`finish(name, ok)`) can never say pass after a check failed; they exit 0 or 1. An async test calls `watchdog()` (90 seconds of game time) so a script error inside a coroutine cannot hang it. `check.sh` runs every test with `--fixed-fps 60`, so a frame is always 1/60 s of game time: wait and measure in physics ticks (`ticks(n)`, `until(cond, max_ticks)`, `TICKS_PER_SECOND`), never with `Time.get_ticks_msec`, and the game's own timing counts frame time too (the Game Over and power popup's first moments do). Tests that write files use their own paths and clean up; none touches the player's save or the real solver cache.
- **Every new test is mutation-checked.** Break the thing it guards on purpose (flip a comparison, drop a field, remove a line), run the test, see it fail, put it back. A test that cannot fail guards nothing. Pull requests say which mutants were tried.
- **Words in the UI and docs are plain.** Short sentences, no jargon, say what the thing does for the player. Numbers in the docs are the real numbers.
- **Report every judgement.** Translating a drawing, nudging a platform, choosing a number: say what was rounded and why (see `AGENTS.md`).

### Recipes

- **A new room.** Add `data/rooms/<id>.txt` and its entry in `data/world.json`; follow `AGENTS.md`; run `tools/render.sh <id>` (geometry only), then `tools/level_images.sh` and commit `docs/level-images/` and playtest it (`?dev=1&room=<id>`); add a test only if the room has behaviour of its own. The solver (`tools/validate.sh`) is optional.
- **A new glyph.** One line in `Tiles.TABLE` with its flags; then whatever reads that flag (`RoomInfo`, `RoomParser`, `Room`, the renderer, the solver). The glyph table in `data/rooms/AGENTS.md` and the design doc.
- **A new legend kind** (like `token`). A subclass of `EntityKind` in `src/world/kinds/` and a line in `Entities._ensure`: it says its keys, its flag, when it is still in the room, the node it builds, the rect a body touches and what the solver does on reaching it. A kind drawn across many cells also needs the room parser's placement. Then `entity_test`.
- **A new exit rule.** A line in `ExitRules.RULES` and a case in `ExitRules.met` (taking flags, never `GameState`), and `problem` if some rooms cannot use it.
- **A new upgrade.** An entry in `data/upgrades.json` (kind `unlock`, `max`, `min` for a number where lower is better such as the cooldown, or `add`; `"dev_only": true` for a legacy upgrade that dev tools may set but no room may give); if it needs a new stat, a `var` on `Abilities` (its `stats()`, `to_dict` and `from_dict` follow from the `var` lines; a floor goes in `CLAMPS`, an old save name in `LEGACY`); then whatever uses it. Add `dev` metadata (`type`: `bool`, `int`, `float`, `effects`, or `unsupported`; numeric `min`, `max`, `step`, and optional `unit`; unsupported entries require `reason`). Effects list `implemented` and `planned` names. The generated panel needs no new widget for these patterns. A new ability field is a `var` on `Abilities`; coverage checks that every `var` is serialized and has a dev control. Verify setting, removing, retrying and saving/reloading a loadout. Keep future planned effects disabled until their runtime exists.
- **A new power the solver must know about.** A class extending `MoveProvider` in `src/world/solver/` (`key`, `applies`, `prepare`, `next`, and `expand` if it searches), registered in `ReachGraph._init` after the providers it depends on. A stat that changes how a jump moves goes in `Abilities.movement_key`. The new file is added to `SolverCache.SOLVER_FILES` (the fingerprint test fails without it). A string room in `solver_test` shows the place shut without the power and open with it. `ClimbMoves` (Tongue Climb) is the example of one that searches and keeps its answers in the cache (`SolverCache.Entry.climb`, filled by `ReachGraph.warm`).
- **A new resource or command.** Register it through `DevCatalog.RESOURCES` or `DevSession`, keep real gameplay limits consistent, and add reset, retry, loadout and isolation coverage. New room IDs appear in the picker automatically.
- **A change to the save.** Add the field to `GameState.to_dict`/`load_dict` with a default; bump `Save.VERSION` only if old files cannot be read as they are, and add the step to `_migrate`.
- **A change to anything the solver reads.** Nothing needs to re-run the solver. The cache invalidates itself (the fingerprint covers the code); when you do run it, check the validator's output is what you expect, and run `--no-cache` once to be sure.

### Working here

- Work on a branch and open a pull request; do not push to `main`. One pull request is one piece of work, and is called by its number.
- Run `tools/check.sh` before opening one. Then serve its web build and play the affected route on the user's machine. Say in the pull request what was not checked (anything a person has to play).
- Update `docs/design/game-design.md` when behaviour changes, and this file when the layout, a rule above, or a command changes.
- Do not playtest inside a cloud agent environment. A headless or brief launch to confirm it runs is fine.
- Put what nobody has played in `docs/testing-checklist.md`, and take it out once it has been played.

## Controllers

A controller works on Mac and PC (Godot's joypad layer) and in the browser (the Gamepad API; the page sees a pad after its first button press). The defaults are in `project.godot`'s `[input]` section and the player's changes in `user://controls.json` (`autoload/input_bindings.gd`; see the design doc's "Controller input and remapping"). Rules the code keeps: the stick is digital (`Player` uses `signf` on the axis, so the solver's model holds); every new input goes through an InputMap action, never a device check in gameplay code; a binding that could break the game (Esc, function keys, Start, Back) is refused by `Controls.binding_from_event`; the controls file is a preference and never part of the save. Every event built from a binding is for any device (`Controls.ANY_DEVICE`, -1), or a second pad would do nothing; Esc and Start are fixed to Pause; A / B are `ui_accept` / `ui_cancel` and the menus test those before the rebindable play actions, so a rebound key cannot take Enter or Space from a menu. Select / Back opens the dev tools where F2 does (`?dev=1`).
