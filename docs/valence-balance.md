# VALENCE — balance

How hard the world is, why, and the numbers it was measured at. Companion to `valence-design.md` and `valence-classes.md`.

---

## The problem this fixed

Two separate things were making the game too easy, and only one of them was a tuning question.

**1. Four characters had no rate limit on their basic attack.** A character whose light attack is a custom move (`MOVES[id].light()`) sets `player.atk = 0` the moment the move returns — that is how a move says "I did my own thing, skip the generic swing". But `player.atk` is also what stops you swinging again. So for **Oxa, Tallow, Corri and Lume** the only limit on the basic attack was how fast the mouse could click. All four sat at the top of the damage table for that reason alone. Vesper and Kohl were fine only because they happened to declare `lightCd`.

Fix: a custom light now costs a swing by default — its own `light.dur` — unless the move asks for a different cooldown.

Measured at level 8, against a boss-sized target that does not get knocked away:

| | before | after |
|---|---|---|
| Oxa | 25.5 | 8.1 |
| Tallow | 25.0 | 8.7 |
| Corri | 16.8 | 7.3 |
| spread across the cast | **×5.2** | **×2.7** |

**2. The world was written for a level 1 party and never moved.** The light swing goes 1 → 5 over twenty levels and a character carries 2.5× the health, so the back half of the game was a walk.

---

## Every place has a level

**Each area carries a level, and an enemy is born at the level of the ground it stands on and keeps it.** The world does not track the party — there is no rubber band, and no making a fight softer by benching somebody. Walk in under-levelled and it is simply hard.

This lives on the **existing** `AREAS` table — the one that already names places out loud when you arrive — not on a second table. The place the game names is the place whose level you fight.

```js
function levelAt(x, y)        // the area's lvl, nearest band in x as a fallback
function atHp(base, lvl)      // base × (1 + .18  × (lvl − 1))
function atDmg(base, lvl)     // base × (1 + .095 × (lvl − 1))
const BOSS_LVL = {ox: 4, brine: 6};   // the two landmarks are pinned by hand
```

Both bases are written for level 1. The rates differ on purpose: health climbs faster than your damage does, so things take longer to put down as you go east; damage climbs just ahead of your own .08/level health growth, so the world gets a little more dangerous and never less.

### Where the levels come from

Not guesses — measured. `xpwalk.js` plays the game through and records the lead character's level and the XP paid out at every beat. A playthrough that kills what it passes hands out **884 XP over 64 kills** and finishes on **level 6**.

| | x | xp by then | lead character |
|---|---|---|---|
| the first radicals | 1700 | 0 | 1 |
| the drifters | 2050 | 20 | 1–2 |
| the deep cave | 2760 | 74 | 3 |
| the dry run | 3560 | 112 | 3 |
| the gate approach | 4260 | 142 | 3–4 |
| **THE OXIDIZER** | 5300 | 150 (+150 for the kill) | **4** |
| the climb | 6620 | 364 | 4–5 |
| the shelf / Firstlight | 7320 | 496 | 5 |
| the spine | 9080 | 602 | 5 |
| the works hall | 8500 | 602 | 5–6 |
| **BRINE** | 8500 | 602 | **6** |

Earlier guesses of Oxidizer at 5 and Brine at 11 were both wrong, which is the whole argument for measuring.

### The table as it stands

| area | lvl | radical | drifter | a touch |
|---|---|---|---|---|
| THE SILENT CAVE (x < 1900) | 1 | 4 | 3 | 14 |
| THE SILENT CAVE (1900–2600) | 2 | 5 | 4 | 15 |
| THE SILENT CAVE (2600–4000) | 3 | 5 | 4 | 17 |
| THE VENT | 3 | 5 | 4 | 17 |
| THE SILENT CAVE (4000–5850) | 4 | 6 | 5 | 18 |
| THE FLUE | 4 | 6 | 5 | 18 |
| THE OPEN ROAD | 4 | 6 | 5 | 18 |
| THE HIGH SHELF / FIRSTLIGHT / THE SPINE | 5 | 7 | 5 | 19 |
| THE UNDERSIDE / THE SUMP | 6 | 8 | 6 | 21 |
| THE IONWORKS / THE SINK / THE RECORD FLOOR | 6 | 8 | 6 | 21 |
| THE HIGH ROAD / THE TOP GALLERY | 7 | 8 | 6 | 22 |

The Silent Cave is the only area long enough to need banding — four entries sharing one key, so it still announces itself once.

**The Underside, the High Road and the top gallery sit deliberately above the level you would be when you can first reach them.** All three are optional, and all three are supposed to feel like somewhere you arrived too early.

