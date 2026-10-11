# reference/

What the Godot port is measured against. Everything here is **generated from the frozen prototype** (`prototype/valence.html`, Version 35) — never edited by hand.

```bash
npm run reference        # extract.js (2s) then golden.js (~1 min)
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
