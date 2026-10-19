extends RefCounted
## Fighting — the prototype's damage, statuses, party buffs, and everything
## the party throws: bolts, beams, zones, waves, the flare, the class verbs
## and the heavies. Line-for-line ports, as static functions taking the Sim
## `s` first. Enemy and boss behaviour is in foes.gd; the named moves are in
## moves.gd.
##
## A JavaScript Set of enemies (who a swing has hit) is an Array here, tested
## by identity with set_has: a Dictionary compares by content, and two
## enemies can be equal and still be two enemies.

const Moves := preload("res://core/sim/moves.gd")


# ═══ small things ═════════════════════════════════════════════════════════

static func set_has(set_: Array, e: Variant) -> bool:
	for x in set_:
		if is_same(x, e):
			return true
	return false


static func set_add(set_: Array, e: Variant) -> void:
	if not set_has(set_, e):
		set_.append(e)


## everything the party can hit: enemies.concat(boss && !boss.dead ? [boss] : [])
static func targets(s) -> Array:
	var out: Array = s.enemies.duplicate()
	if s.boss != null and not s.boss.dead:
		out.append(s.boss)
	return out


static func hypot(a: float, b: float) -> float:
	return sqrt(a * a + b * b)


## the electron deposits live in machinery.gd; every attack reaches them through here
static func box_deposits(s, box: Dictionary, dmg: float, dir: float) -> bool:
	return s.Machinery.box_deposits(s, box, dmg, dir)


static func rad_deposits(s, x: float, y: float, r: float, dmg: float) -> void:
	s.Machinery.rad_deposits(s, x, y, r, dmg)


static func refill_deposits(s) -> void:
	s.Machinery.refill_deposits(s)


# ═══ party buffs ══════════════════════════════════════════════════════════
# Several of the named moves do not hit anything at all — they change what
# everybody else's hits are worth for a while. One place to keep that.

static func give_buff(s, k: String, mult: float, secs: float) -> void:
	s.buffs[k] = maxf(s.buffs[k], mult)
	s.buffs[k + "T"] = maxf(s.buffs[k + "T"], secs)


static func update_buffs(s, dt: float) -> void:
	var b: Dictionary = s.buffs
	if b.dmgT > 0:
		b.dmgT -= dt
		if b.dmgT <= 0:
			b.dmg = 1.0
	if b.defT > 0:
		b.defT -= dt
		if b.defT <= 0:
			b.def = 1.0
	if b.redirectT > 0:
		b.redirectT -= dt
		if b.redirectT <= 0:
			b.redirect = null
	if b.redirect != null and s.hp_pool.has("kohl") and s.hp_pool.kohl <= s.max_hp_of("kohl") * 0.5:
		b.redirect = null
		b.redirectT = 0.0
		s.toast("the bond breaks")


static func clear_buffs(s) -> void:
	var b: Dictionary = s.buffs
	b.dmg = 1.0
	b.def = 1.0
	b.dmgT = 0.0
	b.defT = 0.0
	b.redirect = null
	b.redirectT = 0.0


## every point of damage the party deals goes through here
static func out_dmg(s, n: float) -> int:
	return int(maxf(1, s.js_round(n * s.buffs.dmg)))


## the party member worst off, as a fraction of their own health — or null
static func worst_off(s, skip := "") -> Variant:
	var a: Variant = null
	for b in s.party:
		if b != skip and s.hp_pool[b] > 0 and (a == null or s.hp_pool[b] / s.max_hp_of(b) < s.hp_pool[a] / s.max_hp_of(a)):
			a = b
	return a


static func heal_party(s, frac: float, all: bool) -> int:
	var ids: Array = s.party.duplicate() if all else ([worst_off(s)] if worst_off(s) != null else [])
	var any := 0
	for id in ids:
		if s.hp_pool[id] <= 0:
			continue
		var up := maxf(1, s.js_round(s.max_hp_of(id) * frac))
		var was: float = s.hp_pool[id]
		s.hp_pool[id] = minf(s.max_hp_of(id), s.hp_pool[id] + up)
		if s.hp_pool[id] > was:
			any += 1
		if id == s.char_now().id:
			s.player.hp = s.hp_pool[id]
	if any:
		var p = s.player
		for i in 10:
			s.P(p.x + 11 + s.rnd(-16, 16), p.y + 20, s.rnd(-50, 50), s.rnd(-150, -50), 0.7, 2.6, "#8fe7ff", 220)
		s.sfx("heal")
	return any


static func heal_flat(s, amount: float) -> float:
	var id: Variant = worst_off(s)
	if id == null or amount <= 0:
		return 0.0
	var was: float = s.hp_pool[id]
	s.hp_pool[id] = minf(s.max_hp_of(id), s.hp_pool[id] + s.js_round(amount))
	if id == s.char_now().id:
		s.player.hp = s.hp_pool[id]
	return s.hp_pool[id] - was


# ═══ zones ════════════════════════════════════════════════════════════════
# Anything that sits on the ground or hangs in the air and keeps being
# dangerous after you have stopped pressing the button.

static func add_zone(s, o: Dictionary) -> void:
	var z := {"t": 0.0, "life": 6.0, "tick": 0.0, "every": 0.5, "dmg": 1.0, "col": "#9fe8ff",
		"arm": 0.0, "pool": 0.0, "owner": null}
	z.merge(o, true)
	s.zones.append(z)


static func update_zones(s, dt: float) -> void:
	for i in range(s.zones.size() - 1, -1, -1):
		var z: Dictionary = s.zones[i]
		z.t += dt
		z.life -= dt
		if z.arm > 0:
			z.arm -= dt
			if z.arm <= 0 and z.has("onArm"):
				z.onArm.call(s, z)
		var live: bool = z.arm <= 0
		if live:
			z.tick += dt
			if z.tick >= z.every:
				z.tick = 0.0
				for e in targets(s):
					if e.dead or not s.overlap(e, z):
						continue
					var m := trait_mult(e, z)
					var n := out_dmg(s, z.dmg * m)
					damage_enemy(s, e, n, 1 if e.x > z.x + z.w / 2 else -1, false, true)
					z.pool += n
					if z.has("status"):
						inflict(s, e, z.get("statusHot") if (traits_of(e).get("flammable", false) and z.has("statusHot")) else z.status)
					if z.get("weaken", false):
						e.weak = maxf(e.get("weak", 0.0), 4)     # hits softer for a while
				if z.has("onPartyIn") and s.overlap(s.player, z):
					z.onPartyIn.call(s, z)
		if s.fxr() < dt * (70 if live else 24):
			s.P(z.x + s.rnd(0, z.w), z.y + s.rnd(0, z.h), s.rnd(-30, 30), s.rnd(-60, 10),
				s.rnd(0.3, 0.8), 2.4, z.col if live else "#9fb3c8", 120)
		if z.life <= 0:
			s.zones.remove_at(i)


