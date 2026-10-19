extends RefCounted
## Everything that fights back: radicals, drifters, the Oxidizer, Brine, the
## stripes of floor they set alight, and the world refilling itself.
## Line-for-line ports of the prototype's makeRadical, makeDrifter, makeBoss,
## makeBrine, updateEnemies, bossHit, updateBoss, updateBrine, warn,
## updateWarns, updateRespawns and reformEnemy — each a static function
## taking the Sim first.
##
## Enemies and bosses are Dictionaries with the prototype's own keys (plus
## "drop_t" and "grounded", so Sim.move_body can carry them). A key the
## prototype might read before it was ever set is read with .get(), the
## default chosen to behave as JavaScript's undefined does at that spot.
## Every roll sits where it sat and in the same order: s.rand / s.rndg /
## s.pick where it decides something, s.rnd / s.fxr where it only places paint.

const Combat := preload("res://core/sim/combat.gd")


# ═══ making them ══════════════════════════════════════════════════════════

static func make_radical(s, x: float, y: float) -> Dictionary:
	var L: int = s.level_at(x, y)
	var H := float(s.at_hp(4, L))
	var cool: float = s.rndg(0.2, 0.9)
	var phase: float = s.rnd(0, 6.3)
	return {"kind": "radical", "lvl": L, "home": {"x": x, "y": y}, "bornBeat": s.beat, "x": x, "y": y,
		"w": 24.0, "h": 24.0, "vx": 0.0, "vy": 0.0, "hp": H, "maxhp": H, "st": {},
		"grounded": false, "cool": cool, "flash": 0.0, "phase": phase, "hurtCd": 0.0, "dead": false,
		"drop_t": 0.0}


static func make_drifter(s, x: float, y: float) -> Dictionary:
	var L: int = s.level_at(x, y)
	var H := float(s.at_hp(3, L))
	var phase: float = s.rnd(0, 6.3)
	var bob: float = s.rndg(0, 6.3)        # the bob moves it, so it's a gameplay roll
	return {"kind": "drifter", "lvl": L, "home": {"x": x, "y": y}, "bornBeat": s.beat, "x": x, "y": y,
		"w": 22.0, "h": 22.0, "vx": 0.0, "vy": 0.0, "hp": H, "maxhp": H, "st": {},
		"flash": 0.0, "phase": phase, "bob": bob, "hurtCd": 0.0, "dead": false,
		"grounded": false, "drop_t": 0.0}


static func make_boss(s, x: float, y: float) -> Dictionary:
	var L := int(s.BOSS_LVL.ox)
	var H := float(s.at_hp(50, L))
	return {"kind": "boss", "who": "ox", "lvl": L, "x": x, "y": y, "w": 62.0, "h": 62.0, "vx": 0.0, "vy": 0.0,
		"hp": H, "maxhp": H, "grounded": false, "flash": 0.0, "phase": 0.0, "state": "idle", "t": 1.2,
		"dir": -1.0, "pulse": null, "pulseHit": false, "hurtCd": 0.0, "dead": false, "spawned": 0,
		"col": "#b45cff", "lo": 4730.0, "hi": 5630.0, "floorY": s.FLOOR_Y, "drop_t": 0.0}


## Brine. Chlorine wants one more electron than it has, and something has
## turned wanting into needing. She does not hit hard — she takes.
static func make_brine(s, x: float, y: float) -> Dictionary:
	var L := int(s.BOSS_LVL.brine)
	var H := float(s.at_hp(38, L))
	return {"kind": "boss", "who": "brine", "lvl": L, "x": x, "y": y, "w": 56.0, "h": 56.0, "vx": 0.0, "vy": 0.0,
		"hp": H, "maxhp": H, "grounded": false, "flash": 0.0, "phase": 0.0, "state": "idle", "t": 1.4,
		"dir": -1.0, "pulse": null, "pulseHit": false, "hurtCd": 0.0, "dead": false, "spawned": 0, "siphon": 0.0,
		"col": "#9fd93f", "lo": 7780.0, "hi": 8620.0, "floorY": s.WORKS_Y - 56, "drop_t": 0.0}


