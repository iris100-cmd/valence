extends RefCounted
## The game, as a thing you can step. No nodes, no drawing, no Godot input:
## `step(dt)` advances one tick, the same way the prototype's step() did, and
## everything that draws or listens reads the state left behind.
##
## Being a plain object is what makes it testable — a test builds one, presses
## actions on `input`, and steps it a few thousand times in a fraction of a
## second, exactly as reference/golden.js stepped the prototype in lockstep.
##
## Ported from prototype/valence.html. Stage 1 is the world and moving
## through it: solids, one-ways, gratings, polarity climbing, crumbling
## ledges, breakable walls, gates, the camera, area names, swapping.

const Data := preload("res://core/data.gd")
const Player := preload("res://core/sim/player.gd")
const SimInput := preload("res://core/sim/sim_input.gd")
const Combat := preload("res://core/sim/combat.gd")
const Foes := preload("res://core/sim/foes.gd")
const Moves := preload("res://core/sim/moves.gd")
const Machinery := preload("res://core/sim/machinery.gd")

# ── constants, from the prototype ────────────────────────────────────────
var W := 960.0            # the view's width; a wider phone may change it (stage 1 decision)
var H := 540.0
var WORLD_W: float
var FLOOR_Y: float
var WORKS_Y: float
var TOWN_X0: float
var TOWN_X1: float
var CAM_TOP: float
var CAM_BOT: float
var SPD: float
var ACC: float
var FRI: float
var GRAV: float
var MAX_LEVEL: int
var MAX_PARTY: int

var CHARS: Dictionary
var CMAP := {}            # compounds by key
var AREAS: Array
var CLASSES: Dictionary
var STATUS: Dictionary
var ELEMENTS: Dictionary
var BOSS_LVL: Dictionary
var XP_KILL: Dictionary
var RESPAWN_SECS: float
var MAX_ENEMIES: int
var CARRY_SECS: float
var MAP_CELL: float
var UNDER_Y: float

# ── the world ────────────────────────────────────────────────────────────
var solids: Array = []
var doors: Array = []
var breakables: Array = []
var hazards: Array = []       # spikes and lasers' footprints — drawn now, they bite in stage 3
var GATE: Dictionary
var WORKS_GATE: Dictionary
var gate_closed := false
var works_gate := false
var crumbled_out := 0
var was_paused := false

# ── the party ────────────────────────────────────────────────────────────
var player := Player.new()
var roster: Array = ["aqua"]
var party: Array = ["aqua"]
var active := 0
var hp_pool := {}
var lvl_pool := {}
var xp_pool := {}
var swap_count := 0

# ── everything else a tick touches ───────────────────────────────────────
var input := SimInput.new()
var time := 0.0
var state := "play"
var hitstop := 0.0
var dlg_active := false
var slip_t := 0.0
var grate_hinted := false
var cam := 0.0
var cam_y := 0.0
var shake := 0.0
var shake_t := 0.0
var peak_y := 1e9
var area_key := ""
var area_t := 0.0
var area_now: Variant = null   # the area whose name is showing
var checkpoint := {"x": 180.0, "y": 400.0}

# ── fighting (stage 2) ───────────────────────────────────────────────────
# Enemies, bosses and everything thrown are Dictionaries with the
# prototype's own keys, so the ported code reads e.hp, e.st, b.vx as it did.
# A key the prototype might not have set is read with .get(key, default),
# the default chosen to behave like JavaScript's undefined in that spot.
var enemies: Array = []
var boss: Variant = null
var drops: Array = []
var ions: Array = []
var bolts: Array = []
var beams: Array = []
var zones: Array = []
var waves: Array = []
var warns: Array = []
var respawn_queue: Array = []
var buffs := {"dmg": 1.0, "def": 1.0, "dmgT": 0.0, "defT": 0.0, "redirect": null, "redirectT": 0.0}
var electrons := 0
var hplus := 0
var xp_tally := 0
var kill_tally := 0
var swing_count := 0
var beat := 41                  # the sandbox's beat; the story arrives in stage 4
var flare_unlocked := true
var bond_unlocked := true
var summon_unlocked := true
var safe_spot: Variant = null
## where the player is aiming, in world coordinates — the mouse on a PC,
## a stick on a controller. Only Vesper's basic attack reads it.
var aim := Vector2.ZERO

# ── the world's machinery (stage 3) ─────────────────────────────────────
var deposits: Array = []
var nodes: Array = []
var cutters: Array = []
var taps: Array = []
var coils: Array = []
var terminals: Array = []
var read_logs := {}
var near_thing: Variant = null      # what E would act on, if anything
var explored := {}                  # "c,r" map cells you've been near
var explore_t := 0.0
var has_map := false
var map_open := false
var memory: Variant = null          # {t, alarm} while the memory is playing
var works_open := false
var cut_freeze := false             # dev only: hold the cutters' cycle for a measurement
var player_floor := 0.0
var loading := false
# talking — the prototype's dq / dLine / dChars / dTimer / dDone
var dq: Array = []
var dq_after: Variant = null
var d_line: Variant = null
var d_chars := 0
var d_timer := 0.0
var d_done := false

