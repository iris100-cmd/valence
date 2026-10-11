extends RefCounted
## The story: the prototype's beats[] and everything they lean on — the
## lesson hold, prompts, the people (NPCs), Fen's map, ensureWorld() and the
## world it furnishes, skipping to a beat the way a save load does, and the
## end. Static functions taking the Sim first, like combat.gd.
##
## Each beat is a pair, enter_N and check_N, ported line for line and kept
## next to each other; run_beats calls them by number. Dialogue is written
## out here so the story reads as a script — tests/test_story.gd holds every
## line of it to reference/story.json's extraction of the prototype's say()
## calls, so a typo here fails a test. The world's furniture (terminals,
## deposits, the townsfolk) is read from that file's `content`, never retyped.
##
## Callbacks that run when a conversation ends take the Sim as their argument
## rather than capturing it (a lambda holding the Sim, held by the Sim, leaks).

const Data := preload("res://core/data.gd")
const Machinery := preload("res://core/sim/machinery.gd")
const Foes := preload("res://core/sim/foes.gd")

const COUNT := 44


static func say(s, lines: Array, after: Variant = null) -> void:
	Machinery.say(s, lines, after)


static func content() -> Dictionary:
	return Data.story().content


# ═══ prompts ══════════════════════════════════════════════════════════════
# The prototype's prompt is a line of HTML (<b>keys</b> <em>what for</em>),
# shown until hidden; it stays as that HTML here and the HUD renders it.

static func show_prompt(s, html: String) -> void:
	s.prompt_html = html
	s.prompt_on = true


static func hide_prompt(s) -> void:
	s.prompt_on = false


# ═══ the lesson hold ══════════════════════════════════════════════════════
# While the game is teaching something you actually have to DO — bond,
# summon, arrange the party — it puts a soft membrane across the road. You
# keep every bit of control inside it; you just cannot walk out of the lesson
# and leave the boss fight behind you. It lifts the moment the beat is
# satisfied.

static func set_hold(s, x0: float, x1: float, why: String) -> void:
	if s.hold != null and s.hold.x0 == x0 and s.hold.x1 == x1:
		s.hold.why = why if why != "" else s.hold.why
		return
	s.hold = {"x0": x0, "x1": x1, "why": why, "bump": 0.0, "side": 1, "nag": 0.0, "armed": false, "baseY": null}


static func clear_hold(s) -> void:
	s.hold = null


static func apply_hold(s, dt: float) -> void:
	var hold: Variant = s.hold
	if hold == null:
		return
	var p = s.player
	# a lesson holds you to a stretch of ROAD. Underground there is no road to
	# hold you to, and every way back up out of the Underside comes out behind
	# the lesson you were in, so nothing can be skipped by going down.
	if p.y > s.FLOOR_Y + 80:
		return
	hold.bump = maxf(0.0, hold.bump - dt * 2.2)
	hold.nag = maxf(0.0, hold.nag - dt)
	var L: float = hold.x0
	var R: float = hold.x1 - p.w
	# the back edge only arms once you have actually walked in past it, so a
	# respawn at a node behind the lesson never yanks you forwards
	if p.x >= L:
		hold.armed = true
	if p.grounded:
		hold.baseY = p.y + p.h            # so it stands on your floor
	if p.x > R + 600:                     # put there by something else
		s.hold = null
		return
	var hit := 0
	if hold.armed and p.x < L:
		p.x = L
		if p.vx < 0:
			p.vx = 0.0
		hit = -1
	elif p.x > R:
		p.x = R
		if p.vx > 0:
			p.vx = 0.0
		hit = 1
	if hit != 0:
		hold.side = hit
		if hold.bump < 0.25:
			s.sfx("hold_bump")
			for i in 5:
				s.P(hold.x1 if hit > 0 else hold.x0, p.y + s.rnd(2, 24),
					-hit * s.rnd(20, 70), s.rnd(-50, 20), 0.35, 2.2, "#8ff3ff", 60)
		hold.bump = 1.0
		if hold.nag <= 0 and hold.why != "":
			hold.nag = 3.2
			s.toast(hold.why)


# ═══ "is the room clear?" means the room the PLAYER is in ═══════════════

static func room_clear(s) -> bool:
	var px: float = s.player.x + 11
	return not s.enemies.any(func(e): return absf((e.x + e.w / 2) - px) < 1200 and (e.y + e.h) - s.player_floor < 150)


# ═══ NPCs — atoms that are not enemies ════════════════════════════════════

static func add_npc(s, o: Dictionary) -> void:
	if o.has("id") and s.npcs.any(func(n): return n.get("id") == o.id):
		return
	var n := {"x": 0.0, "y": s.FLOOR_Y - 26, "r": 16.0, "decay": 0.0, "ph": s.rnd(0, 6.3), "gone": 0.0}
	n.merge(o.duplicate(true), true)
	if s.talked_npcs.has(n.get("id")):
		n.talked = true
	s.npcs.append(n)


## Persistent cast, kept OUT of beat.enter() so a loaded file can rebuild them.
## A beat that spawns people spawns them through here.
static func add_townsfolk(s) -> void:
	for n in content().townsfolk:
		add_npc(s, n)


static func add_kess(s) -> void:
	add_npc(s, content().kess)


## A hundred electrons is a lot early and nothing later, which is the point:
## she is worth coming back for.
static func sell_map(s) -> void:
	if s.has_map:
		say(s, [["fen", "Still walking it, then."],
			["fen", "Anywhere you have not been yet is blank. That is not me being lazy. I have not been there either."]])
		return
	if s.electrons < s.MAP_COST:
		say(s, [["fen", "A hundred electrons."],
			["aqua", "That's everything I have."],
			["fen", "It was everything I had, too. I spent four years walking it and I drew it as I went."],
			["fen", "Come back when you can afford it. I am not going anywhere — I have been everywhere."]])
		return
	s.electrons -= s.MAP_COST
	s.has_map = true
	s.hud_fx("loss")
	s.sfx("gate")
	var p = s.player
	for i in 26:
		s.P(p.x + 11, p.y + 13, s.rnd(-140, 140), s.rnd(-220, -40), s.rnd(0.5, 1.1), 3, "#ffcf7a", 300)
	say(s, [["fen", "A hundred. Thank you."],
		["fen", "It is not finished. Nobody's is. It fills in as you walk — what you have seen is on it, and what you have not is blank."],
		["wick", "Is the spine on it?"],
		["fen", "The bottom of the spine is on it. I got about a third of the way up and decided I liked being alive."],
		["aqua", "Thank you."],
		["fen", "Come back and tell me what is up there. I will draw it in."]],
		func(s2): s2.toast("press N for the map"))