# ═══ ENEMY AI ═════════════════════════════════════════════════════════════

static func update_enemies(s, dt: float) -> void:
	var player = s.player
	for e in s.enemies:
		if Combat.has_status(e, "freeze"):
			e.vx *= pow(0.02, dt)
			e.vy = minf(e.vy + s.GRAV * dt, 900)
			s.move_body(e, dt, false)
			if s.fxr() < dt * 10:
				s.P(e.x + s.rnd(0, e.w), e.y + s.rnd(0, e.h), s.rnd(-10, 10), s.rnd(-20, 10), 0.6, 2, "#9fe8ff", 60)
			continue
		if e.get("frozen", false):
			e.vx = 0.0
			e.vy = minf(e.vy + s.GRAV * dt, 900)
			s.move_body(e, dt, false)
			continue
		if e.dead:
			continue
		e.flash = maxf(0.0, e.flash - dt)
		e.phase += dt * 4
		var px: float = player.x + 11
		var py: float = player.y + 13
		var cx: float = e.x + e.w / 2
		var cy: float = e.y + e.h / 2
		var dist := sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy))

		if e.kind == "radical":
			e.cool -= dt
			if e.grounded:
				e.vx *= pow(0.02, dt)
				if dist < 380 and e.cool <= 0 and player.dead <= 0:
					e.cool = s.rndg(0.75, 1.15)
					var want: float
					if Combat.has_status(e, "confuse"):
						want = 1.0 if s.rand() < 0.5 else -1.0
					else:
						want = signf(px - cx)
					e.vx = want * s.rndg(150, 210)
					e.face = signf(e.vx) if signf(e.vx) != 0 else 1.0     # it is committed until it lands
					e.vy = -s.rndg(330, 430)
					for i in 5:
						s.P(cx, e.y + e.h, s.rnd(-60, 60), s.rnd(-20, 40), 0.3, 2, "#b45cff", 260)
			e.vy = minf(e.vy + s.GRAV * dt, 900)
			s.move_body(e, dt, false)

		if e.kind == "drifter":
			e.bob += dt * 2.4
			# a drifter turns, but slowly enough that you can get round it
			if absf(e.vx) > 40:
				var turn: float = e.get("turn", 0.0)
				e.turn = turn + (signf(e.vx) - turn) * minf(1.0, dt * 1.6)
			e.face = 1.0 if e.get("turn", 0.0) >= 0 else -1.0
			if player.dead <= 0 and dist < 520:
				var ang := atan2(py - cy, px - cx)
				if Combat.has_status(e, "confuse"):
					var wob: float = e.get("wob", 0.0)
					e.wob = (wob if wob else s.rndg(0, 6.3)) + dt * 2.2
					ang += sin(e.wob) * 2.6           # it is aiming at nothing in particular
				e.vx += cos(ang) * 210 * dt
				e.vy += sin(ang) * 190 * dt
			e.vx *= pow(0.55, dt)
			e.vy *= pow(0.55, dt)
			var sp := sqrt(e.vx * e.vx + e.vy * e.vy)
			var MX := 138.0
			if sp > MX:
				e.vx = e.vx / sp * MX
				e.vy = e.vy / sp * MX
			e.x += e.vx * dt
			e.y += (e.vy + sin(e.bob) * 22) * dt
			if s.faithful or not e.get("under", false):
				e.y = clampf(e.y, 100, s.FLOOR_Y - e.h - 4)
			else:
				# AMENDMENT — a drifter that lives under the road stays under it. The
				# prototype clamped every drifter to the band above the road, so the
				# Underside's two were pulled up through it on their first frame and
				# spent the game as level-6 drifters on the cave floor — one in the
				# Oxidizer's arena, one at the cave mouth — respawning there when killed.
				e.y = clampf(e.y, s.FLOOR_Y + 220, s.UNDER_Y - e.h - 4)
			e.x = clampf(e.x, 10, s.WORLD_W - e.w - 10)

		# belt and braces: anything that belongs on the surface and has ended up
		# under it has fallen down a hole. A beat waiting for the room to be
		# clear must never be able to wait on something it cannot reach.
		if not e.get("under", false) and e.y > s.FLOOR_Y + 140:
			e.dead = true
			for i in 10:
				s.P(cx, cy, s.rnd(-60, 60), s.rnd(-90, 10), 0.4, 2.4, "#b45cff", 240)

		if s.fxr() < dt * 7:
			s.P(cx + s.rnd(-9, 9), cy + s.rnd(-9, 9), s.rnd(-16, 16), s.rnd(-26, -6), 0.5, 2, "#b45cff")
	s.enemies = s.enemies.filter(func(q): return not q.dead)