**Bosses.** The Oxidizer is Lv4, 77 hp, blows of 46 / 62 / 33 / 24 (charge / brand / pulse / body) from level-1 bases of 36 / 48 / 26 / 19. Brine is Lv6, 72 hp. Enrage multiplier 1.35, and an enraged Oxidizer also **acts ~30% faster** — the late-fight difficulty is in its tempo, not only in the size of the numbers. The boss bar shows the level.

**The consequence, accepted on purpose:** a level 20 party walks through this world. Fixed levels mean you outgrow places, which is the point — the alternative was the rubber band, and the rubber band is what got replaced.

---

## Damage per second, measured

`dps.js` stands each character in front of an inert boss-sized target, holds the attack and fires the heavy whenever it is off cooldown.

| | Lv1 | Lv8 | Lv20 |
|---|---|---|---|
| aqua | 4.3 | 6.9 | 12.6 |
| wick | 3.6 | 6.5 | 15.6 |
| oxa | 6.6 | 8.1 | 12.1 |
| lume | 5.2 | 5.2 | 13.0 |
| kohl | 5.8 | 7.2 | 11.5 |
| rust | 8.7 | 13.8 | 26.0 |
| vesper | 8.1 | 10.4 | 16.2 |
| tallow | 6.1 | 8.7 | 16.2 |
| corri | 6.1 | 7.3 | 15.6 |
| aurum | 8.6 | 10.3 | 15.5 |

Rust is top because the bench always fires Flake Off, which costs 80% of his health — a best case he cannot hold in a real fight. Wick is understated because the inert target has no facing, so the ×3 backstab never triggers.

### The small per-character changes that closed the gap

- **Aqua** light 1 → 2. He is the baseline the rest are measured against and he was last.
- **Corri** arc 1 → 2 + bonus. The arc is the only damage she has.
- **Lume** light was hard-wired to `1` and never improved at any level — now `1 + ⌊lb/2⌋`.
- **Aurum** on-hit +3 → +2. Best survivability, total status immunity, and a top-three swing.

---

## Measuring method

Four scripts, because the obvious ones lied.

- **`xpwalk.js`** — a playthrough that records level and XP paid out at every beat. This is what the area levels are derived from.
- **`dps.js`** — damage per second against an *inert boss-sized* target. A boss barely moves when hit, so this is what a boss fight actually measures.
- **`balance.js`** — an ordinary dummy. Melee reads low here because knockback punts the dummy out of reach every swing. Useful for world-value tables, not for comparing characters.
- **`levels.js`** — reads the area table back out of the running game, checks every real spawn point against it, and proves the level does not move when the party does (same spot, party at Lv1 and Lv20 → identical) and that a respawn reforms out of the same ground.
- **`fight.js`** — real arena, real boss, no god mode, a bot that closes, swings and jumps out of the way on any wind-up. Takes a `BUILD` env var so the same bot can fight old numbers and new ones.

Traps found the hard way:

1. **Range.** The first bench stood the player 90px from the target — outside melee reach. Half the cast measured as swinging at air.
2. **Standoff.** The boss is 62 wide and touching it costs ~24/s. A bot that closes to the boss's *centre* pays contact damage for every swing. The band between "close enough to reach" and "close enough to be standing in it" is where the fight is actually fought.
3. **Corpses.** `clear()` does not empty the enemy array synchronously, so a spawn-and-read in one `evaluate` reads the previous enemy. Let the clear settle, and read the last entry, not the first.
4. **Respawn rules.** The queue will not fire within 620px of the player or on the beat the enemy was born in — so a respawn test in the sandbox (beat 41, everything born at 41) waits forever. Check the home the queue kept instead.

### Control run (same bot, old numbers vs new, Lv5, solo)

| | old | new |
|---|---|---|
| Kohl vs Oxidizer | won 24s, finished on 79% | **won 15s, finished on 84%, took 9 blows** |
| Aqua vs Oxidizer | timed out, boss on 79% | died, boss on 88% |

Kohl is the data point that matters: still winnable, and a real fight. Aqua lost on the old numbers too — the bot never beat the Oxidizer with him solo, so that is the bot's ceiling, not a regression.

---

## Open

- Nothing in the world inflicts a **status on the player** yet, so Tallow's fire immunity, Aurum's total immunity and Lume's superfluidity are still untriggered in real play.
- Brine's fight is about electrons rather than health; the bot takes almost no damage from her, so her numbers have had far less real testing than the Oxidizer's.
- There is no content above level 7, so there is nothing for a late-game party to be challenged by yet. That is a content gap, not a tuning one.
