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
| **Art** | The current code-drawn look, for now — can change later |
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
| Jump heights | Aqua 102px · Wick double 167px · Kohl 80px — and the other seven, recorded | a new probe |
| Damage per second | every character, every level, vs the inert boss-sized target | `tests/dps.js` |
| XP over a playthrough | 884 XP, 64 kills, ends on level 6 | `tests/xpwalk.js` |
| Area levels | every spawn point; Oxidizer Lv4, Brine Lv6; same at party level 1 and 20 | `tests/levels.js` |
| Geometry | no traps; the redox puzzle can't be walked around | `tests/reach.js` |
| Moves | 17 assertions, all twenty named moves | `tests/moves.js` |
| Classes | five classes, five different verbs | `tests/classes.js` |
| The High Road | crossable if you read the beams, costly if you don't; ~12% duty | `tests/cutters.js` |
| Story | all 44 beats, start to finish, no soft-lock | `tests/town.js` |
| Bites | spike / laser = 50% of max health | `tests/cutters.js` |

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
- **Screen shapes.** Designed at 960×540 (16:9). Phones are wider (about 19.5:9) and have notches. The HUD anchors to the safe area. Whether a wider screen *sees more world* is a decision for stage 1 — the lesson-hold membrane and the sealed seam both depend on what's on screen.
- **Menus**: nothing that only works on hover, tap targets sized for a thumb, text readable on a six-inch screen.
- **Performance** is measured on both phones at the end of milestone 1, in the heaviest places: the High Road (37 cutters), the Brine fight, Firstlight.

---

## Milestone 1 — the faithful port

Each stage ends with its tests passing and something you can play and judge. A stage isn't done because it was reasoned about; it's done because a test says so.

### Stage 0 — setup

- Install Godot 4.7; create the project.
- Repo layout: `prototype/` (the frozen HTML game and its Playwright tests), `game/` (the Godot project), `reference/` (data and golden numbers extracted from the prototype).
- Write the extraction scripts; fill `reference/`.
- A headless test runner that runs one trivial test.
- **You check:** nothing to play yet.

### Stage 1 — moving through the world

- Solids, one-ways, gratings, polarity climbing, crumbling ledges, breakable walls, camera, area names.
- All ten characters' movement — jump, Wick's double jump, Lume's glide — and swapping.
- **Tests:** jump heights for all ten match; `reach` BFS finds no traps and the puzzle can't be walked around.
- **You check:** run the whole map with every character. Does it feel like the HTML game?

### Stage 2 — fighting

- Light and heavy, the five classes, the twenty named moves, the four statuses, bolts, beams, zones and waves.
- Radicals, drifters, the Oxidizer, Brine. XP, levels, area levels, respawns, drops, hitstop and shake.
- **Tests:** moves (17), classes, DPS against the reference table, the fight bot against both bosses, levels.
- **You check:** fight both bosses with each character.

### Stage 3 — the world's machinery

- Spikes, the cutters and their warnings, the redox puzzle (taps, coils, doors, charge), deposits.
- Stable nodes and checkpoints, terminals and logs, the map and exploration, the memory sequence.
- **Tests:** cutters, reach with doors in play, checkpoints and respawn.

### Stage 4 — everything around the fighting

- HUD; the gacha (rates, the pull animation, forced pulls, named-vs-loose); summon, bond and party screens; the seven compounds; both currencies.
- Dialogue, toasts, prompts, lesson holds, all 44 beats, the NPCs, saves and profiles, the sandbox, title and ending, sounds, fonts, the level editor.
- **Tests:** full playthrough reaches the end; XP walk matches 884 / 64 / level 6; save → reload keeps the town; trying to run out of every lesson fails; the sandbox opens.
- **You check:** a full playthrough on PC.

### Stage 5 — phones

- Install Xcode and the Android SDK (neither is on this Mac yet).
- Export to both phones. There are no touch controls yet, so drive it with a Bluetooth controller or the playthrough bot.
- Measure frame rate in the heaviest scenes; choose the renderer (Godot's *Compatibility* renderer reaches the most Android phones; *Mobile* is newer) on the numbers.

### Milestone 1 is done when

1. every ported test passes headless,
2. every golden number matches within its tolerance,
3. you've played it start to finish on PC and signed off on the feel, and
4. it holds frame rate on both phones.

---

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
| Does a wider screen see more world? | Stage 1 |
| Renderer | Stage 5, on measured numbers |
| Touch scheme; Vesper's aim on a phone | M2 |
| Server provider (e.g. Nakama, PlayFab, Firebase) | M4 |
| The game's name | Any time — everything is still a placeholder |
| Party cap · compound uptime · where personalities come from · what broke decay | Carried over from `docs/handoff.md` |

---

## The working rules carry over

Everything in `CLAUDE.md` applies to the Godot code: measure, don't eyeball; the four ways benches lie; control runs against the old build; nothing called verified without a test; the invariants table; area levels; a custom `light()` costs a swing; persistent NPCs through `addNpc` and `ensureWorld`; never a hold's back edge east of someone with something to say; one bad frame must not stop the game. And comments keep explaining *why*, including what went wrong before.