# ═══ beams ════════════════════════════════════════════════════════════════
# Vesper's light. Fired as a ray, stopped by the first wall it meets, and
# drawn for a moment afterwards so you can see what you did.

static func fire_beam(s, x: float, y: float, ang: float, dmg: float, opt: Dictionary = {}) -> int:
	var max_len: float = opt.get("len", 520.0)
	var step := 8.0
	var length := max_len
	var cs := cos(ang)
	var sn := sin(ang)
	var d := step
	while d <= max_len:
		var px: float = x + cs * d
		var py: float = y + sn * d
		var blocked := false
		for s2 in s.all_solids():
			if s2.oneway:
				continue
			if px > s2.x and px < s2.x + s2.w and py > s2.y and py < s2.y + s2.h:
				blocked = true
				break
		if blocked:
			length = d - step
			break
		d += step
	var hit: Array = []
	d = 6.0
	while d <= length:
		var px: float = x + cs * d
		var py: float = y + sn * d
		var box := {"x": px - 7, "y": py - 7, "w": 14.0, "h": 14.0}
		for e in targets(s):
			if e.dead or set_has(hit, e) or not s.overlap(box, e):
				continue
			hit.append(e)
			damage_enemy(s, e, out_dmg(s, dmg * trait_mult(e, opt)), 1 if cs > 0 else -1)
			if opt.has("status"):
				inflict(s, e, opt.status)
		box_deposits(s, box, 1, 1 if cs > 0 else -1)
		d += 7
	s.beams.append({"x": x, "y": y, "ang": ang, "len": length, "t": 0.0, "life": 0.22, "col": opt.get("col", "#ff9a52")})
	return hit.size()


static func update_beams(s, dt: float) -> void:
	for i in range(s.beams.size() - 1, -1, -1):
		s.beams[i].life -= dt
		if s.beams[i].life <= 0:
			s.beams.remove_at(i)


# ═══ travelling water waves ═══════════════════════════════════════════════

static func spawn_wave(s, x: float, y: float, dir: float, big: bool) -> void:
	s.waves.append({"x": x, "y": y, "dir": dir, "big": big, "life": 1.5 if big else 0.95, "max": 1.5 if big else 0.95,
		"spd": 620.0 if big else 520.0, "h": 250.0 if big else 140.0,
		"dmg": (5 if big else 2) + s.heavy_bonus(s.char_now().id), "hit": []})
	var cols := ["#8ff3ff", "#eafdff", "#3fc9d8"]
	for i in (40 if big else 18):
		s.P(x, y + s.rnd(-40, 40), dir * s.rnd(200, 520), s.rnd(-260, 60), s.rnd(0.3, 0.7), s.rnd(3, 7),
			cols[int(s.fxr() * cols.size())], 420)


static func update_waves(s, dt: float) -> void:
	for w in s.waves:
		w.life -= dt
		w.x += w.dir * w.spd * dt
		var box := {"x": w.x - (10 if w.dir > 0 else 44), "y": w.y - w.h / 2, "w": 54.0, "h": w.h}
		for e in targets(s):
			if e.dead or set_has(w.hit, e):
				continue
			if s.overlap(box, e):
				w.hit.append(e)
				damage_enemy(s, e, w.dmg, w.dir, w.big)
		if not w.has("dep"):
			w.dep = 1
			box_deposits(s, box, 3, w.dir)
		if s.fxr() < dt * 60:
			s.P(w.x + s.rnd(-24, 24), w.y + s.rnd(-w.h / 2, w.h / 2), -w.dir * s.rnd(40, 200), s.rnd(-140, 40),
				s.rnd(0.25, 0.6), s.rnd(2, 6), "#8ff3ff" if s.fxr() < 0.5 else "#eafdff", 380)
	# a wave that has run off the screen is gone — the prototype filters on the camera
	s.waves = s.waves.filter(func(w): return w.life > 0 and w.x > s.cam - 200 and w.x < s.cam + s.W + 200)


# ═══ status effects ═══════════════════════════════════════════════════════
# Attacks stopped being interchangeable when classes went in; statuses are
# what make them stop being interchangeable WITHIN a class. Traits decide who
# is vulnerable to what — properties of the thing being hit.

## what a thing IS, which decides what lands on it
static func traits_of(e: Dictionary) -> Dictionary:
	if e.has("traits"):
		return e.traits
	if e.kind == "drifter":
		return {"flammable": true}
	if e.kind == "radical":
		return {"oxidizes": true}
	if e.get("who", "") == "ox":
		return {}                         # it is the oxidiser; nothing oxidises it
	if e.get("who", "") == "brine":
		return {"oxidizes": true}         # chlorine wants the electron too
	return {}


static func status_immune(e: Dictionary, k: String) -> bool:
	var t := traits_of(e)
	if t.get("noStatus", false):
		return true
	if (k == "burn" or k == "bburn") and t.get("fireproof", false):
		return true
	return false


static func inflict(s, e: Variant, k: String, mult := 1.0) -> bool:
	if e == null or e.dead or status_immune(e, k):
		return false
	if not s.STATUS.has(k):
		return false
	var S: Dictionary = s.STATUS[k]
	if not e.has("st"):
		e.st = {}
	# badly burned replaces burn rather than stacking beside it
	if k == "bburn":
		e.st.burn = 0.0
	if k == "burn" and e.st.get("bburn", 0.0) > 0:
		return false
	e.st[k] = maxf(e.st.get(k, 0.0), S.dur * (mult if mult else 1.0))
	if not e.has("stT"):
		e.stT = {}
	s.ring(e.x + e.w / 2, e.y + e.h / 2, S.col, 4, 46, 0.3)
	return true


static func has_status(e: Variant, k: String) -> bool:
	return e != null and e.has("st") and e.st.get(k, 0.0) > 0


## a damage multiplier for one attack against one target
static func trait_mult(e: Dictionary, o: Dictionary) -> float:
	var t := traits_of(e)
	var m := 1.0
	if o.get("vsFlammable", 0) and t.get("flammable", false):
		m *= o.vsFlammable
	if o.get("vsOxidize", 0) and t.get("oxidizes", false):
		m *= o.vsOxidize
	return m


