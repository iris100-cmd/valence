extends RefCounted
## ══ NAMED MOVES ═══════════════════════════════════════════════════════════
## The class is the chassis. THIS is the character. Each may supply:
##
##   on_hit(e, dmg)  a hook on the class box, for characters whose basic
##                   attack is the class verb plus one idea
##   light()         a completely custom basic attack; return true and the
##                   class verb is skipped entirely
##   heavy()         a completely custom heavy
##   light_cd        a cooldown on the BASIC attack, for the few that need one
##
## Everything a move does to an enemy goes through out_dmg(), so party-wide
## damage buffs apply to all of it without any of them knowing about it.
## Ported from the prototype's MOVES table. AQUA has no entry — unchanged on
## purpose. He is the baseline you measure the rest against, and the
## tutorial teaches the game through him.

const LIGHT := ["oxa", "lume", "vesper", "tallow", "corri"]
const HEAVY := ["wick", "oxa", "lume", "kohl", "rust", "vesper", "tallow", "aurum", "corri"]
const ON_HIT := ["wick", "kohl", "aurum"]
const LIGHT_CD := {"kohl": 0.55, "vesper": 0.62}


static func _c():
	return load("res://core/sim/combat.gd")


static func has_light(id: String) -> bool:
	return LIGHT.has(id)


static func has_heavy(id: String) -> bool:
	return HEAVY.has(id)


static func has_on_hit(id: String) -> bool:
	return ON_HIT.has(id)


## the move's own cooldown on the basic attack, or null
static func light_cd(id: String) -> Variant:
	return LIGHT_CD.get(id, null)


static func on_hit(s, id: String, e: Dictionary, dmg: float) -> float:
	var C = _c()
	match id:
		"wick":
			# a jab that is mostly a lie: it does very little, and sometimes it
			# convinces the thing it hit that you are somewhere else
			if s.rand() < 0.3 and C.inflict(s, e, "confuse"):
				s.toast("it loses track of him")
				s.burst(e.x + e.w / 2, e.y + e.h / 2, 10, s.STATUS.confuse.col, 220, 2.6)
			return dmg
		"kohl":
			# one slow enormous swing instead of a flurry
			return dmg + 2
		"aurum":
			# DEADWEIGHT — one blow, and it is the mass that does it
			e.vx = (1.0 if e.x > s.player.x else -1.0) * 520
			e.vy = -260.0
			return dmg + 2
	return dmg


static func light(s, id: String) -> bool:
	var C = _c()
	var p = s.player
	match id:
		"oxa":
			# a ball of oxygen: it shoves, it sets fire to anything that burns,
			# and it is worth double against anything that wants an electron
			C.spawn_bolt(s, p.x + 11 + p.face * 16, p.y + 13, p.face, 2 + s.lb(), "#5fe0c8",
				{"speed": 430.0, "r": 14.0, "knock": 380.0, "status": "burn", "statusIf": "flammable",
				"vsOxidize": 2.0, "trail": "#c8fff2"})
			s.sfx("o2_ball")
			return true
		"lume":
			# it barely scratches. That is not what it is for.
			var box: Dictionary = C.attack_box(s)
			for e in C.targets(s):
				if e.dead or C.set_has(p.hit_list, e) or not s.overlap(box, e):
					continue
				p.hit_list.append(e)
				C.damage_enemy(s, e, C.out_dmg(s, 1 + floorf(s.lb() / 2.0)), 1 if e.x > p.x else -1)
			C.box_deposits(s, box, 1, p.face)
			s.ring(p.x + 11, p.y + 13, "#c9a9ff", 5, 74, 0.34)
			C.heal_party(s, 0.05, true)
			s.sfx("settle")
			return true
		"vesper":
			# the only basic attack in the game you aim with the mouse
			var ox: float = p.x + 11
			var oy: float = p.y + 13
			var ang := atan2(s.aim.y - oy, s.aim.x - ox)
			p.face = 1 if cos(ang) >= 0 else -1
			C.fire_beam(s, ox, oy, ang, 3 + s.lb(), {"status": "burn", "col": "#ff9a52", "len": 560.0, "vsFlammable": 1.4})
			s.shake_it(4, 0.14)
			s.sfx("sign_flash")
			return true
		"tallow":
			# the wrench of a mechanic
			C.spawn_bolt(s, p.x + 11 + p.face * 16, p.y + 10, p.face, 2 + s.lb(), "#cfd6dd",
				{"speed": 470.0, "r": 15.0, "knock": 200.0, "spin": true, "gravity": 260.0})
			s.sfx("wrench")
			return true
		"corri":
			# CHARGE — a short arc, and half of what it takes goes back into
			# whoever needs it
			var ox: float = p.x + 11
			var oy: float = p.y + 13
			var dealt := 0
			var box := {"x": ox if p.face > 0 else ox - 150, "y": oy - 40, "w": 150.0, "h": 80.0}
			for e in C.targets(s):
				if e.dead or not s.overlap(box, e):
					continue
				var n: int = C.out_dmg(s, 2 + s.lb())
				C.damage_enemy(s, e, n, p.face)
				dealt += n
				for i in 5:
					s.P(ox + (e.x + e.w / 2 - ox) * s.fxr(), oy + s.rnd(-10, 10), s.rnd(-40, 40), s.rnd(-40, 40), 0.25, 2, "#bfe6ff", 200)
			C.box_deposits(s, box, 1, p.face)
			if dealt:
				C.heal_flat(s, dealt * 0.5)
			s.sfx("charge_arc")
			return true
	return false


