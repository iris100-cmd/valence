extends RefCounted
## The dev harness — the prototype's window.__VAL, for the port. It is the
## seam tests drive the game through: add a probe here rather than reaching
## into the simulation from a test.
##
## Wraps one Sim. The running game makes one for its own sim; a test makes one
## for a sim it built itself and steps it as fast as it likes.

const Sim := preload("res://core/sim/sim.gd")
const Combat := preload("res://core/sim/combat.gd")
const Foes := preload("res://core/sim/foes.gd")

var sim: Sim


## faithful: the prototype exactly, deliberate fixes switched off — what the
## parity tests compare against reference/
func _init(s: Sim = null, faithful := false) -> void:
	sim = s if s != null else Sim.new(faithful)


## The dt every tick uses — computed the way the reference stepper computes
## it, (1000/60)/1000, so the two agree to the last bit. See reference/lib/proto.js.
const DT := (1000.0 / 60.0) / 1000.0


## run n ticks of exactly 1/60s
func tick(n := 1) -> void:
	for i in n:
		sim.step(DT)


# ── the verbs __VAL had ──────────────────────────────────────────────────

## The SANDBOX, as a test wants it: the prototype's own sandbox state, with the
## story switched off unless asked for — as every parity runner switches off
## the prototype's runBeats. (The sandbox sits at beat 41, whose conversation
## starts the moment you are east of x 8820, anywhere in the world; golden.js
## had to close it whenever it opened.)
func sandbox(story := false) -> void:
	sim.setup_sandbox()
	sim.story_on = story


func warp(x: float, y: Variant = null) -> void:
	sim.warp(x, y)


func set_party(ids: Array) -> void:
	sim.set_party(ids)


func swap(i: int) -> bool:
	return sim.swap_to(i)


func bond_now(key := "water") -> bool:
	return sim.bond_free(key)


func unbond_now() -> void:
	sim.unbond()


func reset_peak() -> void:
	sim.peak_y = 1e9


func break_wall(id := "cliffseam") -> bool:
	return sim.break_wall(id)


func reset_ledges() -> void:
	sim.reset_crumbles()


func level_at(x: float, y: float) -> Variant:
	return sim.area_at(x, y)


## become a character, the way the reference probe did: put them second in a
## two-person party and swap until it takes (a swap has a cooldown)
func become(id: String) -> bool:
	set_party(["aqua", "wick"] if id == "aqua" else ["aqua", id])
	for k in 20:
		if sim.party[sim.active] == id:
			return true
		swap(sim.party.find(id))
		tick(20)
	return false


# ── fighting ─────────────────────────────────────────────────────────────

func god() -> void:
	sim.player.maxhp = 1e6
	sim.player.hp = 1e6


## everyone back to their real maximum, the active one included
func mortal() -> void:
	sim.sync_active()
	for id in sim.roster:
		sim.hp_pool[id] = sim.max_hp_of(id)
	sim.player.hp = sim.hp_pool[sim.char_now().id]


func heal_all() -> void:
	for id in sim.roster:
		sim.hp_pool[id] = sim.max_hp_of(id)
	sim.player.hp = sim.player.maxhp


func hurt_all(f: float) -> void:
	for id in sim.roster:
		sim.hp_pool[id] = maxf(1, sim.js_round(sim.max_hp_of(id) * f))
	sim.player.hp = sim.hp_pool[sim.char_now().id]


func set_lvl(n: int) -> int:
	for id in sim.roster:
		sim.lvl_pool[id] = clampi(n, 1, sim.MAX_LEVEL)
		sim.xp_pool[id] = 0
		sim.hp_pool[id] = sim.max_hp_of(id)
	sim.sync_active()
	sim.player.hp = sim.player.maxhp
	return sim.lvl_of(sim.char_now().id)