static func update_statuses(s, dt: float) -> void:
	for e in targets(s):
		if not e.has("st"):
			continue
		for k in e.st.keys():
			if e.st[k] <= 0:
				continue
			if k != "unreact":
				e.st[k] -= dt
			var S: Dictionary = s.STATUS[k]
			if S.has("tick"):
				if not e.has("stT"):
					e.stT = {}
				e.stT[k] = e.stT.get(k, 0.0) + dt
				if e.stT[k] >= S.every:
					e.stT[k] = 0.0
					if e.st[k] > 0:
						damage_enemy(s, e, S.tick, 0, false, true)
			if e.st[k] > 0 and s.fxr() < dt * (30 if k == "bburn" else 14):
				s.P(e.x + s.rnd(0, e.w), e.y + s.rnd(0, e.h), s.rnd(-20, 20), s.rnd(-70, -20), 0.5, 2, S.col, 180)


# ═══ damage ═══════════════════════════════════════════════════════════════

static func damage_enemy(s, e: Dictionary, dmg: float, dir: float, big := false, over_time := false) -> void:
	# AURUM: while it is unreactive nothing in the party can touch it except
	# the gold that silenced it, and five of those hits bring it back.
	if has_status(e, "unreact") and not over_time:
		if s.char_now().id != "aurum":
			s.ring(e.x + e.w / 2, e.y + e.h / 2, s.STATUS.unreact.col, 3, 40, 0.25)
			s.sfx("unreact")
			return
		e.unreactHits = e.get("unreactHits", 0) + 1
		if e.unreactHits >= 5:
			e.st.unreact = 0.0
			e.unreactHits = 0
			s.toast("the silence breaks")
	e.hp -= dmg
	e.flash = 0.14
	var cx: float = e.x + e.w / 2
	var cy: float = e.y + e.h / 2
	s.hitstop = maxf(s.hitstop, 0.09 if big else 0.055)
	s.shake_it(12 if big else 5, 0.3 if big else 0.16)
	s.sfx("hit")
	s.burst(cx, cy, 16 if big else 8, "#ff4d6d", 340 if big else 200, 3.6)
	s.burst(cx, cy, 5, "#eafdff", 260, 2.6)
	if not over_time:
		if e.kind == "boss":
			e.vx = dir * 60.0
		else:
			e.vx = dir * (460.0 if big else 250.0)
			e.vy = -300.0 if big else -140.0
	if e.hp <= 0:
		kill_enemy(s, e)


static func kill_enemy(s, e: Dictionary) -> void:
	if e.dead:
		return
	e.dead = true
	var cx: float = e.x + e.w / 2
	var cy: float = e.y + e.h / 2
	s.sfx("kill")
	s.shake_it(9, 0.28)
	s.burst(cx, cy, 26, "#b45cff", 320, 5)
	s.burst(cx, cy, 10, "#ff4d6d", 240, 4)
	s.ring(cx, cy, "#b45cff", 8, 76, 0.4)
	grant_xp(s, s.XP_KILL.get(e.kind, 8))
	if e.kind != "boss" and not e.get("summoned", false) and e.has("home"):
		s.respawn_queue.append({"kind": e.kind, "x": e.home.x, "y": e.home.y, "bornBeat": e.get("bornBeat", 0),
			"under": e.get("under", false), "t": s.RESPAWN_SECS})
	var n := 24 if e.kind == "boss" else (2 if e.kind == "drifter" else 3)
	for i in n:
		s.drops.append({"x": cx, "y": cy, "vx": s.rndg(-190, 190), "vy": s.rndg(-330, -120), "age": 0.0,
			"got": false, "ph": s.rnd(0, 6.3)})
	# it was hoarding ions it took off somebody
	if e.kind == "boss":
		# Knockback can put a boss flat against its own lo/hi stop — and for the
		# Oxidizer that stop is 8px from the sealed gate, so an ion offset 70 to
		# the west lands on the far side of the barrier and can never be had.
		# Both of them go inside the arena, whatever the boss was doing.
		var L: float = e.get("lo", 0.0) + 80
		var R: float = e.get("hi", s.WORLD_W) - 110
		var gy: float = (s.WORKS_Y if e.get("who", "") == "brine" else s.FLOOR_Y) - 36
		var mid := clampf(cx, L + 70, R - 70)    # move the PAIR, so they never stack
		drop_ion(s, mid - 70, gy, 0)
		drop_ion(s, mid + 70, gy, 1.9)
	elif s.summon_unlocked and s.rand() < (0.02 if e.kind == "drifter" else 0.03):
		# some of them still had one on them
		drop_ion(s, cx, cy if e.get("under", false) else minf(cy, s.FLOOR_Y - 30), s.rnd(0, 6.3))


## An ion that lands where you are not allowed to walk is an ion you cannot
## have — and the summon lessons wait on you having them. So every ion gets
## put back inside whatever box the player is actually in right now.
static func drop_ion(s, x: float, y: float, ph: float) -> void:
	if s.gate_closed:
		x = maxf(x, s.GATE.x + s.GATE.w + 46)
	if s.works_gate:
		x = maxf(x, s.WORKS_GATE.x + s.WORKS_GATE.w + 46)
	# (the lesson hold clamps it too — stage 4)
	s.ions.append({"x": clampf(x, 40, s.WORLD_W - 40), "y": y, "got": false, "ph": ph})


# ═══ what lands on the player ═════════════════════════════════════════════
# Immunity only means something if there is something to be immune to, so
# the player carries the same four statuses the enemies do. Nothing in the
# world applies them yet — the things that will are the next job — but the
# rules are here and they are testable.

static func inflict_player(s, k: String) -> bool:
	var ch2: Dictionary = s.char_now()
	var p = s.player
	if p.form != "H":
		return false              # a compound is a different body
	if ch2.get("imm", "") == "all":
		s.toast(ch2.name + " does not react")
		return false
	if ch2.get("imm", "") == "fire" and (k == "burn" or k == "bburn"):
		s.toast(ch2.name + " does not burn")
		return false
	# LUME — freeze a superfluid and it simply stops having edges
	if k == "freeze" and ch2.id == "lume":
		p.superfluid = 3.0
		p.iframe = maxf(p.iframe, 0.4)
		s.ring(p.x + 11, p.y + 13, "#eafdff", 10, 150, 0.7)
		s.toast("superfluidity — she goes straight through")
		return false
	p.st[k] = maxf(p.st.get(k, 0.0), s.STATUS[k].dur)
	s.ring(p.x + 11, p.y + 13, s.STATUS[k].col, 5, 60, 0.4)
	return true


