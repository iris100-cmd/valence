# VALENCE — the world

Arriving somewhere new puts its name on screen for a few seconds. Every place has one.

---

## THE RULE THAT MAKES THE WORLD WORK

**Summoning does not create anybody. It calls somebody who already exists and drags them to you.**

An H⁺ ion is an atom with a hole in it. Fill the hole and it reaches out, finds a matching atom somewhere in the world, and fetches them — mid-sentence, off a roof, out of a nap.

This is load-bearing in three directions:

1. **King Mercury can be a playable pull.** He already rules a kingdom; a summon yanks him out of it. Any established character can enter the roster without being "born" from nothing.
2. **Every named character has a life before you meet them.** Wick was on a roof. Oxa was mid-sentence. Kohl was asleep. Nobody arrives blank.
3. **Loose atoms make sense too.** They came when called, same as anyone. They just don't have names.

It also makes the currency mean something. Marl in Firstlight says it out loud: *"Every one of those ions is somebody you haven't met yet."*

---

## LOCKED DOORS AND COMING BACK

The world is built to be re-walked. A route you cannot open yet is left in plain sight — and **nobody in the party points at it.** No line of dialogue, no toast, no marker, no glow. If the player wants to come back for it they have to have noticed it and remembered it themselves.

**The seam at the foot of the cliff — *built, sealed*.** A hole in the base of the cliff below Firstlight, filled flush with packed earth in almost the cliff's own colour, cracked right through — and there is light on the other side of it, squeezing along the cracks and spilling out into the open air. You walk into it, it does not budge, and no one says a word. It is deliberately easy to walk straight past, and it quietly answers its own question: something in there is lit.

The key is the **alkali-metal-and-water explosion** the Alkali Kingdom teaches. What is behind it is not decided yet; the tunnel mouth is there and dead-ends one room in. `breakWall('cliffseam')` opens it and the broken state saves.

The rule for every future door of this kind: **the lock and its key are both real chemistry, and the player is trusted to remember where the door was.**

---

## PLACES

### The Silent Cave — *built*
> *nobody has been down here in a long time*

Where Aqua wakes with no memory. Radicals, the Oxidizer, and the first summons. The townspeople of Firstlight will tell you nothing has ever come out of it before.

### Firstlight — *built*
> *hydrogen and helium · the first town*

The first town, up on the high shelf above the cave mouth. Hydrogen and helium — the two oldest elements there are, so the oldest town there is. Round huts with lit windows, lanterns on posts, no enemies ever.

**Wick and Lume live here.** Because summoning teleports, they get called into the cave *from* Firstlight — so arriving in town is a homecoming, and Bram has been looking for Wick for two days. The washing is still in a tree.

Townsfolk: **Bram** (old hydrogen, watches the cave mouth), **Pip** (helium kid, wants to be summoned), **Marl** (hydrogen, gives the advice about banking your ions).

*(Name is a placeholder — swap it whenever.)*

**A rule learned the hard way, twice:** never put a lesson hold's back edge east of somebody who still has something to say. The hold during Aqua's speech originally started at 8300 — east of all three townsfolk — so a file loaded past the town could never walk back to them, and they read as "missing" even though they were standing right there. Two separate bug reports came out of that one number. The hold now starts at the town's west end, and `updateNpcs` re-runs `ensureWorld()` once a second so a missing persistent NPC self-heals rather than soft-locking.

### The Spine — *built*
> *the only way up off the shelf*

East of Firstlight the shelf runs out. What is above it is **not a ladder** — it is three phases, and each one is a door that something in the party opens.

**1. The east face.** Five ledges climbing up and to the *west*, away from the summit. Two of the rises are **130** — the number Aqua's 102 jump cannot reach and Wick's 167 double can, the same number as the step in the cave. Two of the ledges (P2, P3) are already fractured and let go under you after half a second. The far lip of every ledge has teeth, except where the far lip is the launch pad; P4 has them in the *middle*, so you land east of them and have to hop west to the edge you jump from.