## Belt and braces: a missing townsperson is a soft-lock, so once a second the
## world checks that everyone who should exist does. ensureWorld is
## idempotent, so this costs nothing and cannot double anybody up.
static func update_npcs(s, dt: float) -> void:
	s.heal_t -= dt
	if s.heal_t <= 0:
		s.heal_t = 1.0
		if s.ensure_on:
			ensure_world(s)
	var p = s.player
	for n in s.npcs:
		n.ph += dt
		var wants: bool = n.has("shop") or (n.has("talk") and not n.get("talked", false))
		n.near = wants and not s.dlg_active and p.dead <= 0 \
			and absf(p.x + 11 - n.x) < 74 and absf(p.y + 13 - n.y) < 84
		if n.near and s.input.just("talk"):
			n.near = false
			s.sfx("npc_talk")
			if n.get("shop") == "map":
				sell_map(s)
			else:
				n.talked = true
				s.talked_npcs[n.id] = true
				say(s, n.talk)
		if n.gone > 0:
			n.gone = maxf(0.0, n.gone - dt)
		if n.decay > 0 and s.fxr() < dt * (14 + n.decay * 26):
			var a: float = s.rnd(0, 6.283)
			var r: float = n.r + s.rnd(6, 26)
			s.P(n.x + cos(a) * r, n.y + sin(a) * r * 0.7,
				cos(a) * s.rnd(30, 110), s.rnd(-90, -20), s.rnd(0.6, 1.3), s.rnd(2, 4),
				"#b45cff" if s.fxr() < 0.4 else "#8fb6cc", -20)
	s.npcs = s.npcs.filter(func(n): return not n.get("dead", false) or n.gone > 0)


# ═══ what is off the path, and what should simply BE there ═══════════════

## None of this is on the way to anything. Every one of these sits at the end
## of a branch that stops, and the reward for walking it is electrons and
## somebody's handwriting.
static func add_world_content(s) -> void:
	var c := content()
	if s.deposits.is_empty():
		for d in c.deposits:
			Machinery.add_deposit(s, d)
	for t in c.terminals.always:
		Machinery.add_terminal(s, t.duplicate(true))
	if s.beat >= 33:
		for t in c.terminals.works:
			Machinery.add_terminal(s, t.duplicate(true))


## The record floor. Three logs give you the shape of what went wrong, and the
## fourth has his name on it.
static func add_records(s) -> void:
	for t in content().terminals.records:
		Machinery.add_terminal(s, t.duplicate(true))


## Anything that should simply BE there at this point in the story. Safe to
## call at any time — every spawn in it is idempotent.
static func ensure_world(s) -> void:
	add_world_content(s)
	# the Underside is not empty. Stocked once, and then it looks after itself
	# through the normal respawn queue like everywhere else.
	if not s.under_stocked and s.beat >= 12:
		s.under_stocked = true
		Foes.stock_underside(s)
	if s.beat >= 39:
		add_records(s)
	if s.beat >= 39:
		add_npc(s, content().brine)
	if s.beat >= 33:
		s.works_open = true
	if s.beat >= 25:
		add_townsfolk(s)
	if s.beat == 20:
		add_kess(s)


# ═══ running the script ═══════════════════════════════════════════════════

static var _me: Script


static func _call(name: String, args: Array) -> Variant:
	if _me == null:
		_me = load("res://core/sim/story.gd")
	return Callable(_me, name).callv(args)


static func run_beats(s, dt: float) -> void:
	if s.beat >= COUNT:
		return
	if not s.beat_started[s.beat]:
		s.beat_started[s.beat] = true
		s.beat_entered = false
		_call("enter_%d" % s.beat, [s])
	if _call("check_%d" % s.beat, [s, dt]):
		clear_hold(s)          # the lesson is done — the road opens again
		s.beat += 1
		if s.beat >= COUNT:
			finish(s)


static func finish(s) -> void:
	s.state = "end"
	s.save_game()
	hide_prompt(s)
	s.flash_screen(0.85)
	s.sfx("finish")


## fast-forward the script, the way a load does: everything before is done,
## the current beat is entered again with the talking skipped, and ensureWorld
## puts back whatever an earlier beat had put in the world
static func skip_to(s, n: int) -> int:
	s.beat = clampi(n, 0, COUNT - 1)
	for i in COUNT:
		s.beat_started[i] = i < s.beat
	s.dq = []
	s.dq_after = null
	s.dlg_active = false
	s.d_line = null
	clear_hold(s)
	s.beat_entered = false
	s.beat_t = 0.0
	s.loading = true
	s.beat_started[s.beat] = true
	_call("enter_%d" % s.beat, [s])
	ensure_world(s)
	s.loading = false
	return s.beat


static func radical(s, x: float, y: float) -> void:
	s.enemies.append(Foes.make_radical(s, x, y))


static func drifter(s, x: float, y: float) -> void:
	s.enemies.append(Foes.make_drifter(s, x, y))


# ═══ THE BEATS ════════════════════════════════════════════════════════════

# 0 — wake
static func enter_0(s) -> void:
	s.beat_t = 0.0
	Machinery.add_node(s, 300)

static func check_0(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 1.1 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["narr", "A cave, somewhere deep. The only light down here is the light Aqua is giving off himself."],
			["aqua", "It's cold."],
			["aqua", "Where am I?"],
			["aqua", "And… who am I? I can't remember anything."]
		])
	return s.beat_entered and not s.dlg_active


# 1 — move
static func enter_1(s) -> void:
	show_prompt(s, "<b>A</b> <b>D</b> &nbsp;or&nbsp; <b>&larr;</b> <b>&rarr;</b> &nbsp;&nbsp;<em>move</em>")

static func check_1(s, _dt: float) -> bool:
	return s.moved_dist > 150