static func update_player_status(s, dt: float) -> void:
	var p = s.player
	p.superfluid = maxf(0.0, p.superfluid - dt)
	if p.superfluid > 0:
		# she phases through things, and freezes whatever she passes through
		p.iframe = maxf(p.iframe, 0.1)
		for e in targets(s):
			if e.dead or not s.overlap(p, e):
				continue
			inflict(s, e, "freeze")
		if s.fxr() < dt * 40:
			s.P(p.x + s.rnd(0, 22), p.y + s.rnd(0, 26), s.rnd(-40, 40), s.rnd(-40, 40), 0.5, 2, "#eafdff", 120)
	for k in p.st.keys():
		if p.st[k] <= 0:
			continue
		p.st[k] -= dt
		var S: Dictionary = s.STATUS[k]
		if S.has("tick"):
			p.stT[k] = p.stT.get(k, 0.0) + dt
			if p.stT[k] >= S.every:
				p.stT[k] = 0.0
				p.hp -= S.tick
				s.hp_pool[s.char_now().id] = p.hp
				if p.hp <= 0:
					p.hp = 0.0
					s.hp_pool[s.char_now().id] = 0.0
		if p.st[k] > 0 and s.fxr() < dt * 16:
			s.P(p.x + s.rnd(0, 22), p.y + s.rnd(0, 26), s.rnd(-20, 20), s.rnd(-70, -20), 0.5, 2, S.col, 160)


static func hurt_player(s, dmg: float, from_x: float, steal := 0) -> void:
	var p = s.player
	if p.iframe > 0 or p.dead > 0 or s.state != "play":
		return
	var cf_a: Variant = s.compound_now()
	if cf_a and cf_a.traits.get("armor", 0):
		dmg = maxf(1, s.js_round(dmg * cf_a.traits.armor))
	# TANK: the swing is slow and wide, and for as long as it lasts the thing
	# swinging it does not care very much what hits it.
	if not cf_a and p.guard > 0:
		dmg = maxf(1, s.js_round(dmg * 0.45))
		s.ring(p.x + 11, p.y + 13, s.CLASSES.tank.tint, 4, 54, 0.3)
	if s.buffs.def > 1:
		dmg = maxf(1, s.js_round(dmg / s.buffs.def))
	# KOHL — a bond he tied earlier: this one is his to take
	if s.buffs.redirect != null and s.buffs.redirect == s.char_now().id and s.hp_pool.kohl > 0:
		s.hp_pool.kohl = maxf(0.0, s.hp_pool.kohl - dmg)
		s.ring(p.x + 11, p.y + 13, "#6fd3a0", 5, 70, 0.4)
		s.sfx("redirect")
		p.iframe = 0.95
		if s.hp_pool.kohl <= 0:
			s.buffs.redirect = null
			s.toast("Kohl is down")
		return
	# KOHL — or a bond he tied around the thing hitting you
	if s.boss != null and not s.boss.dead and s.boss.get("reflect", 0.0) > 0 and s.boss.get("reflectT", 0.0) > 0:
		var back := maxf(1, s.js_round(dmg * s.boss.reflect))
		damage_enemy(s, s.boss, back, 1 if s.boss.x > p.x else -1, false, true)
		s.ring(s.boss.x + s.boss.w / 2, s.boss.y + s.boss.h / 2, "#6fd3a0", 5, 80, 0.4)
	p.hp -= dmg
	p.iframe = 0.95
	p.vx = (-1.0 if p.x < from_x else 1.0) * 260
	p.vy = -260.0
	s.shake_it(9, 0.3)
	s.hitstop = 0.07
	s.sfx("hurt")
	s.burst(p.x + 11, p.y + 13, 10, "#ff4d6d", 220, 4)
	s.hud_fx("hurt")
	if steal and s.electrons > 0:
		var n := mini(s.electrons, steal)
		s.electrons -= n
		s.hud_fx("loss")
		for i in n:
			s.P(p.x + 11, p.y + 13, s.rnd(-90, 90), s.rnd(-190, -60), 0.7, 3, "#b45cff", 300)
	if p.hp <= 0:
		p.hp = 0.0
		s.hp_pool[s.char_now().id] = 0.0
		s.burst(p.x + 11, p.y + 13, 32, s.char_now().color, 400, 5)
		s.ring(p.x + 11, p.y + 13, s.char_now().color, 10, 120, 0.5)
		if s.any_left():
			# whoever is still standing steps in
			for i in s.party.size():
				if s.hp_pool[s.party[i]] > 0:
					s.active = i
					break
			s.sync_active()
			p.swap_cd = 0.7
			p.swap_fx = 0.55
			p.iframe = 1.25
			p.atk = 0.0
			p.charge = 0.0
			p.dash = null
			p.cd = 0.0
			s.shake_it(15, 0.5)
			s.hitstop = 0.1
			s.sfx("stand_in")
			s.ring(p.x + 11, p.y + 13, s.char_now().color, 6, 90, 0.45)
		else:
			p.dead = 1.4
			s.sfx("kill")
			s.shake_it(16, 0.6)


static func respawn(s) -> void:
	var p = s.player
	if p.form != "H":
		s.unbond()
	# a node outside a sealed arena is not a place you can respawn to
	if s.gate_closed and s.checkpoint.x < s.GATE.x + s.GATE.w:
		s.checkpoint = {"x": s.GATE.x + 70, "y": 400.0}
		if s.boss != null and not s.boss.dead:     # and the fight starts over, fairly
			var b: Dictionary = s.boss
			b.hp = b.maxhp
			b.x = 5300.0
			b.y = 280.0
			b.vx = 0.0
			b.vy = 0.0
			b.state = "idle"
			b.t = 1.6
			b.pulse = null
			b.flash = 0.0
			s.enemies = []
	s.safe_spot = {"x": s.checkpoint.x, "y": s.checkpoint.y}
	s.reset_crumbles()
	refill_deposits(s)
	for id in s.roster:
		s.hp_pool[id] = s.max_hp_of(id)
	s.active = 0
	s.sync_active()
	p.iframe = 1.2
	p.vx = 0.0
	p.vy = 0.0
	p.x = s.checkpoint.x
	p.y = s.checkpoint.y
	s.electrons = maxi(0, s.electrons - 2)


# ═══ levels ═══════════════════════════════════════════════════════════════
# The one you are playing takes the full share; anyone else standing in the
# party takes half. Benched characters learn nothing — rotating them through
# is the point of the party screen.

