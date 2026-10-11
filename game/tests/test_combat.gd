extends "res://tests/lib/case.gd"
## Combat, against reference/combat.json.
##
## reference/combat.js played every scenario in reference/combat-scenarios.json
## on the prototype, stepping it at exactly 1/60s with every random roll pinned;
## this plays the same list on the port with the same pin, builds the same
## snapshots the same way, and they have to agree. A pinned roll can't depend
## on the order rolls are drawn in, which is the only reason two programs can
## be held to the same fight.

const Ref := preload("res://tests/lib/reference.gd")
const Dev := preload("res://dev/dev.gd")
const Sim := preload("res://core/sim/sim.gd")

var dev: Dev
var ticks := 0


func tick(n := 1) -> void:
	dev.tick(n)
	ticks += n


func key(action: String, down: bool) -> void:
	dev.sim.input.set_action(action, down, down)


static func r2(v: float) -> float:
	return floorf(v * 100 + 0.5) / 100


static func st(o: Dictionary) -> Dictionary:
	var q := {}
	for k in o:
		if o[k] > 0:
			q[k] = floorf(o[k] * 1000 + 0.5) / 1000
	return q


## the prototype's snapshot, field for field (reference/combat.js)
func snap(label: String) -> Dictionary:
	var s := dev.sim
	var p := s.player
	var hps := {}
	var lvls := {}
	for id in s.party:
		hps[id] = r2(s.hp_pool[id])
		lvls[id] = "%d:%d" % [s.lvl_of(id), s.xp_of(id)]
	var b: Variant = null
	if s.boss != null:
		b = {"who": s.boss.who, "hp": r2(s.boss.hp), "state": s.boss.state, "x": r2(s.boss.x), "y": r2(s.boss.y),
			"dead": s.boss.dead}
	return {"label": label, "t": ticks,
		"player": {"x": r2(p.x), "y": r2(p.y), "vx": r2(p.vx), "vy": r2(p.vy), "hp": r2(p.hp), "maxhp": p.maxhp,
			"face": p.face, "form": p.form, "dead": p.dead > 0, "st": st(p.st), "who": s.party[s.active]},
		"hps": hps, "lvls": lvls, "xp": s.xp_tally, "kills": s.kill_tally, "electrons": s.electrons, "hplus": s.hplus,
		"enemies": s.enemies.map(func(e): return {"kind": e.kind, "x": r2(e.x), "y": r2(e.y), "hp": r2(e.hp),
			"lvl": e.lvl, "st": st(e.get("st", {}))}),
		"boss": b,
		"buffs": {"dmg": s.buffs.dmg, "def": s.buffs.def, "redirect": s.buffs.redirect},
		"zones": s.zones.size(), "bolts": s.bolts.size(), "beams": s.beams.size(),
		"warns": s.warns.filter(func(w): return not w.fired).size(),
		"drops": s.drops.size(), "ions": s.ions.size()}


func become(id: String) -> void:
	dev.set_party(["aqua", "wick"] if id == "aqua" else ["aqua", id])
	for k in 20:
		if dev.sim.party[dev.sim.active] == id:
			return
		dev.sim.swap_to(dev.sim.party.find(id))
		tick(20)


func run(sc: Dictionary) -> Array:
	dev = Dev.new(null, true)      # faithful: the prototype exactly
	dev.sandbox()
	dev.sim.const_random = sc.get("random", 0.5)
	ticks = 0
	var out: Array = []
	var s := dev.sim
	for o in sc.ops:
		match o.op:
			"become": become(o.id)
			"party": dev.set_party(o.ids)
			"lvl": dev.set_lvl(int(o.n))
			"warp": dev.warp(o.x, o.y)
			"face": s.player.face = int(o.d)
			"god": dev.god()
			"mortal": dev.mortal()
			"hurtAll": dev.hurt_all(o.f)
			"electrons": s.electrons = int(o.n)
			"readyHeavy": dev.ready_heavy()
			"spawn":
				var e: Dictionary = (Dev.Foes.make_drifter(s, o.x, o.y) if o.kind == "drifter" else Dev.Foes.make_radical(s, o.x, o.y))
				if o.get("frozen", false):
					e.frozen = true
				if o.has("hp"):
					e.hp = float(o.hp)
					e.maxhp = float(o.hp)
				if o.has("faceAway"):
					e.face = s.player.face if o.faceAway else -s.player.face
				s.enemies.append(e)
			"bossDummy": dev.boss_dummy(o.x, o.y)
			"summonBoss": dev.summon_boss(o.who)
			"aim": s.aim = Vector2(o.x, o.y)
			"press":
				key(o.action, true)
				tick(int(o.get("hold", 1)))
				key(o.action, false)
			"tick": tick(int(o.n))
			"snap": out.append(snap(o.label))
			"dps": out.append(_dps(o.secs))
			"bot": out.append_array(_bot(o.secs, int(o.get("every", 0))))
	return out