# ═══ boss ═════════════════════════════════════════════════════════════════
# Both bosses hit harder once they are cornered. Everything either of them
# does runs through here, so the enrage multiplier is stated once.

static func boss_hit(s, base: float) -> int:
	if s.boss != null and s.boss.get("weak", 0.0) > 0:
		base *= 0.6
	var b = s.boss
	var raging: bool = b != null and b.hp < b.maxhp * (0.5 if b.who == "brine" else 0.45)
	return s.at_dmg(s.js_round(base * (1.35 if raging else 1.0)), b.lvl if b != null else 1)


static func update_boss(s, dt: float) -> void:
	var boss = s.boss
	if boss == null or boss.dead:
		return
	if boss.get("inert", false):
		return        # dev harness: a boss-sized target that does nothing
	var player = s.player
	boss.flash = maxf(0.0, boss.flash - dt)
	boss.phase += dt * 2.2
	boss.t -= dt
	var px: float = player.x + 11
	var py: float = player.y + 13
	var cx: float = boss.x + boss.w / 2
	var cy: float = boss.y + boss.h / 2

	if boss.who == "brine":
		update_brine(s, dt, px, py, cx, cy)
		return

	if boss.state == "idle":
		boss.dir = signf(px - cx) if signf(px - cx) != 0 else 1.0
		# it closes distance rather than waiting to be found
		var gap := absf(px - cx)
		boss.vx = lerpf(boss.vx, boss.dir * 118 if gap > 190 else 0.0, 1 - pow(0.02, dt))
		if boss.t <= 0:
			var enraged: bool = boss.hp < boss.maxhp * 0.45
			var opts: Array = ["charge", "brand", "pulse", "charge", "brand", "spawn"] if enraged \
				else ["charge", "pulse", "brand", "spawn"]
			boss.state = s.pick(opts)
			boss.t = (0.68 if boss.state == "charge" else 0.8 if boss.state == "pulse" else 0.3 if boss.state == "brand" else 0.5) \
				* (0.72 if enraged else 1.0)
			if boss.state == "charge":
				s.sfx("boss_charge")
			if boss.state == "pulse":
				s.sfx("boss_pulse")
	elif boss.state == "charge":
		# telegraph then dash
		if boss.t > 0:
			boss.vx *= pow(0.02, dt)
			if s.fxr() < 0.6:
				s.P(cx + s.rnd(-30, 30), cy + s.rnd(-30, 30), 0, s.rnd(-70, -20), 0.3, 3, "#ff4d6d")
		elif boss.t > -0.55:
			boss.vx = boss.dir * 620
			if s.fxr() < 0.95:
				s.P(cx - boss.dir * 24, cy + s.rnd(-20, 20), -boss.dir * 180, s.rnd(-40, 40), 0.3, 4, "#ff4d6d")
			if player.iframe <= 0 and s.overlap(player, boss):
				Combat.hurt_player(s, boss_hit(s, 36), cx, 3)
		else:
			boss.state = "idle"
			boss.t = s.rndg(0.9, 1.4) * (0.65 if boss.hp < boss.maxhp * 0.45 else 1.0)
	elif boss.state == "pulse":
		if boss.t > 0:
			boss.vx *= pow(0.02, dt)
			if s.fxr() < 0.8:
				var a: float = s.rnd(0, PI * 2)
				var r: float = s.rnd(70, 120)
				s.P(cx + cos(a) * r, cy + sin(a) * r, -cos(a) * 220, -sin(a) * 220, 0.3, 3, "#b45cff")
		elif boss.pulse == null:
			boss.pulse = {"r": 20.0}
			boss.pulseHit = false
			s.ring(cx, cy, "#b45cff", 20, 260, 0.5)
			s.shake_it(14, 0.35)
			s.sfx("pulse_go")
		if boss.pulse != null:
			boss.pulse.r += 640 * dt
			var d := sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy))
			if not boss.pulseHit and d < boss.pulse.r and d > boss.pulse.r - 60:
				boss.pulseHit = true
				Combat.hurt_player(s, boss_hit(s, 26), cx, 4)
			if boss.pulse.r > 300:
				boss.pulse = null
				boss.state = "idle"
				boss.t = s.rndg(1.0, 1.5)
	elif boss.state == "brand":
		# it marks three stripes of floor and then sets fire to them. Standing
		# in one is worth 26 — nearly a third of most of the cast — and the
		# gaps between them are wide enough to stand in on purpose.
		if boss.t <= 0:
			var lanes := [px - 300, px - 40, px + 220]
			for lx in lanes:
				warn(s, clampf(lx - 46, boss.lo - 40, boss.hi + 40), boss.floorY - 100, 92, 160,
					1.15, boss_hit(s, 48), "#b45cff", 3)
			boss.state = "idle"
			boss.t = s.rndg(1.4, 1.8)
	elif boss.state == "spawn":
		if boss.t <= 0:
			for i in 2:
				var nx: float = cx + (90 if i else -90)
				var e := make_radical(s, clampf(nx, boss.lo + 30, boss.hi - 50), boss.floorY)
				e.summoned = true
				s.enemies.append(e)
				s.burst(nx, 300, 14, "#b45cff", 260, 4)
				s.ring(nx, 312, "#b45cff", 6, 54, 0.35)
			s.sfx("boss_spawn")
			boss.state = "idle"
			boss.t = s.rndg(1.0, 1.4)

	boss.vy = minf(boss.vy + s.GRAV * dt, 900)
	s.move_body(boss, dt, false)
	boss.x = clampf(boss.x, boss.lo, boss.hi)

	if player.iframe <= 0 and s.overlap(player, boss) and boss.state != "charge":
		Combat.hurt_player(s, boss_hit(s, 19), cx, 1)

	if s.fxr() < dt * 22:
		s.P(cx + s.rnd(-26, 26), cy + s.rnd(-26, 26), s.rnd(-20, 20), s.rnd(-40, -10), 0.6, 2.6, "#b45cff")
	# (the boss bar was set here; the HUD reads s.boss.hp itself)