**2. The polarity wall.** 400 of sheer stone with nothing on it at all. One end of a water molecule sticks to a wall and the other end doesn't — so water goes up this and nothing else does. You bond at the top of the east face and climb.

**3. The roof.** A run east over open spikes and then through a **slot**: a stone ceiling 96 above the floor, with a spike bed under it. You cannot jump the spikes without cracking your head on the ceiling, so the hop has to be exactly big enough and no bigger. Then two steps to the summit.

Two things make the whole thing bite:

- **A spike takes half of your maximum health** — not a flat number. It costs exactly as much at full health as it does at a sliver, so two touches without a rest kills whoever is out. It still puts you back on the last safe ground you stood on (unless that ground is more than 520 away, in which case it just bites and knocks you clear).
- **There is no stable node between the shelf and the summit.** Fall, and you re-climb from Firstlight.

Plus drifters in the shaft and a radical on the approach, so it is not only geometry.

The summit's own face is deliberately **too smooth to climb** — without that you could bond at the bottom, stick to it and ride straight to the top, and the whole Spine would be a formality. Pressing into it as water says *"too slippery to climb"* and slides you off, so it reads as the wall refusing you rather than the controls failing.

Every hop is tested by searching a grid of take-off spots and jump lengths for Aqua, Wick and Oxa: the ungated hops must be landable by all three, and the two gated ones must be landable by **Wick and only Wick**, and only with his second jump.

**This is where Aqua asks.** At the east edge of town he says out loud what he wants — to find out why decay stopped working, who stopped it, and what he was before the cave, which he thinks are the same question — and asks four people who were pulled out of their own lives by accident whether they want to come. They all say yes. Then they climb.

### The Ionworks — *built*
> *it used to keep four towns from coming apart*

A long low building on the plateau at the top of the Spine. Two hundred of headroom, no sky, and a deck floor of steel plate. Channels run off into the dark carrying current between four settlements; a few still carry a bead of light and most do not. **This is where the game stops being about a cave and starts being about a conspiracy.**

**Aqua half-recognises it, and it costs him.** He says *"I've been here"* before he can stop himself, takes it back, and then the memory arrives on its own: alarms, the screen draining to red behind letterbox bars, a voice shouting his name, and a woman standing in a doorway with every bit of light behind her — you do not see her, you see the shape that is missing from the light. His hand is going out towards a machine and he is not deciding to do it. Then it cuts.

Oxa asks if he is all right. **He says he is fine. It is the first time he lies to them,** and the narrator says so.

**The charge puzzle — redox without a lecture.** Three shutters, each stamped with a sign, each opening only for the opposite one:

- A **tap** in the floor holds a loose electron. What happens there depends on who you are: **Oxa takes one** (she is one short of a full shell and always will be), **Aqua, Wick and the metals give one away**, and **Lume and Kohl refuse** — a noble gas is complete and says so, and carbon shares rather than hands over.
- Whichever you did, you walk away carrying the opposite sign, over your head, on a timer.
- Deliver it to a **coil** and the shutter beside it reads it. Door one is positive, so it needs a taker. Door two is negative, so it needs a giver. **Door three needs two coils, one of each sign, and a charge will not sit still for long** — so it is a relay against the clock.

Nobody explains oxidation. Oxa says *"I always want one more than I have — that is the entire story of oxygen"*, Wick says *"I'd rather not have it"*, and the player has understood redox before anyone uses the word.

**Brine (Cl) — the boss who is not a villain.** She is announced as **A SHADOWY FIGURE · STARVING** and her opening line is *"You have electrons. Give me one."* Wick makes a joke. She attacks.

Her fight is about your **electrons**, not your health: she lunges to take them, and her siphon drags you towards her and strips them one at a time — and when you have none left she starts taking health instead, which is the argument being made. She is drawn as chlorine with seven electrons and a visible gap in the outer shell that she keeps turning towards you.