# 2 — jump
static func enter_2(s) -> void:
	hide_prompt(s)

static func check_2(s, _dt: float) -> bool:
	if s.player.x > 690 and not s.beat_entered:
		s.beat_entered = true
		show_prompt(s, "<b>SPACE</b> &nbsp;&nbsp;<em>jump</em>")
	return s.player.x > 1180


# 3 — first fight
static func enter_3(s) -> void:
	hide_prompt(s)
	s.beat_entered = false
	Machinery.add_node(s, 1580, 404)            # up on the ledge, not on your path
	radical(s, 1700, 300)
	radical(s, 1850, 300)
	say(s, [
		["narr", "Something moves in the dark. It's an atom, but it's broken — bits of it keep coming loose."],
		["aqua", "That thing is missing an electron."],
		["aqua", "And it's staring at mine."]
	], func(s2): show_prompt(s2, "<b>LEFT CLICK</b> &nbsp;&nbsp;<em>gas slash &mdash; click again for the second swing</em>"))

static func check_3(s, _dt: float) -> bool:
	return not s.dlg_active and room_clear(s)


# 4 — electrons
static func enter_4(s) -> void:
	hide_prompt(s)
	s.beat_t = 0.0

static func check_4(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 1.0 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["aqua", "Its electrons floated over to me when it died."],
			["aqua", "I can pick them up. I think I'm supposed to be holding them."]
		])
	return s.beat_entered and not s.dlg_active


# 5 — the first stable node
static func enter_5(s) -> void:
	s.beat_entered = false
	drifter(s, 2050, 250)
	drifter(s, 2320, 200)
	say(s, [
		["narr", "There's a crystal in the rock ahead. Six points, all still joined — nothing has come loose from it."],
		["aqua", "That one isn't broken."],
		["narr", "It's a stable node. Stand in one and your whole party heals to full. It saves your progress too."]
	], func(s2): show_prompt(s2, "<em>stand in the node to heal and save</em>"))

static func check_5(s, _dt: float) -> bool:
	return s.player.x > 2520


# 6 — flare unlock
static func enter_6(s) -> void:
	hide_prompt(s)
	Machinery.add_node(s, 2230, 295)            # up on the high platform
	radical(s, 2760, 280)
	radical(s, 2900, 280)
	radical(s, 3040, 280)
	drifter(s, 2860, 200)
	s.flare_unlocked = true
	say(s, [
		["aqua", "There's something inside me. Under the shell."],
		["aqua", "It's been pushing this whole time and I never noticed."],
		["narr", "Hydrogen is the fuel stars burn. There is a little of that in him."]
	], func(s2): show_prompt(s2, "<b>RIGHT CLICK</b> &nbsp;&nbsp;<em>fusion flare &mdash; long cooldown, use it well</em>"))

static func check_6(s, _dt: float) -> bool:
	return not s.dlg_active and room_clear(s)


# 7 — after flare
static func enter_7(s) -> void:
	hide_prompt(s)
	s.beat_entered = false
	s.beat_t = 0.0

static func check_7(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 0.8 and not s.beat_entered:
		s.beat_entered = true
		say(s, [["aqua", "That came from inside me. Nobody taught me how to do that."]])
	return s.beat_entered and not s.dlg_active


# 8 — the ions
static func enter_8(s) -> void:
	s.ions.append({"x": 3245.0, "y": 300.0, "got": false, "ph": 0.0})
	s.ions.append({"x": 3325.0, "y": 300.0, "got": false, "ph": 1.7})
	say(s, [
		["aqua", "Something up on that shelf is warm."],
		["narr", "Two bare protons, sitting where somebody dropped them. They are called H&#8314; ions."],
		["narr", "A proton on its own is only half an atom. Give it electrons and it becomes a person."]
	], func(s2): show_prompt(s2, "<em>walk over the H&#8314; ions</em>"))
	set_hold(s, 2450, 3420, "take the two H⁺ ions first")

static func check_8(s, _dt: float) -> bool:
	return s.hplus >= 2


# 9 — the first summons
static func enter_9(s) -> void:
	hide_prompt(s)
	s.summon_unlocked = true
	set_hold(s, 2450, 3420, "press G and spend the two ions")
	s.forced_pulls = ["wick", "oxa"]
	say(s, [
		["aqua", "They're pulling at me. Like they want to be finished."],
		["narr", "An H&#8314; ion is an atom with a hole in it. Fill the hole and it does not make somebody new."],
		["narr", "It reaches out, finds somebody who already exists, and brings them here."],
		["narr", "They will keep. You can hold on to H&#8314; and spend it whenever you want to."]
	], func(s2): show_prompt(s2, "<b>G</b> &nbsp;&nbsp;<em>summon &mdash; you have <b>2</b> H&#8314;</em>"))

static func check_9(s, _dt: float) -> bool:
	return not s.dlg_active and s.gacha == null and not s.summon_open and s.roster.size() >= 3


# 10 — they arrive, from somewhere else entirely
static func enter_10(s) -> void:
	s.beat_entered = false
	hide_prompt(s)
	say(s, [
		["wick", "WHAT."],
		["wick", "What— where am I? I was ON A ROOF. I was on a roof about thirty seconds ago."],
		["oxa", "You were in the middle of a sentence, in my case."],
		["aqua", "I'm sorry — I don't know what I did. There were two of those warm things and then you were here."],
		["oxa", "You called us. That is what a filled ion does. It finds someone and it fetches them."],
		["wick", "It FETCHED me?"],
		["oxa", "Yes. It fetched me too, and I was busy."],
		["wick", "…okay. Okay, that's the coolest thing that has ever happened to me."],
		["wick", "I'm Wick, by the way. Hydrogen, same as you, and much faster."],
		["oxa", "Oxa. Oxygen, eight protons. Slower than either of you and I hit much harder."],
		["aqua", "Can I send you back?"],
		["oxa", "Not that I know of. So we may as well work out where we are."],
		["oxa", "You can switch between the three of us whenever you want."]
	])

static func check_10(s, _dt: float) -> bool:
	return not s.dlg_active


# 11 — swapping
static func enter_11(s) -> void:
	Machinery.add_node(s, 3380)
	radical(s, 3560, 280)
	radical(s, 3700, 280)
	radical(s, 3840, 280)
	drifter(s, 3660, 210)
	show_prompt(s, "<b>1</b> <b>2</b> <b>3</b> &nbsp;or&nbsp; <b>TAB</b> &nbsp;&nbsp;<em>swap &mdash; each of them fights differently</em>")

static func check_11(s, _dt: float) -> bool:
	return s.swap_count > 0 and room_clear(s)


# 12 — Wick's step
static func enter_12(s) -> void:
	hide_prompt(s)
	s.beat_entered = false

static func check_12(s, _dt: float) -> bool:
	if s.player.x > 3880 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["aqua", "I can't jump that."],
			["wick", "You can't. I can."],
			["wick", "I'm the lightest thing there is, Aqua. I get a second jump in mid-air."],
			["oxa", "Switch to him — press 2. Then jump, and jump again before you land."],
			["wick", "It's how I get on roofs. It's how I was ON a roof, before somebody fetched me."]
		], func(s2): show_prompt(s2, "<b>2</b> &nbsp;<em>swap to Wick &mdash; he can jump twice</em>"))
	return s.beat_entered and not s.dlg_active and s.player.x > 4090


