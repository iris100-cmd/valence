extends RefCounted
## Pulling, and what you do with what you pulled: rarity and the pull itself,
## the pull animation's timing, the summon screen, the bond menu, the party
## menu, the collection (loose atoms) and discovering compounds — and bond()
## itself, with its price. Static functions taking the Sim first.
##
## The prototype's menus were HTML that rebuilt itself on every click; their
## clicks land here as plain functions (summon_pull, party_add …), so a test,
## a mouse and a phone's finger all go through the same door. How they look
## is the UI's (ui/menus.gd).
##
## Rarity follows cosmic abundance — hydrogen and helium are ~98% of all the
## matter there is, so they are what you mostly pull. Gold, mercury and
## uranium are forged in dying stars, so they are what you do not. Only plot
## characters get names; everything else is an atom.

const Combat := preload("res://core/sim/combat.gd")


## real shell filling, near enough to draw
static func shells_for(num: int) -> Array:
	var caps := [2, 8, 8, 18, 18, 32, 32]
	var out: Array = []
	var left := num
	for c in caps:
		if left <= 0:
			break
		out.append(mini(left, c))
		left -= c
	return out if not out.is_empty() else [1]


## The party is who you FIGHT as. Bonding draws on everything you own — named
## characters AND loose atoms — otherwise a molecule like caffeine (24 atoms)
## could never be fielded.
static func count(s, sym: String) -> int:
	var n := 0
	for id in s.roster:
		if s.CHARS[id].sym == sym:
			n += 1
	return n + int(s.stock.get(sym, 0))


## a compound is only named once you have held everything it needs
static func check_discoveries(s) -> Array:
	var found: Array = []
	for c in s.COMPOUNDS:
		if s.discovered.has(c.key):
			continue
		var ok := true
		for k in c.need:
			if count(s, k) < c.need[k]:
				ok = false
				break
		if ok:
			s.discovered[c.key] = true
			found.append(c)
	return found


# ═══ RARITY, ELEMENTS, PULLS ══════════════════════════════════════════════
# Characters share a slice of their own rarity tier with the plain atoms, so
# a named one can turn up in any pull — you do not get handed them.

static func unclaimed_chars(s, rarity: String) -> Array:
	return s.CHARS.keys().filter(func(id): return not s.roster.has(id) and s.CHARS[id].rarity == rarity)


static func named_remaining(s) -> int:
	return s.CHARS.keys().filter(func(id): return not s.roster.has(id)).size()


static func roll_rarity(s, min_rarity := "") -> String:
	var order: Array = s.RARITY_ORDER
	var pool: Array = order.slice(order.find(min_rarity)) if min_rarity != "" else order
	var total := 0.0
	for k in pool:
		total += s.RARITY[k].rate
	var r: float = s.rand() * total
	var acc := 0.0
	for k in pool:
		acc += s.RARITY[k].rate
		if r <= acc:
			return k
	return pool[pool.size() - 1]


static func pull_of_char(s, id: String) -> Dictionary:
	var c: Dictionary = s.CHARS[id]
	var el: Dictionary = s.ELEMENTS.get(c.sym, {"name": c.get("elem", ""), "color": c.color, "num": c.num, "mass": c.mass})
	return {"sym": c.sym, "charId": id, "el": el, "rarity": c.rarity, "num": int(c.num), "mass": c.mass,
		"title": c.name, "sub": c.note, "color": c.color, "shells": c.shells}


static func pull_of_element(s, sym: String) -> Dictionary:
	var el: Dictionary = s.ELEMENTS[sym]
	return {"sym": sym, "charId": null, "el": el, "rarity": el.rarity, "num": int(el.num), "mass": el.mass,
		"title": el.name + " ATOM", "sub": "Came when it was called. No name, no opinions — but it bonds like anyone.",
		"color": el.color, "shells": shells_for(int(el.num))}


