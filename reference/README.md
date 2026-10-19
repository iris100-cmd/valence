# reference/

What the Godot port is measured against. Everything here is **generated from the frozen prototype** (`prototype/valence.html`, Version 35) — never edited by hand.

```bash
npm run reference        # extract.js (2s), golden.js (~1 min), combat.js (~5 min), machinery.js (40s),
                         # story.js (~6 min), ui.js (1 min), editor.js (5s)
```

| | |
|---|---|
| `manifest.json` | the prototype's sha256, counts, and anything the extractor couldn't find. `game/tests/test_reference.gd` fails if the prototype's hash ever stops matching. |
| `world.json` | constants, solids, hazards, areas, doors, cutters, deposits |
| `scenery.json` | palettes and the decoration the backgrounds are drawn from |
| `tables.json` | characters, classes, moves, statuses, elements, compounds — and `levels`: every level-dependent number at levels 1–20, computed by the game's own functions |
| `story.json` | the 44 beats, every line of dialogue (with the source line it came from), terminal text, NPC talk, and the world at the start of a new game and after the last beat |
| `golden.json` | **measured behaviour**: jump heights, airtime, run speed, stopping, Wick's best double jump, water — per character, in lockstep |
| `runs/` | raw output of the prototype's real-time benches (DPS, XP walk, cutters, classes, balance, fight) |
| `combat-scenarios.json` | 63 fights written as data — become Wick, spawn a dummy, swing, snapshot — played identically by `combat.js` here and `game/tests/test_combat.gd` in the port |
| `combat.json` | what the prototype did in each, with every random roll pinned (see `combat.js` for why) |
| `levels.json` | the area and level at each of the 35 points the story spawns an enemy |
| `sandbox.json` | the world as the SANDBOX profile finds it — nodes, deposits, terminals, cutters, taps, coils, doors, the checkpoint, the enemies and respawn queue, what's explored and read — which the port's `setup_sandbox` builds from |
| `machinery-scenarios.json` | 15 runs through the world's machinery — spikes, cutters, the redox puzzle, deposits, nodes and dying, terminals, the map — played by `machinery.js` here and `game/tests/test_machinery.gd` in the port |
| `machinery.json` | what the prototype did in each, rolls pinned as in `combat.json`, each snapshot with a `world` section |
| `story-scenarios.json` / `story-runs.json` | 20 runs through the story from a NEW GAME with nothing stubbed — the whole playthrough by the prototype's own bot, every beat entered, the lesson holds pushed from both sides, the townsfolk, Kess, pulls, the menus, a save and a load, the end — each snapshot with a `story` section; `game/tests/test_story.gd` |
| `ui-scenarios.json` / `ui-runs.json` | 13 states of the interface (the HUD, talking, the menus, the map, the editor, the title and end cards) and every visible element in each: box, real opacity, own text, colour, font, at 960×540; `game/tests/test_ui.gd`, and `tools/ui-shots.js` for the pictures |
| `editor-scenarios.json` / `editor-runs.json` | 4 runs through the map editor — every brush, the built-in map rubbed out and put back, panning, the grid, COPY THE MAP — each snapshot with an `editor` section; `game/tests/test_editor.gd` |
| `glyphs.json` | the browser's advance and line box for every character outside plain ASCII the interface shows, in every face — Google Fonts serves the faces in subsets, so ◀, a subscript or H⁺'s plus came from a system font with its own width |

**Every sound and every white flash is in the snapshots.** From the moment a scenario starts, `lib/proto.js` replaces the prototype's `blip()` and `noise()` with a log of the exact arguments and the tick, and wraps `flashScreen`; each snapshot carries the `sounds` and `flashes` since the last. The port's sounds are names (`s.sfx("jump")`) that `game/core/sounds.gd` expands into the same calls, so a missing, extra, mistimed or mistuned sound fails a parity test at the tick it happened. (Regenerating the four references with the log added changed nothing else in them, to the byte.)

## How it's read out

`lib/proto.js` opens the game in headless Chromium with two additions, **in memory only**:

- `window.__REF`, injected inside the game's closure so it can read tables the dev harness never exposed. Functions inside tables come out as `{"$fn": name}` — the data records *that* a custom behaviour exists; the behaviour is ported from the source and proved by tests.
- **Lockstep**: the browser's frame loop is never started, and `__REF.tick(n)` runs n frames of exactly 1/60s. The prototype normally steps by real frame time, so its jump height drifts slightly with the screen's refresh rate; lockstep measures it at the fixed 60 ticks the port runs at. Math.random is seeded, so two runs agree.

## Findings from extracting it

- **`reach.js` exited 1 at Version 35** while printing `TRAPS: none` and `PASS`. It counted the tops of the Vent and Flue pockets' back walls (180–200px tall, 40 wide) as surfaces that should be reachable. They're walls. The test now excludes them by name with the reason; the game is unchanged. `npm test` had been stopping there and never running `moves` or `levels`.
- **The design doc's HP numbers are stale.** Wick is 70 (doc: 82), Kohl 178 (doc: 162). The extracted numbers are what the port matches.
- **Wick's double jump tops out at 170.9px**, with the second press on frame 19. The 167 in CLAUDE.md was one timing; sweeping the timing finds the ceiling. He clears the 130px gate either way.
- One line of dialogue is built in code (it depends on who is speaking) — `story.json` keeps its raw source.

## Findings from the benches (`runs/`)

