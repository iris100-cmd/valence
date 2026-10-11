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

# what the presentation layer picks up and clears: these never feed back in
var parts: Array = []
var toasts: Array = []
var sounds: Array = []

# gameplay randomness and cosmetic randomness are kept apart, so adding a
# particle can never change what an enemy does
var rng := RandomNumberGenerator.new()
var fx := RandomNumberGenerator.new()


func _init() -> void:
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
	for id in CHARS:
		hp_pool[id] = float(CHARS[id].maxhp)
		xp_pool[id] = 0
		lvl_pool[id] = 1
	rng.seed = 1
	fx.seed = 2
	sync_active()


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
		var a := fx.randf_range(0, TAU)
		var s := fx.randf_range(spd * 0.3, spd)
		P(x, y, cos(a) * s, sin(a) * s, fx.randf_range(0.25, 0.6), fx.randf_range(size * 0.5, size), color, grav)


func ring(x: float, y: float, color: String, r0: float, r1: float, life: float) -> void:
	parts.append({"ringed": true, "x": x, "y": y, "r": r0, "r1": r1, "life": life, "max": life, "color": color})


func rnd(a: float, b: float) -> float:
	return fx.randf_range(a, b)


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
			if s.t > 0.18 and fx.randf() < dt * 26:
				P(s.x + rnd(0, s.w), s.y + 16, rnd(-24, 24), rnd(10, 70), rnd(0.4, 0.9), rnd(2, 3.4), "#5c5c66", 420)
			if s.t > 0.55:
				s.t = 0.0
				s.gone = 3.4
				sfx("crumble")
				shake_it(7, 0.22)
				for i in 22:
					P(s.x + rnd(0, s.w), s.y + rnd(0, 18), rnd(-90, 90), rnd(-40, 90),
						rnd(0.6, 1.3), rnd(2, 5), "#5c5c66" if fx.randf() < 0.5 else "#3f3f48", 620)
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
					rnd(0.5, 1.2), rnd(2, 5), "#8a6a4a" if fx.randf() < 0.5 else "#c9a06a", 700)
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
		p.dead -= dt     # dying and respawning are stage 2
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
			if fx.randf() < dt * 34:
				P(p.x + (p.w + 2 if side > 0 else -2.0), p.y + rnd(0, 26), -side * rnd(20, 70), rnd(20, 90),
					0.5, 2.6, "#8ff3ff" if fx.randf() < 0.5 else "#eafdff", 120)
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
		if fx.randf() < dt * 22:
			P(p.x + 11, p.y + 24, rnd(-60, 60), rnd(-40, 10), 0.5, 2.4, ch.eshell, -40)
	var was_air := not p.grounded
	move_body(p, dt, true)
	# applyHold — stage 4; touchHazards — stage 3
	if p.grounded and was_air and p.vy == 0:
		p.sq = 0.74
		for i in 6:
			P(p.x + 11, p.y + 26, rnd(-110, 110), rnd(-40, 10), 0.26, 2.2, "#7fb6cc", 340)
	p.sq = lerpf(p.sq, 1.0, 1.0 - pow(0.0009, dt))

	# trail
	p.trail.push_front({"x": p.x + 11, "y": p.y + 13})
	if p.trail.size() > 9:
		p.trail.pop_back()


# ═══ the tick ═════════════════════════════════════════════════════════════

func step(dt: float) -> void:
	dt = minf(dt, 1.0 / 30)
	time += dt
	if state == "play":
		if hitstop > 0:
			was_paused = true
			hitstop -= dt
		else:
			update_player(dt)
			update_area(dt)
			update_crumbles(dt)
		# particles run even in hitstop for punch
		for p in parts:
			p.life -= dt
			if not p.get("ringed", false):
				p.vy += p.grav * dt
				p.x += p.vx * dt
				p.y += p.vy * dt
		parts = parts.filter(func(q): return q.life > 0)

	if player.y < peak_y:
		peak_y = player.y
	update_camera(dt)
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
	works_gate = false
	gate_closed = false
	for d in doors:
		d.open = true
	sync_active()
	checkpoint = {"x": 6300.0, "y": WORKS_Y - 26}
	player.x = checkpoint.x
	player.y = checkpoint.y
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
