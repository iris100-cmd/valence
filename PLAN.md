# The Godot port

*Written 2026-10-11. The HTML game is frozen at artifact Version 35; everything new happens in Godot.*

The HTML file proved the game. This is the plan for rebuilding it on a real engine without losing what was proved, and without building anything that can't later run on a phone.

---

## What's decided

| | |
|---|---|
| **Platforms** | PC (Steam) and mobile (iOS + Android) |
| **Business** | Free-to-play, real money can buy pulls |
| **Engine** | Godot 4 (4.7.x), scripts in GDScript |
| **Art** | A painted look from the Pinterest board, built beside the prototype's (see "The painted look") — the prototype's stays the measured reference until milestone 1 is signed off |
| **Team** | You direct, design and playtest; Claude writes the code |
| **First milestone** | A faithful port of Version 35, built mobile-ready |
| **The HTML game** | Frozen at Version 35. It is the spec, and stays playable at the artifact link |
| **Test phones** | One iPhone, one Android |

**Why Godot.** Free with no revenue share; strong at 2D; exports to PC, iOS and Android. Its project files are plain text, so Claude can edit them and git can diff them, and it runs headless from the command line — so the way this project finds bugs (scripts that measure, not eyeballs) carries straight over.

**The known risk.** Godot is the most-used indie engine now (47% of GMTK Jam 2026, and Slay the Spire 2 sold 3M copies in a week on it), but it is young on *mobile free-to-play*. The official store-payment plugins only came under the Godot Foundation's care in April 2026, and there is no well-known gacha shipped on Godot yet. Mitigation: the free-to-play machinery mostly lives on a server, which is engine-independent, and it isn't built until milestone 4.

---

## What "faithful" means

Not "looks about the same". **Numbers are pulled out of the HTML build by script and the Godot build has to reproduce them.** If a number can't be measured, it isn't part of the definition of done.

| Reference | Value at Version 35 | Measured by |
|---|---|---|
| Movement | jump, tap-jump, airtime, run, stop — all ten characters and water; Aqua 101.97px, Kohl 80.18, Wick double 170.92 | `reference/golden.js`, in lockstep |
| Damage per second | every character, every level, vs the inert boss-sized target | `prototype/tests/dps.js` → a lockstep bench in stage 2 |
| XP over a playthrough | 884 XP, 64 kills, ends on level 6 | `prototype/tests/xpwalk.js` |
| Area levels | every spawn point; Oxidizer Lv4, Brine Lv6; same at party level 1 and 20 | `prototype/tests/levels.js` |
| Geometry | no traps; the redox puzzle can't be walked around | `prototype/tests/reach.js` |
| Moves | 17 assertions, all twenty named moves | `prototype/tests/moves.js` |
| Classes | five classes, five different verbs | `prototype/tests/classes.js` |
| The High Road | crossable if you read the beams, costly if you don't; ~12% duty | `prototype/tests/cutters.js` |
| Story | all 44 beats, start to finish, no soft-lock | `prototype/tests/town.js` |
| Bites | spike / laser = 50% of max health | `prototype/tests/cutters.js` |

These get written to `reference/golden.json` once, from the frozen build, with a tolerance on each. The Godot tests compare against that file.

---

## How the pieces carry over

**Movement and collision: port the hand-written version, don't swap in Godot's.** The HTML game has its own box-collision and gravity (`moveBody`, `SPD 288 / GRAV 2100 / JUMP −672`). Every jump height and gate in the invariants table was measured on *that* code. Godot's built-in character physics would feel different and silently move all of them. It runs at a **fixed 60 ticks a second** — which also fixes a quiet flaw in the HTML version, where jump height drifts slightly with the screen's refresh rate because each step uses the real frame time.

**World data comes out by script, not by retyping.** The solids, hazards, `AREAS`, characters, moves, compounds, elements, rarity table and every line of dialogue are extracted from the running HTML build into data files in `reference/`. Retyping ~250 solids by hand is how a 70px rise becomes 75.

**Drawing.** The game is already drawn in code, and Godot draws the same way (polygons, arcs, lines, gradients), so the look ports almost one-to-one. The exceptions are the 7 glow effects and 3 blend modes, which need Godot equivalents. Scenery that doesn't move is drawn once and cached — that matters on a phone.

**Menus and HUD.** Everything that's HTML today — HUD, party, summon, bond, dialogue, boss bar, map, title and profiles, toasts — becomes Godot UI, laid out for touch from the start (see below).

**Sound.** The game synthesises its sounds live. Rather than port the synth, each sound is rendered to a WAV from the HTML build itself, so Godot plays the identical sound.

**Fonts.** Chakra Petch, IBM Plex Sans and IBM Plex Mono are open-licence; they get bundled.

**Story.** `beats[]` stays a list of *enter / check*, ported one beat at a time in order, with the same `skipTo` and `ensureWorld` behaviour. The rule stands: a persistent NPC goes through `addNpc` *and* gets a line in `ensureWorld`.