func clear() -> void:
	for e in sim.enemies.duplicate():
		Combat.kill_enemy(sim, e)
	if sim.boss != null and not sim.boss.dead:
		sim.boss.hp = 0.0
		Combat.kill_enemy(sim, sim.boss)


func zap() -> void:
	sim.zones.clear()
	sim.bolts.clear()
	sim.beams.clear()
	Combat.clear_buffs(sim)


func drop_boss() -> void:
	if sim.boss != null:
		sim.boss.dead = true
		sim.boss = null


## a boss-sized target that does nothing — what a DPS bench should hit
func boss_dummy(x: float, y: float) -> void:
	var b: Dictionary = Foes.make_boss(sim, x, y)
	b.inert = true
	b.lo = x - 4
	b.hi = x + 4
	b.hp = 1000000.0
	b.maxhp = 1000000.0
	b.floorY = y + 62
	sim.boss = b


func summon_boss(who: String) -> Dictionary:
	sim.boss = Foes.make_brine(sim, 8200, sim.WORKS_Y - 56) if who == "brine" else Foes.make_boss(sim, 5200, sim.FLOOR_Y - 62)
	return {"hp": sim.boss.hp, "max": sim.boss.maxhp}


func face_right() -> void:
	sim.player.face = 1


func ready_heavy() -> void:
	sim.player.cd = 0.0
	sim.player.lcd = 0.0


func heavy_ready() -> bool:
	return sim.player.cd <= 0 and sim.player.atk <= 0


## a radical that stands there and takes it; face_away turns its back to you
func spawn(x: float, y: float, face_away: Variant = null) -> void:
	var e: Dictionary = Foes.make_radical(sim, x, y)
	if face_away != null:
		e.face = sim.player.face if face_away else -sim.player.face
	e.frozen = true
	sim.enemies.append(e)


func spawn_kind(x: float, y: float, kind: String, hp := 30.0) -> Dictionary:
	var e: Dictionary = Foes.make_drifter(sim, x, y) if kind == "drifter" else Foes.make_radical(sim, x, y)
	e.frozen = true
	e.hp = hp
	e.maxhp = hp
	sim.enemies.append(e)
	return e


func spawn_at(x: float, y: float) -> int:
	var e: Dictionary = Foes.make_radical(sim, x, y)
	e.frozen = true
	e.under = y > 620
	sim.enemies.append(e)
	return e.lvl


func enemy_hp() -> Array:
	return sim.enemies.map(func(e): return e.hp)


func status_of(i: int) -> Dictionary:
	return sim.enemies[i].get("st", {}).duplicate() if i < sim.enemies.size() else {}


func my_status() -> Dictionary:
	return sim.player.st.duplicate()


func burn_me() -> bool:
	return Combat.inflict_player(sim, "burn")


func freeze_me() -> bool:
	return Combat.inflict_player(sim, "freeze")


func hps() -> Dictionary:
	var o := {}
	for id in sim.roster:
		o[id] = Sim.js_round(sim.hp_pool[id])
	return o


# ── the world's machinery ────────────────────────────────────────────────

## every cutter on (or every one dark), mid-cycle
func cutter_all(on: bool) -> void:
	for c in sim.cutters:
		c.t = c.period - 0.4 if on else 0.0
		c.on = on
		c.warn = false


func cutter_freeze(v: bool) -> bool:
	sim.cut_freeze = v
	return v


## the middle of one beam — on the line whatever angle it's at
func cutter_mid(i := 0) -> Vector2:
	var c: Dictionary = sim.cutters[i]
	return Vector2(floorf((c.ax + c.bx) / 2 + 0.5), floorf((c.ay + c.by) / 2 + 0.5))


func die() -> void:
	for id in sim.roster:
		sim.hp_pool[id] = 0.0
	sim.player.hp = 0.0
	sim.player.maxhp = sim.CHARS[sim.char_now().id].maxhp
	sim.player.dead = 1.2