# what the presentation layer picks up and clears: these never feed back in
var parts: Array = []
var toasts: Array = []
var sounds: Array = []

# Gameplay randomness and cosmetic randomness are kept apart, so adding a
# particle can never change what an enemy does. The prototype drew both from
# one Math.random; for parity tests const_random pins every draw from both to
# one value, exactly as reference/combat.js pins the prototype's.
var rng := RandomNumberGenerator.new()
var fx := RandomNumberGenerator.new()
var const_random := -1.0

## Deliberate differences from the prototype — bugs found while porting and
## fixed on purpose, each with its own test (PLAN.md lists them). `faithful`
## switches every one of them off, so the parity tests and the screenshot
## comparison can still hold the port to the prototype exactly.
var faithful := false


## a gameplay roll in [0, 1) — the prototype's Math.random() where it decided something
func rand() -> float:
	return const_random if const_random >= 0 else rng.randf()


## the prototype's rnd(a, b) where the result decided something
func rndg(a: float, b: float) -> float:
	return a + rand() * (b - a)


## the prototype's pick(list)
func pick(a: Array) -> Variant:
	return a[int(rand() * a.size())]


## a cosmetic roll — where Math.random only moved paint
func fxr() -> float:
	return const_random if const_random >= 0 else fx.randf()


func _init(faithful_ := false) -> void:
	faithful = faithful_
	var w: Dictionary = Data.world()
	var c: Dictionary = w.constants
	WORLD_W = c.WORLD_W
	FLOOR_Y = c.FLOOR_Y
	WORKS_Y = c.WORKS_Y
	TOWN_X0 = c.TOWN_X0
	TOWN_X1 = c.TOWN_X1
	CAM_TOP = c.CAM_TOP
	CAM_BOT = c.CAM_BOT
	SPD = c.SPD
	ACC = c.ACC
	FRI = c.FRI
	GRAV = c.GRAV
	MAX_LEVEL = int(c.MAX_LEVEL)
	MAX_PARTY = int(c.MAX_PARTY)
	var t: Dictionary = Data.tables()
	CHARS = t.CHARS
	for cf in t.COMPOUNDS:
		CMAP[cf.key] = cf
	AREAS = w.AREAS
	CLASSES = t.CLASSES
	STATUS = t.STATUS
	ELEMENTS = t.ELEMENTS
	BOSS_LVL = w.BOSS_LVL
	XP_KILL = t.XP_KILL
	RESPAWN_SECS = c.RESPAWN_SECS
	MAX_ENEMIES = int(c.MAX_ENEMIES)
	CARRY_SECS = c.CARRY_SECS
	UNDER_Y = c.UNDER_Y
	MAP_CELL = c.MAP_CELL
	# the machinery the world is built with; the sandbox and the story fill the rest
	for cu in w.cutters:
		cutters.append(cu.duplicate(true))
	for tp in w.taps:
		taps.append(tp.duplicate(true))
	for co in w.coils:
		coils.append(co.duplicate(true))
	# every rectangle gets every flag, so code can read s.oneway where the
	# prototype read a property that might not be there
	for s in w.solids:
		solids.append(_solid(s))
	for d in w.doors:
		doors.append(_solid(d))
	for b in w.breakables:
		breakables.append(_solid(b))
	for hz in w.HAZARDS:
		hazards.append(hz.duplicate(true))
	GATE = _solid(w.GATE)
	WORKS_GATE = _solid(w.WORKS_GATE)
	if not faithful:
		for a in AMENDED_SOLIDS:
			solids.append(_solid(a))
	for id in CHARS:
		hp_pool[id] = float(CHARS[id].maxhp)
		xp_pool[id] = 0
		lvl_pool[id] = 1
	rng.seed = 1
	fx.seed = 2
	sync_active()


## AMENDMENT — the summit's east end. The pillar the Spine tops out on runs
## to x 10020; walk off it and you fall 1,060px to the ground east of the
## Spine, which is walled in by the shelf's face and the summit's own
## too-smooth-to-climb face. Nothing gets out, water included: a soft-lock a
## playtester found at stage 2. The land below is meant to be King Mercury's
## (docs/valence-world.md — "what the party is looking down at from the top
## of the Spine"), so the view stays and the fall goes: a crag at the end of
## the summit, flush with its east edge. 360 tall — the best the party can do
## is Wick's double jump into a swap and Lume's updraft, about 260, and
## tests/test_amendments.gd sweeps every timing of that to prove it — and too
## smooth to climb, like the face below it. (A first version was 20 wide and
## read as a pole.) When Mercury's land is built, this comes out and a way
## down goes in.
const AMENDED_SOLIDS := [
	{"x": 9960.0, "y": -960.0, "w": 60.0, "h": 360.0, "rock": true, "noclimb": true, "amended": true},
]


