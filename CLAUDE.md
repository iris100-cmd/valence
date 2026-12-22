# VALENCE — working notes for Claude

A gacha action game where every playable character is a chemical element. It was proved as **one HTML file**, `prototype/valence.html` (~386KB, ~8,650 lines, no build step), and is now being **ported to Godot 4** in `game/`.

Read `README.md` for the human-facing version. This file is the working agreement.

> **Read `PLAN.md` before doing anything.** The HTML file is **frozen at Version 35** — it is the spec the port is measured against, so don't add features to it. The user directs and playtests; Claude writes all the code.

```
prototype/   the frozen HTML game and its Playwright tests
game/        the Godot 4 project — all new work
reference/   data and golden numbers extracted from the prototype by script
tools/       the headless Godot test wrapper
docs/        read-only mirror of the design docs
```

---

## How to work on this

**Measure, don't eyeball.** This is the single most important thing about this project. Nearly every real bug here was found by a script that searched a parameter space or analysed a data structure — not by one hand-tuned assertion, and never by looking at a screenshot and deciding it seemed fine.

- `prototype/tests/reach.js` BFSes the solids *backwards* to find places you can get into and not out of. That caught two separate traps a human would have had to fall into to notice.
- `prototype/tests/dps.js` found that four characters had no rate limit on their basic attack by measuring all ten and seeing the shape of the table, not by reading the code.
- `prototype/tests/xpwalk.js` decided the area levels. Guesses had the Oxidizer at level 5 and Brine at 11; measurement said 4 and 6.

When you change combat, geometry or balance, **write the script that would catch you being wrong**, and prefer one that sweeps a range over one that asserts a value you picked.

**Benches lie if you let them.** Four traps already paid for in this project:

1. **Range** — a DPS bench that stands the player 90px from the target measures half the cast swinging at air.
2. **Knockback** — an ordinary dummy gets punted out of reach every swing, so melee reads low and mages read high. Bosses barely move when hit, hence the inert boss-sized target in `dps.js`.
3. **Corpses** — `clear()` doesn't empty the enemy array synchronously. Spawn-and-read in one `evaluate` reads the *previous* enemy. Let it settle; read the last entry, not the first.
4. **Arithmetic on the dead** — a backstab or a Kohl hit can simply kill a 3HP dummy, and a dead enemy leaves the list. Naive before/after subtraction reads that as NaN or "no damage". Fix the assertion, not the game.

**A test that only ever passes hasn't been tested.** When you add a check, break the thing once and watch it fail. The Godot runner was proved this way against a wrong value, a script crash, a parse error and a tampered reference hash.

**Control runs beat opinions.** When changing balance, reconstruct the old numbers and run the *same* bot against both. `prototype/tests/fight.js` takes a `BUILD=` env var for exactly this.

**Don't narrate a fix as verified unless a test says so.** The user has reported the same bug three times before, each time because the previous fix was reasoned about rather than measured.

---

## The port

**Faithful means measured.** `reference/` holds data and numbers pulled out of the prototype by script (`npm run reference`). Port tests compare against them. Never retype a table from the HTML — read it from `reference/`. See `reference/README.md`.

**Movement and collision are the prototype's own, ported — not Godot's physics.** Every invariant below was measured on `moveBody` and friends; `CharacterBody2D` would quietly move them all.

**Fixed 60 ticks a second.** `reference/golden.json` was measured in lockstep at exactly 1/60s a frame, so movement should match to the pixel (tolerance 0.5px).

**Godot tests** live in `game/tests/test_*.gd`, extend `res://tests/lib/case.gd`, and report through `check` / `eq` / `near` — never `assert()`. `await frames(n)` runs n ticks. `res://tests/lib/reference.gd` reads `reference/`. A test that makes no checks fails; a test file with no tests fails.

**The simulation is a plain object.** `core/sim/sim.gd` has no nodes, no drawing and no Godot input: `step(dt)` advances one tick, as the prototype's `step()` did. `main.gd` feeds it input and draws it; tests build one and step it thousands of times in a fraction of a second. Keep it that way — it's what makes the parity tests possible.