# 13 — the first bond
static func enter_13(s) -> void:
	hide_prompt(s)
	s.beat_entered = false
	s.beat_t = 0.0
	Machinery.add_node(s, 4120)
	s.bond_unlocked = true
	radical(s, 4260, 280)
	radical(s, 4420, 280)
	radical(s, 4560, 280)
	drifter(s, 4380, 210)
	say(s, [
		["oxa", "Stop. The three of us together — can you feel that?"],
		["oxa", "Two hydrogens and one oxygen. That isn't a group, Aqua. That's water."],
		["wick", "Hang on. All three of us at once? Inside the same thing?"],
		["oxa", "Yes. You don't stand next to it — you go in. You're one of the two hydrogens."],
		["aqua", "And then what am I?"],
		["oxa", "Water, for a little while. It costs ten electrons. Press B to do it."]
	])
	# the boss gate is at 4700 — nobody walks into it having skipped this
	set_hold(s, 4040, 4640, "become water once before you go on")

static func check_13(s, dt: float) -> bool:
	s.beat_t += dt
	var cost: int = int(s.CMAP.water.cost)
	if not s.dlg_active:
		if s.electrons < cost and room_clear(s) and s.beat_t > 2:
			s.beat_t = 0.0
			radical(s, 4300 + s.rndg(-70, 70), 260)
			radical(s, 4460 + s.rndg(-70, 70), 260)
		show_prompt(s, "<b>B</b> &nbsp;&nbsp;<em>bond &mdash; 2 H + 1 O, 10 e&#8315;</em>" if s.electrons >= cost
			else "<em>break radicals for electrons &mdash; you need <b>%d</b> more</em>" % (cost - s.electrons))
	return s.player.form != "H"


# 14 — after the bond
static func enter_14(s) -> void:
	hide_prompt(s)
	s.beat_entered = false
	s.beat_t = 0.0
	set_hold(s, 4040, 4640, "")

static func check_14(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 1.4 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["aqua", "That was all three of us at once."],
			["oxa", "No. That was one of us. That's the whole point."],
			["oxa", "Save your electrons. You're going to want to do that again very soon."]
		])
	return s.beat_entered and not s.dlg_active


# 15 — the gate
static func enter_15(s) -> void:
	s.beat_entered = false
	Machinery.add_node(s, 4620, 380)

static func check_15(s, _dt: float) -> bool:
	if s.player.x > 4740 and not s.beat_entered:
		s.beat_entered = true
		s.gate_closed = true
		s.sfx("gate")
		s.shake_it(16, 0.5)
		s.boss = Foes.make_boss(s, 5300, 280)
		s.boss_bar.lvl = "Lv %d" % (s.boss.lvl if s.boss != null else int(s.BOSS_LVL.ox))
		s.boss_bar.on = true
		s.sfx("boss")
		say(s, [
			["ox", "Three of you. Generous."],
			["ox", "Do you know what you are, little hydrogen? You're spare change."],
			["aqua", "I don't know what I am."],
			["aqua", "But I know I'm not yours."],
			["oxa", "Aqua — if this goes badly, bond. Don't save it for a better moment."]
		])
	return s.beat_entered and not s.dlg_active


# 16 — the fight
static func enter_16(s) -> void:
	s.beat_entered = false

static func check_16(s, _dt: float) -> bool:
	return s.boss != null and s.boss.dead


# 17 — two more called
static func enter_17(s) -> void:
	s.gate_closed = false
	s.boss_bar.on = false
	Machinery.add_node(s, 5150)
	s.forced_pulls = ["lume", "kohl"]
	s.beat_t = 0.0
	s.beat_entered = false

static func check_17(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 1.2 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["narr", "It falls apart the same way it lived — piece by piece, until there's nothing left."],
			["aqua", "It wanted our electrons. Not to use them. Just so we wouldn't have them."],
			["oxa", "That's all it was for."],
			["wick", "Hey — it was sitting on something. Two more of the warm ones."],
			["narr", "Two H&#8314; ions. It took them off somebody who isn't here to want them back."],
			["oxa", "Fill them and two more people get pulled out of their day. Be ready to apologise."]
		], func(s2): show_prompt(s2, "<em>take the ions, then <b>G</b> to summon</em>"))
		set_hold(s, 4760, 5620, "take the two ions and press G")
	return s.beat_entered and not s.dlg_active and s.roster.size() >= 5


# 18 — who turned up
static func enter_18(s) -> void:
	hide_prompt(s)
	s.beat_entered = false
	set_hold(s, 4760, 5620, "press P and set your party first")
	say(s, [
		["lume", "…Wick."],
		["wick", "LUME! Hi! Look where I am!"],
		["lume", "Wick, I have been looking for you for two days. Where have you—"],
		["lume", "…where are we?"],
		["aqua", "A cave. I'm sorry. I did that."],
		["lume", "I see. Hello. Lume. Helium, and apparently the person responsible for him."],
		["kohl", "Kohl."],
		["wick", "That's it? That's the whole introduction?"],
		["kohl", "Carbon. Four bonds. I was asleep."],
		["oxa", "Five of us now, and four is the most that can be out at once. Somebody sits out."],
		["aqua", "Does sitting out stop them bonding?"],
		["oxa", "No. Bonding uses everything you own, on the bench or not. The party is only who fights."]
	], func(s2): show_prompt(s2, "<b>P</b> &nbsp;&nbsp;<em>arrange the party &mdash; field, bench and reorder</em>"))