const FLAGS := ["oneway", "grate", "crumble", "noclimb", "gate", "rock", "works", "breakable",
	"doorPanel", "nograss", "open", "broken"]


func _solid(src: Dictionary) -> Dictionary:
	var s := src.duplicate(true)
	for f in FLAGS:
		if not s.has(f):
			s[f] = false
	for f in ["t", "gone", "reform"]:
		if not s.has(f):
			s[f] = 0.0
	return s


# ═══ helpers the prototype leaned on ══════════════════════════════════════

## JavaScript's Math.round: halves go up, toward +infinity. GDScript's round()
## takes halves away from zero, which differs for negatives.
static func js_round(v: float) -> float:
	return floorf(v + 0.5)


func char_now() -> Dictionary:
	return CHARS[party[active]]


func compound_now() -> Variant:
	return CMAP.get(player.form, null)


func lvl_of(id: String) -> int:
	return lvl_pool.get(id, 1)


func xp_of(id: String) -> int:
	return xp_pool.get(id, 0)


static func xp_need(lvl: int) -> int:
	return 20 + lvl * lvl * 6


## damage arrives in whole points, so it steps rather than creeps
func light_bonus(id: String) -> int:
	var L := lvl_of(id)
	return 4 if L >= 20 else 3 if L >= 15 else 2 if L >= 10 else 1 if L >= 5 else 0


func heavy_bonus(id: String) -> int:
	return int(floorf(lvl_of(id) / 4.0))


func lb() -> int:
	return light_bonus(char_now().id)


func hb() -> int:
	return heavy_bonus(char_now().id)


## the class — the shape of the basic attack
func class_of(id: String) -> Dictionary:
	return CLASSES[CHARS[id].get("cls", "melee")]


## What a level is worth. Both bases are written for level 1; health climbs
## faster than damage does, so things take longer to put down as you go east.
static func at_hp(base: float, lvl: int) -> int:
	return int(maxf(1, js_round(base * (1 + 0.18 * ((lvl if lvl else 1) - 1)))))


static func at_dmg(base: float, lvl: int) -> int:
	return int(maxf(1, js_round(base * (1 + 0.095 * ((lvl if lvl else 1) - 1)))))


## the level of the ground at a point. Anywhere the table does not name falls
## back to its nearest band in x, so a stray spawn is never level 0.
func level_at(x: float, y: float) -> int:
	var a: Variant = area_at(x, y)
	if a != null:
		return int(a.lvl)
	var near: Variant = null
	for z in AREAS:
		if z.has("y0"):
			continue
		if near == null or absf(x - (z.x0 + z.x1) / 2) < absf(x - (near.x0 + near.x1) / 2):
			near = z
	return int(near.lvl) if near != null else 1


func any_left() -> bool:
	return party.any(func(id): return hp_pool[id] > 0)


func max_hp_of(id: String) -> float:
	return js_round(float(CHARS[id].maxhp) * (1.0 + 0.08 * (lvl_of(id) - 1)))


func sync_active() -> void:
	var c := char_now()
	player.maxhp = max_hp_of(c.id)
	hp_pool[c.id] = minf(hp_pool[c.id], player.maxhp)
	player.hp = hp_pool[c.id]
	player.cd_max = c.heavyCd


func shake_it(mag: float, dur: float) -> void:
	shake = maxf(shake, mag)
	shake_t = maxf(shake_t, dur)


func toast(text: String) -> void:
	toasts.append(text)


func sfx(name: String) -> void:
	sounds.append(name)


# ═══ particles (cosmetic) ═════════════════════════════════════════════════

func P(x: float, y: float, vx: float, vy: float, life: float, size: float, color: String,
		grav := 0.0, fade := true) -> void:
	if parts.size() > 460:
		parts.pop_front()
	parts.append({"x": x, "y": y, "vx": vx, "vy": vy, "life": life, "max": life, "size": size,
		"color": color, "grav": grav, "fade": fade})


func burst(x: float, y: float, n: int, color: String, spd: float, size: float, grav := 0.0) -> void:
	for i in n:
		var a := rnd(0, PI * 2)
		var s := rnd(spd * 0.3, spd)
		P(x, y, cos(a) * s, sin(a) * s, rnd(0.25, 0.6), rnd(size * 0.5, size), color, grav)


func ring(x: float, y: float, color: String, r0: float, r1: float, life: float) -> void:
	parts.append({"ringed": true, "x": x, "y": y, "r": r0, "r1": r1, "life": life, "max": life, "color": color})


## the prototype's rnd(a, b) where it only moved paint
func rnd(a: float, b: float) -> float:
	return a + fxr() * (b - a)


# ═══ collision ════════════════════════════════════════════════════════════

