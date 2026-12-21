# VALENCE

*Working title.* A gacha action game where every playable character is a chemical element. Named characters drive the plot; everything else you pull is a loose atom — unnamed, but every bit as bondable.

It was proved as one HTML file, and is being rebuilt in **Godot 4** for PC and phones. The plan is in [`PLAN.md`](PLAN.md).

```
prototype/        the HTML game, frozen at Version 35 — the spec the port is measured against
  valence.html      the entire prototype — open it in a browser
  tests/            Playwright scripts that drive it through a dev harness
game/             the Godot project
reference/        data and numbers pulled out of the prototype by script
tools/            test plumbing
docs/             the design docs (a snapshot; the claude.ai project is canonical)
```

## Running it

**The prototype:** double-click `prototype/valence.html`, or `npm run play:proto`. It's also playable at the claude.ai artifact (Version 35).

Saves live in that browser's `localStorage` under `valence.saves.v1`, keyed by the name you type on the title card. The **SANDBOX** button on the title screen gives you every character at level 8, 999 electrons, four of every element and all the shutters open.

**The Godot version:** `npm run game` runs it, `npm run edit` opens it in the Godot editor. Needs Godot 4.7 (`brew install --cask godot`).

At stage 1 it's the world and moving through it — no enemies or story yet. It starts like the prototype's SANDBOX, on the works floor with every shutter up. The controls are the prototype's (A/D, space, 1–4, Tab), a controller works too, and there are a few dev keys:

| | |
|---|---|
| `[` `]` | change which four of the ten are in the party |
| `B` | become water, and back — water climbs walls |
| `T` / `shift+T` | jump to the next / previous named place |
| `H` | hide the key list |

## Running the tests

```bash
npm install          # playwright, once
npx playwright install chromium
npm test             # the Godot tests, headless — a few seconds
npm run shots        # photograph both games at 28 scenes and compare them
npm run bench:phone  # time the heaviest scenes on the phone plugged in (USB debugging on)
npm run test:proto   # the prototype: story + world + moves + levels — about three minutes
```

The rest of this section is about the prototype's tests. Each script is standalone — `node prototype/tests/<name>.js`. They resolve `valence.html` relative to their own directory, so the checkout can live anywhere.

| | what it proves |
|---|---|
| `town.js` | the whole story runs start to finish without a soft-lock |
| `reach.js` | static geometry: every surface reachable, no traps, no way around the redox puzzle |
| `moves.js` | all twenty named moves do the thing only they do (17 assertions) |
| `classes.js` | the five classes are five different verbs, not one verb with different numbers |
| `levels.js` | every spawn point sits in the area it should, and its level does not follow the party |
| `cutters.js` | the High Road is crossable if you read the beams, and costs you if you don't |
| `sbx2.js` | the sandbox opens its menus and isn't boxed in |
| `dps.js` | damage per second per character per level, against an inert boss-sized target |
| `fight.js` | a real boss fight, no god mode, with a bot that dodges — takes `BUILD=` to compare builds |
| `xpwalk.js` | how much XP the game actually hands out, and what level you are at each landmark |
| `balance.js` | world values per level (melee reads low — knockback, see below) |

### The method, which matters more than any individual script

**Measure, don't eyeball.** Nearly every real bug in this project was found by a script that searched a parameter space or analysed a data structure, not by one hand-tuned assertion. `reach.js` does a BFS over the solids *backwards* to find places you can get into and not out of; that is what caught two separate traps a human playtester would have had to fall into.

Benches lie if you let them. Three traps already paid for:

1. **Range.** A DPS bench that stands the player 90px from the target measures half the cast swinging at air.
2. **Knockback.** An ordinary dummy gets punted out of reach every swing, so melee reads low and mages read high. Bosses barely move when hit — hence the inert boss-sized target in `dps.js`.
3. **Corpses.** `clear()` doesn't empty the enemy array synchronously. Spawn-and-read in one `evaluate` reads the *previous* enemy.

### The dev harness

`window.__VAL` is the seam the tests drive the game through — `warp`, `skipTo`, `setLvl`, `god`, `clear`, `spawnAt`, `bossDummy`, `levelAt`, `cutterFreeze`, and a long list of getters. It is defined at the bottom of `valence.html`. Add a probe there rather than reaching into game internals from a test.

## Design notes

The full design lives in the **"game" project on claude.ai**, not in this repo:

- `valence-design.md` — the design bible: the central question, currencies, summoning, the lesson hold
- `valence-world.md`, `valence-exploration.md` — geography and traversal
- `valence-characters.md`, `valence-classes.md`, `valence-moves.md` — the roster
- `valence-compounds.md`, `valence-corruption.md` — chemistry as mechanics
- `valence-balance.md` — area levels, the DPS table, and how both were measured

### Things worth knowing before editing

- **The camera transform.** Rendering applies `ctx.translate(sxo, syo)` then `ctx.translate(0, -camY)`. Anything drawn inside that must **not** subtract `camY` again. This has caused a real bug (invisible cutters).
- **Balance invariants, measured:** Aqua's jump 102px · Wick's double 167px · Kohl's 80px. Every new rise in the world is **70px**; anything over 84 is a deliberate gate.
- **Area levels.** Enemies are born at the level of the ground they stand on and keep it — the world does not scale to the party. The levels come from `xpwalk.js`, not from guesses.
- **A custom `light()` must cost a swing.** Returning `true` sets `player.atk = 0`, which also removes the only thing stopping you swinging again. Four characters were click-speed-limited for exactly this reason.
- **Persistent NPCs** go through `addNpc` (idempotent by id) *and* get a line in `ensureWorld()`, or they vanish from saves made after their beat.
- **The frame loop schedules the next frame before running**, so one bad frame can't freeze the game.

### Publishing

The playable build is an artifact on claude.ai. The source file must **not** contain `<!doctype>`, `<html>`, `<head>` or `<body>` — the artifact tool wraps it.
