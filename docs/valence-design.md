# VALENCE — design bible

*Working title. The world's name becomes the game's name; "Valence" is the current placeholder.*

A gacha action game where every character is a chemical element. Named characters are playable and drive the plot; everything else you pull is a loose atom — unnamed, but every bit as bondable. The depth comes from combining them the way real chemistry does.

Playable vertical slice: https://claude.ai/code/artifact/3bcd4e19-5ada-43aa-b830-29b0ec0e578e

---

## Controls

**A/D** move · **Space** jump · **Left click** attack · **Right click** heavy · **1–4 / Tab** swap · **P** party · **G** summon · **B** bond · **E** talk

## THE CENTRAL QUESTION

**Why is everything decaying?**

Decay is supposed to *mean* something. A potassium-40 atom comes apart and becomes calcium — becomes bone, becomes part of something that holds a body together. That is the arrangement.

Something has broken it. Atoms still come apart, but nothing catches them. No transmutation, no becoming — just less, and then whatever is left gets up angry. **The free radicals are not a species. They are people who died wrong.** Every enemy in the game was somebody waiting to become something else.

Aqua's amnesia and this question are the same thread: he doesn't know what he is either.

**The scene that states it (built, just after the cave):** they find **Kess**, a potassium atom, sitting against the rock shedding electrons that don't come back. She isn't afraid of decaying — that part is supposed to happen. She's afraid because it isn't *taking*. She was supposed to become calcium. She gives them the ten H⁺ she'd been saving for the change, because she isn't going to need them.

> *"Nobody knows. You just have to still be here when it happens."*

## Currencies

| Currency | Source | Spent on |
|---|---|---|
| **H+ ions** | Story, hoards, occasional enemy drops | Summons — **banked, spent when you choose** |
| **Electrons** | Enemy drops | Chemical bonds |

H⁺ are what an atom saves up to become someone else. Spending them on a summon is spending somebody's savings — Kess's gift makes that literal.

## Summoning

**G** opens the summon screen: your banked H⁺, the published rates, and **Pull ×1** (1 H⁺) or **Pull ×10** (10 H⁺, guarantees Epic or better).

**Rarity follows cosmic abundance** — real, not arbitrary. Hydrogen and helium are ~98% of all matter, so they're what you mostly pull. Gold, mercury and uranium are forged in dying stars, so they're what you don't.

| Tier | Rate | Elements |
|---|---|---|
| Common | 60% | H, He |
| Rare | 28% | C, N, O, Ne, Mg, Si, S, Fe |
| Epic | 10% | Na, Al, P, Cl, Ar, K, Ca, Cu, Zn |
| Legendary | 2% | Ag, Sn, Pt, Au, **Hg**, Pb, U |

*(Mercury being Legendary sets up King Mercury.)*

**Named characters vs. loose atoms.** Only plot-important atoms get names. Each element can have unclaimed plot characters attached; pulling that element gives you the character the first time and a plain atom every time after. So "you pulled HYDROGEN — Wick joins" happens once, and after that it's just "HYDROGEN ATOM ×1" in your reagent stock. No naming 118 elements.

The pull animation is a bare proton with exactly the element's atomic number in electrons spiralling into its real shells.

## Party vs. collection

- **The COLLECTION** — named characters *and* loose atoms. This is your reagent list: anything you own can bond.
- **The PARTY** — up to **4**, mapped to 1–4, swapped instantly mid-combat. Only these can attack.

The split is load-bearing: caffeine is 24 atoms, so bonding has to draw on the whole collection or the compound ladder collapses at molecule three. **P** opens the party screen — field, bench, reorder, with the loose-atom stock listed below.

Each character carries their own health. When one drops the next steps in; you fail only when all are down.

## Stable nodes (checkpoints)

A lattice that hasn't come apart — six points, none of them loose. Standing in one **fully restores the party and sets your respawn**. In a world where structure is failing everywhere, a checkpoint being *a thing that is still whole* is the same idea as the plot.

## The lesson hold

While the game is teaching something you actually have to **do** — take the ions, summon, bond, set the party, talk to the people who have something to tell you — a soft luminous membrane closes across the road. You keep every bit of control inside it: you can still fight, farm electrons, swap, jump, open every menu. You just cannot walk out of the lesson and arrive at the boss gate having skipped the thing the boss fight assumes you know.

Rules it follows, so it never feels like a cage:

- It lifts the instant the beat is satisfied, and the far edge fades out with it.
- The **back** edge only arms once you have walked in past it, so respawning at a node behind the lesson never yanks you forwards.
- It stands on whatever floor you're on, not on a fixed ground line, so it works up on the shelf as well as in the cave.
- It is invisible until you're near it, brightest at the moment you push on it, and pushing raises a one-line reminder of what it's waiting for.