## the solids in play right now: crumbled ledges are gone, shut doors,
## unbroken walls and closed gates are in
func all_solids() -> Array:
	var list: Array = solids
	if crumbled_out:
		list = solids.filter(func(s): return not (s.crumble and s.gone > 0))
	var extra: Array = []
	for d in doors:
		if not d.open:
			extra.append(d)
	for b in breakables:
		if not b.broken:
			extra.append(b)
	if gate_closed:
		extra.append(GATE)
	if works_gate:
		extra.append(WORKS_GATE)
	return list + extra if extra.size() else list


static func overlap(a, b) -> bool:
	return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y


## is the thing holding you up a one-way, and only a one-way?
func oneway_under(e) -> Variant:
	var probe := {"x": e.x + 2, "y": e.y + e.h, "w": e.w - 4, "h": 6.0}
	var hit: Variant = null
	for s in all_solids():
		if not overlap(probe, s):
			continue
		if s.oneway:
			if hit == null:
				hit = s
		else:
			return null
	return hit


func move_body(e, dt: float, use_oneway: bool) -> void:
	var list := all_solids()
	# X
	e.x += e.vx * dt
	for s in list:
		if s.oneway:
			continue
		if overlap(e, s):
			if e.vx > 0:
				e.x = s.x - e.w
			elif e.vx < 0:
				e.x = s.x + s.w
			e.vx = 0.0
	# Y
	var prev_bottom: float = e.y + e.h
	e.y += e.vy * dt
	e.grounded = false
	for s in list:
		if s.oneway:
			# A grating in the road is a FLOOR to anything that does not get to
			# choose. Enemies ignore one-ways entirely, so without this they walk
			# over a grating, fall into the Underside, and a beat that is waiting
			# for the room to be cleared waits forever.
			if not use_oneway:
				if not s.grate:
					continue
			else:
				if e.drop_t > 0:
					continue
				if e.vy < 0:
					continue
				if prev_bottom > s.y + 4:
					continue
		if overlap(e, s):
			if e.vy > 0:
				e.y = s.y - e.h
				e.vy = 0.0
				e.grounded = true
			elif e.vy < 0:
				e.y = s.y + s.h
				e.vy = 0.0


## A polar molecule sticks to a charged surface. Hold into a wall to climb.
func wall_at(e, dir: int) -> Variant:
	var probe := {"x": e.x + e.w if dir > 0 else e.x - 4, "y": e.y + 5, "w": 4.0, "h": e.h - 10}
	for s in all_solids():
		if s.oneway or s.noclimb:
			continue
		if overlap(probe, s):
			return s
	return null


## Some rock is too smooth for polarity to get hold of. Probing for it is
## separate from wall_at so the answer can be "there IS a wall here, it just
## will not have you" rather than "there is nothing here".
func smooth_at(e, dir: int) -> Variant:
	var probe := {"x": e.x + e.w if dir > 0 else e.x - 4, "y": e.y + 5, "w": 4.0, "h": e.h - 10}
	for s in all_solids():
		if s.oneway or not s.noclimb or s.gate:
			continue
		if overlap(probe, s):
			return s
	return null


# ═══ crumbling rungs ══════════════════════════════════════════════════════
# Three of the Spine's rungs are already coming apart. Stand on one and it
# holds for barely half a second, then lets go. You cannot rest on the way
# up; you have to keep moving. They set themselves again after a few
# seconds, so a mistake costs the climb, never the run.

func update_crumbles(dt: float) -> void:
	crumbled_out = 0
	# A cracked ledge is meant to punish RESTING on it, not opening a menu.
	# Any frame the game spent paused hands back a full window, so you are
	# never dumped off a ledge the moment you finish bonding.
	if was_paused:
		was_paused = false
		for s in solids:
			if s.crumble and s.gone <= 0:
				s.t = 0.0
	for s in solids:
		if not s.crumble:
			continue
		if s.gone > 0:
			s.gone -= dt
			if s.gone <= 0:
				s.t = 0.0
				s.reform = 0.45
				ring(s.x + s.w / 2, s.y, "#9aa2ae", 6, 90, 0.4)
			else:
				crumbled_out += 1
				continue
		if s.reform > 0:
			s.reform -= dt
		var standing: bool = player.grounded and player.dead <= 0 \
			and player.y + player.h >= s.y - 3 and player.y + player.h <= s.y + 10 \
			and player.x + player.w > s.x + 2 and player.x < s.x + s.w - 2
		if standing:
			s.t += dt
			if s.t > 0.18 and fxr() < dt * 26:
				P(s.x + rnd(0, s.w), s.y + 16, rnd(-24, 24), rnd(10, 70), rnd(0.4, 0.9), rnd(2, 3.4), "#5c5c66", 420)
			if s.t > 0.55:
				s.t = 0.0
				s.gone = 3.4
				sfx("crumble")
				shake_it(7, 0.22)
				for i in 22:
					P(s.x + rnd(0, s.w), s.y + rnd(0, 18), rnd(-90, 90), rnd(-40, 90),
						rnd(0.6, 1.3), rnd(2, 5), "#5c5c66" if fxr() < 0.5 else "#3f3f48", 620)
		else:
			s.t = maxf(0.0, s.t - dt * 1.4)