**The dev harness** is `dev/dev.gd`, wrapping a Sim with `window.__VAL`'s verbs (`warp`, `set_party`, `swap`, `become`, `bond_now`, `geom`, `landmarks` …). `Dev.DT` is the tick: `(1000/60)/1000`, computed exactly as `reference/lib/proto.js` computes the prototype's, so the two agree to the last bit. Add probes there, not in tests.

**Drawing is the prototype's code, through a canvas stand-in.** `render/canvas2d.gd` implements the slice of CanvasRenderingContext2D the prototype uses; `render/paint/*.gd` are line-for-line ports of its draw functions, each starting by unpacking `v.c`, `v.cam`, `v.cam_y`, `v.time` … so the body reads like the original. Same camera rule: world-layer functions subtract `cam` and never `camY`. Keep `seeded()` call order exactly as the original — every tuft and crack depends on it.

**Combat is held to the prototype by scenario.** `reference/combat-scenarios.json` lists fights as data; `reference/combat.js` plays them on the prototype and `game/tests/test_combat.gd` on the port, both stepping 1/60s with every random roll **pinned** (`Sim.const_random` / `constRandom`), so roll order can't matter. Add a scenario before changing combat; `SCENARIO=<name> ONLY=combat npm test` runs one. A mismatch names the first field that differs.

**The world's machinery is held the same way** — `reference/machinery.js` → `game/tests/test_machinery.gd`: spikes, cutters, the redox puzzle, deposits, nodes and dying, terminals, the map. These scenarios set `world: true`, which keeps the machinery in place, and their snapshots carry a `world` section. Both suites play through **one shared runner per side** — `reference/lib/scenarios.js` and `game/tests/lib/scenarios.gd` — so a new op goes in both runners, never in a test file. The runners always stub the prototype's `ensureWorld` and `runBeats`: its once-a-second restock and the story running underneath both interfered with measurement (a node healed a bench mid-fight; a conversation froze a fight for 32 seconds).

**The story, the interface and the editor are held the same way.** `reference/story.js` → `test_story.gd` starts from a NEW GAME with nothing stubbed (`story: true`; snapshots carry a `story` section); `reference/editor.js` → `test_editor.gd` from the SANDBOX button (`editor: true`). In lockstep the prototype's `setTimeout` runs on the game clock (`proto.js`'s CLOCK; the port's `Sim.later`), so a delayed toast or sound lands on the same tick. The story's beats are `enter_N` / `check_N` in `core/sim/story.gd`; a dialogue `after` callback takes the Sim as a parameter, never captures it. The faithful runners replay what the prototype's page did that the game didn't ask for — the SANDBOX click also swinging, the pointer left over the button.

**Every sound and flash is compared, tick by tick.** The sim never plays anything: `s.sfx("name")` says what happened, `core/sounds.gd` turns a name into the prototype's exact `blip()` / `noise()` calls, and every parity snapshot carries the `sounds` and `flashes` since the last, logged on the prototype's side by `proto.js`. A new sound is a new table entry, and `test_sounds.gd` fails on a name the table hasn't got or an entry nothing uses. `audio/synth.gd` renders the calls as Web Audio did (measured off the samples in `test_sounds.gd`); `audio/sfx.gd` plays them.

**The interface is the prototype's HTML and CSS, laid out by hand** (`ui/`: `screen.gd` paints `hud_view`, `menus_view`, `cards_view`, `editor_view` through the canvas stand-in, with `css.gd` for line boxes, text, borders and shadows). Every element is recorded under the prototype's DOM key (`#id`, or parent `>` first class `[n]`), and `test_ui.gd` holds its box, opacity, text, colour and font to what the prototype's browser reported (`reference/ui.js`, 13 states, 1px). A new element is a new key in both. Parts that rarely change are drawn once and kept (`Screen.block(key, sig, fn)`): **everything the part shows goes in `sig`**, or it goes stale — `test_kept_drawing_never_goes_stale` exists because that happened. A click the interface takes never reaches the game (`main.gd` `_ui_click_frame`).