- **The real-time benches drift between runs.** The XP walk read 880 XP over 64 kills here (the handoff says 884); Oxa's level-8 DPS read 7.9 (handoff: 8.1). Treat them as context, not targets — stage 2 replaces them with lockstep benches run against both builds.
- **`balance.js` is stale.** It crashes reading `foeStats`, whose shape changed when area levels arrived in Version 34, and it reads Vesper as 0 DPS because it never aims her mouse-aimed attack. Not part of any suite; `levels.js` and `dps.js` cover the same ground now. Its output is kept as-is.
- **`cutters.js` failed once, then passed 12/12 alone.** The first run overlapped other work on the machine; one of three walks up the top-gallery stair ended back at a stale safe spot. `runs/cutters.txt` is the clean rerun. Related, from reading the code: falling out of the bottom of the world returns you to your last safe spot however far away it is (the spike return refuses past 520px). A scan of the geometry found no bottomless column inside the world, so it can't happen in normal play — but the port should keep the 520px rule for both.
- **The fight bot is a measuring tool, not a good player** — it loses to the Oxidizer at levels 5 and 12. Two things for stage 2: Aqua beat Brine taking **zero** blows (the handoff's "Brine is undertested"), and **Oxa did no damage to Brine at all in 100 seconds** — either the bot can't aim her, or something about oxygen against Brine.

## Findings from measuring combat (`combat.js`)

- **A gameplay write hides in the HUD code.** `syncHud()` copies the active character's health into the party's pool every frame, after drawing. The port does it in the simulation tick.
- **`ensureWorld()` runs once a second** as a safety net, and puts every node and deposit back. In a bench that means a fighter healing on a node mid-fight; `combat.js` switches it off, along with the story's beats (the sandbox sits at beat 41, and a bot dodging onto the Record Floor started a conversation that froze the fight for 32 seconds).
- **Electron drops ignore the ground.** They fall until they reach the road's height (y 454) wherever they were dropped: an Underside kill's electrons jump up to the road; an Ionworks kill's fall through the floor — Brine's 24 included. Verified by script, not just read. Fixed in the port as a deliberate difference (PLAN.md).
- **Brine's outer shell gap** is aimed with the camera counted twice, and the shell's spin is never taken off, so it doesn't face the player. Fixed in the port as a deliberate difference.
- **The summit's east end is a soft-lock** (found by the user playing): the drop lands on the ground east of the Spine, which nothing can climb out of. `reach.js` can't see it — the road is one surface to it even where the shelf stands on it, and it ignores drops over 900px. Fixed in the port with a crag; `game/tests/lib/falls.gd` finds the trap here and not there.
- **`fight.js` didn't wait out a death between fights**, so the next fighter respawned 1,900px from the arena. That was the whole of "Oxa does no damage to Brine". Fixed in the test.

## Findings from measuring the machinery (`machinery.js`)

- **The Underside's two drifters never lived in the Underside.** Every drifter is clamped to the band above the road, so these two were pulled up through it on their first frame and spent the game as level-6 drifters on the cave floor — one in the Oxidizer's arena, one at the cave mouth — and respawned there. It only showed once the scenarios kept the world's enemies in place. Fixed in the port as a deliberate difference.
- **E was both "use" and "next character",** and the swap is read first. With two in the party, Oxa pressing E at a tap became Wick, who put a plus in instead of her taking one. Kept in the parity runs (the runner presses both, as the key did); fixed in the port by making E only "use".
- **The memory is the one place the prototype uses canvas blend modes** (`saturation` to drain the room, `lighter` behind her). The port's canvas stand-in does both now; the shot that compares them read 10/255 off before and 0.64 after.
- Moving `combat.js` onto the shared runner (`lib/scenarios.js`) changed `combat.json` by zero bytes.

## Findings from measuring the story, the interface, the sounds and the editor

- **The record floor could never be finished.** Beat 41 waited for *every* terminal in the world to be read — the four logs it asks for and the seventeen marks scratched into rock everywhere else, one behind spikes in the flooded pocket. The prototype's own playthrough test never noticed: it called `readAll()`. Fixed in the port (it asks for the four).
- **Six lines of dialogue showed `H&#8314;`** — the HTML code for a superscript plus — because the dialogue box set its text as plain text. Fixed in the port.
- **A click on the interface was also a click in the game.** The page's mousedown handler only ignored the editor's panel, so every button press reached the game as an attack: browsing the bond menu's arrows bonded you into whatever was showing, and clicking SANDBOX made Aqua lunge 1.58px on the first tick (the faithful runner replays that click). Fixed in the port: what the interface takes, the game doesn't see.
- **The map editor's camera wouldn't stay panned.** The camera followed the player every frame, editing or not, so two seconds of D moved the view 105px of the 1,400 asked for, and let go, it drifted home. Measured by `editor.js`'s scenarios. Fixed in the port.
- **The map editor drew a camera-height away.** `drawEditor` ran inside the world's `translate(0, -camY)` and subtracted `camY` again: 62px out on the cave floor, and at the sandbox (camY −1320) entirely off the screen — opening the editor there changed 2,271 pixels, the same as a frame of ordinary animation; on the cave floor, 50,744. Fixed in the port.
- **The brush in your hand looked like the rest.** `.ed-brushes button.sel` is outranked by `#edit button` (an id beats any number of classes); the UI dump reads the selected brush's background as the same `#132433` as the others. Fixed in the port.
- **The real-time XP walk's 884 is noise.** In lockstep, every run of the playthrough pays 880 XP over 64 kills and ends with Aqua on level 6.
- **`joinChar()` is never called** — characters join through the gacha's `grantPull` — so its sound and its toast never happen.
- **The title card overflows a 960×540 page**: the atom mark is cut off at the top and NEW FILE wraps. The port reproduces it.
- **Two level-ups on one tick are two white flashes**, and the second of each level-up's two notes comes 120ms later on a `setTimeout` — both only visible once the sounds and flashes were logged per tick.