## Brine's fight is about your electrons, not your health. She lunges to
## take them and she siphons to take more, and if you have none left she
## starts taking health instead — which is the point being made.
static func update_brine(s, dt: float, px: float, py: float, cx: float, cy: float) -> void:
	var b = s.boss
	var player = s.player
	var enraged: bool = b.hp < b.maxhp * 0.5

	if b.state == "idle":
		b.dir = signf(px - cx) if signf(px - cx) != 0 else 1.0
		var gap := absf(px - cx)
		b.vx = lerpf(b.vx, b.dir * (190 if enraged else 132) if gap > 150 else 0.0, 1 - pow(0.02, dt))
		if b.t <= 0:
			b.state = s.pick(["lunge", "purge", "siphon", "lunge", "purge", "shards"] if enraged
				else ["lunge", "siphon", "purge", "shards"])
			b.t = 0.5 if b.state == "lunge" else 0.55 if b.state == "siphon" else 0.3 if b.state == "purge" else 0.45
			if b.state == "lunge":
				s.sfx("brine_lunge")
			if b.state == "siphon":
				s.sfx("brine_siphon")
			if b.state == "shards":
				s.sfx("brine_shards")
	elif b.state == "lunge":
		if b.t > 0:
			b.vx *= pow(0.02, dt)
			if s.fxr() < 0.6:
				s.P(cx + s.rnd(-26, 26), cy + s.rnd(-26, 26), 0, s.rnd(-70, -20), 0.3, 3, b.col)
		elif b.t > -0.46:
			b.vx = b.dir * (700 if enraged else 580)
			if s.fxr() < 0.9:
				s.P(cx - b.dir * 20, cy + s.rnd(-18, 18), -b.dir * 200, s.rnd(-40, 40), 0.3, 4, b.col)
			if player.iframe <= 0 and s.overlap(player, b):
				Combat.hurt_player(s, boss_hit(s, 13 if s.electrons > 0 else 30), cx, 5)
		else:
			b.state = "idle"
			b.t = s.rndg(0.8, 1.2)
	elif b.state == "siphon":
		if b.t > 0:
			b.vx *= pow(0.05, dt)
		else:
			if b.siphon <= 0:
				b.siphon = 1.5
				s.shake_it(6, 0.25)
			b.siphon -= dt
			# she pulls, and what she is pulling on is you
			var d := sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy))
			if d < 320:
				var k := (1 - d / 320) * 640 * dt
				player.vx -= signf(px - cx) * k
				if s.fxr() < dt * 30:
					var a: float = s.rnd(0, 6.283)
					s.P(px + cos(a) * s.rnd(10, 40), py + sin(a) * s.rnd(10, 40),
						(cx - px) * 1.6, (cy - py) * 1.6, 0.45, 3, "#b9e36b", 0)
				b.drainT = b.get("drainT", 0.0) + dt
				if b.drainT > 0.34:
					b.drainT = 0.0
					if s.electrons > 0:
						s.electrons -= 1
						s.hud_fx("loss")
						# (the HUD flashed the electron count here; it reads s.electrons itself)
						s.sfx("electron_loss")
					elif player.iframe <= 0:
						Combat.hurt_player(s, boss_hit(s, 13), cx)
			if b.siphon <= 0:
				b.state = "idle"
				b.t = s.rndg(0.9, 1.3)
				b.drainT = 0.0
	elif b.state == "purge":
		# she opens everything at once. A wide stripe centred on herself, and a
		# second one where you are standing now — so the answer is to move, and
		# to not move to the obvious place. 30 damage and six electrons.
		if b.t <= 0:
			warn(s, cx - 150, b.floorY - 90, 300, 150, 1.3, boss_hit(s, 54), "#9fd93f", 8)
			warn(s, clampf(px - 66, b.lo - 40, b.hi + 40), b.floorY - 90, 132, 150, 1.3, boss_hit(s, 54), "#9fd93f", 8)
			b.state = "idle"
			b.t = s.rndg(1.5, 1.9)
	elif b.state == "shards":
		if b.t <= 0:
			for i in range(-1, 2):
				var e := make_drifter(s, cx + i * 34, cy - 40)
				e.summoned = true
				e.hp = 1.0
				e.shard = true
				e.x = clampf(e.x, b.lo, b.hi)
				s.enemies.append(e)
				s.burst(cx + i * 34, cy - 40, 10, b.col, 220, 3)
			b.state = "idle"
			b.t = s.rndg(1.0, 1.4)

	b.vy = minf(b.vy + s.GRAV * dt, 900)
	s.move_body(b, dt, false)
	b.x = clampf(b.x, b.lo, b.hi)

	if player.iframe <= 0 and s.overlap(player, b) and b.state != "lunge":
		Combat.hurt_player(s, boss_hit(s, 15), cx, 1)
	if s.fxr() < dt * 20:
		s.P(cx + s.rnd(-24, 24), cy + s.rnd(-24, 24), s.rnd(-20, 20), s.rnd(-40, -10), 0.6, 2.4, b.col)
	# (the boss bar was set here; the HUD reads s.boss.hp itself)