**Saves.** A file on the device instead of browser storage; same contents as today, plus a version number. Browser saves don't carry over — it's a prototype. The format is shaped so a server can hold it later.

**Pulls go through one door.** Every pull roll and every H⁺ spent goes through a single `PullService`. Today it rolls locally; in milestone 4 the same door talks to a server. That is the whole of the free-to-play preparation in milestone 1.

**The level editor comes too.** The backtick editor and its "copy the map, paste it to Claude" flow is how you sketch levels, so it gets ported. In a dev build it can save straight to the level file.

**The dev harness.** `window.__VAL` becomes a `Dev` autoload with the same verbs — `warp`, `skipTo`, `setLvl`, `god`, `clear`, `spawnAt`, `bossDummy`, `levelAt`, `cutterFreeze`, `calmCamera` and the getters — and the tests drive the game through it, headless, from the command line.

---

## Mobile-ready, built in now and switched on later

- **Every control is a named action** — move, jump, light, heavy, swap 1–4, swap next, party, summon, bond, talk, map — never a raw key. Touch controls later are just another way to press the same actions. So is a controller, which Steam players expect anyway; controller bindings come almost free.
- **Vesper is the one aimed attack.** Her basic attack aims at the mouse — the only one in the game. Aim goes through its own input: mouse on PC, right stick on a controller, and on a phone it's a milestone 2 decision (auto-aim, or drag to aim).
- **The heavy** is right-click (or ctrl+click on a trackpad) today; it becomes the *heavy* action.
- **Screen shapes.** Designed at 960×540 (16:9). Phones are wider (about 19.5:9) and have notches. A wider screen sees more world to the sides, up to 20:9 (decided at stage 1). The HUD anchors to the safe area.
- **Menus**: nothing that only works on hover, tap targets sized for a thumb, text readable on a six-inch screen.
- **Performance** is measured on both phones at the end of milestone 1, in the heaviest places: the High Road (37 cutters), the Brine fight, Firstlight.

---

## Milestone 1 — the faithful port

Each stage ends with its tests passing and something you can play and judge. A stage isn't done because it was reasoned about; it's done because a test says so.

### Stage 0 — setup ✅ *done 2026-10-11*

- Install Godot 4.7; create the project.
- Repo layout: `prototype/` (the frozen HTML game and its Playwright tests), `game/` (the Godot project), `reference/` (data and golden numbers extracted from the prototype).
- Write the extraction scripts; fill `reference/`.
- A headless test runner that runs one trivial test.
- **You check:** nothing to play yet.

What it turned out to involve:

- **Lockstep measurement.** The extractor can stop the prototype's own frame loop and step it at exactly 1/60s, so movement reference numbers are measured at the rate the port runs at — exact to the pixel instead of "about 102". Aqua 101.97px, Kohl 80.18, Wick's best double jump 170.92 (second press on frame 19).
- **The Godot tests run at fixed 60fps as fast as the machine allows**, so a minute of play tests in about a second. The runner was proved to fail on a wrong value, a script crash, a parse error and a tampered reference hash.
- **`reach.js` had been exiting 1 since before the move** — it counted two pocket back-walls' tops as ledges. Fixed in the test, not the game; `npm test` used to stop there and skip `moves` and `levels`.
- **The design doc's HP numbers are stale** (Wick 70 not 82, Kohl 178 not 162). The extracted numbers win.
- **The prototype's DPS and XP benches are real-time and noisy** (Oxa at level 8 read 7.9 this run, 8.1 in the handoff; the XP walk 880, handoff 884). Stage 2 gets lockstep benches run against *both* builds, rather than comparing against a noisy number.
- **For stage 2:** in the fight bench, Oxa did no damage at all to Brine in 100 seconds, and Aqua beat Brine without taking a hit. Find out which is the bot and which is the game before porting Brine.
- **For stage 3:** falling out of the bottom of the world returns you to your last safe spot however far away it is, unlike the spike return, which refuses past 520px. It can't happen in the current map (no bottomless columns), but the port keeps the 520px rule for both.
- Everything else is in `reference/README.md`.

### Stage 1 — moving through the world ✅ *done 2026-10-11 — you played it: "pretty similar"*

- Solids, one-ways, gratings, polarity climbing, crumbling ledges, breakable walls, camera, area names.
- All ten characters' movement — jump, Wick's double jump, Lume's glide — and swapping.
- **Tests:** jump, tap-jump, airtime, run and stop numbers for all ten and for water match `reference/golden.json`; `reach` BFS finds no traps and the puzzle can't be walked around.
- **You check:** run the whole map with every character. Does it feel like the HTML game?

What it turned out to involve:

- **Movement matches to the pixel.** 91 checks across all ten characters and water — jump, tapped jump, airtime, top speed, frames to top speed, distance, stopping — plus Wick's best double jump on the same frame. Breaking the short-hop by 3% fails them.
- **The reference clock had to be made exact.** Wick's landing sits on a knife-edge — at frame 39 his feet are at *exactly* y 460 — and the prototype's stepping clock carried rounding noise that tipped it a frame early. Both sides now step by the identical number, computed the identical way; the reference says 40 frames, and so does the port.
- **The world is the same rectangles.** All 132 solids in play at beat 41, in the same order; the trap search gives exactly the prototype's verdict, and still finds a trap planted on purpose.
- **Drawing is the prototype's own code, through a canvas stand-in** (`render/canvas2d.gd`), ported line by line in five modules. Two of them were ported by parallel helpers.
- **It looks the same, measured:** `npm run shots` photographs both games at 15 places and compares them pixel by pixel. Every place is under 1 of 255 average difference and 0.21% of pixels — what's left is edge smoothing, which the canvas does and the stand-in doesn't. It caught one real fault: electron glows painted far too bright (the Sink was at 0.96%), fixed by modelling the canvas's blur properly.
- **Drawing is too slow for a phone.** It started at 50ms a frame; windowing the world-wide ground bands and flatness-based curve tessellation brought it to 11.6ms at worst on this Mac (`godot --path game -- --bench`). Fine for 60fps here, not on a phone 3–5× slower. The fix is known — draw what doesn't move once and keep it — and belongs in stage 5, when there's a phone to measure on. *(Done in stage 5 — see there.)*
- **The real keys are tested**, end to end: key events go in through Godot's input, and the player has to walk, jump, swap, bond and teleport.

- **Decided: a wider screen sees more world to the sides.** Same height always (every vertical number in the game was written for 540); a screen wider than 16:9 widens the view up to 20:9 — 1200 wide, the widest common phone — and bars past that. Squarer screens (a 16:10 Mac, an iPad) keep the exact 960×540 with thin bars. `WIDE=1 npm run shots` checks the drawing covers the whole view at phone widths; breaking it leaves ~70,000 pixels bare and fails.

Stage 1 dev keys, until the story and menus arrive: `[` `]` change who's in the party · `B` become water (and back) · `T` / `shift+T` jump to the next / previous named place · `H` hide the key list.

### Stage 2 — fighting ✅ *done 2026-10-11 — you played it: "it felt similar"*

- Light and heavy, the five classes, the twenty named moves, the four statuses, bolts, beams, zones and waves.
- Radicals, drifters, the Oxidizer, Brine. XP, levels, area levels, respawns, drops, hitstop and shake.
- **Tests:** moves (17), classes, DPS against the reference table, the fight bot against both bosses, levels.
- **You check:** fight both bosses with each character.

What it turned out to involve:

- **Combat matches the prototype exactly, in 63 scenarios** (`reference/combat.js` → `game/tests/test_combat.gd`, 127 checks): every character's light and heavy, the damage bench for all ten at levels 1, 8 and 20, enemy movement, XP, contact damage and the party stepping in, and eight boss fights against a dodging bot — same result, same tick. Weakening Oxa's bonus by a quarter fails three of them.
- **How two programs can be held to the same fight:** combat is full of chance, and two games only roll the same numbers if they draw them in the same order — they don't. So for these runs every roll is pinned to one value on both sides; then order can't matter. Different pins make each boss pick each of its moves. What a pin can't reach (Wick's 30% confuse) is tested by rate.
- **The prototype's own tests pass on the port:** all 17 move assertions, the class checks, the level checks — and every one of the 35 spawn points in the game is born at the prototype's level.
- **The combat drawing matches,** measured: three fight scenes photographed in both games, all under 0.1% of pixels different.
- **The Brine puzzles from stage 0 were both the bench, not the game.** Oxa "doing no damage" happened only when the previous fight ended in a death the bot didn't wait out — she was respawned 1,900px away. Alone, she beats Brine in 25s. Brine landing no hits on a dodging bot is her design: her fight takes electrons, not health. `fight.js` now waits out a death.
- **Things the parity tests dug out of the prototype:**
  - a gameplay line hiding in the HUD code — the active character's health was copied into the party's pool by the display, every frame. It's in the simulation now;
  - a once-a-second safety net that puts every node and deposit back, which had a bench healing on a node mid-fight;
  - the story still running under the sandbox: a bot that dodged onto the Record Floor walked into a conversation that froze the fight for 32 seconds.
- **Two prototype bugs found while measuring, and a soft-lock you found playing — all three fixed.** See "Deliberate differences" below.
- Drawing now costs up to 14.7ms a frame on this Mac with enemies on screen; the simulation 0.8ms.

Stage 2 dev keys: `R` a radical, `F` a drifter, `O` fight the Oxidizer, `I` fight Brine, `C` clear, `=` / `-` the party's level, `V` invincible. The bottom-left panel is an interim HUD; the prototype's real one is stage 4.

### Stage 3 — the world's machinery ✅ *built 2026-10-11 — waiting for you to play it*

