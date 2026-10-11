# VALENCE — moves and status effects

*The named move for every character, the four statuses, and what is still owed.*

---

## STATUS EFFECTS

Four of them, all time-based, all drawn as coloured pips over the thing carrying them.

| status | what it does | duration | tick |
|---|---|---|---|
| **BURN** | small damage over time | 4.0s | 1 every 0.7s |
| **BADLY BURNED** | more damage, longer — **replaces** burn rather than stacking beside it | 7.0s | 2 every 0.55s |
| **FROZEN** | cannot move or attack; it still falls | 2.6s | — |
| **CONFUSED** | a radical leaps in a random direction, a drifter's aim wanders | 5.0s | — |
| **UNREACTIVE** | Aurum only — see below | until broken | — |

### TRAITS — who is vulnerable to what

Traits belong to the thing being *hit*, which is what makes one attack read completely differently depending on where you point it.

| trait | who has it | what it means |
|---|---|---|
| `flammable` | drifters | catches fire; several attacks upgrade burn → badly burned against it |
| `oxidizes` | radicals, Brine (Cl) | wants an electron, so oxygen attacks multiply against it |
| — | **the Oxidizer boss** | has neither. It *is* the oxidiser; nothing oxidises it |

### IMMUNITIES

The player carries the same four statuses enemies do, so immunity has something to be immune to.

- **TALLOW** — `imm:'fire'`. Burn and badly-burned slide off.
- **AURUM** — `imm:'all'`. Nothing lands at all.
- **LUME — SUPERFLUIDITY.** Freeze her and she does not freeze: she becomes superfluid for 3 seconds, phases through enemies, and **freezes everything she passes through**. The attempt to stop her is what turns her into a weapon.

**Nothing in the world applies a status to the player yet.** The rules are in and testable (`__VAL.burnMe()`, `__VAL.freezeMe()`); the enemies and hazards that will apply them are the next job.

---

## THE MOVES

| character | class | LEFT CLICK | RIGHT CLICK |
|---|---|---|---|
| **AQUA** H | melee | **Gas Slash** — unchanged on purpose. He is the baseline the tutorial teaches through. | **Fusion Flare** |
| **WICK** H | assassin | **Feint** — short jab, **30% chance to confuse for 5s** | **Vanishing Act** — a long dash that *phases through* enemies (invulnerable). Everything passed takes 1; everything still standing where he stops takes **double** |
| **OXA** O | mage | **O₂ Ball** — thrown, knocks back, **burns anything flammable, ×2 vs anything that oxidises** | **Ozone Cloud** — a 6.5s zone. ×1.5 and **badly burned** vs flammable, **×2.5** vs oxidising |
| **LUME** He | support | **Settle** — 1 damage, **heals 5% of max to the whole party** | **Stabilisation** — party damage **×1.7 for 9s**, and **heals 35%** to everyone |
| **KOHL** C | tank | **Lattice Break** — the two-sided shove, +2 damage, on a 0.55s cooldown | **Strong Bonds** — party **+50% defence for 12s**, and ties a thread: to the **boss** (30% of what it deals comes back) if there is one, otherwise to the **worst-off ally** (their damage goes to Kohl until he is at half health) |
| **RUST** Fe | assassin | **Anvil Swing** — a plain slash. Rust is rare, not clever | **Flake Off** — loses **80% of current health** for **×2.5 damage for 14s** |
| **VESPER** Ne | mage | **Sign Flash** — a laser **aimed with the mouse**, burns, 0.62s cooldown, **stopped by walls** | **Look At Me** — a laser **every 15°** (24 of them) at 75% damage, plus **+20% damage for 5s** |
| **TALLOW** Na | assassin | **Wrench Toss** — a spinning wrench with gravity on it | **Flashpoint** — **hold to fill the flask** (30%→100%). More water is more damage, more radius, and more of him: self-damage scales, and **over 60% inflicts badly burned instead of burn** |
| **AURUM** Au | tank | **Deadweight** — one blow, +3 damage, enormous knockback | **The Silence of Unreactivity** — everything within 220 goes **unreactive**: *no party member but Aurum can damage it*, and **five of Aurum's hits** end it |
| **CORRI** Li | support | **Charge** — a short electric arc, **50% of damage dealt heals whoever is worst off** | **Thermal Runaway** — a pool that **ignites after 3 seconds**, then burns, damages, and **weakens enemies that stand in it**; step in it yourself and you draw back **70% of everything it has dealt** |

### CORRI is new

Lithium, support, legendary. 76 HP. *Wanted in the Alkali Kingdom. Takes electrons off whoever has too many.*

### Class stat pass

Per the spec — tanks slower with longer cooldowns, assassins glassier and faster:

| | HP | speed | heavy cd |
|---|---|---|---|
| KOHL (tank) | 178 | 206 | 9s |
| AURUM (tank) | 196 | 232 | 10s |
| WICK (assassin) | 70 | 360 | 4.5s |
| TALLOW (assassin) | 74 | 332 | 6s |
| RUST (assassin, **rare**) | 62 | 344 | 7s |

Rust moved from melee to assassin, and his base stats are deliberately below the epics because he is the only rare on the roster.

---

## WHAT I SIMPLIFIED, AND WHY

Two moves in the spec ask the player to make a choice through a menu. Both are implemented with an automatic target so they are playable now; both are one UI away from the spec:

- **Tallow's flask** — rather than a modal with a slider, you **hold right-click to fill it**. A tap is 30% (the spec's default) and a full 1.6s hold is 100%. The amount is readable from the water particles and reported in the toast afterwards.
- **Kohl's Strong Bonds** — rather than asking which ally or enemy to bond, it takes **the boss if there is one** (the reflect case, which is what the spec says it is for) and otherwise **the worst-off ally** (the redirect case).

---

## THE SANDBOX FILE

A **SANDBOX** button sits beside NEW FILE on the title screen. It makes a real save file called SANDBOX — it saves, loads and deletes like any other — that starts at beat 41 with:

- **all ten characters** on the roster at level 8, three spares of each in stock to bond with
- **999 electrons, 40 H⁺**
- every compound already discovered, the map already bought, every lesson already learned
- standing in the Ionworks hall with the whole world open and nodes at the works, the cave and the boss arena

It exists so moves, bonds and statuses can be tried without playing the slice through first.

---

## HOW IT IS TESTED

`moves.js` drives all twenty moves and checks each by the thing only it does — Wick's dash moving him 312px *through* two enemies and hurting both, Oxa's ball setting a drifter alight at range, her cloud taking an enemy from 30 to 8 over two seconds, Lume's heals, Kohl's defence buff and bond target, Rust going 97→20 HP for ×2.5, Vesper's mouse-aimed laser reaching 300 and burning, Tallow's flask costing him health and his immunity refusing burn, Aurum shrugging off both statuses and **Aqua being unable to damage a silenced enemy**, Corri healing from her own damage and her pool arming at 2.6s and lighting at 0.

Two failures in that run were the test's arithmetic rather than the game: a backstab and a Lattice Break both simply *kill* a 3HP dummy, and a dead enemy leaves the list, which naive before/after subtraction reads as "no damage".

## STILL OWED

- Backstories for Oxa, Kohl, Rust, Vesper, Aurum.
- The alkali characters K, Rb, Cs, Fr.
- Something in the world that actually inflicts burn/freeze/confusion **on the player**, so the immunities and Lume's superfluidity get used in real play.
- More statuses when the brain energy is there.