Beaten, she does not get up, and she apologises. She is the mouth the corruption rule comes out of — see **valence-corruption**. She cannot be near people yet, so she stays in the Sink, and Aqua promises to come back for her. *(She is Epic in the pull table, so she is also a character the player could one day summon.)*

**The record floor.** Four terminals still lit. A load report watching the current stop rather than leak. A behaviour note from a group-1 work crew who could not stop themselves and all used the same phrase afterwards. A damaged origin trace pointing at **SITE THREE, SALTMARCH** — group one, the Alkali Kingdom, Kess's people. And a plate that reads:

> **PROJECT AQUA — STATUS UNKNOWN**

Every line under the heading has been taken off with something sharp. The heading survived because it is stamped, not written. Wick says the quiet part: *somebody wrote your name down in a building you have never been in.*

> **Aqua:** *"...I don't know what that means."*

He is telling the truth, and that is worse. The slice now ends with a destination rather than a direction.

### The Alkali Kingdom — *planned, next*
Group 1: hydrogen, lithium, sodium, potassium and the rest. Explosive, fiery. **Tallow (Na) is from here**, and **Site Three, Saltmarch** is where the origin trace points.

Teaches a signature reaction: **an alkali metal + water**, which really does explode. Mechanically — bonding a group-1 metal with H and O produces an enormous blast that leaves **the metal at 1 HP**. Huge damage, and you nearly lose the character who paid for it. That is a genuinely different shape of move from anything in the game now, and it comes straight out of real chemistry.

It is also the **key to the seam** at the foot of the cliff, so learning it sends you back to the very first cliff you ever climbed — if you remembered it was there.

Kess was potassium. This kingdom is her home. And corruption turns group-1 atoms into matches, so it is the worst possible place for this to have started.

### The Kingdom of Fluidity — *planned*
Liquid at room temperature. **King Mercury** rules it. Mercury is already Legendary in the pull table, so he can be summoned out of his own throne room, which is a good scene waiting to happen. It is what the party is looking down at from the top of the Spine.

### The Noble Gas Council — *planned, near endgame*
Secretive and very powerful. They keep the peace and refuse to fight — which is exactly what noble gases do, in a game whose central verb is bonding.

**They invite Lume to join**, because the previous helium on the council went missing. Given that atoms are currently decaying into nothing, a missing council member is not a coincidence — and corruption makes a noble gas stop answering, which is a much darker reason for a disappearance.

---

## THE ANTIMATTER WOMAN

The villain. She appears once so far, in Aqua's memory, as a silhouette: everything behind her is lit and she is the shape that is missing from it. She knew his name and was telling him to put something down.

She is unnamed on purpose for now. What matters is that she is the **opposite of everything the game is about** — the game's whole verb is bonding, combining, becoming more; she is the absence where matter should be.

---

## THE SHAPE THAT WORKS

Every region from here on should be built the way the Spine and the Ionworks are:

- **Gate it on the cast, not on twitch.** A stretch that only Wick's double jump opens, a wall only water climbs, a door that only a taker or only a giver can charge. That makes the roster matter and rewards having pulled somebody.
- **Punish overshooting, not landing.** Teeth go on the lip you never need.
- **Say as little as possible.** The party names the danger once and then shuts up; the level does the rest. Chemistry is taught by being made to do it, never by being told it.
- **Leave one door you cannot open.** The mechanic that opens it is taught somewhere else, and nobody mentions either.
- **Every enemy used to be somebody, and the game should keep proving it.** Kess. The radicals. The spikes on the Spine. Brine.

---

## Places still to invent

Sean adds these as he thinks of them. The pattern that works: a kingdom is a *property* of a group of elements, made literal, with one character who embodies it and one mechanic it teaches — and, where possible, one door somewhere back down the map that its mechanic unlocks, left unmentioned for the player to remember.