static func check_18(s, _dt: float) -> bool:
	return not s.dlg_active and s.party_menu_open


# 19 — out of the dark
static func enter_19(s) -> void:
	s.beat_entered = false

static func check_19(s, _dt: float) -> bool:
	if not s.party_menu_open and s.beat_entered:
		hide_prompt(s)
	if s.player.x > 5760 and not s.beat_entered:
		s.beat_entered = true
		hide_prompt(s)
		Machinery.add_node(s, 5820)
		say(s, [
			["narr", "The cave just stops. Outside it, there's a sky."],
			["aqua", "So there is an outside."],
			["wick", "Oh, thank goodness. I know where we are."],
			["lume", "Do you?"],
			["wick", "No. But it looks like a place I might know."]
		])
	return s.beat_entered and not s.dlg_active


# 20 — Kess
static func enter_20(s) -> void:
	s.beat_entered = false
	add_kess(s)

static func check_20(s, _dt: float) -> bool:
	if s.player.x > 6230 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["narr", "Someone is sitting against the rock. Electrons are drifting off her, and they are not coming back."],
			["aqua", "Hey — you're losing your electrons!"],
			["kess", "I know. It's alright. That part is meant to happen."],
			["kess", "I'm potassium. Nineteen protons. I've been unstable since the day I was made — that's just what I am."],
			["kess", "I'm supposed to fall apart. And when I do, I'm supposed to turn into calcium."],
			["aqua", "Turn into it?"],
			["kess", "That's how it works. You come apart, and you wake up as something else. Calcium becomes bone."],
			["kess", "That's the deal. You decay, and it turns you into something new."],
			["oxa", "Then why are you still sitting here?"],
			["kess", "Because it isn't working any more. I fall apart, and nothing catches me."],
			["kess", "No calcium. No bone. I just get smaller. And then whatever is left of me gets up angry."],
			["aqua", "Gets up?"],
			["wick", "Aqua. The things in the cave."],
			["kess", "Yes. Those were people."],
			["aqua", "Then we'll stop it. Whoever is doing this — how long do you have?"],
			["kess", "Long enough to give you these. I'd been saving them for when I changed."],
			["narr", "Ten H&#8314; ions. Enough to call ten people to your side."],
			["kess", "I won't need them now. Go and find out who broke it."],
			["aqua", "I don't even know who I am."],
			["kess", "Neither did I. I was going to find out on the day I became bone."],
			["kess", "Nobody knows, Aqua. You just have to still be here when it happens."],
			["lume", "…Wick. Firstlight is up on the shelf. We should go home and tell them."],
			["wick", "Yeah. Yeah, we should."]
		], func(s2): _kess_goes(s2))
	return s.beat_entered and not s.dlg_active


static func _kess_goes(s) -> void:
	for k in s.npcs:
		if k.get("id") == "kess":
			k.dead = true
			k.gone = 1.6
			break
	s.hplus += 10
	for i in 26:
		var a: float = s.rnd(0, 6.283)
		s.P(6330 + cos(a) * 20, s.FLOOR_Y - 20 + sin(a) * 16,
			cos(a) * s.rnd(40, 150), s.rnd(-200, -40), s.rnd(0.8, 1.6), s.rnd(2, 4), "#e5b8ff", -10)
	s.ring(6330, s.FLOOR_Y - 20, "#e5b8ff", 8, 130, 0.9)
	s.sfx("kess")
	s.toast("+10 H⁺ — she was saving them")
	show_prompt(s, "<b>G</b> &nbsp;&nbsp;<em>summon &mdash; a ten-pull costs 10 H&#8314;</em>")


# 21 — the road to the cliff
static func enter_21(s) -> void:
	s.beat_entered = false
	Machinery.add_node(s, 6180, 410)
	radical(s, 6620, 280)
	radical(s, 6900, 280)
	drifter(s, 6760, 240)

static func check_21(s, _dt: float) -> bool:
	if not s.summon_open and s.gacha == null and not s.beat_entered and s.player.x > 6480:
		s.beat_entered = true
		hide_prompt(s)
	return s.player.x > 7000


# 22 — the cliff
static func enter_22(s) -> void:
	s.beat_t = 0.0
	say(s, [
		["narr", "The rock goes straight up. No ledges, no cracks, nothing to grab."],
		["wick", "That's the shelf. Firstlight is right on top of that."],
		["aqua", "Can we get up it?"],
		["wick", "Not this side. Nobody comes up this side, that's rather the point of it."],
		["kohl", "I can jump once. It's embarrassing."],
		["oxa", "Then we go up as water. Water climbs, Aqua. Water will climb a sheet of glass."],
		["oxa", "One end of a water molecule sticks to the wall and the other end doesn't. That's all it takes."]
	])
	set_hold(s, 6420, 7400, "become water — water is what climbs")

static func check_22(s, dt: float) -> bool:
	s.beat_t += dt
	var cost: int = int(s.CMAP.water.cost)
	if not s.dlg_active:
		if s.electrons < cost and room_clear(s) and s.beat_t > 2:
			s.beat_t = 0.0
			radical(s, 6700 + s.rndg(-70, 70), 260)
			radical(s, 6900 + s.rndg(-70, 70), 260)
		show_prompt(s, "<b>B</b> &nbsp;&nbsp;<em>bond &mdash; then hold into the wall</em>" if s.electrons >= cost
			else "<em>break radicals for electrons &mdash; you need <b>%d</b> more</em>" % (cost - s.electrons))
	return s.player.form != "H"


# 23 — the climb
static func enter_23(s) -> void:
	show_prompt(s, "<em>hold <b>&rarr;</b> against the wall &mdash; polarity does the rest</em>")
	s.beat_t = 0.0
	set_hold(s, 6420, 7400, "")