- Spikes, the cutters and their warnings, the redox puzzle (taps, coils, doors, charge), deposits.
- Stable nodes and checkpoints, terminals and logs, the map and exploration, the memory sequence.
- **Tests:** cutters, reach with doors in play, checkpoints and respawn.
- **You check:** cross the High Road, solve the three shutters, read a terminal, open the map, die and come back at a node.

What it turned out to involve:

- **The machinery matches the prototype exactly, in 15 scenarios** (`reference/machinery.js` → `game/tests/test_machinery.gd`, 31 checks): spikes biting and putting you back, the Underside's quarter-bite, standing in a cutter for six seconds, a bot that reads the beams and one that walks blind, every shutter solved in order, Lume refusing, the charge slipping away after fifteen seconds, a deposit cracked and collected, dying and coming back at the last node, a terminal read through, the map filling in. Each snapshot compares the player, the fight *and* the world — carry, coils, doors, nodes, deposits, what's been read, what's been surveyed, who's talking.
- **One scenario runner per side, shared.** Combat and machinery now play their lists through the same runner (`reference/lib/scenarios.js`, `game/tests/lib/scenarios.gd`). Moving combat onto it changed its reference output by zero bytes.
- **The prototype's own cutter tests pass on the port** (`test_cutters.gd`, 8): the beams cycle on their own clocks and are never all live at once, a beam bites exactly a spike's half, a careful walker crosses with health to spare, barging through hurts, the top gallery's stair is walkable three times running, its three plates read.
- **The puzzle still can't be walked around** with the doors in play, and both trap searches still find nothing in our world.
- **It looks the same, measured:** the shots now keep the nodes, deposits, cutters and terminals on both sides, and add the open map and two moments of the memory — 21 scenes, all under 1 of 255 and 0.21% of pixels.
- **The memory needed blend modes.** The prototype drains the room's colour with the canvas's `saturation` blend and lights the space behind her with `lighter`; the stand-in had neither, and the memory read 10 of 255 off. The canvas stand-in now does both (a child canvas item per blend change; `saturation` reads the screen). 0.64 now. Taking out `lighter` fails the shot at 3.4.
- **Two more prototype bugs, fixed on purpose** — see "Deliberate differences" below.
- **Drawing is now 16.6ms a frame at worst** on this Mac (the Open Road, with its enemies, deposits and breakables), up from 14.7 — right at the edge of 60fps here, on a laptop. Stage 5's cache is no longer optional.

Stage 3 keys: `E` use a tap, a coil or a terminal · `N` the map · `Y` play the memory (dev; the story triggers it in stage 4). Talking is the interim box at the bottom; `Space`, `Enter` or an attack moves it on. On a controller: D-pad up is use, Back is the map — and a test now sweeps every action the game reads for a controller button, ready for stage 5.

### Stage 4 — everything around the fighting ✅ *built 2026-10-18 — waiting for you to play it*

- HUD; the gacha (rates, the pull animation, forced pulls, named-vs-loose); summon, bond and party screens; the seven compounds; both currencies.
- Dialogue, toasts, prompts, lesson holds, all 44 beats, the NPCs, saves and profiles, the sandbox, title and ending, sounds, fonts, the level editor.
- **Tests:** full playthrough reaches the end; XP walk matches 884 / 64 / level 6; save → reload keeps the town; trying to run out of every lesson fails; the sandbox opens.
- **You check:** a full playthrough on PC.

What it turned out to involve:

- **The story matches the prototype tick for tick, in 20 scenarios from a new game** (`reference/story.js` → `game/tests/test_story.gd`): the whole playthrough by the prototype's own bot (lockstep `town.js`), every one of the 44 beats entered as a save load enters it, the lesson holds pushed from both sides, the townsfolk and Fen's map, Kess, pulls under five pinned rolls, the bond and party menus clicked through, a file saved and loaded, the end. Every line of dialogue in the port is held to the prototype's text, in order.
- **The XP walk:** in lockstep the playthrough pays **880 XP over 64 kills and ends on level 6** — every run. The 884 above was the real-time bench's noise (see stage 0's note); the test states 880.
- **The interface is laid out from the prototype's CSS by hand and measured**, not eyeballed: `reference/ui.js` read every visible element's box, opacity, text, colour and font out of the browser in 13 states, and `game/tests/test_ui.gd` holds the port's to within a pixel — HUD, dialogue, prompts, toasts, boss bar, the three menus, the map, the editor, the title and end cards. `npm run ui-shots` compares the pictures (20 moments, all within 2.5 of 255 and 2% of pixels). Text needed the browser's own numbers: line boxes from the fonts' hhea tables, widths measured at 1000px, the glyphs Google Fonts' subsets didn't have taken from the system font the browser used (`reference/glyphs.json`), LayoutUnit rounding for baselines.
- **The interface is drawn once and kept** while nothing it shows changes (`Screen.block`): 0.05–0.6ms a frame, where drawing it fresh cost up to 14ms. A test runs one interface through a long sequence of states and checks that kept drawing is never stale.
- **Every sound is the prototype's, at the tick the prototype made it.** The prototype's synth calls are logged per tick in every reference run (4,500 of them across combat, machinery and the story) and the port's named sounds expand through `game/core/sounds.gd` into the same calls; the parity tests compare them. The white flash is logged the same way — which found the port missing it on level-ups, the flare and nodes. The synth renders Web Audio's oscillators and envelopes into buffers (`game/audio/synth.gd`), band-limited like the browser's; `test_sounds.gd` measures pitch, envelope, filter and aliasing off the samples.
- **The map editor** (F2 or `) is the prototype's: brushes, the eraser and its ghosts, the grid, COPY THE MAP, a map that persists apart from the save files. Four scenarios hold it to the prototype (`reference/editor.js` → `test_editor.gd`), the camera's behaviour included, and its panel and its drawing pass both screenshot comparisons.
- **Six more prototype bugs, fixed on purpose** — the record floor, H⁺, clicks on the interface, and three in the editor. See "Deliberate differences" below.
- **Drawing is 16.9ms a frame at worst** on this Mac (the Open Road), about where stage 3 left it; the simulation is 1.1ms.

Playing it: the title card is the prototype's — type a name and NEW FILE (or ENTER), SANDBOX for everything unlocked, or click a saved file. `E` talks, uses and reads; `B` bond, `P` party, `G` summon, `N` map once you have it, `M` mute, `ESC` closes a menu, `F2` or `` ` `` the map editor. On a controller: `B` bond, left shoulder party, Start summon. `H` lists the dev keys, which are still there.

### Stage 5 — phones

- Install Xcode and the Android SDK (neither is on this Mac yet).
- Export to both phones. There are no touch controls yet, so drive it with a Bluetooth controller or the playthrough bot.
- Measure frame rate in the heaviest scenes; choose the renderer (Godot's *Compatibility* renderer reaches the most Android phones; *Mobile* is newer) on the numbers.

Progress:

- **Android is set up and proved** (2026-10-18): Java 17 and the Android SDK Godot 4.7 asks for (platform-tools, build-tools 35.0.1 and 36.0.0, platform 35, NDK r28b, CMake 3.10.2) are installed under `~/Library/Android/sdk`, with Godot's 4.7.2 export templates (checksum checked against the release's). `game/export_presets.cfg` has an Android preset — arm64, immersive, the data files included, package `com.iris100.valence`. The debug APK builds, signs and verifies, and on an emulated Pixel 7 (Android 16, software GL) it opens on the title card and SANDBOX starts the game at 20:9, no errors in the log. Emulator frame rates mean nothing; the real numbers come from the phones.
- **iOS is waiting on Xcode**, which needs your Apple ID to install.
- **Drawing, made cheap enough to take to a phone** (2026-12-21). The worst place on this Mac went from 21.2ms of drawing a frame to 8.1 (`--bench`); Firstlight and the Open Road from 21.2 to 6.2 and 6.6. Found by measuring, in this order:
  - **Every fill was its own draw call.** The canvas stand-in handed each fill to the renderer as a triangle array of its own — a vertex buffer and a draw call each, 700 to 850 a frame at the heavy places — which is why drawing with a real window cost twice what it costs headless. Fills that follow one another now go as one array; nothing on screen changes. (21.2 → 10.4ms with the next one.)
  - **An atom's highlight was worked out on the CPU.** A radial gradient between two circles that don't share a centre has no texture equivalent, so it was cut into 4px triangles and every corner coloured by the canvas spec's formula: 2.6ms of the player's 3, and the same in every townsperson and enemy. A shader does it per pixel now. The prototype comparison couldn't vouch for it — painted solid red, the town still passed — so `npm run shots` also holds it to the CPU way at every place: at most 21 of 255 apart (the CPU way's blending), and a wrong radius fails by 167.
  - **The ground is drawn once and kept**, and only moved with the camera after that. It was 450 to 600 of those fills a frame. What moves — the caps swaying, a gate pulsing, a ledge crumbling — is drawn live in its place in the order. Kept and drawn fresh are the same picture to the pixel at all 28 places, with the camera a fraction of a pixel off the grid (moving the kept ground 1px puts 529 pixels out at the town); `test_nothing_kept_moves` draws every kept part at two moments and fails if anything moved — it caught the caps when they were kept on purpose.
  - **The interface spiked.** The frame benchmark below found frames costing 30ms where the average was under 10: the place names faded by drawing their glow again for every frame of the 0.8s fade (17ms a frame), and the top left was one kept drawing redrawn whole on every hit, kill, swap and cooldown frame (4.7ms). The names now fade and slide as a whole; the top left is kept in parts, its bars and lines as small parts of their own. Frames missing 60 at Firstlight: 16% → 4%; at Brine 19% → 2%.
