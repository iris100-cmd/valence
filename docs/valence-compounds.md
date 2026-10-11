# VALENCE — the compound table

Every cost is the molecule's **real total electron count**. Nothing here is tuned; chemistry already priced it.

| Formula | Name | Reagents | Cost | Duration | What it does |
|---|---|---|---|---|---|
| H₂O | Water | 2 H + 1 O | **10** | 22s | Polar — **climbs sheer walls**. Bond burst: super wave. Heavy: Surge. |
| CH₄ | Methane | 1 C + 4 H | **10** | 22s | Lighter than air — **glides**. Heavy: Flashover (dash). |
| NH₃ | Ammonia | 1 N + 3 H | **10** | 20s | Caustic **damage aura**, 92px. Heavy: Fume. |
| O₂ | Oxygen gas | 2 O | **16** | 16s | What fire is made of — highest light damage, fastest. Heavy: Ignite. |
| CO₂ | Carbon dioxide | 1 C + 2 O | **22** | 20s | Heavy, sinks, smothers. 30% damage reduction. Heavy: Smother (slam). |
| NaCl | Rock salt | 1 Na + 1 Cl | **28** | 18s | A lattice — **halves damage taken**. Heavy: Crystallise. |
| C₈H₁₀N₄O₂ | Caffeine | 8 C + 10 H + 4 N + 2 O | **102** | 30s | Climb + glide + armour, fastest, 3s cooldowns. The endgame bond. |

Check the arithmetic: H₂O = 2(1)+8 = 10. CH₄ = 6+4(1) = 10. NH₃ = 7+3 = 10. O₂ = 16. CO₂ = 6+16 = 22. NaCl = 11+17 = 28. Caffeine = 48+10+28+16 = 102.

## The bond menu

**B** opens it, **← →** browse, **Enter** bonds. Dots along the bottom show how many of the seven you've identified.

**Partial discovery.** A compound is unidentified until you have held everything it needs at least once. Until then:
- The formula and name read **???** / UNIDENTIFIED, and the cost reads **?? e⁻**.
- Each reagent slot shows either the **real element and count** — if you already have enough of it — or a bare **?** if you don't.

So caffeine shows `? ? ? 2 O 4/2` when the only thing you're holding enough of is oxygen. You can see how close you are without being told what you're building. When a pull completes a set, a toast announces the new reaction.

## Rendering

Each compound carries its own atom layout (`shape`), drawn generically: bonds run from the first atom out to the rest, atoms coloured from the element table, and the player's eyes stay on the hub atom — you're still in there. Water keeps its real 104.5° bend; CO₂ is linear; methane is tetrahedral; caffeine is a ring with satellites.

## Traits available to future compounds

`climb` (polarity), `glide`, `armor` (a damage multiplier), `aura` (periodic AoE). Heavy behaviours reuse the character kit: `wave`, `flare`, `dash`, `combust`, `slam`, `updraft`.

Adding a compound is one entry in the `COMPOUNDS` array — no other code changes.