static func grant_xp(s, amount: int) -> void:
	s.xp_tally += amount
	s.kill_tally += 1
	var levelled: Array = []
	for i in s.party.size():
		var id: String = s.party[i]
		if s.hp_pool[id] <= 0:
			continue               # down means out
		s.xp_pool[id] = s.xp_of(id) + (amount if i == s.active else int(s.js_round(amount * 0.5)))
		var up := false
		while s.lvl_of(id) < s.MAX_LEVEL and s.xp_pool[id] >= s.xp_need(s.lvl_of(id)):
			s.xp_pool[id] -= s.xp_need(s.lvl_of(id))
			s.lvl_pool[id] = s.lvl_of(id) + 1
			up = true
		if up:
			levelled.append(id)
	for id in levelled:
		on_level_up(s, id)


static func on_level_up(s, id: String) -> void:
	s.hp_pool[id] = s.max_hp_of(id)                 # a level restores you
	var c: Dictionary = s.CHARS[id]
	var p = s.player
	if id == s.party[s.active]:
		s.sync_active()
		p.hp = p.maxhp
		s.ring(p.x + 11, p.y + 13, c.color, 10, 130, 0.6)
		s.ring(p.x + 11, p.y + 13, "#ffffff", 4, 80, 0.45)
		s.burst(p.x + 11, p.y + 13, 34, c.color, 340, 5)
		s.flash_screen(0.22)
	s.sfx("level_up")
	s.later(0.12, func(s2): s2.sfx("level_up2"))
	s.toast(c.name + "  reached  LEVEL " + str(s.lvl_of(id)))


# ═══ the class verbs ══════════════════════════════════════════════════════

static func attack_box(s) -> Dictionary:
	var p = s.player
	var kind: int = p.atk_kind
	var cf: Variant = s.compound_now()
	var ch: Dictionary = s.char_now()
	var L: Dictionary = ch.light
	if cf:
		var reach: float = (54.0 if kind == 1 else 62.0) * cf.reach
		var hgt: float = (40.0 if kind == 1 else 50.0) * cf.reach
		return {"x": p.x + 10 if p.face > 0 else p.x + p.w - 10 - reach, "y": p.y - (hgt - p.h) / 2, "w": reach, "h": hgt}
	var k: String = s.class_of(ch.id).light
	var reach: float = L.reach if kind == 1 else L.reach2
	var hgt: float = (36.0 if kind == 1 else 46.0) * (ch.r / 13.0)
	if k == "jab":
		reach *= 0.82          # a point, not a sweep
		hgt *= 0.72
	if k == "shove":
		reach *= 0.95          # tall, and it goes both ways
		hgt *= 1.9
	if k == "pulse":           # a ring, centred on you
		var r: float = 30 + 46 * (1 - p.atk / maxf(0.01, L.dur if kind == 1 else L.dur2))
		return {"x": p.x + 11 - r, "y": p.y + 13 - r * 0.78, "w": r * 2, "h": r * 1.56}
	if k == "shove":
		return {"x": p.x + 11 - reach, "y": p.y - (hgt - p.h) / 2, "w": reach * 2, "h": hgt}
	return {"x": p.x + 10 if p.face > 0 else p.x + p.w - 10 - reach, "y": p.y - (hgt - p.h) / 2, "w": reach, "h": hgt}


## ── MAGE: the mote ──────────────────────────────────────────────────────
## The only basic attack in the game that is not a box stapled to your
## body. It leaves, it travels, it pops on the first thing it touches.
static func spawn_bolt(s, x: float, y: float, dir: float, dmg: float, col: String, o: Dictionary = {}) -> void:
	var b := {"x": x, "y": y, "vx": dir * o.get("speed", 520.0), "vy": s.rndg(-14, 14), "dmg": dmg, "col": col,
		"life": o.get("life", 0.95), "t": 0.0, "ph": s.rnd(0, 6.3), "hit": [], "r": o.get("r", 9.0),
		"knock": 0.0, "gravity": 0.0, "spin": false}
	b.merge(o, true)
	s.bolts.append(b)


static func update_bolts(s, dt: float) -> void:
	for i in range(s.bolts.size() - 1, -1, -1):
		var b: Dictionary = s.bolts[i]
		b.t += dt
		b.life -= dt
		if b.gravity:
			b.vy += b.gravity * dt
		if b.spin:
			b.ph += dt * 22
		b.x += b.vx * dt
		b.y += b.vy * dt
		if s.fxr() < dt * 40:
			s.P(b.x, b.y, -b.vx * 0.06 + s.rnd(-30, 30), s.rnd(-30, 30), 0.3, 2, b.col, 180)
		var gone: bool = b.life <= 0
		if not gone:
			for s2 in s.all_solids():
				if s2.oneway:
					continue
				if b.x > s2.x and b.x < s2.x + s2.w and b.y > s2.y and b.y < s2.y + s2.h:
					gone = true
					break
		if not gone:
			var box := {"x": b.x - b.r, "y": b.y - b.r, "w": b.r * 2, "h": b.r * 2}
			for e in s.enemies:
				if e.dead or set_has(b.hit, e):
					continue
				if s.overlap(box, e):
					b.hit.append(e)
					_bolt_lands(s, b, e)
					gone = true
					break
			if not gone and s.boss != null and not s.boss.dead and s.overlap(box, s.boss):
				_bolt_lands(s, b, s.boss)
				gone = true
			if not gone and box_deposits(s, box, 1, signf(b.vx)):
				gone = true
		if gone:
			s.burst(b.x, b.y, 9, b.col, 150, 2.4)
			s.sfx("pop")
			s.bolts.remove_at(i)


static func _bolt_lands(s, b: Dictionary, e: Dictionary) -> void:
	var n := out_dmg(s, b.dmg * trait_mult(e, b))
	damage_enemy(s, e, n, signf(b.vx))
	if b.knock:
		e.vx = signf(b.vx) * b.knock
		e.vy = -140.0
	if b.has("status") and (not b.has("statusIf") or traits_of(e).get(b.statusIf, false)):
		inflict(s, e, b.status)