**Gameplay randomness and paint randomness are separate in the port** — `s.rand()/rndg()/pick()` for anything that decides something, `s.rnd()/fxr()` for particles — so adding a particle can't change a fight. The prototype used one Math.random for both.

**Entities are Dictionaries with the prototype's keys** (`e.hp`, `e.st`, `b.vx`). A key the prototype might read before setting is read with `.get(key, default)`, the default matching JavaScript's `undefined` at that spot. A JS `Set` of entities is an Array checked by identity (`Combat.set_has`) — Dictionaries compare by content. Never let a callback stored on an entity capture the Sim: hand it in when calling (a zone holding a lambda holding the Sim leaked).

**Deliberate differences from the prototype live behind `Sim.faithful`.** A bug fixed on purpose checks `if not s.faithful:` (or the faithful branch reproduces the prototype exactly), is listed in PLAN.md's "Deliberate differences", and gets a test in `test_amendments.gd` showing the bug in faithful mode and its absence otherwise. Parity tests build `Dev.new(null, true)`; the screenshot comparison runs faithful. Never fix a prototype bug silently — the parity tests would stop meaning anything.

**Two trap searches.** `tests/lib/reach.gd` is the prototype's reach.js, kept exact for parity. `tests/lib/falls.gd` is stricter (floors split where something stands on them; falls land on the first thing below, at any height) — run it on any geometry change.

**Scratch Godot scripts: always pass `--quit-after`.** A script that fails to compile leaves Godot idling forever; two runs hung for minutes that way.

**Wider screens see more world to the sides**, at the same 540 height, up to 20:9 (1200 wide) — `main.gd` `view_size_for`. Draw with `v.W` / `v.H`, never 960 / 540, except where the prototype itself wrote 540.

**Blend modes are child canvas items.** Setting `c.global_composite_operation` moves drawing onto a fresh child item that blends that way (`lighter` adds; `saturation` reads the screen), and setting it back moves on to *another*, so order holds. Only the memory uses them. `begin_frame()` empties the children; `Frame.paint` calls it.

**Looks are measured too.** `npm run shots` poses both games identically at 28 scenes (15 places, the open map, the memory twice, Kess, the townsfolk, a lesson hold, two moments of a pull, three fights, the editor twice) and compares the frames (limits: mean ≤ 1.2/255, ≤ 0.4% of pixels off). It then photographs the port twice more at each — the ground kept and drawn fresh, with the camera off the pixel grid (must match to the pixel), and atom highlights by the shader and on the CPU (within 28/255) — because the prototype comparison is too coarse to see either go wrong. `npm run ui-shots` does the same for the interface in reference/ui.js's 20 moments (limits 2.5/255, 2%). Images land in `build/shots/` and `build/ui/` — look at the `.compare.png` files, but trust the numbers.

**Speed is measured, on the phone.** `godot --path game -- --bench` prints per-layer drawing cost; `godot --path game -- --frame-bench` plays the heavy scenes in the real loop and times every frame (`game/dev/bench.gd`); `npm run bench:phone` does that on the phone adb can see, as a separate app, and pulls the report into `build/bench/`. Look at frames that missed 60 and the p95 of the code's cost, not the mean: the interface's spikes hid under a mean of 0.4ms.

**Draw what doesn't change once, and keep it.** The ground is drawn once into a canvas item of its own and only moved with the camera after (`View.kept`, `Canvas2D.keep`); the interface's parts are kept while their signature holds (`Screen.block`, which can also fade, slide or scale a kept part as a whole). Anything that moves — sways with the clock, shakes, fades by being drawn again — stays out of a kept drawing and is drawn live, in its place in the order. `test_nothing_kept_moves` and `test_kept_drawing_never_goes_stale` catch the two ways this goes wrong. Text and pixel-exact lines can't be moved off the grid they were drawn on, so `keep` refuses them.