static func check_23(s, dt: float) -> bool:
	s.beat_t += dt
	var p = s.player
	if p.form == "H" and p.y > 400 and s.electrons < int(s.CMAP.water.cost) \
			and room_clear(s) and s.beat_t > 2:
		s.beat_t = 0.0
		radical(s, 6740 + s.rndg(-70, 70), 260)
		radical(s, 6900 + s.rndg(-70, 70), 260)
	return p.x > 7120 and p.y + p.h < s.LEDGE_Y + 6


# 24 — the shelf
static func enter_24(s) -> void:
	hide_prompt(s)
	Machinery.add_node(s, 7220, s.LEDGE_Y)
	s.enemies = s.enemies.filter(func(e): return e.get("under", false) or e.y < s.LEDGE_Y)
	radical(s, 7320, 100)
	drifter(s, 7420, 150)
	s.beat_entered = false
	s.beat_t = 0.0

static func check_24(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 0.6 and not s.beat_entered:
		s.beat_entered = true
		say(s, [["aqua", "Every one of these used to be somebody. Didn't they."],
			["oxa", "Every one of them was waiting to turn into something else."],
			["wick", "…I wish I hadn't asked."],
			["lume", "Wick. Look."]])
	return s.beat_entered and not s.dlg_active and room_clear(s) and s.player.x > 7560


# 25 — Firstlight, up on the shelf
static func enter_25(s) -> void:
	s.beat_entered = false
	add_townsfolk(s)

static func check_25(s, _dt: float) -> bool:
	if s.player.x > 7640 and not s.beat_entered:
		s.beat_entered = true
		show_prompt(s, "<b>E</b> &nbsp;&nbsp;<em>talk to the townspeople &mdash; look for the speech marks</em>")
		set_hold(s, 7200, 8460, "somebody here is waiting to talk to you — press E")
	# Bram and Pip are the two who actually have something to tell you
	if s.beat_entered and s.talked_npcs.has("bram") and s.talked_npcs.has("pip"):
		clear_hold(s)
	return s.player.x > 8480 and not s.dlg_active


# 26 — telling them what is happening
static func enter_26(s) -> void:
	hide_prompt(s)
	s.beat_entered = false
	s.beat_t = 0.0
	Machinery.add_node(s, 8520, s.TOWN_Y)

static func check_26(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 0.6 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["lume", "Bram. There's something in the cave under us."],
			["bram", "There always has been. That's why nobody goes in it."],
			["oxa", "It's taking atoms apart and leaving them like that. They were people, before."],
			["bram", "…that isn't supposed to happen. You come apart and you become the next thing. That's the arrangement."],
			["oxa", "Not any more. We met a potassium on the road who is never going to be bone."],
			["bram", "Kess."],
			["lume", "You knew her?"],
			["bram", "Everyone knew her. She used to come up here and complain about the wind."],
			["bram", "…go on, then. Whatever this is, somebody had better go and look at it."],
			["wick", "Obviously we're going. I got pulled into a cave by a stranger and it was the best day of my life."],
			["lume", "…then so am I. Somebody has to keep him alive."]
		])
	return s.beat_entered and not s.dlg_active


# 27 — Aqua says what he wants
static func enter_27(s) -> void:
	hide_prompt(s)
	s.beat_entered = false
	s.beat_t = 0.0
	Machinery.add_node(s, 8660, s.TOWN_Y)
	set_hold(s, 7620, 8880, "")   # the whole town stays behind you

static func check_27(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 1.1 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["aqua", "I want to say something before we go anywhere."],
			["aqua", "I woke up in a hole in the ground and I still don't know my own name. Not the one that's mine, anyway."],
			["aqua", "And every single thing that has attacked us was somebody first. Kess is going to be one of them."],
			["aqua", "I don't want to walk to the next safe place and sit in it. I want to go and find out."],
			["aqua", "Why decay stopped working. Who stopped it. And what I was before the cave."],
			["aqua", "I think those are the same question. I can't explain why I think that."],
			["aqua", "So I'm going. Up the spine, and then wherever that goes."],
			["aqua", "You were all pulled here by accident. None of you signed up for this. Do you want to come?"],
			["wick", "Yes."],
			["lume", "Wick, let him finish."],
			["wick", "He finished! He said do you want to come and I said yes!"],
			["lume", "…he's right, annoyingly. Yes."],
			["kohl", "I was asleep for a hundred years and I woke up in a fight. I may as well see it out."],
			["oxa", "I knew what my answer was before you started talking."],
			["oxa", "You should still have asked, though. So — yes."],
			["aqua", "Then let's go up."]
		], func(s2): show_prompt(s2, "<em>east, and up</em>"))
	return s.beat_entered and not s.dlg_active


# 28 — the foot of the spine
static func enter_28(s) -> void:
	s.beat_entered = false

static func check_28(s, _dt: float) -> bool:
	if s.player.x > 8790 and not s.beat_entered:
		s.beat_entered = true
		hide_prompt(s)
		say(s, [
			["narr", "The shelf ends. A shaft of broken rock goes up out of sight, and there is nothing kind in it."],
			["wick", "Nobody climbs the spine. That is not me being dramatic, that is just true."],
			["oxa", "Those white things are atoms as well. Lattice that came apart and set hard, pointing at the sky."],
			["aqua", "Do they hurt?"],
			["kohl", "Half of you, every time you touch one. It does not care how much you have left."],
			["lume", "And there is nowhere to rest between here and the top. So don't start unless you mean it."],
			["aqua", "I mean it."]
		], func(s2): show_prompt(s2, "<em>the spikes take half your health &mdash; there is no node until the summit</em>"))
	return s.beat_entered and not s.dlg_active


# 29 — the climb
static func enter_29(s) -> void:
	s.beat_t = 0.0                          # no stable node until the top
	# things in the shaft, so the climb is not only geometry
	drifter(s, 9080, 100)
	drifter(s, 9080, -180)
	radical(s, 9260, 180)

static func check_29(s, dt: float) -> bool:
	s.beat_t += dt
	return s.player.y + s.player.h < -574 and s.player.x > 9490


# 30 — the top
static func enter_30(s) -> void:
	hide_prompt(s)
	s.beat_entered = false
	s.beat_t = 0.0
	Machinery.add_node(s, 9700, s.SUMMIT_Y)

