extends RefCounted
## The dev harness — the prototype's window.__VAL, for the port. It is the
## seam tests drive the game through: add a probe here rather than reaching
## into the simulation from a test.
##
## Wraps one Sim. The running game makes one for its own sim; a test makes one
## for a sim it built itself and steps it as fast as it likes.

const Sim := preload("res://core/sim/sim.gd")

var sim: Sim


func _init(s: Sim = null) -> void:
	sim = s if s != null else Sim.new()


## The dt every tick uses — computed the way the reference stepper computes
## it, (1000/60)/1000, so the two agree to the last bit. See reference/lib/proto.js.
const DT := (1000.0 / 60.0) / 1000.0


## run n ticks of exactly 1/60s
func tick(n := 1) -> void:
	for i in n:
		sim.step(DT)


# ── the verbs __VAL had ──────────────────────────────────────────────────

func sandbox() -> void:
	sim.setup_sandbox()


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