- **The phone benchmark.** `npm run bench:phone` exports a separate app (`com.iris100.valence.bench`, so it never replaces the game), installs it on the phone adb sees, and runs `game/dev/bench.gd`: the real game loop, interface and sound on, a bot walking Firstlight, the Open Road, the High Road and the Ionworks, fighting both bosses, then a lap of every place. Each frame is timed. It reports the frame rate, frame times (median, 95th, worst), the frames that missed 60, what the game's own code cost (simulation + world + interface), and the drawing on arriving somewhere (when that ground is first drawn and kept: up to 20ms on this Mac — the number to watch on a phone). The report comes back into `build/bench/`. Proved end to end on the emulator (whose 3fps is its software renderer, nothing more). On the Mac: `godot --path game -- --frame-bench`.
- **An icon**: Aqua, drawn by the game's own drawPlayer on the interface's blue (`game/dev/icon.gd` makes it) — a placeholder like the rest of the art.
- **Still to do:** plug in the Android phone (USB debugging on) and run `npm run bench:phone`; install Xcode for iOS; then choose the renderer on the numbers. If arriving somewhere stalls on the phone, the ground can be drawn and kept on the title card instead.

### The painted look — started early, beside the port *(2026-12-21)*

You pinned the direction on Pinterest ("游戏", pinterest.com/irisxie100), in nine sections, each a style or a place:

| Section | Pins | What it shows | In Valence |
|---|---|---|---|
| character art style | 3 | Cookie Run Kingdom cookies: chibi, big heads and eyes, tinted outlines, themed costumes | how the whole cast is drawn |
| aqua | 4 | blue curly hair with a shell clip and water on the skin; the Sea Fairy cookie; a knight with a scarf | Aqua |
| cool character (decide which later) | 5 | moon mage, fencer, leaf elf, sword girl, hooded archer | a pool for the others |
| general art style | 9 | pixel-art platformer forests and caves, Hollow Knight: Silksong, light through foliage | the overall look |
| Tutorial cave + outside cave (Firstlight) | 13 | glowing cyan and green caves, light pouring through a cave mouth, forests and streams, an autumn village, a treehouse village | the Silent Cave, the road, Firstlight |
| ionworks | 8 | giant fans, pipes and gears, a furnace hall, labs of glowing green and blue tanks | the Ionworks |
| alkali kingdom | 11 | red canyons, lava and crystal caves, an explosion (alkali metal meets water) | Saltmarch (planned) |
| fluidity kingdom | 8 | underwater ruins, flooded marble halls, glass domes, waterfall stairs | King Mercury's kingdom (planned) |
| noble gas council | 4 | a golden cathedral, a white palace, ruins floating in cloud | the Noble Gas Council (planned) |

(Pinterest's board page doesn't render to a fetcher; its RSS gives only the newest 25 pins. The sections come from `pinterest.com/resource/BoardSectionsResource/get/` with the board's id, and each section's pins from `BoardSectionPinsResource` with the header `X-Pinterest-PWS-Handler: www/[username]/[slug]/[section_slug].js`.)

Decided:

- **The cast become people who are elements.** Each wears its element: its atom's colours, its weight (Kohl and Aurum broad, Wick and Lume slight), what its class carries, and a ring of its outer electrons turning round it.
- **The places: painted, flat shapes.** Layered silhouettes, gradients, light, fog and glow — what code draws well.
- **Now, and switchable.** `L` in play flips between the prototype's look and the painted one. The prototype's stays the default, and everything milestone 1 measures (`npm run shots`, `test_ui`, the parity tests) is measured on it, unchanged.

The first slice (`game/render/look.gd`, `render/paint/people.gd`, `render/paint/atmosphere.gd`):