static func heavy(s, id: String) -> bool:
	var C = _c()
	var p = s.player
	match id:
		"wick":
			# he does not dash INTO things, he dashes THROUGH them, and the
			# daggers land on whatever is still standing where he stops
			p.dash = {"t": 0.46, "hit": [], "phase": true, "passDmg": 1 + s.hb(),
				"endDmg": (1 + s.hb()) * 2, "endR": 82.0}
			p.iframe = maxf(p.iframe, 0.5)
			s.sfx("vanish")
			s.shake_it(8, 0.2)
			return true
		"oxa":
			# and the cloud is the same argument held down for six seconds
			var dir: float = p.face
			C.add_zone(s, {"x": p.x + 11 + (24 if dir > 0 else -224), "y": p.y - 46, "w": 200.0, "h": 92.0,
				"life": 6.5, "dmg": 2.0, "every": 0.5, "col": "#8ffbe0",
				"status": "burn", "statusHot": "bburn", "vsFlammable": 1.5, "vsOxidize": 2.5})
			s.shake_it(7, 0.25)
			s.sfx("ozone")
			return true
		"lume":
			# STABILISATION — nothing in the party comes apart for a while, and
			# everything it swings hits harder
			C.give_buff(s, "dmg", 1.7, 9)
			C.heal_party(s, 0.35, true)
			s.ring(p.x + 11, p.y + 13, "#eafdff", 10, 190, 0.8)
			for id2 in s.party:
				if s.hp_pool[id2] > 0:
					for i in 8:
						s.P(p.x + 11 + s.rnd(-30, 30), p.y + 13, s.rnd(-60, 60), s.rnd(-180, -40), 0.9, 3, "#c9a9ff", 240)
			s.toast("everything holds together")
			s.sfx("stabilise")
			return true
		"kohl":
			# STRONG BONDS — the party stops coming apart, and one thread is
			# tied either to Kohl or around the biggest thing in the room
			C.give_buff(s, "def", 1.5, 12)
			var b: Variant = s.boss if (s.boss != null and not s.boss.dead) else null
			if b != null:
				b.reflect = 0.3
				b.reflectT = 12.0
				s.toast("bonded to it — a third of what it deals comes back")
				s.ring(b.x + b.w / 2, b.y + b.h / 2, "#6fd3a0", 8, 130, 0.7)
			else:
				var worst: Variant = C.worst_off(s, "kohl")
				if worst != null:
					s.buffs.redirect = worst
					s.buffs.redirectT = 20.0
					s.toast("bonded to " + s.CHARS[worst].name + " — their damage comes to Kohl")
			s.ring(p.x + 11, p.y + 13, "#6fd3a0", 9, 170, 0.8)
			s.shake_it(9, 0.3)
			s.sfx("strong_bonds")
			return true
		"rust":
			# FLAKE OFF — the loose rust comes away, and so does most of him
			var cost := maxf(1, floorf(p.hp * 0.8))
			p.hp -= cost
			s.hp_pool[s.char_now().id] = p.hp
			C.give_buff(s, "dmg", 2.5, 14)
			for i in 34:
				s.P(p.x + 11, p.y + 13, s.rnd(-220, 220), s.rnd(-220, 120), s.rnd(0.5, 1.2), s.rnd(2, 5),
					"#b5651d" if s.fxr() < 0.5 else "#e08b3a", 420)
			s.ring(p.x + 11, p.y + 13, "#e08b3a", 9, 150, 0.7)
			s.toast("what is left of him hits like a hammer")
			s.shake_it(14, 0.4)
			s.sfx("flake_off")
			return true
		"vesper":
			# LOOK AT ME — every fifteen degrees, all at once
			var ox: float = p.x + 11
			var oy: float = p.y + 13
			var a := 0
			while a < 360:
				C.fire_beam(s, ox, oy, a * PI / 180, maxf(1, s.js_round((3 + s.lb()) * 0.75)),
					{"status": "burn", "col": "#ffd27a", "len": 380.0, "vsFlammable": 1.4})
				a += 15
			C.give_buff(s, "dmg", 1.2, 5)
			s.ring(ox, oy, "#ffd27a", 12, 210, 0.9)
			s.shake_it(13, 0.4)
			s.sfx("look_at_me")
			return true
		"tallow":
			# FLASHPOINT — hold the button to let more water into the flask.
			# More water is more damage, further out, and more of him.
			p.flask = {"t": 0.0, "amt": 0.30}
			s.sfx("flask_open")
			return true
		"aurum":
			# THE SILENCE OF UNREACTIVITY — nothing round it reacts with
			# anything, including the rest of the party
			var n := 0
			for e in C.targets(s):
				if e.dead:
					continue
				if C.hypot(e.x + e.w / 2 - p.x - 11, e.y + e.h / 2 - p.y - 13) > 220:
					continue
				if not e.has("st"):
					e.st = {}
				e.st.unreact = 99.0
				e.unreactHits = 0
				n += 1
				s.ring(e.x + e.w / 2, e.y + e.h / 2, s.STATUS.unreact.col, 6, 70, 0.5)
			s.ring(p.x + 11, p.y + 13, s.STATUS.unreact.col, 10, 230, 0.9)
			s.toast("nothing here reacts with anything" if n else "nothing close enough to silence")
			s.sfx("silence")
			return true
		"corri":
			# THERMAL RUNAWAY — a pool of electrolyte that catches three
			# seconds later, and then keeps paying out
			var dir: float = p.face
			C.add_zone(s, {"x": p.x + 11 + (10 if dir > 0 else -270), "y": (p.y + p.h) - 26, "w": 260.0, "h": 30.0,
				"life": 11.0, "arm": 3.0, "armMax": 3.0, "dmg": 2.0, "every": 0.6, "col": "#ff8a3d",
				"status": "burn", "weaken": true, "pool": 0.0,
				# the sim is handed in when these are called, never captured: a
				# zone the sim holds, holding the sim, is a cycle nothing frees
				"onArm": func(s2, _z): s2.shake_it(10, 0.3); s2.sfx("runaway_arm"); s2.toast("it goes up"),
				"onPartyIn": func(s2, z):
					if z.get("paid", false) or z.pool <= 0:
						return
					z.paid = true
					var got: float = _c().heal_flat(s2, z.pool * 0.7)
					if got:
						s2.toast("drew %d back out of it" % int(got))})
			s.sfx("runaway")
			return true
	return false
