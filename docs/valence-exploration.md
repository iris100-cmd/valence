# VALENCE — exploration

*What is off the path, why anyone would go there, and the rules that keep it honest.*

---

## THE PRINCIPLE

The main line is still a line — the story beats need an order. What changed is that **the line is now the narrowest reading of the map**, and a player who looks up, or looks *down*, or backtracks, or asks "can I get on that", is rewarded every single time.

Three rules, and none of them are ever broken:

1. **Everything off the path is optional.** No beat, no unlock and no fight is behind a branch. A player who walks straight through misses content and nothing else.
2. **No branch is a shortcut.** Nothing skips a lesson, a fight or a beat. The one big loop (the Underside) runs *backwards* through the world and comes out behind you, which is the opposite of a skip.
3. **Every branch has something at the bottom of it** — electrons, or somebody's handwriting, usually both. Walking a dead end is never punished with nothing.

---

## THE THREE AXES

The world used to be a line you walked east. It now has three directions in it.

**East** — the story. Cave → road → cliff → Firstlight → the Spine → the Ionworks.

**Up** — two chimneys off the cave and four decks inside the Ionworks. Everything up is optional and every chimney ends in a pocket with a view of nothing.

**Down and then west** — the Underside. The one area you travel in the opposite direction to everything else.

### Traversal numbers

Every new rise in the world is **70**, because **Kohl only jumps 80** and Rust 82. Measured single-jump rises: Aqua 102, Wick 111 (167 doubled), Oxa 86, Lume 99, Vesper 108, Rust 82, Kohl 80. A rise over 84 is a *gate*, not a route, and is only used deliberately (the 128 steps are Wick's; the 230 cliff is water's).

---

## THE UNDERSIDE

**The road is not broken — it is grated.** Two iron gratings sit flush in the floor, at x 3620 and x 5980. You walk over both without falling in. To go down you **hold DOWN and jump**, which is a new mechanic (`player.dropT` makes one-ways transparent for a quarter second), and the first time you stand on a grating the game tells you so, once.

- **The sink hole (5980)** drops you into **THE SUMP**, a flooded chamber under the open road. Six rungs climb back out, the top three inside the thickness of the road itself.
- From the sump you can only go **west and down**, off a lip into **THE DEEP GALLERY** — 2000 long, 460 tall, with a pillar hanging off the ceiling, three spike beds and a line of arrows scratched along the wall, every one of them pointing west.
- **THE WEST SHAFT** at 3620 is the way out: nine rungs, 660 of climb, coming up through the other grating a third of the way back through the world. You surface a long way behind where you went in.

Two dead ends hang off it:

- **The false stair** — four rungs and a landing that climbs the whole height of the gallery and stops flat against the underside of the road. No hatch, no seam, one patch worn smooth about the size of two hands. *They kept trying.*
- **The flooded pocket** — a hole in the gallery floor with a room under it, a spike bed, and the fattest deposit in the world (18 electrons) behind it. Under the water line there is a shape pressed into the silt, and it is not the shape of anything you know.

**Spikes down here bite for 25% of max health, not 50%.** Optional content should not use the Spine's teeth. That is what the `bite` field on a hazard is for.

## THE TWO CHIMNEYS

- **THE VENT** (cave, 3180–3460) — five rungs straight up off the ion shelf into a pocket you can barely stand in. A burnt-out lamp, two deposits, and one line: *I THOUGHT IT WENT SOMEWHERE.*
- **THE FLUE** (boss cave, 5060–5380) — seven rungs, the full height of the cavern, ending on a shelf with a view of the roof. Cut neatly into it: *THE WAY OUT IS NOT UP.*

## THE IONWORKS, FOUR DECKS

The building was one corridor 3520 long and 200 tall. It is now the same footprint and **1100 tall**: hall (−600) → gantry (−690) → **mezzanine** (−880) → **top gallery** (−1160), roof at −1360.

- Two stairs off the hall floor (west well and east, behind the records) reach the mezzanine — three rungs of 70 and a step.
- Three more stairs reach the top gallery, which is **three islands that do not join each other**. Each one is its own pocket, reached from its own stair, and each ends in a wall:
  - **run D** ends at the office, and the shift board: WEST LINE — Saltmarch, Cinder Row, Two Bells, Firstlight. The first three are ruled through. *Firstlight is the one they did not get to* — **yet**.
  - **run E** ends at a pocket somebody plated over **from the inside**, with marks on the plate. On this side.
  - **run F** ends at WEST LINE — SHUTTER 1. SEALED BY ORDER. DO NOT RAISE. And scratched under the stencil, by hand: *it is not out there any more. it came in.*

That last one is the payoff for climbing at all, and it is the same fact the bent plate over the records gives you from the other end.

---

## ELECTRON DEPOSITS

Knots of loose lattice set into the rock: pale blue crystal clusters that glow faintly and hold beads of light. **Hit one and it cracks; hit it again and it lets go**, scattering 6–18 electron drops.

- Any attack breaks them — light, heavy, wave, flare, dash, ground slam. No special verb to learn.
- **They come back when you rest at a stable node**, exactly the way the enemies do.
- **32 of them** now: 15 on the old surface routes, 6 underground, 4 up the two chimneys, 7 inside the Ionworks upstairs.

## THINGS PEOPLE SCRATCHED INTO THE ROCK

Read with **E**. They draw as scratched marks rather than lit terminals, so they read as handwriting rather than an interface. Thirteen of them now: the six original ones (the tally, the supply crate, the shelter note, the marker stone, the crawl logs, the bent plate) plus the two chimney lines, the four Underside marks, and the three upstairs in the Ionworks.

---

## HOW IT IS TESTED

Two scripts, and they answer different questions.

- **`reach.js` — the static one, and the important one.** It pulls every solid out of the running game, treats each top edge as a standable surface, and works out from the geometry alone which surfaces can be reached from which, using a **conservative 84 jump** (Kohl's 80 plus nothing) and a 110 sideways reach. It then BFSes from the world start (seeded with the two places the story puts you that no jump reaches: the top of the cliff and the Ionworks deck) and reports **anything orphaned**. This is what catches "you built a ledge nobody can get on" and "that solid is a lid, not a step" — deterministic, in ten seconds, with no keyboard involved.
- **`vert.js` — the walking one.** An autopilot that jumps first and steers in the air (walking to a target x off a narrow rung just drops you off the edge) and hits waypoints in order. Proves the routes are *playable*, not just geometrically possible, and that every new mark reads.

`explore.js` still walks the original branches and proves they stop. **A new ledge means a new row in `reach.js`'s region list.** An orphaned surface is a bug.