static func make_pull(s, min_rarity := "") -> Dictionary:
	if not s.forced_pulls.is_empty():
		var f: String = s.forced_pulls.pop_front()
		return pull_of_char(s, f) if s.CHARS.has(f) else pull_of_element(s, f)
	var rarity := roll_rarity(s, min_rarity)
	var chars := unclaimed_chars(s, rarity)
	if not chars.is_empty() and s.rand() < s.CHAR_SHARE:
		return pull_of_char(s, s.pick(chars))
	var syms: Array = s.ELEMENTS.keys().filter(func(k): return s.ELEMENTS[k].rarity == rarity)
	return pull_of_element(s, s.pick(syms))


static func grant_pull(s, p: Dictionary) -> void:
	var id: Variant = p.charId
	if id != null and not s.roster.has(id):
		s.roster.append(id)
		s.lvl_pool[id] = s.lvl_pool.get(id, 1) if s.lvl_pool.get(id, 0) else 1
		s.xp_pool[id] = s.xp_pool.get(id, 0)
		s.hp_pool[id] = s.max_hp_of(id)
		if s.party.size() < s.MAX_PARTY:
			s.party.append(id)
	else:
		s.stock[p.sym] = int(s.stock.get(p.sym, 0)) + 1
	s.pull_count += 1
	var found := check_discoveries(s)
	if not found.is_empty():
		var c: Dictionary = found[0]
		# (the prototype's setTimeout, 400ms — on the game's clock here)
		s.later(0.4, func(s2): s2.toast("NEW REACTION — " + c.sym + " " + c.name))


# ═══ THE PULL ANIMATION ═══════════════════════════════════════════════════
# A bare proton, then exactly as many electrons as the atomic number
# spiralling into that element's real shells. (Drawn by render/paint/gacha.gd.)

static func start_gacha(s, p: Dictionary, after: Variant) -> void:
	var shown := mini(p.num, 26)
	var es: Array = []
	for i in shown:
		var shell := 0
		var acc := 0
		var sh: Array = p.shells
		for k in sh.size():
			acc += int(sh[k])
			if i < acc:
				shell = k
				break
			shell = k
		es.append({
			"shell": mini(shell, 2),
			"a0": s.rnd(0, 6.283),
			"r0": s.rnd(420, 700),
			# when each electron arrives decides when the flash comes, so it's a gameplay roll
			"delay": 0.1 + (float(i) / shown) * 0.9 + s.rndg(0, 0.05),
			"spin": s.rnd(2.0, 3.2) * (-1 if s.fxr() < 0.5 else 1),
			"dinged": false,
		})
	s.gacha = {"p": p, "es": es, "t": 0.0, "phase": "spiral", "after": after, "settled": 0, "shown": shown}
	s.sfx("gacha_start")


static func update_gacha(s, dt: float) -> void:
	var g: Variant = s.gacha
	if g == null:
		return
	g.t += dt
	if g.phase == "spiral":
		var done := 0
		for e in g.es:
			var k := clampf((g.t - e.delay) / 1.0, 0, 1)
			if k >= 1:
				done += 1
			if k > 0 and k < 1 and s.fxr() < dt * 22:
				var ease := 1 - pow(1 - k, 3)
				var r := lerpf(e.r0, 40 + e.shell * 34, ease)
				var a: float = e.a0 + ease * e.spin * 6.283
				s.P(s.W / 2 + cos(a) * r, s.H / 2 + sin(a) * r * 0.62, 0, 0, 0.35, 2.4, "#4fd6e0", 0)
			if k >= 1 and not e.dinged:
				e.dinged = true
				s.sfx("ding:%d" % mini(g.settled, 14))
				g.settled += 1
		if done >= g.es.size() and g.t > 1.35:
			g.phase = "flash"
			g.t = 0.0
			var rar: String = g.p.rarity
			var R: Dictionary = s.RARITY[rar]
			s.flash_screen(1.0 if rar == "legendary" else 0.8 if rar == "epic" else 0.55)
			s.shake_it(24 if rar == "legendary" else 14, 0.45)
			s.sfx("gacha_flash")
			if rar == "legendary" or rar == "epic":
				s.sfx("gacha_rare")
			for i in 70:
				var a: float = s.rnd(0, 6.283)
				var sp: float = s.rnd(120, 660)
				s.P(s.W / 2 + cos(a) * 30, s.H / 2 + sin(a) * 30, cos(a) * sp, sin(a) * sp,
					s.rnd(0.4, 1), s.rnd(2, 7), R.color if i % 3 else "#eafdff", 0)
	elif g.phase == "flash":
		if g.t > 0.45:
			g.phase = "reveal"
			g.t = 0.0
	elif g.phase == "reveal":
		if g.t > 0.45 and s.Machinery.any_key(s):
			grant_pull(s, g.p)
			var after: Variant = g.after
			s.gacha = null
			s.sfx("gacha_done")
			if after is Callable:
				after.call(s)