func reset_crumbles() -> void:
	for s in solids:
		if s.crumble:
			s.gone = 0.0
			s.t = 0.0
			s.reform = 0.0
	crumbled_out = 0


func break_wall(id: String) -> bool:
	for b in breakables:
		if b.id == id and not b.broken:
			b.broken = true
			shake_it(20, 0.6)
			sfx("gate")
			ring(b.x + b.w / 2, b.y + b.h / 2, "#e0a866", 8, 150, 0.8)
			for i in 40:
				var a := rnd(0, TAU)
				P(b.x + rnd(0, b.w), b.y + rnd(0, b.h), cos(a) * rnd(60, 320), rnd(-320, 40),
					rnd(0.5, 1.2), rnd(2, 5), "#8a6a4a" if fxr() < 0.5 else "#c9a06a", 700)
			toast("the seam gives way")
			return true
	return false


# ═══ places ═══════════════════════════════════════════════════════════════
# Places have names, the game says them out loud when you arrive, and each
# one carries the LEVEL of everything that lives in it.

func area_at(x: float, y: float) -> Variant:
	for z in AREAS:
		if x >= z.x0 and x < z.x1 and (not z.has("y0") or (y >= z.y0 and y < z.y1)):
			return z
	return null


func update_area(dt: float) -> void:
	if area_t > 0:
		area_t -= dt
		if area_t <= 0:
			area_now = null
	var a: Variant = area_at(player.x + 11, player.y + 13)
	if a == null or a.key == area_key:
		return
	area_key = a.key
	area_now = a
	area_t = 4.2
	sfx("area")


# ═══ the party ════════════════════════════════════════════════════════════

func swap_to(i: int) -> bool:
	if i == active or i < 0 or i >= party.size():
		return false
	if player.form != "H" or player.swap_cd > 0 or player.dead > 0:
		return false
	if hp_pool[party[i]] <= 0:
		return false
	hp_pool[char_now().id] = player.hp          # bank the outgoing one's health
	active = i
	sync_active()
	player.swap_cd = 0.5
	player.swap_fx = 0.35
	swap_count += 1
	player.iframe = maxf(player.iframe, 0.28)
	player.atk = 0.0
	player.charge = 0.0
	player.dash = null
	player.slam = false
	player.guard = 0.0
	player.flask = null
	player.cd = 0.0
	var c := char_now()
	ring(player.x + 11, player.y + 13, c.color, 8, 74, 0.34)
	burst(player.x + 11, player.y + 13, 18, c.color, 260, 4)
	sfx("swap")
	return true


## change the lineup without changing who you're playing, if they're still in it
func set_party(ids: Array) -> void:
	var id: String = party[active]
	party = ids.slice(0, MAX_PARTY)
	var i := party.find(id)
	active = i if i >= 0 else 0
	sync_active()


## Bonding as the prototype's bond() does it, minus the price and the burst's
## effect on enemies — those are stage 4 and stage 2. Stage 1 needs water
## because water is how you climb.
func bond_free(key: String) -> bool:
	var c: Variant = CMAP.get(key, null)
	if c == null or player.form != "H":
		return false
	player.form = key
	player.form_t = c.dur
	player.cd = 0.0
	player.slam = false
	player.dash = null
	player.charge = 0.0
	var px := player.x + 11
	var py := player.y + 13
	ring(px, py, c.tint, 20, 240, 0.6)
	ring(px, py, "#eafdff", 8, 170, 0.5)
	burst(px, py, 46, c.tint, 520, 6)
	shake_it(22, 0.6)
	hitstop = 0.12
	sfx("bond")
	return true


func unbond() -> void:
	if player.form == "H":
		return
	player.form = "H"
	player.form_t = 0.0
	player.climbing = 0
	burst(player.x + 11, player.y + 13, 26, "#8ff3ff", 300, 4)
	ring(player.x + 11, player.y + 13, "#4fd6e0", 10, 90, 0.4)
	sfx("unbond")
	# never leave the player stranded mid-cliff
	if not player.grounded:
		player.vy = minf(player.vy, -180)


# ═══ the player ═══════════════════════════════════════════════════════════

