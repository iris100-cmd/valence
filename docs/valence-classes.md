# VALENCE — classes

*What class a character is, what the class actually changes, and why each element got the one it got.*

---

## WHY THIS EXISTS

Every **heavy** in the game was already its own thing — a flare, a dash, a slam, an updraft, a combust. The **light** attack was not. It was one rectangle in front of you for all nine characters, differing only in reach and duration. That is why the game felt like "a slash and an explode" regardless of who you were playing.

A class is **the shape of your basic attack** — the verb you press a hundred times an hour. Five verbs, and they do not overlap.

| class | verb | what only it does |
|---|---|---|
| **MELEE** | `combo` | three beats, the third one shoves. The baseline. |
| **ASSASSIN** | `jab` | two fast short jabs that carry you in — and **×3 damage on anything whose back is turned**. |
| **MAGE** | `bolt` | **no melee box at all.** Throws a mote that travels, is stopped by terrain, and pops on the first thing it touches. |
| **TANK** | `shove` | short, very tall, **hits both sides at once**, knocks enemies off their feet, and **soaks 55% of incoming damage for the length of the swing**. |
| **SUPPORT** | `pulse` | a ring centred on you, so it hits all the way round. Barely hurts — and every connection puts health back into **whoever in the party is worst off**, including you. |

The class also supplies the colour it is tagged in and the one-line description shown in the party menu.

---

## THE ROSTER

| character | element | class | why that class |
|---|---|---|---|
| **AQUA** | H · hydrogen | MELEE | The protagonist and the baseline. Hydrogen bonds with everything; he is balanced at everything. |
| **WICK** | H · hydrogen | ASSASSIN | The lightest thing there is. Fastest in the cast, the only double jump, lowest reach. |
| **OXA** | O · oxygen | MAGE | Oxidation is *taking electrons at a distance*. She never has to be there — she throws a piece of herself instead. |
| **LUME** | He · helium | SUPPORT | A noble gas does not react. It stabilises other things and it lifts them. |
| **KOHL** | C · carbon | TANK | The structural element — the backbone everything else is built on. Heaviest health in the starting five. |
| **RUST** | Fe · iron | MELEE | Where fusion stops. A straightforward anvil. |
| **VESPER** | Ne · neon | MAGE | A noble gas that *glows*. Light thrown across a room. |
| **TALLOW** | Na · sodium | ASSASSIN | Alkali metal: touch water and it goes off instantly. Burst, not endurance. |
| **AURUM** | Au · gold | TANK | Does not tarnish, corrode, or hurry. The densest thing in the cast. |

**2 melee · 2 assassin · 2 mage · 2 tank · 1 support.**

### The thing worth preserving

**The five characters the vertical slice hands you are exactly one of each class.** Aqua (melee) → Wick (assassin) → Oxa (mage) → then the forced pulls at beat 17 give Lume (support) and Kohl (tank). That was not engineered after the fact — it fell out of assigning classes by chemistry — but it means the player meets every verb in the game once, in order, as part of the story, and it should be protected if the roster ever changes.

---

## WHAT THE BACKSTAB NEEDED

Assassins get ×3 from behind, which required something the game did not have: **enemies with a facing**. They had none at all, so the mechanic would have been dead code.

Enemy facing is now **the direction they committed to**, not where you are:

- A **radical** sets its facing when it *leaps*, and keeps it until it lands. Get round behind a committed leap and it is worth three hits.
- A **drifter** turns toward you but turns *slowly* (a 1.6/s lerp on its heading), so there is a readable lag to exploit.

Neither ever simply "faces the player", which would make the backstab impossible.

## COMPOUNDS ARE NOT CLASSED

While bonded, the compound's own light parameters apply and the verb falls back to `combo`. A molecule is not a class — it is a different body. The HUD shows `COMPOUND` where the class name would be.

---

## WHERE IT LIVES IN THE CODE

- `CLASSES` — the five classes: key, display name, tint, verb, blurb.
- `CL(id)` — the class of a character id, defaulting to melee.
- `cls:'...'` on each `CHARS` entry.
- `attackBox()` — branches on the verb for the hitbox shape (jab narrows, shove widens both ways and doubles height, pulse returns a growing ring).
- The light-attack trigger — branches on the verb for what pressing the button *does* (throw vs lunge vs guard vs pulse).
- The hit resolution — branches for the backstab multiplier, the two-way knockback, and the support heal.
- `bolts` / `spawnBolt` / `updateBolts` / `drawBolts` — the mage projectile, the only basic attack not stapled to the player's body.
- `player.guard` — the tank's armour window, read in `hurtPlayer`.

**Named moves per character are still to come.** The class is the chassis: it is what makes two characters of the same class still read differently (through their stats and their heavy) while two of different classes play nothing alike.

## HOW IT IS TESTED

`classes.js` checks each class by **the thing only it can do**, rather than by reading its data back:

- the mage damages a dummy 300px away in clear ground, and a melee at the same distance reaches nothing;
- the tank damages a dummy *behind* it and a melee at the same two positions only damages the one in front;
- the tank takes 18 from a 40 hit mid-swing and 40 at rest;
- the assassin does 1 to a dummy facing it and 3 to one with its back turned;
- the support's swing raises a party member's health;
- and the five starting characters are asserted to be five distinct classes.

Two real bugs came out of writing it: enemies had no facing at all (so backstabs could never fire), and the tank's shove reach was too short to actually reach behind itself.