# ═══ SUMMON SCREEN ════════════════════════════════════════════════════════

static func toggle_summon(s, force: Variant = null) -> void:
	var want: bool = force if force != null else not s.summon_open
	if want == s.summon_open:
		return
	s.summon_open = want
	s.multi_results = null
	s.sfx("summon_open" if want else "menu_close")


## a click on PULL ×1 or PULL ×10
static func summon_pull(s, n: int) -> void:
	if not s.summon_open or s.gacha != null:
		return
	if s.hplus < n:
		return
	s.hplus -= n
	if n == 1:
		var p := make_pull(s)
		start_gacha(s, p, func(s2): _again(s2))
	else:
		var ps: Array = []
		for i in 10:
			var min_r := "epic" if i == 9 and not ps.any(func(x): return x.rarity == "epic" or x.rarity == "legendary") else ""
			ps.append(make_pull(s, min_r))
		for p in ps:
			grant_pull(s, p)
		s.multi_results = ps
		var order: Array = s.RARITY_ORDER
		var best: Dictionary = ps[0]
		for b2 in ps:
			if order.find(b2.rarity) > order.find(best.rarity):
				best = b2
		s.flash_screen(0.9 if best.rarity == "legendary" else 0.5)
		s.shake_it(20 if best.rarity == "legendary" else 10, 0.4)
		s.sfx("pull10")
		if best.rarity == "legendary" or best.rarity == "epic":
			s.sfx("pull10_rare")


## after a single pull the summon screen closes and opens again, fresh
static func _again(s) -> void:
	toggle_summon(s, false)
	toggle_summon(s, true)


# ═══ BOND MENU ════════════════════════════════════════════════════════════

static func can_bond(s, c: Dictionary) -> bool:
	if s.electrons < c.cost:
		return false
	return have_all(s, c)


static func have_all(s, c: Dictionary) -> bool:
	for k in c.need:
		if count(s, k) < c.need[k]:
			return false
	return true


static func nav_bond(s, d: int) -> void:
	var n: int = s.COMPOUNDS.size()
	s.bond_index = (s.bond_index + d + n) % n
	s.sfx("menu_nav")


static func toggle_bond(s, force: Variant = null) -> void:
	var want: bool = force if force != null else not s.bond_open
	if want == s.bond_open:
		return
	s.bond_open = want
	if want:
		s.Story.hide_prompt(s)
		check_discoveries(s)
		# keep where you were browsing; only jump if that one is not makeable
		if not can_bond(s, s.COMPOUNDS[s.bond_index]):
			for i in s.COMPOUNDS.size():
				if can_bond(s, s.COMPOUNDS[i]):
					s.bond_index = i
					break
		s.sfx("bond_open")


## Enter in the bond menu
static func bond_confirm(s) -> void:
	var c: Dictionary = s.COMPOUNDS[s.bond_index]
	if can_bond(s, c):
		toggle_bond(s, false)
		bond(s, c)
	else:
		s.sfx("nope")