static func check_30(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 0.7 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["wick", "We climbed the spine. WE CLIMBED THE SPINE."],
			["lume", "You can tell Pip. Once. Then you can stop telling people."],
			["aqua", "What's down there?"],
			["oxa", "Silver, from here. It moves like water but it isn't water."],
			["oxa", "That's the Kingdom of Fluidity. Somebody there will know things."],
			["kohl", "Later. There's a building up here."],
			["wick", "There is NOT. Nobody has ever been up here."],
			["kohl", "Then somebody built it and left."]
		])
	return s.beat_entered and not s.dlg_active


# 31 — the Ionworks, and the thing that happens to Aqua in front of it
static func enter_31(s) -> void:
	s.beat_entered = false
	s.beat_t = 0.0

static func check_31(s, dt: float) -> bool:
	s.beat_t += dt
	var p = s.player
	if p.x > 6100 and p.x < 6470 and p.y < -1040 and not s.beat_entered:
		s.beat_entered = true
		set_hold(s, 9500, 10120, "")
		say(s, [
			["narr", "Low and long, running back along the plateau further than the light goes. Pipes come out of it and go nowhere."],
			["narr", "Letters over the door, worn almost flat: THE IONWORKS."],
			["lume", "My grandmother talked about this. It kept the current moving between the towns."],
			["lume", "So that nothing anywhere ever came apart for want of an electron."],
			["oxa", "Then it stopped, and here we all are."],
			["aqua", "I've been here."],
			["wick", "You what?"],
			["aqua", "I don't— I haven't. I don't know why I said that."]
		], func(s2): _memory_comes(s2))
	return s.beat_entered and not s.dlg_active and s.mem_pending


static func _memory_comes(s) -> void:
	Machinery.start_memory(s)
	s.mem_pending = true


# 32 — the memory
static func enter_32(s) -> void:
	s.beat_entered = false
	s.beat_t = 0.0
	s.mem_pending = false

static func check_32(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 0.9 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["mem", "— CONTAINMENT FAILING —"],
			["mem", "— CONTAINMENT FAILING —"],
			["mem", "Somebody is shouting. Everything is very bright and none of it is warm."],
			["voice", "AQUA. Put it down. AQUA, look at me—"],
			["mem", "There is a woman in the doorway."],
			["mem", "You cannot see her. You can see where she is not: everything behind her is lit, and she is the shape that is missing from it."],
			["mem", "Your hand is going out towards the machine."],
			["mem", "You are not deciding to do that."],
			["voice", "AQUA—"],
			["mem", "—"]
		], func(s2): Machinery.end_memory(s2))
	return s.beat_entered and not s.dlg_active and s.memory == null


# 33 — and he lies about it
static func enter_33(s) -> void:
	s.beat_entered = false
	s.beat_t = 0.0

static func check_33(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 1.2 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["oxa", "Aqua."],
			["oxa", "You stopped. You were standing there with your hand out."],
			["wick", "You were saying something. It wasn't words."],
			["aqua", "I'm fine."],
			["lume", "…are you."],
			["aqua", "Yes. It's the height. I'm fine."],
			["narr", "That is not true, and he knows it while he is saying it."],
			["kohl", "Door's open. After you."]
		], func(s2): _door_opens(s2))
	return s.beat_entered and not s.dlg_active


static func _door_opens(s) -> void:
	s.works_open = true
	show_prompt(s, "<em>inside</em>")


# 34 — what is happening in here
static func enter_34(s) -> void:
	s.beat_entered = false
	Machinery.add_node(s, 6350, s.WORKS_Y)

static func check_34(s, _dt: float) -> bool:
	if s.player.x > 6380 and not s.beat_entered:
		s.beat_entered = true
		hide_prompt(s)
		say(s, [
			["narr", "Rows of channels run off into the dark. A few still carry a bead of light. Most do not."],
			["oxa", "It's the same thing Kess had. This is just the size of a building."],
			["aqua", "Where are the electrons going?"],
			["oxa", "Nowhere. That's what's frightening about it. They aren't going anywhere, they're stopping."],
			["kohl", "The doors are still live, though. Look — that one's asking for something."],
			["oxa", "It's a charge lock. Positive plate. It will open for a negative one and nothing else."],
			["oxa", "Put a charge in the coil beside it and it will let go."],
			["wick", "And where do we get a charge?"],
			["oxa", "Out of the floor. There is one in that tap."],
			["oxa", "I'll take it. I always want one more than I have — that is the entire story of oxygen."],
			["wick", "And I'd rather not have it, so I can put one in. That's just me being hydrogen."],
			["oxa", "Yes. That's the whole of it. Whoever gives, gives; whoever takes, takes."]
		], func(s2): show_prompt(s2, "<b>E</b> &nbsp;&nbsp;<em>draw from the tap, then charge the coil &mdash; the door opens for the opposite</em>"))
	return s.beat_entered and not s.dlg_active


# 35 — the first door: a POSITIVE plate, so it wants a negative coil (Oxa)
static func enter_35(s) -> void:
	s.beat_entered = false

static func check_35(s, _dt: float) -> bool:
	if s.doors[0].open and not s.beat_entered:
		s.beat_entered = true
		hide_prompt(s)
		say(s, [
			["wick", "It just… let go."],
			["oxa", "Opposites. It is the least surprising thing in the world and it is also everything."]
		])
	return s.doors[0].open and not s.dlg_active


# 36 — the second door: NEGATIVE plate, wants a positive coil (a giver)
static func enter_36(s) -> void:
	s.beat_entered = false
	show_prompt(s, "<em>this one is negative &mdash; it wants the other sign</em>")

static func check_36(s, _dt: float) -> bool:
	if s.doors[1].open and not s.beat_entered:
		s.beat_entered = true
		hide_prompt(s)
	return s.doors[1].open


# 37 — into the Sink, and the shape at the back of it
static func enter_37(s) -> void:
	s.beat_entered = false
	s.beat_t = 0.0
	Machinery.add_node(s, 7700, s.WORKS_Y)