func update_player(dt: float) -> void:
	var p := player
	if p.dead > 0:
		p.dead -= dt
		if p.dead <= 0:
			Combat.respawn(self)
		return
	p.phase += dt * 3.2
	p.wobble += dt * 2.6
	if p.form != "H":
		p.form_t -= dt
		if p.form_t <= 0:
			unbond()
	p.iframe = maxf(0.0, p.iframe - dt)
	slip_t = maxf(0.0, slip_t - dt)
	p.cd = maxf(0.0, p.cd - dt)
	p.guard = maxf(0.0, p.guard - dt)
	p.combo_win = maxf(0.0, p.combo_win - dt)

	var locked: bool = p.charge > 0 or p.dash != null or p.slam or p.flask != null
	var mv := "" if compound_now() else String(char_now().id)    # the named move, if this one has one
	p.lcd = maxf(0.0, p.lcd - dt)

	var ch := char_now()
	var cf: Variant = compound_now()
	var spd: float = cf.spd if cf else ch.spd
	var jump: float = cf.jump if cf else ch.jump

	# swapping
	p.swap_cd = maxf(0.0, p.swap_cd - dt)
	p.swap_fx = maxf(0.0, p.swap_fx - dt)
	if party.size() > 1 and p.form == "H":
		var want := input.swap_to()
		if want >= 0 and want < party.size():
			swap_to(want)
		elif input.just("swap_next"):
			for n in range(1, party.size()):
				var i := (active + n) % party.size()
				if hp_pool[party[i]] > 0:
					swap_to(i)
					break

	# horizontal
	var dir := 0
	if not locked:
		if input.held("left"):
			dir -= 1
		if input.held("right"):
			dir += 1
	if dir != 0 and p.atk <= 0:
		p.face = dir
	var target := dir * spd
	if dir != 0:
		var a := ACC * (0.35 if p.atk > 0 else 1.0)
		p.vx += signf(target - p.vx) * a * dt
		if signf(target - p.vx) != signf(target):
			p.vx = target
		p.vx = clampf(p.vx, -spd, spd)
	else:
		var f := FRI * dt
		p.vx = 0.0 if absf(p.vx) <= f else p.vx - signf(p.vx) * f

	# jump
	if p.grounded:
		p.air_jumps = 0 if cf else int(ch.airJumps)
	p.coyote = 0.1 if p.grounded else maxf(0.0, p.coyote - dt)
	if input.just("jump"):
		p.buffer = 0.12
	else:
		p.buffer = maxf(0.0, p.buffer - dt)
	# down + jump on a one-way drops you through it. This is how you get into
	# the Underside: the road is not broken, it is grated, and you choose.
	p.drop_t = maxf(0.0, p.drop_t - dt)
	var under: Variant = oneway_under(p) if p.grounded else null
	if under != null and under.grate and not grate_hinted and not dlg_active:
		grate_hinted = true
		toast("hold DOWN and jump to go through")
	if p.buffer > 0 and p.grounded and not locked and input.held("down") and under != null:
		p.drop_t = 0.26
		p.buffer = 0.0
		p.coyote = 0.0
		p.y += 3
		p.vy = 40.0
		sfx("drop")
	elif p.buffer > 0 and p.coyote > 0 and not locked:
		p.vy = jump
		p.buffer = 0.0
		p.coyote = 0.0
		p.sq = 1.26
		sfx("jump")
		for i in 8:
			P(p.x + 11, p.y + 26, rnd(-70, 70), rnd(-30, 60), 0.3, 2.4, ch.eshell, 200)
	# the lightest thing there is gets a second one
	elif p.buffer > 0 and p.air_jumps > 0 and not locked and not p.climbing:
		p.air_jumps -= 1
		p.buffer = 0.0
		p.vy = -520.0
		p.sq = 1.2
		sfx("air_jump")
		ring(p.x + 11, p.y + 22, ch.color, 4, 40, 0.3)
		for i in 12:
			P(p.x + 11, p.y + 24, rnd(-140, 140), rnd(0, 110), 0.34, 2.6, ch.eshell, 260)
	if not input.held("jump") and p.vy < -150:
		p.vy += 1750 * dt

	# ── polarity climb (water only) ──
	p.climbing = 0
	if cf and cf.traits.get("climb", false) and not p.grounded and p.atk <= 0:
		var w_r: Variant = wall_at(p, 1) if input.held("right") else null
		var w_l: Variant = wall_at(p, -1) if (w_r == null and input.held("left")) else null
		var wall: Variant = w_r if w_r != null else w_l
		var side := 1 if w_r != null else (-1 if w_l != null else 0)
		if side == 0:
			# pressing into something that will not hold you: say so, once in a while
			var want := 1 if input.held("right") else (-1 if input.held("left") else 0)
			if want != 0 and smooth_at(p, want) != null and slip_t <= 0:
				slip_t = 2.6
				toast("too slippery to climb")
				sfx("slip")
				for i in 10:
					P(p.x + (p.w if want > 0 else 0.0), p.y + rnd(0, 24), -want * rnd(10, 40), rnd(60, 170),
						rnd(0.3, 0.7), 2.2, "#8ff3ff", 260)
		if side != 0:
			p.climbing = side
			p.face = side
			p.vy = 190.0 if input.held("down") else -152.0
			p.vx = 0.0
			# topping out: hop over the lip instead of stalling against it
			if p.y + p.h <= wall.y + 15:
				p.vy = -336.0
				p.vx = side * 250.0
				p.climbing = 0
				sfx("jump")
				burst(p.x + 11, p.y + 20, 10, "#8ff3ff", 200, 3)
			if fxr() < dt * 34:
				P(p.x + (p.w + 2 if side > 0 else -2.0), p.y + rnd(0, 26), -side * rnd(20, 70), rnd(20, 90),
					0.5, 2.6, "#8ff3ff" if fxr() < 0.5 else "#eafdff", 120)
			if p.buffer > 0:          # kick off the wall
				p.vy = jump * 0.92
				p.vx = -side * 300.0
				p.buffer = 0.0
				p.climbing = 0
				sfx("jump")

	if not p.climbing:
		p.vy = minf(p.vy + GRAV * dt, 940.0)
	# a noble gas is in no hurry to come down
	var glides: bool = (cf and cf.traits.get("glide", false)) or (not cf and ch.get("glide", false))
	if glides and not p.slam and input.held("jump") and p.vy > 130:
		p.vy = minf(p.vy, 148.0)
		if fxr() < dt * 22:
			P(p.x + 11, p.y + 24, rnd(-60, 60), rnd(-40, 10), 0.5, 2.4, ch.eshell, -40)
	var was_air := not p.grounded
	move_body(p, dt, true)
	# applyHold — stage 4
	Machinery.touch_hazards(self)
	if p.grounded and was_air and p.vy == 0:
		p.sq = 0.74
		for i in 6:
			P(p.x + 11, p.y + 26, rnd(-110, 110), rnd(-40, 10), 0.26, 2.2, "#7fb6cc", 340)
	p.sq = lerpf(p.sq, 1.0, 1.0 - pow(0.0009, dt))

	# trail
	p.trail.push_front({"x": p.x + 11, "y": p.y + 13})
	if p.trail.size() > 9:
		p.trail.pop_back()

	Combat.player_attacks(self, dt, ch, cf, locked, mv)