# ═══ warnings ═════════════════════════════════════════════════════════════
# A stripe of floor that lights up, and a moment later goes off.

static func warn(s, x: float, y: float, w: float, h: float, dur: float, dmg: float,
		col := "#ff4d6d", steal := 0) -> void:
	s.warns.append({"x": x, "y": y, "w": w, "h": h, "t": 0.0, "dur": dur, "dmg": dmg,
		"col": col if col else "#ff4d6d", "steal": steal if steal else 0, "fired": 0.0})
	s.sfx("warn:%s" % str(dur))


static func update_warns(s, dt: float) -> void:
	var player = s.player
	var i: int = s.warns.size() - 1
	while i >= 0:
		var a: Dictionary = s.warns[i]
		if a.fired > 0:
			a.fired -= dt
			if a.fired <= 0:
				s.warns.remove_at(i)
			i -= 1
			continue
		a.t += dt
		if s.fxr() < dt * 30:
			s.P(a.x + s.rnd(0, a.w), a.y + a.h - s.rnd(0, 14), s.rnd(-20, 20), s.rnd(-160, -40),
				s.rnd(0.3, 0.7), s.rnd(2, 4), a.col, -30)
		if a.t < a.dur:
			i -= 1
			continue
		# it goes off
		a.fired = 0.45
		s.shake_it(20, 0.45)
		s.hitstop = 0.06
		s.sfx("warn_fire")
		for k in 34:
			s.P(a.x + s.rnd(0, a.w), a.y + a.h - s.rnd(0, 20), s.rnd(-160, 160), s.rnd(-620, -160),
				s.rnd(0.4, 0.9), s.rnd(3, 7), a.col if k % 2 else "#ffffff", 700)
		if s.overlap(player, a) and player.iframe <= 0 and player.dead <= 0:
			Combat.hurt_player(s, a.dmg, a.x + a.w / 2, a.steal)
		i -= 1