## close any conversation, the way the prototype's closeDlg did
func close_dlg() -> void:
	sim.dq.clear()
	sim.Machinery.next_line(sim)


# ── the story's verbs (stage 4) ─────────────────────────────────────────

## the title card's NEW FILE, as reference/lib/proto.js's newGame does it
func new_game(name := "REF") -> void:
	sim.new_game(name)


func skip_to(n: int) -> int:
	return sim.Story.skip_to(sim, n)


func take_ions() -> void:
	for io in sim.ions:
		if not io.got:
			io.got = true
			sim.hplus += 1


func give_e(n: int) -> void:
	sim.electrons += n


func moved(n: float) -> void:
	sim.moved_dist = n


func read_all() -> void:
	for t in sim.terminals:
		t.read = true
		sim.read_logs[t.id] = true


func tap() -> void:
	sim.Machinery.use_tap(sim)


func coil(id: String) -> void:
	for c in sim.coils:
		if c.id == id:
			sim.Machinery.use_coil(sim, c)
			return


## a click on PULL ×n
func pull(n: int) -> void:
	sim.Gacha.summon_pull(sim, n)


func unhold() -> void:
	sim.Story.clear_hold(sim)


# ── getters ──────────────────────────────────────────────────────────────

func me() -> Dictionary:
	var p := sim.player
	return {"x": p.x, "y": p.y, "vx": p.vx, "vy": p.vy, "g": p.grounded, "who": sim.party[sim.active],
		"form": p.form, "climbing": p.climbing, "face": p.face}


func active() -> String:
	return sim.party[sim.active]


func peak_y() -> float:
	return sim.peak_y


## every solid in play, as the prototype's __VAL.geom reported them
func geom() -> Array:
	var out: Array = []
	for s in sim.all_solids():
		if s.gate:
			continue
		out.append({"x": s.x, "y": s.y, "w": s.w, "h": s.h, "oneway": s.oneway, "works": s.works})
	return out


func door_rects() -> Array:
	return sim.doors.map(func(d): return {"x": d.x, "y": d.y, "w": d.w, "h": d.h})


# ── places to stand ──────────────────────────────────────────────────────

## Somewhere to stand in every named place, found from the geometry rather
## than typed in: the top of a solid inside the place, near its middle, with
## nothing overhead for a body's height and no spikes underfoot.
## tests/test_places.gd lands on every one of them.
func landmarks() -> Array:
	var out: Array = []
	for a in sim.AREAS:
		var spot: Variant = _spot_in(a)
		out.append({"name": a.name, "key": a.key, "lvl": a.lvl, "x0": a.x0,
			"x": spot.x if spot else NAN, "y": spot.y if spot else NAN})
	return out


func _spot_in(a: Dictionary) -> Variant:
	var y_lo: float = a.y0 if a.has("y0") else -420.0
	var y_hi: float = a.y1 if a.has("y1") else 600.0
	var cx := clampf((a.x0 + a.x1) / 2, 40, sim.WORLD_W - 60)
	var best: Variant = null
	var best_d := INF
	var list := sim.all_solids()
	for s in list:
		if s.gate or s.crumble:
			continue
		var top: float = s.y
		if top < y_lo or top >= y_hi:
			continue
		var x0 := maxf(s.x, a.x0) + 4
		var x1 := minf(s.x + s.w, a.x1) - 26
		if x1 < x0:
			continue
		var x := clampf(cx, x0, x1)
		var room := {"x": x - 4, "y": top - 64, "w": 30.0, "h": 63.0}
		var clear := true
		for t in list:
			if t != s and not t.oneway and sim.overlap(room, t):
				clear = false
				break
		for hz in sim.hazards:
			if sim.overlap({"x": x - 30, "y": top - 40, "w": 82.0, "h": 50.0}, hz):
				clear = false
		if clear and absf(x - cx) < best_d:
			best_d = absf(x - cx)
			best = {"x": x, "y": top - 28}
	return best