## AMENDMENT — a drop lands on whatever is under it. The prototype bounced
## every electron off the road's height (y 454) wherever it fell: an
## Underside kill's electrons jumped UP to the road, an Ionworks kill's fell
## straight through the floor — Brine's 24 included, in the fight that is all
## about electrons. Here it falls until it meets the top of a solid (a
## one-way too, from above), and bounces there as it used to off the road.
func _land_drop(d: Dictionary, prev_y: float) -> void:
	if d.vy <= 0:
		return
	for s in all_solids():
		if d.x < s.x or d.x > s.x + s.w:
			continue
		if prev_y + 6 <= s.y and d.y + 6 > s.y:
			d.y = s.y - 6
			d.vy *= -0.42
			d.vx *= 0.7
			return


# ═══ the tick ═════════════════════════════════════════════════════════════

## everything that moves when nothing is paused, in the prototype's order
func _world_tick(dt: float) -> void:
	# the prototype's order, with the stages still to come marked where they go
	update_player(dt)
	Foes.update_enemies(self, dt)
	Combat.update_statuses(self, dt)
	Combat.update_zones(self, dt)
	Combat.update_beams(self, dt)
	Combat.update_buffs(self, dt)
	Combat.update_player_status(self, dt)
	if boss != null and boss.get("reflectT", 0.0) > 0:
		boss.reflectT -= dt
	for e in enemies:
		if e.get("weak", 0.0) > 0:
			e.weak -= dt
	if boss != null and boss.get("weak", 0.0) > 0:
		boss.weak -= dt
	Foes.update_boss(self, dt)
	for d in drops:
		if d.got:
			continue
		d.age += dt
		d.vy = minf(d.vy + 1500 * dt, 700)
		var prev_y: float = d.y
		d.x += d.vx * dt
		d.y += d.vy * dt
		if faithful:
			# the prototype: every drop bounces off the ROAD's floor, wherever
			# it was dropped
			if d.y > FLOOR_Y - 6:
				d.y = FLOOR_Y - 6
				d.vy *= -0.42
				d.vx *= 0.7
		else:
			_land_drop(d, prev_y)
	drops = drops.filter(func(d): return not d.got)
	Combat.update_waves(self, dt)
	Combat.update_bolts(self, dt)
	Machinery.update_nodes(self, dt)
	update_area(dt)
	Machinery.mark_explored(self, dt)
	Foes.update_respawns(self, dt)
	# updateNpcs — stage 4
	update_crumbles(dt)
	Machinery.update_charge(self, dt)
	Machinery.update_deposits(self, dt)
	Foes.update_warns(self, dt)
	Machinery.update_cutters(self, dt)
	Machinery.update_interact(self)


func step(dt: float) -> void:
	dt = minf(dt, 1.0 / 30)
	time += dt
	if input.just("map") and has_map and state == "play" and not dlg_active and memory == null:
		map_open = not map_open
		sfx("map_open" if map_open else "map_close")
	if (not has_map or state != "play") and map_open:
		map_open = false
	if state == "play":
		if map_open:
			was_paused = true             # crumbling ledges must not bank the time
		elif hitstop > 0:
			was_paused = true
			hitstop -= dt
		else:
			Machinery.update_dialogue(self, dt)
			Machinery.update_memory(self, dt)
			if dlg_active:
				was_paused = true
			if not dlg_active:
				_world_tick(dt)
			# runBeats — stage 4
		# particles run even in hitstop for punch
		for p in parts:
			p.life -= dt
			if not p.get("ringed", false) and not p.get("arc", false):
				p.vy += p.get("grav", 0.0) * dt
				p.x += p.vx * dt
				p.y += p.vy * dt
		parts = parts.filter(func(q): return q.life > 0)

	if player.y < peak_y:
		peak_y = player.y
	update_camera(dt)
	# The prototype kept the active character's health in the party's pool
	# from inside its HUD code (syncHud, after drawing, every frame) — a
	# gameplay write hiding in the display. It belongs here, and the parity
	# tests found it: without it, a swap or a death banks a stale number.
	if player.form == "H":
		hp_pool[char_now().id] = player.hp
	input.end_tick()