**There are two looks.** `View.look` is `"prototype"` — the prototype's own, which every parity test, `npm run shots` and `test_ui` measure, and the default — or `"painted"`, the art direction from the user's Pinterest board (`render/look.gd`; `L` flips it in play). Painted-only drawing checks `v.look == "painted"`, and the prototype's branch must stay exactly the port it was. The painted look recolours through `Canvas2D.recolour` and keeps its own kept ground (keys start with the look). `test_the_painted_look_draws_everywhere` draws all ten as people everywhere. `render/paint/scenery.gd` holds the painted look's own scenery (rounded ground, stalactites, tree kinds, Firstlight's huts, the foreground). A pixel-art filter (`main.gd` `PIXEL_SHADER`, a CanvasLayer at 5, under the interface's 10) is off by default; `U` toggles it. `T` in play opens the dev teleport list (`ui/hud.gd`). `godot --path game -s res://dev/cast.gd --quit-after 600` draws the cast sheet to `build/cast.png`.

**Fills go out together.** The canvas stand-in batches plain fills into one triangle array until something else is drawn, so a frame must end with `c.flush()` (Frame.paint and Screen.paint do), and anything that talks to the RenderingServer directly must get its item from `c.out()`, never `c._rid` — or it lands before fills drawn ahead of it.

**The canvas stand-in covers pixels the way the browser does where it shows**: rectangle outlines and straight horizontal or vertical lines are drawn as exact pixel coverage (a 1px line on a whole coordinate is two half-bright pixels), not as Godot polylines. `c.trace = []` makes it record the device-space bounds and colour of every fill and stroke, for a test that needs to know where something landed (it also turns keeping off, so everything is drawn into the frame).

---

## The prototype's architecture

Everything is in `prototype/valence.html`, in this order: styles → DOM → constants → world geometry → characters/moves → systems → beats (the story script) → the frame loop → the dev harness.

**The dev harness** is `window.__VAL`, at the bottom of the file. It is the seam every test drives the game through: `warp`, `skipTo`, `setLvl`, `god`, `clear`, `spawnAt`, `bossDummy`, `levelAt`, `cutterFreeze`, `calmCamera`, plus a long list of getters. **Add a probe there** rather than reaching into game internals from a test. (`reference/lib/proto.js` is the one exception: it reads the closure, in memory only, to extract data.)

**The story** is a `beats[]` array of `{enter(), check(dt)}` driven by `runBeats(dt)`. `skipTo(n)` fast-forwards the way a save load does. Anything an *earlier* beat spawned is restored by `ensureWorld()`.

**The camera.** Rendering applies `ctx.translate(sxo, syo)` then `ctx.translate(0, -camY)`. **Anything drawn inside that transform must not subtract `camY` again.** This has caused a real bug — 37 invisible laser cutters.

**Saves** live in `localStorage` under `valence.saves.v1`, keyed by profile name. `loadGame` sanitises unknown stock keys and force-opens the shutters for the `SANDBOX` profile, because an old save was stranding the player.

---

## Invariants — check these before changing geometry or numbers

| | |
|---|---|
| Aqua's jump | 102px |
| Wick's double jump | 167px (170.9 at the best timing — `reference/golden.json`) |
| Kohl's jump | 80px |
| **Every new rise in the world** | **70px** |
| A deliberate cast-gate | 130px (Wick only) |
| A spike / laser bite | 50% of max health, always |

Anything over 84px is a gate, not scenery, and should be gated on the *cast* — a jump only Wick clears, a wall only water climbs, a door only a taker or giver can charge. Never on twitch.

**Area levels.** Enemies are born at the level of the ground they stand on and keep it; the world does not scale to the party. The level lives on the `AREAS` table — the same one that names places on screen. `prototype/tests/levels.js` proves a spot gives the same enemy at party level 1 and 20.

**A custom `light()` must cost a swing.** Returning `true` sets `player.atk = 0`, which is also the only thing stopping you swinging again. Four characters were click-speed-limited because of this. `player.lcd` defaults to the character's own `light.dur` now — don't undo that.