static func spawn_slash_fx(s, kind: int) -> void:
	var ch: Dictionary = s.char_now()
	var wet: bool = s.compound_now() != null
	var p = s.player
	var dirx: float = p.face
	var reach: float = 34.0 if wet else ch.r * 2
	var ox: float = p.x + 11 + dirx * reach
	var oy: float = p.y + 13
	var hot: String = "#eafdff" if wet else ch.core
	var cool: String = "#6be7f5" if wet else ch.color
	for i in 16:
		var spread: float = s.rnd(-0.85, 0.85)
		var a: float = (0.0 if dirx > 0 else PI) + spread
		var sp: float = s.rnd(180, 420) * (1.25 if kind == 2 else 1.0)
		var px: float = ox + cos(a) * s.rnd(0, 18)
		var py: float = oy + sin(a) * s.rnd(0, 22)
		s.P(px, py, cos(a) * sp, sin(a) * sp - 40, s.rnd(0.16, 0.34), s.rnd(2, 5.5), hot if kind == 2 else cool, 60)
	s.parts.append({"arc": true, "x": ox, "y": oy, "dir": dirx, "life": 0.2, "max": 0.2, "kind": kind,
		"col": hot if kind == 2 else cool, "scale": 1.4 if wet else ch.r / 13.0})


static func fire_flare(s, kind := "") -> void:
	var p = s.player
	var combust := kind == "combust"
	if kind == "updraft":
		p.flare = {"x": p.x + 11, "y": p.y + 13, "r": 24.0, "t": 0.0, "hit": [], "max": 126.0,
			"dmg": 2 + s.hb(), "dur": 0.4, "slow": false, "col": "#c9a9ff"}
		s.ring(p.x + 11, p.y + 13, "#c9a9ff", 14, 150, 0.45)
		s.burst(p.x + 11, p.y + 13, 30, "#d5bcff", 300, 5)
		s.shake_it(9, 0.28)
		s.hitstop = 0.05
		s.sfx("updraft")
		return
	p.flare = {"x": p.x + 11, "y": p.y + 13, "r": 34.0 if combust else 26.0, "t": 0.0, "hit": [],
		"max": 182.0 if combust else 148.0, "dmg": (3 if combust else 4) + s.hb(), "dur": 0.62 if combust else 0.42,
		"slow": combust, "col": "#5fe0c8" if combust else "#ff7a59"}
	if combust:
		s.ring(p.x + 11, p.y + 13, "#5fe0c8", 26, 210, 0.62)
		s.ring(p.x + 11, p.y + 13, "#c8fff2", 12, 150, 0.5)
		s.burst(p.x + 11, p.y + 13, 40, "#5fe0c8", 400, 6)
		s.burst(p.x + 11, p.y + 13, 18, "#c8fff2", 300, 5)
		s.shake_it(16, 0.55)
		s.hitstop = 0.09
		s.sfx("combust")
		s.flash_screen(0.3)
	else:
		s.ring(p.x + 11, p.y + 13, "#eafdff", 20, 190, 0.45)
		s.ring(p.x + 11, p.y + 13, "#ff7a59", 10, 150, 0.55)
		s.burst(p.x + 11, p.y + 13, 42, "#eafdff", 560, 6)
		s.burst(p.x + 11, p.y + 13, 22, "#ff7a59", 420, 5)
		s.shake_it(20, 0.5)
		s.hitstop = 0.1
		s.sfx("flare")
		s.flash_screen(0.5)


# ═══ the player's half of a fight, each tick ══════════════════════════════
# The prototype's updatePlayer from "attacks" to the end: the swing in
# progress, starting a new one, the heavy, Kohl's slam, Wick's dash, Tallow's
# flask, the flare, pickups, ammonia's aura, ions, and enemy contact.