## reference/combat.js's damage bench, the same loop
func _dps(secs: float) -> Dictionary:
	dev.god()
	dev.clear()
	dev.drop_boss()
	dev.zap()
	dev.boss_dummy(4700, 398)
	dev.warp(4668, 420)
	dev.face_right()
	var h0: float = dev.sim.boss.hp
	var heavies := 0
	for i in int(secs * 60):
		dev.sim.aim = Vector2(4731, 429)
		var ready := dev.heavy_ready()
		if ready:
			heavies += 1
		var a := "heavy" if ready else "light"
		key(a, true)
		tick(1)
		key(a, false)
		dev.face_right()
		dev.god()
		dev.warp(4668, 420)
	tick(54)
	var h1: float = dev.sim.boss.hp
	return {"label": "dps", "damage": h0 - h1, "heavies": heavies, "dps": floorf((h0 - h1) / (secs + 0.9) * 100 + 0.5) / 100}


## reference/combat.js's fight bot, the same decisions on the same ticks
func _bot(secs: float, every: int) -> Array:
	var out: Array = []
	var s := dev.sim
	var result := "TIMED OUT"
	var held := {"left": false, "right": false}
	for t in int(secs * 60):
		var b: Variant = s.boss
		if b == null or b.dead:
			result = "WON"
			break
		if s.player.dead > 0:
			result = "DIED"
			break
		if t % 6 == 0:
			var gap: float = (b.x + b.w / 2) - (s.player.x + 11)
			var windup: bool = b.state != "idle" or s.warns.filter(func(w): return not w.fired).size() > 0
			var want: Variant = "keep"
			var press := ""
			if windup:
				if absf(gap) < 340:
					want = "left" if gap > 0 else "right"
					if s.player.grounded:
						press = "jump"
				else:
					want = null
			elif absf(gap) > 92:
				want = "right" if gap > 0 else "left"
			elif absf(gap) < 64:
				want = "left" if gap > 0 else "right"
			else:
				want = null
				press = "heavy" if (s.player.cd <= 0 and s.player.atk <= 0) else "light"
			if typeof(want) != TYPE_STRING or want != "keep":
				for k in ["left", "right"]:
					var on: bool = want == k
					if held[k] != on:
						held[k] = on
						key(k, on)
			if press != "":
				key(press, true)
		tick(1)
		for a in ["jump", "light", "heavy"]:
			dev.sim.input.set_action(a, false, false)
		if every and (t + 1) % every == 0:
			out.append(snap("t%d" % (t + 1)))
	for k in ["left", "right"]:
		key(k, false)
	var end := snap("end")
	end.result = result
	out.append(end)
	return out


## the first place two snapshots differ, as a path, or ""
static func diff(got: Variant, want: Variant, path := "") -> String:
	if (got is float or got is int) and (want is float or want is int):
		return "" if absf(float(got) - float(want)) < 1e-6 else "%s: got %s, want %s" % [path, got, want]
	if got is Dictionary and want is Dictionary:
		for k in want:
			if not got.has(k):
				return "%s.%s: missing" % [path, k]
			var d := diff(got[k], want[k], "%s.%s" % [path, k])
			if d != "":
				return d
		for k in got:
			if not want.has(k):
				return "%s.%s: extra (%s)" % [path, k, got[k]]
		return ""
	if got is Array and want is Array:
		if got.size() != want.size():
			return "%s: %d entries, want %d — got %s" % [path, got.size(), want.size(), JSON.stringify(got).left(240)]
		for i in want.size():
			var d := diff(got[i], want[i], "%s[%d]" % [path, i])
			if d != "":
				return d
		return ""
	if got == null and want == null:
		return ""
	return "" if got == want else "%s: got %s, want %s" % [path, got, want]


func test_every_scenario_fights_like_the_prototype() -> void:
	var scenarios: Variant = Ref.json("combat-scenarios.json")
	var golden: Variant = Ref.json("combat.json")
	if not check(scenarios != null and golden != null, "reference/combat-scenarios.json and combat.json read"):
		return
	var only := OS.get_environment("SCENARIO")
	for sc in scenarios:
		if only != "" and not sc.name.contains(only):
			continue
		if not check(golden.results.has(sc.name), "%s was measured on the prototype" % sc.name):
			continue
		var got := run(sc)
		var d := diff(got, golden.results[sc.name], sc.name)
		check(d == "", d)