- **The world is recoloured, not redrawn**: a map from each of the prototype's scenery colours to the board's (the cave deep teal, the grass sunlit, the Ionworks green), applied by the canvas as it draws.
- **Each place is graded like a painting**: one colour multiplied over the scenery — cool in the cave and darkest at its floor, warm in the open, green in the works — then its lights added back so they glow through it: the caps, the crystals, spores drifting in the dark, slanting sunlight and dust outside. The open air gets a sky deepening upward from warm light, and two far tree lines. The people, enemies and fighting are drawn after the grade, ungraded, so they stand in the light.
- **All ten as people, in the Cookie Run style**, drawn in code at about 44px: a head nearly half the height, big eyes with light in them, every part outlined in a tinted line, hair built of curls and locks, and an ornament for what each is made of (Aqua's shell, Wick's flame, Oxa's storm cloud, Lume's halo, Kohl's diamond, Vesper's star, Aurum's crown). Aqua is from his own section: blue curls, a seashell clip, water on his cheeks, a scarf of water trailing bubbles. They stand, run (by distance, so feet don't slide), rise, fall and swing in time with the swing. `game/dev/cast.gd` draws the sheet large (`build/cast.png`).
- **The cave's mouth** lets daylight in: a soft beam leaning in along the floor from the way out, brightest just inside.
- **Firstlight is the autumn village**: cream walls, red roofs, orange and gold trees behind the huts (drawn once and kept), a golden afternoon grade, leaves coming down.
- **Rendered, not flat.** Every part of a person is shaded in three tones — its colour, a lit edge, a shadow side (the part less a copy of itself moved along the light) — the lit edge in the place's light (the cave's cyan, Firstlight's gold); the fringe shades the face; a soft shadow lies under the feet. The ground deepens into the earth, with stones in the soil, flowers along the grass outside and glowing moss in the cave (kept with each piece of ground). The cave has two ranks of far pillars and spires going back into the dark, and the sky has clouds. The far tree lines and the cave's ranks are kept and slide at their own parallax (`View.kept_parallax`).
- **The "general art style": a forest in layers.** (A pixel-art filter was tried - 2px blocks, a dithered palette - and you preferred it smooth; it's off, and `U` still shows it.) Outside, big trunks under heavy crowns stand in the middle distance and foliage hangs into the top of the view; vines with glowing tips hang from the cave's roof; bushes and ferns grow along the ground's edges and roots hang under ledges; butterflies wander in the open. Everything that doesn't move is kept.
- **More detailed, each piece its own** (`render/paint/scenery.gd`), after you played it: "each tree looks the same as well as the stalactites", "edges more round (not too round)", "more colours", "houses in Firstlight more detailed". Trees come in four kinds - round, a layered pine, a slender birch, a willow - in six palettes (mostly greens; now and then blue-teal, pink or violet, as the board's pink trees and purple mushroom forest); Firstlight's are the same kinds in autumn. Each stalactite is rounded and lumpy, banded, lit down one side, in its own shade - some violet, some with a glowing crystal, some dripping. Ground is drawn through a clip that rounds its corners - only the ones out in the open, as rounding a corner where two pieces meet would open a notch between them. The huts have a stone footing, plaster in a timber frame, tiled roofs, chimneys with smoke, framed windows with shutters and flower boxes, planked doors, signs. The sky runs blue to lilac to a peach horizon; violet crystals and pink mushrooms grow in the cave; dark ferns frame the bottom of the view; sunbeams are stronger and light the ground where they land; the corners are pressed darker.
- **Drawn like an illustration** - the style of the board's Hollow Knight scene and its forest under a pink sky, not their colours (you were clear: "don't copy colours, just the art style - lines and illustration style"). Every tree, bush, stalactite and hut is lined in ink - a deeper shade of its own colour (`Canvas2D.fill_lined`, `View.ink`) - flat colour with a lit side and a dark side; crowns are clumps with one scalloped outline and leaf ticks; pines have ragged, drooping tiers, each lined; trunks have bark strokes and moss. From Hollow Knight: the near ferns catch a rim of light along one edge, and soft orbs of light drift through the near air. The stalactites are thinner (about half as wide), each its own shade, and kept - two layers, one per depth - with only their drips drawn live.
- **The teleport list** (dev): `T` opens every named place and both boss fights as buttons - click one, or arrows and Enter; it opens on the place after the last, so T, Enter steps through the world.
- **What arriving costs.** A kept layer is drawn the first time it's seen, the whole world's width of it: the painted look's first frame somewhere new is 40-75ms on this Mac, against the prototype look's 5-18. To do: draw kept layers in stretches near the camera, so arriving costs only what's on screen.
- **What it costs**, headless, back to back on this Mac: the painted look 9.5–11ms of drawing a frame, the prototype's 5–9. The person is the biggest part of the difference, about 2.6ms of shading and outlines; drawing every townsperson that way would need each pose drawn once and kept, like the ground. (Rendering first cost 16–19ms: building every shape point by point in script. `Canvas2D.fill_points` and `View.blob` hand whole shapes over to be transformed natively.)
- Still atoms in the painted look: the townsfolk and Kess, enemies, compounds (water), the pull card and the HUD tile.

**The honest limit:** code-drawn people at 44px read by colour, silhouette and the Cookie Run shapes, but they're nowhere near the polish of the board's character art. Portraits for pulls, menus and dialogue — where people are seen large — need drawn art, from an artist or generated. That choice is still open. So is pixel art: the "general art style" section leans that way, against the earlier answer of painted, flat shapes.

### Milestone 1 is done when

1. every ported test passes headless,
2. every golden number matches within its tolerance,
3. you've played it start to finish on PC and signed off on the feel, and
4. it holds frame rate on both phones.

---

## Deliberate differences from the prototype

Milestone 1 is a faithful port, so every difference is on purpose, listed here, and tested both ways: `Sim.faithful` switches all of them off, and the parity tests and the screenshot comparison run that way — so the port is still held to the prototype exactly. `game/tests/test_amendments.gd` shows each bug in faithful mode and its absence in the game as shipped.

| | What the prototype did | Found by | Now |
|---|---|---|---|
| **Electron drops** | fall until they reach the road's height, wherever they were dropped: an Underside kill's electrons jump *up* to the road; an Ionworks kill's fall through the floor — Brine's 24 included | reading the port of the drop code, then a script on the prototype | land on whatever is under them, and can be picked up there |
| **Brine's shell** | the gap meant to face you points elsewhere — the camera counted twice, and the shell's spin never taken off | the helper porting her drawing | faces you from every side, to the hundredth of a degree |
| **The Underside's drifters** | are clamped to the band above the road like every other drifter, so the Underside's two are pulled up through it on their first frame and spend the game as level-6 drifters on the cave floor — one in the Oxidizer's arena, one at the cave mouth, respawning there when killed | the machinery parity tests, which kept the world's enemies in place | stay under the road, in the Underside, at its level |
| **E at a tap** | E is both "use" and "next character", so with more than one in the party, E at a tap swaps first and the *new* character uses it: Oxa walks up to take a charge, and Wick gives one instead | porting the input map, then a scenario on the prototype | E is only "use". Next character is `Tab` or `Q` (and the controller's right shoulder) |
| **The record floor** | waits for *every* terminal in the world to be read — the four logs beat 41 asks for and the seventeen marks in the rock everywhere else, one behind spikes in the flooded pocket — so reading the four stops the story for good | porting beat 41's check | asks for the four records |
| **H⁺ in dialogue** | six lines say `H&#8314;` on screen: the dialogue box set the HTML code for a superscript plus as plain text | the dialogue parity test, which compares the text | `H⁺` |
| **A click on the interface** | also reaches the game as an attack: browsing the bond menu's ◀ ▶ bonded you into whatever was showing, and clicking SANDBOX makes Aqua lunge | trying the bond menu with a real mouse; the editor's parity runs, for SANDBOX | what the interface takes, the game doesn't see |
| **The map editor's camera** | follows the player all the while you pan: two seconds of D moves the view 105px of the 1,400 asked for, and it drifts home when you let go | the editor's parity scenarios, then a script on the prototype | stays where you pan it; leaving the editor brings it back to you |
| **The map editor's drawing** | subtracts the camera's height twice: 62px out on the cave floor, entirely off screen at the sandbox — no grid, no cursor, none of your pieces | reading the port of `drawEditor`, then counting the prototype's pixels | drawn where the world is |
| **The brush in your hand** | looks like the other seven: `#edit button` outranks `.ed-brushes button.sel` | the interface measurement, which read the same background off both | lit |
| **The summit's east end** | walk off it and you fall 1,060px to the ground east of the Spine, walled in by faces nobody can climb — a soft-lock | **you**, playing stage 2 | a rock crag at the end of the summit, 360 tall, too smooth to climb. The land below is King Mercury's (planned); when it's built, this comes out and a way down goes in |

The summit trap was invisible to the prototype's own trap search (`reach.js`): it treats the road as one surface even where the shelf sits on it, and ignores any drop over 900px. A new, more physical search (`game/tests/lib/falls.gd`) finds exactly that one trap in the prototype's world and none in ours.

## After milestone 1

To be planned in detail when we get there.

- **M2 — touch.** The phone control scheme (including Vesper's aim, the heavy, four-way swap, the menus), tested on both phones.
- **M3 — the owed list resumes**, from `docs/handoff.md`: statuses inflicted on the player, Brine's testing, content above level 7 starting with Saltmarch, backstories, Tallow's hold-to-fill and Kohl's target picking.
- **M4 — the free-to-play backbone.** Accounts; pulls decided on a server; purchases through Steam, the App Store and Google Play; saves that follow you between PC and phone; published odds; loot-box rules by country; age ratings. The server provider is chosen here.
- **M5 — art and sound direction**, whenever the code-drawn look is replaced.
- **M6 — store pages and a soft launch.**

---

## Open decisions (none needed yet)

| | When |
|---|---|
| Renderer | Stage 5, on measured numbers |
| Who draws the cast's portraits (pulls, menus, dialogue): an artist, or generated | The painted look |
| Vesper's and Aurum's pronouns — the docs never say | The painted look |
| Touch scheme; Vesper's aim on a phone | M2 |
| Server provider (e.g. Nakama, PlayFab, Firebase) | M4 |
| The game's name | Any time — everything is still a placeholder |
| Party cap · compound uptime · where personalities come from · what broke decay | Carried over from `docs/handoff.md` |

---

## The working rules carry over

Everything in `CLAUDE.md` applies to the Godot code: measure, don't eyeball; the four ways benches lie; control runs against the old build; nothing called verified without a test; the invariants table; area levels; a custom `light()` costs a swing; persistent NPCs through `addNpc` and `ensureWorld`; never a hold's back edge east of someone with something to say; one bad frame must not stop the game. And comments keep explaining *why*, including what went wrong before.