static func bond(s, c: Dictionary) -> bool:
	var p = s.player
	if s.electrons < c.cost:
		return false
	for k in c.need:
		if count(s, k) < c.need[k]:
			return false
	s.electrons -= int(c.cost)
	p.form = c.key
	p.form_t = c.dur
	p.cd = 0.0
	p.slam = false
	p.dash = null
	p.charge = 0.0
	s.discovered[c.key] = true

	# each compound's bond burst is its own
	var px: float = p.x + 11
	var py: float = p.y + 13
	if c.burst == "wave":
		Combat.spawn_wave(s, px + p.face * 20, py, p.face, true)
	elif c.burst == "flare":
		for i in 60:
			var a: float = s.rnd(0, 6.283)
			var sp: float = s.rnd(160, 620)
			s.P(px, py, cos(a) * sp, sin(a) * sp, s.rnd(0.4, 0.9), s.rnd(3, 7), c.tint if i % 2 else "#ffffff", 60)
		p.flare = {"x": px, "y": py, "r": 34.0, "t": 0.0, "hit": [], "max": 210.0, "dmg": 5, "dur": 0.55,
			"slow": false, "col": c.tint}
	elif c.burst == "slam":
		s.ring(px, py, c.tint, 12, 260, 0.6)
		var foes: Array = s.enemies.duplicate()
		if s.boss != null and not s.boss.dead:
			foes.append(s.boss)
		for e in foes:
			if e.dead:
				continue
			if absf(e.x + e.w / 2 - px) < 240:
				Combat.damage_enemy(s, e, 6, 1 if e.x > p.x else -1, true)
		for i in 50:
			s.P(px, py + 12, s.rnd(-620, 620), s.rnd(-340, -40), s.rnd(0.4, 0.9), s.rnd(3, 8), c.tint if i % 2 else "#ffffff", 900)
	s.ring(px, py, c.tint, 20, 240, 0.6)
	s.ring(px, py, "#eafdff", 8, 170, 0.5)
	s.burst(px, py, 46, c.tint, 520, 6)
	s.shake_it(22, 0.6)
	s.hitstop = 0.12
	s.flash_screen(0.55)
	s.sfx("bond")
	s.hud_fx("loss")
	return true


# ═══ PARTY MENU ═══════════════════════════════════════════════════════════
# Number keys stop scaling once the roster grows, so the lineup is arranged
# here instead. Benching a character does not lock you out of bonding with
# them — the collection is the reagent list, the party is only who you fight as.

static func with_active_kept(s, ids: Array) -> void:
	var id: String = s.party[s.active]
	s.party = ids
	var i: int = s.party.find(id)
	if i < 0:
		i = 0
	s.active = i
	s.sync_active()


static func toggle_party_menu(s, force: Variant = null) -> void:
	var want: bool = force if force != null else not s.party_menu_open
	if want == s.party_menu_open:
		return
	s.party_menu_open = want
	s.sfx("party_open" if want else "menu_close")


## the ◀ ▶ under a slot
static func party_move(s, i: int, d: int) -> void:
	var j := i + d
	if j >= 0 and j < s.party.size():
		var ids: Array = s.party.duplicate()
		var tmp: String = ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
		with_active_kept(s, ids)
		s.sfx("party_move")


## the × on a slot
static func party_remove(s, id: String) -> void:
	if s.party.size() > 1:
		with_active_kept(s, s.party.filter(func(x): return x != id))
		s.sfx("party_bench")


## a click on a character's tile: field them, or bench them
static func party_toggle(s, id: String) -> void:
	if s.party.has(id):
		if s.party.size() > 1:
			with_active_kept(s, s.party.filter(func(x): return x != id))
			s.sfx("party_bench")
	elif s.party.size() < s.MAX_PARTY:
		var ids: Array = s.party.duplicate()
		ids.append(id)
		with_active_kept(s, ids)
		s.sfx("party_field")
	else:
		s.sfx("nope_party")