Held beats: the two H⁺ in the grit · the first summon · the first bond (the boss gate is 60px past the far edge) · the boss's hoarded ions · the party screen · the cliff bond · Firstlight until Bram and Pip have said their piece.

Dialogue is a harder lock — the player is frozen outright and no menu opens while someone is talking.

## The roster so far

| | | HP | Identity |
|---|---|---|---|
| **Aqua** | H | 100 | Protagonist. Balanced. No memory. Named for what he becomes. |
| **Wick** | H | 82 | Fastest, **double jump**, made of paper. |
| **Oxa** | O | 138 | Slowest, heaviest, double damage. Knows things. |
| **Lume** | He | 70 | Noble — bonds with nothing. **Glides.** |
| **Kohl** | C | 162 | Four bonds. Tankiest. **Ground slam.** |
| **Kess** | K | — | NPC. Decaying. The one who explains the world. |

**Traversal earns a slot.** Wick's double jump clears a 130px step Aqua's 102px jump cannot. Lume glides. Water climbs a 230px cliff nothing else can.

## Chemical reactions

- **You control the result.** Aqua goes *in* as one of the two hydrogens; swapping is disabled while bonded.
- Each compound has its **own** bond burst. Water's is a super wave.
- **Cost = the molecule's real total electron count.** Water 10, caffeine 102.
- **Polarity is the traversal verb** — δ− and δ+ show on the molecule while climbing.
- Bonding is taught **before** the mini boss so water is available mid-fight. The boss gate is a field, not a wall, so water can't climb out.

## Enemies

- **Radical** — hopper, 3 HP, steals 1 electron.
- **Drifter** — floating chaser, 2 HP.
- **The Oxidizer** — 34 HP. Charge dash, drain pulse, spawns radicals, enrages below 45%. Hoards two H⁺ taken off somebody.

## Prologue (built, in order)

wake → move → jump → first radicals → electrons → **first stable node** → Fusion Flare → two H⁺ in the grit → **summon screen** (forced H then O: Wick and Oxa) → they meet → swap tutorial → Wick's step → the first bond, as a weapon → the gate → the Oxidizer with water available → his hoarded ions (forced He then C: Lume and Kohl) → party screen → out of the cave → **Kess** → her ten H⁺ and the first real ten-pull → the cliff → water climbs it → the shelf → **Firstlight**, Wick and Lume's home town.

## Save files

Kept in this browser, keyed by the name you type on the title card. A file stores the beat, roster, party, per-character HP and XP, loose-atom stock, electrons, H⁺, discovered compounds, lit nodes, unlock flags, and **who you have already talked to**.

Loading rebuilds the world at that beat rather than only re-entering the current one — `ensureWorld()` puts back anything an *earlier* beat spawned. That bug is why Bram and Pip were missing from a file saved inside Firstlight: the beat that spawns the townsfolk had already passed, so nothing put them back. Any future persistent NPC goes through `addNpc` (idempotent by id) and gets a line in `ensureWorld()`.

## Open questions

- The world's name (and the game's name).
- What actually broke the arrangement — and whether the villain caused it or is feeding on it.
- Where element personalities come from — group? period? physical property?
- Duration vs. hit-count for compound uptime (water is 22s).
- Whether the party cap stays at 4.

## Build notes (vertical slice 0.6)

Single-file HTML5 canvas, no dependencies. Chakra Petch / IBM Plex Sans / IBM Plex Mono. Charge convention is real — warm positive, cool negative. Water's oxygen is teal, not CPK red, so it never reads as an enemy.

Balance invariants, measured: Aqua's jump 102px · Wick's double 167px · the step 130px · the cliff 230px.

The frame loop schedules the next frame *before* running, so one bad frame can't freeze the game — an unregistered dialogue speaker did exactly that during development.

Dev harness: `__VAL.god()`, `.clear()`, `.warp(x)`, `.giveE(n)`, `.giveIons(n)`, `.hurt(n)`, `.swap(i)`, `.setParty([...])`, `.openParty()`, `.openSummon()`, `.pull(1|10)`, `.stock`, `.beat`, `.hold`, `.npcs`, `.talked`, `.save()`, `.load(name)`.

Test scripts: `town.js` (full beat-driven playthrough), `savetest.js` (save → hard page reload → assert the town is still there), `holdtest.js` (tries to run away from every lesson), `holdedge.js` (leans on and jumps at the membrane), `micro.js` (jump heights and hit registration).
