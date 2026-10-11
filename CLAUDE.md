# VALENCE — working notes for Claude

A gacha action game where every playable character is a chemical element. **One HTML file**, `valence.html`, ~386KB, ~8,650 lines. No build step, no bundler, no runtime dependencies. Open it in a browser and it runs.

Read `README.md` for the human-facing version. This file is the working agreement.

> **The game is being ported to Godot 4. Read `PLAN.md` before doing anything.** The HTML file is **frozen at Version 35** — it is the spec the port is measured against, so don't add features to it. The user directs and playtests; Claude writes all the code.

---

## How to work on this

**Measure, don't eyeball.** This is the single most important thing about this project. Nearly every real bug here was found by a script that searched a parameter space or analysed a data structure — not by one hand-tuned assertion, and never by looking at a screenshot and deciding it seemed fine.

- `tests/reach.js` BFSes the solids *backwards* to find places you can get into and not out of. That caught two separate traps a human would have had to fall into to notice.
- `tests/dps.js` found that four characters had no rate limit on their basic attack by measuring all ten and seeing the shape of the table, not by reading the code.
- `tests/xpwalk.js` decided the area levels. Guesses had the Oxidizer at level 5 and Brine at 11; measurement said 4 and 6.

When you change combat, geometry or balance, **write the script that would catch you being wrong**, and prefer one that sweeps a range over one that asserts a value you picked.

**Benches lie if you let them.** Four traps already paid for in this project:

1. **Range** — a DPS bench that stands the player 90px from the target measures half the cast swinging at air.
2. **Knockback** — an ordinary dummy gets punted out of reach every swing, so melee reads low and mages read high. Bosses barely move when hit, hence the inert boss-sized target in `dps.js`.
3. **Corpses** — `clear()` doesn't empty the enemy array synchronously. Spawn-and-read in one `evaluate` reads the *previous* enemy. Let it settle; read the last entry, not the first.
4. **Arithmetic on the dead** — a backstab or a Kohl hit can simply kill a 3HP dummy, and a dead enemy leaves the list. Naive before/after subtraction reads that as NaN or "no damage". Fix the assertion, not the game.

**Control runs beat opinions.** When changing balance, reconstruct the old numbers in a throwaway `base.html` and run the *same* bot against both. `tests/fight.js` takes a `BUILD=` env var for exactly this.

**Don't narrate a fix as verified unless a test says so.** The user has reported the same bug three times before, each time because the previous fix was reasoned about rather than measured.

---

## Architecture

Everything is in `valence.html`, in this order: styles → DOM → constants → world geometry → characters/moves → systems → beats (the story script) → the frame loop → the dev harness.

**The dev harness** is `window.__VAL`, at the bottom of the file. It is the seam every test drives the game through: `warp`, `skipTo`, `setLvl`, `god`, `clear`, `spawnAt`, `bossDummy`, `levelAt`, `cutterFreeze`, `calmCamera`, plus a long list of getters. **Add a probe there** rather than reaching into game internals from a test.

**The story** is a `beats[]` array of `{enter(), check(dt)}` driven by `runBeats(dt)`. `skipTo(n)` fast-forwards the way a save load does. Anything an *earlier* beat spawned is restored by `ensureWorld()`.

**The camera.** Rendering applies `ctx.translate(sxo, syo)` then `ctx.translate(0, -camY)`. **Anything drawn inside that transform must not subtract `camY` again.** This has caused a real bug — 37 invisible laser cutters.

**Saves** live in `localStorage` under `valence.saves.v1`, keyed by profile name. `loadGame` sanitises unknown stock keys and force-opens the shutters for the `SANDBOX` profile, because an old save was stranding the player.

---

## Invariants — check these before changing geometry or numbers

| | |
|---|---|
| Aqua's jump | 102px |
| Wick's double jump | 167px |
| Kohl's jump | 80px |
| **Every new rise in the world** | **70px** |
| A deliberate cast-gate | 130px (Wick only) |
| A spike / laser bite | 50% of max health, always |

Anything over 84px is a gate, not scenery, and should be gated on the *cast* — a jump only Wick clears, a wall only water climbs, a door only a taker or giver can charge. Never on twitch.

**Area levels.** Enemies are born at the level of the ground they stand on and keep it; the world does not scale to the party. The level lives on the `AREAS` table — the same one that names places on screen. `tests/levels.js` proves a spot gives the same enemy at party level 1 and 20.

**A custom `light()` must cost a swing.** Returning `true` sets `player.atk = 0`, which is also the only thing stopping you swinging again. Four characters were click-speed-limited because of this. `player.lcd` defaults to the character's own `light.dur` now — don't undo that.

**Persistent NPCs** go through `addNpc` (idempotent by id) *and* get a line in `ensureWorld()`, or they vanish from any save made after their beat. This produced three separate "the NPCs are missing" reports.

**Lesson holds**: never put a hold's back edge east of somebody who still has something to say. Two bug reports came out of one number.

**The frame loop schedules the next frame before running it**, so one bad frame can't freeze the game. Keep it that way.

---

## Testing

```bash
npm install && npx playwright install chromium
npm test                  # town + reach + moves + levels
node tests/<name>.js      # anything individually
```

`tests/town.js` must print `REACHED END`. `tests/reach.js` must print `TRAPS: none` and `PASS the puzzle cannot be walked around`. `tests/moves.js` is 17 assertions and all must pass.

Runs are slow (a full playthrough is ~3 minutes). Launch long ones in the background and poll, rather than blocking.

---

## Publishing

The playable build is an **artifact on claude.ai** — currently **Version 35** at
`https://claude.ai/artifact/8PJoaS8hzwqL8sTXuSQ7Gh`

Publishing happens from the Claude desktop/web surface, not from Claude Code. If you're in Claude Code you can edit and test freely, but say so rather than claiming a build was published.

**The source file must not contain `<!doctype>`, `<html>`, `<head>` or `<body>`** — the artifact tool wraps it. It starts at `<title>`.

---

## Design docs

`docs/` holds a mirror of the nine design docs. **The claude.ai project "game" is canonical for prose**; treat `docs/` as a read-only snapshot and re-sync rather than editing both. Start with `docs/valence-design.md` (the bible) and `docs/valence-world.md` (geography and what's planned).

`docs/handoff.md` is the current state of play: what's done, what's owed, what's undecided.

---

## Tone

The user is building this for love, iterates fast, and reports bugs in short informal messages — often several at once, sometimes with typos. Take every one seriously; several "small" reports turned out to be real soft-locks.

Comments in `valence.html` explain *why*, in plain prose, including what went wrong before. Keep writing them that way — they are most of this project's memory.