# ═══ the world refills ════════════════════════════════════════════════════
# The world does not stay cleared. Anything that is not the boss comes back
# once you are away from it — and everything comes back when you rest.

static func reform_enemy(s, q: Dictionary) -> void:
	var e := make_drifter(s, q.x, q.y) if q.kind == "drifter" else make_radical(s, q.x, q.y)
	e.bornBeat = q.get("bornBeat")
	e.under = bool(q.get("under", false))
	s.enemies.append(e)
	s.ring(q.x, q.y, "#b45cff", 4, 52, 0.45)
	for i in 16:
		var a: float = s.rnd(0, 6.283)
		s.P(q.x, q.y, cos(a) * s.rnd(60, 220), sin(a) * s.rnd(60, 220), s.rnd(0.3, 0.7), 3, "#b45cff", 240)


static func update_respawns(s, dt: float) -> void:
	var i: int = s.respawn_queue.size() - 1
	while i >= 0:
		var q: Dictionary = s.respawn_queue[i]
		q.t -= dt
		# (JS `beat <= undefined` is false, so a queue entry without a bornBeat never waits on it)
		var born: Variant = q.get("bornBeat")
		if q.t > 0 \
				or (born != null and s.beat <= born) \
				or s.enemies.size() >= s.MAX_ENEMIES \
				or absf(q.x - (s.player.x + 11)) < 620 \
				or (q.x > s.TOWN_X0 - 120 and q.x < s.TOWN_X1 + 120):
			# its room still has to be cleared · never in your face · and never in Firstlight
			i -= 1
			continue
		reform_enemy(s, q)
		s.respawn_queue.remove_at(i)
		i -= 1


## The Underside is not empty. The prototype's ensureWorld() stocks it once,
## from beat 12 on, and then it looks after itself through the normal respawn
## queue like everywhere else. (The rest of ensureWorld arrives in stage 4.)
static func stock_underside(s) -> void:
	for e in [make_radical(s, 6180, 820), make_drifter(s, 5900, 760),
			make_radical(s, 4700, 1040), make_radical(s, 4400, 1040),
			make_drifter(s, 4900, 900), make_radical(s, 3980, 1280)]:
		e.under = true              # these LIVE down here — do not sweep them
		s.enemies.append(e)