static func check_37(s, dt: float) -> bool:
	s.beat_t += dt
	if s.player.x > 7820 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["narr", "The channels all come together here and stop, like a river arriving at nothing."],
			["narr", "Something is crouched in the dark at the far end of the room, and it has been listening for a while."],
			["shade", "You have electrons."],
			["aqua", "…we do."],
			["shade", "Give me one."],
			["wick", "Wow. No hello, no how was the climb—"],
			["wick", "—we did climb the spine, by the way, which nobody does—"],
			["shade", "GIVE ME ONE."],
			["lume", "Wick. Move."]
		], func(s2): _brine_rises(s2))
	return s.beat_entered and not s.dlg_active


static func _brine_rises(s) -> void:
	s.boss = Foes.make_brine(s, 8500, s.WORKS_Y - 100)
	s.boss_bar.who = "A SHADOWY FIGURE"
	s.boss_bar.sub = "STARVING"
	s.boss_bar.lvl = "Lv %d" % (s.boss.lvl if s.boss != null else int(s.BOSS_LVL.brine))
	s.boss_bar.on = true
	s.sfx("boss")
	s.works_gate = true


# 38 — the fight
static func enter_38(s) -> void:
	s.beat_entered = false

static func check_38(s, _dt: float) -> bool:
	return s.boss != null and s.boss.dead


# 39 — she is not a monster, she is a chlorine atom having a very bad time
static func enter_39(s) -> void:
	s.works_gate = false
	s.boss_bar.on = false
	s.beat_entered = false
	s.beat_t = 0.0
	Machinery.add_node(s, 8120, s.WORKS_Y)
	add_npc(s, content().brine)

static func check_39(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 1.1 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["narr", "She does not get up. Seven electrons go round her, and the eighth place is empty, and she keeps turning it towards them like a sore tooth."],
			["brine", "…sorry."],
			["aqua", "You attacked us."],
			["brine", "I know. I know what I did."],
			["brine", "I'm chlorine. I have always been one short. Every chlorine that has ever existed has been one short — that is not a fault, that is what we ARE."],
			["brine", "You want one, you take one, you're done. It takes a second and then you never think about it again."],
			["brine", "Now I take one and it does not finish. It just starts again."],
			["oxa", "How long?"],
			["brine", "Long enough to strip this room. I pulled it out of the walls. I could hear it in there."],
			["brine", "I knew it was somebody's current. I did it anyway."],
			["kohl", "That's not corruption making you evil. That's corruption turning you up."],
			["brine", "Yes. That's it exactly. Nothing new was put in me."],
			["brine", "Whatever this is, it finds the thing you already were and it will not let you stop doing it."],
			["lume", "…then what happens to a helium."],
			["brine", "You stop answering. You get further and further away from everybody and you feel fine about it."],
			["brine", "And the group-one metals go off like matches. And the heavy ones come apart and cannot stop."],
			["aqua", "And oxygen?"],
			["oxa", "Burns everything it touches. Yes. I had worked that out."],
			["brine", "Don't go slowly. Whoever did this — the further in you get, the more you will be the worst version of yourselves."],
			["aqua", "Come with us."],
			["brine", "I can't be near people. Not yet."],
			["brine", "The record floor is through there. Somebody was writing all of this down."],
			["aqua", "Then we'll come back for you."],
			["brine", "…all right."]
		], func(s2): add_records(s2))
	return s.beat_entered and not s.dlg_active


# 40 — the third door: one coil each way, and the charges do not wait
static func enter_40(s) -> void:
	s.beat_entered = false
	show_prompt(s, "<em>two coils, one of each sign &mdash; and a charge will not sit still for long</em>")

static func check_40(s, _dt: float) -> bool:
	if s.doors[2].open and not s.beat_entered:
		s.beat_entered = true
		hide_prompt(s)
	return s.doors[2].open


# 41 — the record floor
static func enter_41(s) -> void:
	s.beat_entered = false
	s.beat_t = 0.0
	Machinery.add_node(s, 8780, s.WORKS_Y)

static func check_41(s, dt: float) -> bool:
	s.beat_t += dt
	if s.player.x > 8820 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["narr", "Terminals down both walls. Most are dark. Four are not."],
			["oxa", "Read them. All of them."]
		], func(s2): show_prompt(s2, "<b>E</b> &nbsp;&nbsp;<em>read the terminals</em>"))
	return s.beat_entered and not s.dlg_active and records_read(s)


## AMENDMENT — the record floor asks for its four. The prototype waited for
## EVERY terminal in the world to be read: the four logs here, and also the
## seventeen marks scratched into rock all over the map — one of them behind
## spikes at the bottom of the flooded pocket. Read the four you were told to
## read and the story stopped there for good; the end of the slice was out of
## reach. (Its own playthrough test never saw it: it called readAll().)
static func records_read(s) -> bool:
	if s.faithful:
		return s.terminals.all(func(t): return t.read)
	var ids: Array = content().terminals.records.map(func(t): return t.id)
	return ids.all(func(id): return s.read_logs.has(id))


# 42 — his name, on a wall, written by somebody else
static func enter_42(s) -> void:
	s.beat_entered = false
	s.beat_t = 0.0
	hide_prompt(s)

static func check_42(s, dt: float) -> bool:
	s.beat_t += dt
	if s.beat_t > 0.8 and not s.beat_entered:
		s.beat_entered = true
		say(s, [
			["narr", "Nobody says anything for a while."],
			["wick", "That's your name."],
			["aqua", "I know."],
			["wick", "No — that's your NAME, Aqua. Somebody wrote your name down in a building you've never been in."],
			["aqua", "...I don't know what that means."],
			["lume", "He's telling the truth. Look at him."],
			["oxa", "Saltmarch is in the Alkali Kingdom. Group one. Sodium, potassium — Kess's people."],
			["oxa", "Whoever wrote that file was working out of there."],
			["aqua", "Then that's where we go."],
			["aqua", "I want to know who knew my name before I did."],
			["kohl", "And what they wanted it for."]
		], func(s2): show_prompt(s2, "<em>on, to the Alkali Kingdom</em>"))
	return s.beat_entered and not s.dlg_active


# 43 — out
static func enter_43(s) -> void:
	Machinery.add_node(s, 9520, s.WORKS_Y)

static func check_43(s, _dt: float) -> bool:
	return s.player.x > 9640