func update_camera(dt: float) -> void:
	var target_cam := clampf(player.x + 11 - W / 2 + player.face * 40, 0, WORLD_W - W)
	cam = target_cam if state == "title" else lerpf(cam, target_cam, 1.0 - pow(0.0016, dt))
	# vertical: hold still through normal play, follow when you climb or drop
	var t_y := cam_y
	var top_band := cam_y + 176
	var bot_band := cam_y + H - 74
	if player.y < top_band:
		t_y = player.y - 176
	elif player.y + player.h > bot_band:
		t_y = player.y + player.h - H + 74
	t_y = clampf(t_y, CAM_TOP, CAM_BOT)
	cam_y = t_y if state == "title" else lerpf(cam_y, t_y, 1.0 - pow(0.0022, dt))
	if shake_t > 0:
		shake_t -= dt
	else:
		shake = lerpf(shake, 0.0, 1.0 - pow(0.0001, dt))


## the screen-shake offset for this frame, drawn fresh each time it's asked
func shake_offset() -> Vector2:
	if shake_t <= 0:
		return Vector2.ZERO
	return Vector2(rnd(-shake, shake), rnd(-shake, shake))


# ═══ starting points ══════════════════════════════════════════════════════

## The prototype's SANDBOX, as much of it as stage 1 has: every character at
## level 8, every shutter up, standing at the west end of the works floor.
func setup_sandbox() -> void:
	roster = CHARS.keys()
	party = roster.slice(0, MAX_PARTY)
	active = 0
	for id in roster:
		lvl_pool[id] = 8
		xp_pool[id] = 0
		hp_pool[id] = max_hp_of(id)
	# the world the prototype's sandbox stands up — nodes, deposits, terminals,
	# cutters mid-cycle, coils, shutters, the Underside's six — as
	# reference/extract.js read it out of the running prototype
	var sb: Dictionary = Data.sandbox()
	nodes = sb.nodes.map(func(n): return n.duplicate(true))
	deposits = sb.deposits.map(func(d): return d.duplicate(true))
	terminals = []
	for t in sb.terminals:
		var tt: Dictionary = t.duplicate(true)
		if tt.get("after") is Dictionary:
			tt.erase("after")           # a callback the story attaches; stage 4
		terminals.append(tt)
	cutters = sb.cutters.map(func(c): return c.duplicate(true))
	coils = sb.coils.map(func(c): return c.duplicate(true))
	taps = sb.taps.map(func(t): return t.duplicate(true))
	for d in doors:
		for want in sb.doors:
			if want.id == d.id:
				d.open = want.open
	enemies = []
	for e in sb.enemies:
		var ee: Dictionary = e.duplicate(true)
		ee.drop_t = 0.0
		if not faithful and ee.kind == "drifter" and ee.get("under", false):
			ee.y = ee.home.y          # the prototype had already pulled them up through the road
		enemies.append(ee)
	respawn_queue = sb.respawnQueue.map(func(q): return q.duplicate(true))
	has_map = sb.hasMap
	works_open = sb.worksOpen
	works_gate = sb.worksGate
	gate_closed = sb.gateClosed
	electrons = int(sb.electrons)
	hplus = int(sb.hplus)
	explored = {}
	for k in sb.explored["$set"]:
		explored[k] = true
	explore_t = sb.exploreT
	player_floor = sb.playerFloor
	read_logs = {}
	for k in sb.readLogs["$set"]:
		read_logs[k] = true
	safe_spot = {"x": float(sb.safeSpot.x), "y": float(sb.safeSpot.y)} if sb.safeSpot != null else null
	grate_hinted = sb.grateHinted
	slip_t = sb.slipT
	sync_active()
	player.x = 6300.0
	player.y = WORKS_Y - 26
	checkpoint = {"x": float(sb.checkpoint.x), "y": float(sb.checkpoint.y)}
	player.vx = 0.0
	player.vy = 0.0
	player.form = "H"
	player.hp = player.maxhp
	cam = clampf(player.x - W / 2, 0, WORLD_W - W)
	cam_y = WORKS_Y - 240
	toast("stage 1 — the world, and moving through it")


func warp(x: float, y: Variant = null) -> void:
	player.x = x
	if y != null:
		player.y = y
	player.vy = 0.0
