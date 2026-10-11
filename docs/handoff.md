# Where things stand

Last updated at **artifact Version 35**, the session that moved the project to local development.

---

## Recently finished

**Version 30 — classes, named moves, statuses.** Five classes (melee / assassin / mage / tank / support), each a different *verb* rather than the same verb with different numbers. Twenty named per-character moves. Four status effects (burn, badly burned, freeze, confused), trait-based vulnerabilities, and immunities. Corri (Li) added. Rust moved melee → assassin. A **SANDBOX** button on the title screen.

**Versions 31–32 — sandbox fixes.** Two bugs, both in `startSandbox()`:
- The party menu threw because the sandbox stocked loose atoms under *character ids* (`stock['aqua']`) when stock is keyed by *element symbol*, so `ELEMENTS['aqua']` was undefined and took the whole panel render down.
- The player spawned at x7000, between two closed shutters, with the coil for the west door on the far side of it.

Version 32 made old saves self-heal: `loadGame` now drops stock keys that aren't real elements, and always raises the shutters for the `SANDBOX` profile.

**Version 33 — the balance pass.** Found by measuring, not by reading code: **four characters had no rate limit on their basic attack at all.** A custom `light()` sets `player.atk = 0` to say "I handled it", which also removed the only thing stopping another swing. Oxa, Tallow, Corri and Lume could fire as fast as you could click, and were exactly the four at the top of the damage table. Oxa went 25.5 → 8.1 damage/sec; the spread across the cast went ×5.2 → ×2.7.

**Version 34 — fixed area levels.** Replaced party-level scaling (a rubber band, and exploitable by benching a high-level character) with a level per *place*, carried on the existing `AREAS` table. Levels derived from `tests/xpwalk.js`: a playthrough pays out **884 XP over 64 kills** and ends on level 6. The Oxidizer is Lv4, Brine Lv6. The boss bar shows the level.

**Version 35 — no camera shake from the cutters.** Each beam lighting kicked the camera. With 37 beams on independent clocks that's a permanent rattle for the length of the High Road — 61 beams lit in a 10-second standstill. Removed the switch-on kick, kept the audio tell, and getting cut still kicks at full strength.

---

## Owed, in rough priority order

**Nothing in the world inflicts a status on the player.** So Tallow's fire immunity, Aurum's total immunity and Lume's superfluidity are all untriggered in real play — three designed features that currently never fire. This is the biggest gap in the combat system.

**No content above level 7.** Fixed area levels mean a level-20 party walks through the world. That is the accepted consequence of the design, and the fix is new high-level areas, not scaling.

**Brine is undertested.** Her fight is about electrons rather than health, so the fight bot takes almost no damage from her and proves almost nothing. Her HP curve has had far less real play than the Oxidizer's.

**Backstories.** Owed for Oxa, Kohl, Rust, Vesper and Aurum. The alkali characters K, Rb, Cs and Fr are listed in the design but have no story at all.

**Two UI choices spec'd but auto-targeted.** Tallow's flask should be hold-to-fill rather than a slider modal; Kohl's Strong Bonds should let you pick a target instead of defaulting to "boss if present, else worst-off ally".

---

## Undecided

- **The world's name, and therefore the game's name.** "Valence", "Firstlight", "Brine" and "Saltmarch" are all explicitly placeholders.
- Whether the party cap stays at 4.
- Duration vs. hit-count for compound uptime (water is currently 22s).
- Where element personalities come from — group? period? a physical property?
- What actually broke decay, and whether the villain caused it or is feeding on it.

---

## Planned but unbuilt

**The Alkali Kingdom / Saltmarch** is next, and the record floor already points at it. It teaches alkali metal + water: an enormous blast that leaves the metal at 1 HP — a genuinely different shape of move, straight out of real chemistry. It is also the key to **the sealed seam at the foot of the cliff**, which is already built and sealed below Firstlight, and which nobody in the game ever mentions. That is deliberate: the player has to have noticed it and remembered.

**King Mercury / the Kingdom of Fluidity**, and **the Noble Gas Council**, who invite Lume because the previous helium went missing.

**The Antimatter Woman** — the villain, seen once as a silhouette in Aqua's memory.

---

## History worth not repeating

- The cloud sandbox was recycled twice mid-project, and `reach.js`, `town.js` and the other tests had to be rewritten from scratch both times. That is why the project now lives on disk.
- "The Firstlight NPCs are missing" was reported **three times**. The first two fixes were reasoned about; the third was measured. The cause was a global `enemies.length === 0` beat check that a distant enemy anywhere in the world could block — now `roomClear()`.
- The chimney pockets and the flooded pocket were both one-way traps, found by BFSing the geometry backwards rather than by playing.
- 37 cutters at ~22% duty was unsurvivable; the careful-walker bot died at 108→0. Duty is now ~12%.