static func player_attacks(s, dt: float, ch: Dictionary, cf: Variant, locked: bool, mv: String) -> void:
	var p = s.player
	# ── attacks ──
	if p.atk > 0:
		p.atk -= dt
		var kind: int = p.atk_kind
		var dur: float = ch.light.dur if kind == 1 else ch.light.dur2
		var t: float = dur - p.atk
		var verb: String = "combo" if cf else s.class_of(ch.id).light
		if verb != "bolt" and t > dur * 0.17 and t < dur * 0.62:
			var box := attack_box(s)
			var base: float = (cf.dmg if cf else ch.light.dmg) + s.lb()
			var landed := 0
			for e in s.enemies:
				if e.dead or set_has(p.hit_list, e):
					continue
				if not s.overlap(box, e):
					continue
				p.hit_list.append(e)
				var dmg: float = base
				var dir: float = p.face
				if verb == "jab":
					# ASSASSIN: hitting something that is not looking at you is worth
					# three of hitting something that is.
					var facing_away: bool = e.has("face") and e.face == p.face
					if facing_away:
						dmg = base * 3
						s.burst(e.x + e.w / 2, e.y + e.h / 2, 14, "#ff5c8a", 260, 3)
						s.sfx("backstab")
						s.hitstop = maxf(s.hitstop, 0.05)
						s.toast("from behind")
				if verb == "shove":
					dir = 1.0 if (e.x + e.w / 2) > (p.x + 11) else -1.0     # it goes both ways
					e.vx = dir * 420
					e.vy = -210.0
				if verb == "pulse":
					dir = 1.0 if (e.x + e.w / 2) > (p.x + 11) else -1.0
				if mv != "" and Moves.has_on_hit(mv):
					dmg = Moves.on_hit(s, mv, e, dmg)
				damage_enemy(s, e, out_dmg(s, maxf(1, s.js_round(dmg))), dir)
				landed += 1
			box_deposits(s, box, 1, p.face)
			if s.boss != null and not s.boss.dead and not set_has(p.hit_list, s.boss) and s.overlap(box, s.boss):
				p.hit_list.append(s.boss)
				var bd := base
				if mv != "" and Moves.has_on_hit(mv):
					bd = Moves.on_hit(s, mv, s.boss, bd)
				damage_enemy(s, s.boss, out_dmg(s, bd), ((1.0 if s.boss.x > p.x else -1.0) if verb == "shove" else p.face))
				landed += 1
			# SUPPORT: it barely hurts, but every connection puts something back
			# into whoever in the party is worst off — including you.
			if verb == "pulse" and landed:
				var worst: Variant = null
				for id in s.party:
					if s.hp_pool[id] > 0 and (worst == null or s.hp_pool[id] / s.max_hp_of(id) < s.hp_pool[worst] / s.max_hp_of(worst)):
						worst = id
				if worst != null:
					var heal := maxf(1, s.js_round(s.max_hp_of(worst) * 0.035) * landed)
					s.hp_pool[worst] = minf(s.max_hp_of(worst), s.hp_pool[worst] + heal)
					if worst == s.char_now().id:
						p.hp = s.hp_pool[worst]
					for i in 6:
						s.P(p.x + 11 + s.rnd(-14, 14), p.y + 13, s.rnd(-40, 40), s.rnd(-120, -40), 0.6, 2.4, "#8fe7ff", 200)
					s.sfx("pulse_heal")
		if p.atk <= 0 and p.combo == 1:
			p.combo_win = 0.28

	if not locked and s.input.just("light") and p.atk <= 0 and p.lcd <= 0:
		if mv != "" and Moves.has_light(mv):
			p.atk_kind = 1
			p.combo = 1
			p.atk = ch.light.dur
			p.hit_list = []
			# A move that does its own thing sets player.atk to 0 the moment it
			# returns, which takes the swing's own duration off the clock — so
			# for Oxa, Tallow, Corri and Lume the ONLY limit on the basic attack
			# was how fast you could click, and all four sat at the top of the
			# damage table for that reason alone. A custom light still costs a
			# swing: its own, unless it asks for a different one.
			var lcd: Variant = Moves.light_cd(mv)
			p.lcd = lcd if lcd != null else ch.light.dur
			s.swing_count += 1
			p.vx *= 0.6
			if Moves.light(s, mv) == true:
				p.atk = 0.0                # it did its own thing
			spawn_slash_fx(s, 1)
		else:
			var kind: String = "combo" if cf else s.class_of(ch.id).light
			var second: bool = p.combo_win > 0
			p.atk_kind = 2 if second else 1
			p.combo = 2 if second else 1
			p.atk = ch.light.dur2 if second else ch.light.dur
			p.combo_win = 0.0
			p.hit_list = []
			s.swing_count += 1
			if kind == "bolt":
				# a mage does not step into it — it stands still and throws
				p.vx *= 0.55
				spawn_bolt(s, p.x + 11 + p.face * 16, p.y + 13, p.face, (cf.dmg if cf else ch.light.dmg) + s.lb(), ch.eshell)
				s.sfx("bolt")
				spawn_slash_fx(s, p.atk_kind)
			elif kind == "jab":
				# short, fast, and it carries you in
				if p.grounded:
					p.vx += p.face * ch.light.lunge * (1.9 if second else 1.25)
				else:
					p.vx += p.face * 90
				s.sfx("jab")
				spawn_slash_fx(s, p.atk_kind)
			elif kind == "shove":
				# nothing interrupts a tank mid-swing
				p.vx *= 0.35
				p.guard = p.atk + 0.06
				s.sfx("shove")
				s.shake_it(5, 0.14)
				spawn_slash_fx(s, p.atk_kind)
			elif kind == "pulse":
				p.vx *= 0.8
				s.sfx("pulse")
				s.ring(p.x + 11, p.y + 13, ch.eshell, 5, 70, 0.34)
			else:
				if p.grounded:
					p.vx += p.face * ch.light.lunge * (1.4 if second else 1.0)
				s.sfx("slash")
				spawn_slash_fx(s, p.atk_kind)
			if mv != "" and Moves.light_cd(mv):
				p.lcd = Moves.light_cd(mv)

	# heavy — Fusion Flare as hydrogen, Surge as water
	if not locked and s.flare_unlocked and s.input.just("heavy") and p.cd <= 0 and p.atk <= 0:
		var hv: String = cf.heavy if cf else ch.heavy
		var hcd: float = cf.heavyCd if cf else ch.heavyCd
		if not cf and Moves.has_heavy(ch.id):
			p.cd_max = hcd
			p.cd = hcd
			Moves.heavy(s, ch.id)
		elif hv == "wave":
			p.cd_max = hcd
			p.cd = hcd
			spawn_wave(s, p.x + 11 + p.face * 20, p.y + 13, p.face, false)
			s.shake_it(11, 0.3)
			s.hitstop = 0.05
			s.sfx("wave")
		elif hv == "flare":
			p.cd_max = hcd
			p.cd = hcd
			p.charge = 0.38
			p.vx = 0.0
			s.sfx("charge")
		elif hv == "dash":
			p.cd_max = hcd
			p.cd = hcd
			p.dash = {"t": 0.27, "hit": []}
			s.sfx("dash")
			s.shake_it(8, 0.2)
		elif hv == "combust":
			p.cd_max = hcd
			p.cd = hcd
			p.vx *= 0.2
			fire_flare(s, "combust")
		elif hv == "updraft":
			p.cd_max = hcd
			p.cd = hcd
			p.vy = -600.0
			p.air_jumps = int(ch.airJumps)
			fire_flare(s, "updraft")
			for e in s.enemies:
				if e.dead:
					continue
				if absf(e.x - p.x) < 130 and absf(e.y - p.y) < 130:
					e.vy = -520.0
		elif hv == "slam":
			p.cd_max = hcd
			p.cd = hcd
			p.slam = true
			p.vy = 1250.0
			p.vx *= 0.3
			s.sfx("slam")

	# Kohl comes down like a continent
	if p.slam:
		p.vx *= pow(0.2, dt)
		if s.fxr() < 0.8:
			s.P(p.x + 11, p.y + 4, s.rnd(-70, 70), s.rnd(-220, -90), 0.3, 4, "#c8d8e6", 0)
		if p.grounded:
			p.slam = false
			var gy: float = p.y + p.h
			s.ring(p.x + 11, gy, "#e6eef5", 10, 220, 0.5)
			s.ring(p.x + 11, gy, "#9fb3c8", 6, 150, 0.6)
			for i in 44:
				var sp: float = s.rnd(160, 620)
				var d := -1.0 if s.fxr() < 0.5 else 1.0
				s.P(p.x + 11, gy, d * sp, s.rnd(-320, -40), s.rnd(0.35, 0.8), s.rnd(3, 8), "#e6eef5" if s.fxr() < 0.5 else "#7c8fa3", 900)
			for e in targets(s):
				if e.dead:
					continue
				var dd: float = absf(e.x + e.w / 2 - (p.x + 11))
				if dd < 210 and absf(e.y + e.h - gy) < 130:
					damage_enemy(s, e, 5 + s.hb(), 1 if e.x + e.w / 2 > p.x else -1, true)
			rad_deposits(s, p.x + 11, gy, 210, 3)
			s.shake_it(26, 0.55)
			s.hitstop = 0.12
			s.sfx("slam_land")

	# Wick's ignition dash
	if p.dash != null:
		var D: Dictionary = p.dash
		D.t -= dt
		p.vx = p.face * 730.0
		p.vy = 0.0
		if D.get("phase", false):
			p.iframe = maxf(p.iframe, 0.12)     # he is not there to be hit
		var box := {"x": p.x - 10, "y": p.y - 8, "w": p.w + 20, "h": p.h + 16}
		for e in targets(s):
			if e.dead or set_has(D.hit, e):
				continue
			if s.overlap(box, e):
				D.hit.append(e)
				damage_enemy(s, e, out_dmg(s, D.passDmg if D.has("passDmg") else 3 + s.hb()), p.face, not D.get("phase", false))
		box_deposits(s, box, 1, p.face)
		for i in 3:
			s.P(p.x + 11, p.y + s.rnd(0, 26), -p.face * s.rnd(80, 280), s.rnd(-110, 20),
				s.rnd(0.2, 0.5), s.rnd(2, 6.5), "#ffc46b" if s.fxr() < 0.5 else "#fff0d2", 200)
		if D.t <= 0:
			if D.get("endDmg", 0):
				# the daggers: everything still standing where he stopped
				var n := 0
				for e in targets(s):
					if e.dead:
						continue
					if hypot(e.x + e.w / 2 - p.x - 11, e.y + e.h / 2 - p.y - 13) > D.endR:
						continue
					damage_enemy(s, e, out_dmg(s, D.endDmg), 1 if e.x > p.x else -1, true)
					n += 1
				rad_deposits(s, p.x + 11, p.y + 13, D.endR, 2)
				s.ring(p.x + 11, p.y + 13, "#ffc46b", 8, D.endR * 1.6, 0.5)
				if n:
					s.shake_it(11, 0.3)
					s.hitstop = maxf(s.hitstop, 0.07)
					s.sfx("daggers")
			p.dash = null
			p.vx *= 0.28

	# TALLOW — the flask fills while the button is down. Water is damage and
	# water is also how much of him goes with it.
	if p.flask != null:
		var F: Dictionary = p.flask
		F.t += dt
		F.amt = clampf(0.30 + F.t * 0.55, 0.30, 1.0)
		p.vx *= pow(0.25, dt)
		if s.fxr() < dt * 50:
			s.P(p.x + 11 + s.rnd(-10, 10), p.y + 10, s.rnd(-50, 50), s.rnd(-90, -20), 0.4, 2.2, "#8fe7ff", 240)
		if not s.input.held("heavy") or F.t > 1.6:
			var a: float = F.amt
			var r: float = 90 + 170 * a
			var dmg: float = s.js_round((3 + s.hb()) * (0.6 + 2.4 * a))
			for e in targets(s):
				if e.dead:
					continue
				if hypot(e.x + e.w / 2 - p.x - 11, e.y + e.h / 2 - p.y - 13) > r:
					continue
				damage_enemy(s, e, out_dmg(s, dmg), 1 if e.x > p.x else -1, true)
				inflict(s, e, "bburn" if a > 0.6 else "burn")
			rad_deposits(s, p.x + 11, p.y + 13, r, 3)
			# the electrons go with the water
			var cost := maxf(1, s.js_round(p.maxhp * 0.10 * (a / 0.3)))
			p.hp -= cost
			s.hp_pool[s.char_now().id] = p.hp
			s.ring(p.x + 11, p.y + 13, "#ffb347", 12, r * 1.7, 0.8)
			for i in 40:
				s.P(p.x + 11, p.y + 13, s.rnd(-1, 1) * r * 2.4, s.rnd(-1, 0.4) * r * 2.2, s.rnd(0.4, 1.1), s.rnd(2, 5),
					"#ffd27a" if s.fxr() < 0.5 else "#ff8a3d", 420)
			s.toast("%d%% flask — %d of him with it" % [int(s.js_round(a * 100)), int(cost)])
			s.shake_it(10 + 16 * a, 0.45)
			s.hitstop = maxf(s.hitstop, 0.07)
			s.sfx("flask")
			if p.hp <= 0:
				p.hp = 0.0
				s.hp_pool[s.char_now().id] = 0.0
			p.flask = null
	if p.charge > 0:
		p.charge -= dt
		p.vx *= 0.8
		if s.fxr() < 0.8:
			var a: float = s.rnd(0, PI * 2)
			var r: float = s.rnd(46, 78)
			s.P(p.x + 11 + cos(a) * r, p.y + 13 + sin(a) * r, -cos(a) * 180, -sin(a) * 180, 0.22, 3, "#eafdff")
		if p.charge <= 0:
			fire_flare(s)
	if p.flare != null:
		p.flare.t += dt
		var f: Dictionary = p.flare
		f.r = lerpf(f.r, f.max, 1 - pow(0.004 if f.slow else 0.0001, dt))
		for e in targets(s):
			if e.dead or set_has(f.hit, e):
				continue
			var cx: float = e.x + e.w / 2
			var cy: float = e.y + e.h / 2
			if hypot(cx - f.x, cy - f.y) < f.r:
				f.hit.append(e)
				damage_enemy(s, e, f.dmg, 1 if cx > f.x else -1, true)
		if not f.has("dep") and f.r > 40:
			f.dep = 1
			rad_deposits(s, f.x, f.y, f.max * 0.8, 3)
		if f.t > f.dur:
			p.flare = null

	# pickups
	for d in s.drops:
		if d.got:
			continue
		var dx: float = p.x + 11 - d.x
		var dy: float = p.y + 13 - d.y
		var dist := hypot(dx, dy)
		if d.age > 0.35 and dist < 190:
			var pull := 900 * dt / maxf(28, dist)
			d.vx += dx * pull
			d.vy += dy * pull
		if dist < 20:
			d.got = true
			s.electrons += 1
			s.sfx("pick")
			s.hud_fx("gain")
			s.burst(d.x, d.y, 5, "#4fd6e0", 120, 2.2)

	# ammonia eats whatever stands next to it
	if cf and cf.traits.get("aura", false):
		p.aura_t -= dt
		if p.aura_t <= 0:
			p.aura_t = 0.45
			for e in s.enemies:
				if e.dead:
					continue
				if hypot(e.x + e.w / 2 - (p.x + 11), e.y + e.h / 2 - (p.y + 13)) < 92:
					damage_enemy(s, e, 1, 1 if e.x > p.x else -1)

	# H+ ions lying in the dark
	for io in s.ions:
		if io.got:
			continue
		if hypot(p.x + 11 - io.x, p.y + 13 - io.y) < 36:
			io.got = true
			s.hplus += 1
			s.sfx("ion")
			s.burst(io.x, io.y, 16, "#ff7a59", 240, 3.6)
			s.ring(io.x, io.y, "#ff7a59", 6, 54, 0.4)

	# enemy contact
	if p.iframe <= 0:
		for e in s.enemies:
			if e.dead:
				continue
			if s.overlap(p, e):
				hurt_player(s, s.at_dmg(11 if e.kind == "drifter" else 14, e.lvl), e.x + e.w / 2, 1)