**Persistent NPCs** go through `addNpc` (idempotent by id) *and* get a line in `ensureWorld()`, or they vanish from any save made after their beat. This produced three separate "the NPCs are missing" reports.

**Lesson holds**: never put a hold's back edge east of somebody who still has something to say. Two bug reports came out of one number.

**The frame loop schedules the next frame before running it**, so one bad frame can't freeze the game. Keep that property in the port: one entity's error must not stop the game.

---

## Testing

```bash
npm install && npx playwright install chromium     # once; Godot 4.7: brew install --cask godot
npm test                  # the Godot tests, headless (~4 min; the story and the playthrough are most of it)
ONLY=<text> npm test      # just the tests whose file::name contains <text>
npm run game              # play the port; npm run edit opens the Godot editor
npm run shots             # does it look like the prototype? (opens a Godot window briefly)
npm run bench:phone       # how fast is it on the phone plugged in? (USB debugging on)
npm run ui-shots          # does the interface? (the same, for the HUD, menus and cards)
WIDE=1 npm run shots      # does the drawing cover a phone-width view?
npm run data              # copy reference/ tables into game/data/
npm run test:proto        # the prototype: town + reach + moves + levels (~3 min)
node prototype/tests/<name>.js
npm run reference         # re-extract reference/ — only if the prototype changes, which it shouldn't
godot --headless --path game --export-debug "Android" ../build/export/valence-debug.apk   # a phone build
```

Android: the SDK is in `~/Library/Android/sdk` (adb is in its `platform-tools/`), Java 17 is Homebrew's `openjdk@17` (keg-only — set `JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home` for the SDK's own tools). An emulated Pixel 7 is the AVD `valence`: `emulator -avd valence -no-window -gpu swiftshader_indirect`, then `adb install -r` and `adb shell am start -n com.iris100.valence/com.godot.game.GodotAppLauncher`. It proves a build runs; its frame rate proves nothing. Godot's Android export stops adb when it exits (the editor setting `export/android/shutdown_adb_on_exit`); `tools/phone-bench.js` starts it again.

`npm test` runs `tools/godot-test.js`, which also fails the run on any script error or engine `ERROR:` in Godot's log — Godot prints those and carries on, so its exit code alone can't be trusted. Run `godot --headless --path game --import` once after adding assets (fonts etc.).

Prototype: `town.js` must print `REACHED END`; `reach.js` must print `TRAPS: none` and `PASS the puzzle cannot be walked around` and exit 0; `moves.js` is 17 assertions and all must pass.

Prototype runs are slow (a full playthrough is ~2 minutes). Launch long ones in the background and poll, rather than blocking.

---

## Publishing

The prototype's playable build is an **artifact on claude.ai** — **Version 35** at
`https://claude.ai/artifact/8PJoaS8hzwqL8sTXuSQ7Gh`. It's frozen; there should be no Version 36.

Publishing happens from the Claude desktop/web surface, not from Claude Code. Say so rather than claiming a build was published.

**The HTML file must not contain `<!doctype>`, `<html>`, `<head>` or `<body>`** — the artifact tool wraps it. It starts at `<title>`.

---

## Design docs

`docs/` holds a mirror of the nine design docs. **The claude.ai project "game" is canonical for prose**; treat `docs/` as a read-only snapshot and re-sync rather than editing both. Start with `docs/valence-design.md` (the bible) and `docs/valence-world.md` (geography and what's planned). Where a doc and `reference/` disagree on a number, `reference/` is what the game actually does.

`docs/handoff.md` is the state of play at Version 35: what's done, what's owed, what's undecided. `PLAN.md` is the state of the port.

---

## Tone

The user is building this for love, iterates fast, and reports bugs in short informal messages — often several at once, sometimes with typos. Take every one seriously; several "small" reports turned out to be real soft-locks. They direct rather than code: explain outcomes in terms of the game, not the implementation.

Comments explain *why*, in plain prose, including what went wrong before — in `valence.html` and now in the GDScript. Keep writing them that way; they are most of this project's memory.
