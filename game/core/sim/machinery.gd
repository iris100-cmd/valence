extends RefCounted
## The world's machinery — line-for-line ports of the prototype's spikes,
## laser cutters, electron deposits, stable nodes, the redox puzzle (taps,
## coils, shutters), terminals and the E key, the map, the memory, and the
## dialogue queue. Static functions taking the Sim `s` first, like combat.gd.

const COIL_SECS := 17.0


static func _combat():
	return load("res://core/sim/combat.gd")


static func hypot(a: float, b: float) -> float:
	return sqrt(a * a + b * b)


# ═══ spikes ═══════════════════════════════════════════════════════════════
# A spike takes half of whatever the character's maximum health is, so it
# costs exactly as much at full health as it does at a sliver.

static func spike_bite(s) -> int:
	return int(maxf(1, ceilf(s.player.maxhp * 0.5)))


static func near_hazard(s, x: float, y: float, pad: float) -> bool:
	var box := {"x": x - pad, "y": y - pad, "w": s.player.w + pad * 2, "h": s.player.h + pad * 2}
	for hz in s.hazards:
		if not s.erased(hz) and s.overlap(box, hz):
			return true
	return false


## The last patch of ground you stood on that was not next to a spike is
## where a spike puts you back. Recorded every frame you are safely down.
static func touch_hazards(s) -> void:
	var p = s.player
	# fallen clean out of the world — normally only possible if you erased the
	# ground in the editor. Put them back rather than dropping forever.
	if p.y > 1600 and p.dead <= 0:
		if s.safe_spot != null:
			p.x = s.safe_spot.x
			p.y = s.safe_spot.y
			p.vx = 0.0
			p.vy = 0.0
		else:
			_combat().respawn(s)
		s.toast("back on solid ground")
		return
	if p.grounded:
		s.player_floor = p.y + p.h
	if p.grounded and p.vy == 0 and not near_hazard(s, p.x, p.y, 12):
		s.safe_spot = {"x": p.x, "y": p.y}
	if p.iframe > 0 or p.dead > 0:
		return
	for hz in s.hazards:
		if s.erased(hz) or not s.overlap(p, hz):
			continue
		var cx: float = hz.x + hz.w / 2
		_combat().hurt_player(s, maxf(1, ceilf(p.maxhp * hz.bite)) if hz.get("bite", 0) else spike_bite(s), cx)
		# a spike puts you back a step, never across the world: if the last safe
		# ground is a long way off, it just bites and knocks you clear
		if s.safe_spot != null and hypot(s.safe_spot.x - p.x, s.safe_spot.y - p.y) > 520:
			s.safe_spot = null
		if p.dead <= 0 and s.safe_spot != null:
			p.x = s.safe_spot.x
			p.y = s.safe_spot.y
			p.vx = 0.0
			p.vy = 0.0
			p.climbing = 0
			p.dash = null
			p.slam = false
			p.iframe = 1.15
			s.ring(p.x + 11, p.y + 13, "#8ff3ff", 6, 60, 0.4)
		break


# ═══ the cutters ══════════════════════════════════════════════════════════
# The high road is a long flat walk, and a long flat walk is nothing. So the
# building still runs current down through its own gantry. They are a cycle,
# not a trap: each one hums on a thread for most of a second before it fires.
# A beam bites for exactly what a spike bites for.

## segment against the player box, as a capsule — walked along in steps no
## bigger than the beam's own half-width, which is exact enough and cheap
static func cutter_hits(c: Dictionary, r) -> bool:
	var pad: float = c.w / 2 + 1
	var lo_x := minf(c.ax, c.bx) - pad
	var hi_x := maxf(c.ax, c.bx) + pad
	var lo_y := minf(c.ay, c.by) - pad
	var hi_y := maxf(c.ay, c.by) + pad
	if r.x + r.w < lo_x or r.x > hi_x or r.y + r.h < lo_y or r.y > hi_y:
		return false
	var n := maxi(2, int(ceilf(c.len / pad)))
	for i in n + 1:
		var t := float(i) / n
		var px: float = c.ax + (c.bx - c.ax) * t
		var py: float = c.ay + (c.by - c.ay) * t
		if px >= r.x - pad and px <= r.x + r.w + pad and py >= r.y - pad and py <= r.y + r.h + pad:
			return true
	return false


static func update_cutters(s, dt: float) -> void:
	var p = s.player
	for c in s.cutters:
		if not s.cut_freeze:
			c.t = fmod(c.t + dt, c.period)
		var fire_at: float = c.period - c.onFor
		c.warn = c.t >= fire_at - c.warnFor and c.t < fire_at
		var was_on: bool = c.on
		c.on = c.t >= fire_at
		# no shake when one lights. There are thirty-seven of these on their own
		# clocks, so a kick each time one fires is not an accent — it is a
		# permanent rattle for the whole length of the High Road. The sound is
		# the tell; the camera stays still.
		if c.on and not was_on:
			s.sfx("cutter")
		if not c.on:
			continue
		if s.fxr() < dt * 22:
			var t: float = s.fxr()
			s.P(c.ax + (c.bx - c.ax) * t, c.ay + (c.by - c.ay) * t, s.rnd(-40, 40), s.rnd(-60, 60), 0.3, 2, "#9fe8ff", 140)
		if p.iframe <= 0 and p.dead <= 0 and cutter_hits(c, p):
			_combat().hurt_player(s, spike_bite(s), c.cx)


# ═══ deposits ═════════════════════════════════════════════════════════════
# Lattice that came apart but did not get up: a knot of loose electrons set
# into the rock. Hit it and it cracks; hit it again and it lets go. They come
# back when you rest at a stable node, so a route you know is a route worth
# walking again.

static func crack_deposit(s, d: Dictionary, dmg: float, dir: float) -> void:
	if d.gone > 0:
		return
	d.hp -= dmg
	d.flash = 0.16
	s.shake_it(5, 0.14)
	s.sfx("deposit_crack:%s" % str(d.maxhp - d.hp))
	for i in 8:
		s.P(d.x + d.w / 2 + s.rnd(-12, 12), d.y + d.h / 2 + s.rnd(-12, 12),
			s.rnd(-140, 140) + dir * 90, s.rnd(-160, 10), s.rnd(0.3, 0.7), s.rnd(2, 4), "#9fe8ff", 420)
	if d.hp > 0:
		return
	# it lets go
	d.gone = 999.0                       # stays broken until you rest
	s.ring(d.x + d.w / 2, d.y + d.h / 2, "#9fe8ff", 8, 90, 0.5)
	s.burst(d.x + d.w / 2, d.y + d.h / 2, 20, "#cdf1ff", 300, 4)
	s.sfx("deposit_break")
	for i in int(d.yield):
		s.drops.append({"x": d.x + d.w / 2 + s.rndg(-8, 8), "y": d.y + d.h / 2, "vx": s.rndg(-180, 180),
			"vy": s.rndg(-360, -140), "age": 0.0, "got": false, "ph": s.rnd(0, 6.3)})


## every attack in the game funnels through one of these two
static func add_deposit(s, o: Dictionary) -> void:
	var d := {"w": 34.0, "h": 34.0, "hp": 3, "maxhp": 3, "yield": 6, "gone": 0.0, "flash": 0.0, "ph": s.rnd(0, 6.3)}
	d.merge(o.duplicate(true), true)
	s.deposits.append(d)


static func box_deposits(s, box: Dictionary, dmg: float, dir: float) -> bool:
	var any := false
	for d in s.deposits:
		if d.gone <= 0 and s.overlap(box, d):
			crack_deposit(s, d, dmg, dir if dir else 1.0)
			any = true
	return any


static func rad_deposits(s, x: float, y: float, r: float, dmg: float) -> void:
	for d in s.deposits:
		if d.gone <= 0 and hypot(d.x + d.w / 2 - x, d.y + d.h / 2 - y) < r:
			crack_deposit(s, d, dmg, 1 if d.x + d.w / 2 > x else -1)


static func update_deposits(s, dt: float) -> void:
	for d in s.deposits:
		d.ph += dt
		d.flash = maxf(0.0, d.flash - dt)


## resting puts them back, the way it puts the enemies back
static func refill_deposits(s) -> void:
	for d in s.deposits:
		if d.gone > 0:
			d.gone = 0.0
			d.hp = d.maxhp


# ═══ stable nodes ═════════════════════════════════════════════════════════
# A lattice that has not come apart. Standing in one re-seats every shell in
# the party and remembers where you were.

static func add_node(s, x: float, y: Variant = null, label := "") -> void:
	var yy: float = y if y != null else s.FLOOR_Y
	for n in s.nodes:
		if absf(n.x - x) < 24 and absf(n.y - yy) < 24:
			return       # restored files already have it
	s.nodes.append({"x": x, "y": yy, "label": label, "lit": false, "cool": 0.0, "ph": s.rnd(0, 6.3)})


static func touch_node(s, n: Dictionary) -> void:
	var p = s.player
	var first: bool = not n.lit
	n.lit = true
	n.cool = 6.0
	s.checkpoint = {"x": n.x - 11, "y": n.y - 60}
	for id in s.roster:
		s.hp_pool[id] = s.max_hp_of(id)
	s.sync_active()
	p.hp = p.maxhp
	refill_deposits(s)          # the rock knits itself back together while you rest
	s.ring(n.x, n.y - 34, "#8fe7ff", 10, 140, 0.6)
	s.ring(n.x, n.y - 34, "#eafdff", 4, 84, 0.45)
	for i in 34:
		var a: float = s.rnd(0, 6.283)
		s.P(n.x + cos(a) * 20, n.y - 34 + sin(a) * 20, cos(a) * s.rnd(40, 180), s.rnd(-260, -60),
			s.rnd(0.5, 1.1), s.rnd(2, 5), "#8fe7ff" if s.fxr() < 0.5 else "#eafdff", 120)
	s.sfx("node_first" if first else "node")
	s.flash_screen(0.18)
	var reformed := 0
	for i in range(s.respawn_queue.size() - 1, -1, -1):
		var q: Dictionary = s.respawn_queue[i]
		if q.x > s.TOWN_X0 - 120 and q.x < s.TOWN_X1 + 120:
			continue
		if s.beat > q.get("bornBeat", 0) and absf(q.x - n.x) > 260 and s.enemies.size() < s.MAX_ENEMIES:
			s.Foes.reform_enemy(s, q)
			s.respawn_queue.remove_at(i)
			reformed += 1
	var saved: bool = s.save_game()
	s.toast(("STABLE NODE — party restored" if first else "party restored")
		+ (" · saved" if saved else "") + (" · the dark refills" if reformed else ""))


static func update_nodes(s, dt: float) -> void:
	var p = s.player
	for n in s.nodes:
		n.ph += dt
		n.cool = maxf(0.0, n.cool - dt)
		if n.cool > 0:
			continue
		if absf(p.x + 11 - n.x) < 34 and absf(p.y + 13 - (n.y - 34)) < 60:
			var hurt: bool = s.roster.any(func(id): return s.hp_pool[id] < s.max_hp_of(id))
			if hurt or not n.lit:
				touch_node(s, n)
			else:
				n.lit = true
				s.checkpoint = {"x": n.x - 11, "y": n.y - 60}
				n.cool = 2.0


# ═══ charge — the Ionworks ════════════════════════════════════════════════
# Redox, without the lecture. An atom that WANTS electrons can take one out
# of a tap; an atom that sheds them can put one in. Whichever you do, you
# walk away carrying the opposite sign, and you can hand that sign to a coil.
# A door reads the coil beside it and opens for the opposite charge, because
# that is what opposite charges do.

static func redox_of(s) -> String:
	return s.CHARS[s.char_now().id].get("redox", "none")


static func use_tap(s) -> void:
	var p = s.player
	var kind := redox_of(s)
	if p.carry:
		s.toast("already carrying one")
		return
	if kind == "none":
		var c: Dictionary = s.char_now()
		s.toast(c.name + " will not")
		say(s, [[c.id, "No. I am complete. That is the entire point of me." if (c.id == "lume" or c.id == "vesper")
			else "I share them. I do not hand them over. There is a difference."]])
		return
	p.carry = -1 if kind == "take" else 1
	p.carry_t = s.CARRY_SECS
	s.sfx("tap_take" if kind == "take" else "tap_give")
	var col := "#8fd3ff" if kind == "take" else "#ffb36b"
	s.ring(p.x + 11, p.y + 13, col, 6, 64, 0.4)
	for i in 16:
		s.P(p.x + 11, p.y + 13, s.rnd(-120, 120), s.rnd(-160, 40), s.rnd(0.4, 0.8), 2.6, col, 240)
	s.toast("took one — you are negative now" if kind == "take" else "gave one away — you are positive now")


static func use_coil(s, c: Dictionary) -> void:
	var p = s.player
	if not p.carry:
		s.toast("it is already holding one" if c.charge else "nothing to give it")
		return
	c.charge = p.carry
	c.t = COIL_SECS
	p.carry = 0
	p.carry_t = 0.0
	s.sfx("coil")
	var col := "#ffb36b" if c.charge > 0 else "#8fd3ff"
	s.ring(c.x, c.y - 30, col, 8, 90, 0.5)
	for i in 22:
		s.P(c.x + s.rnd(-14, 14), c.y - s.rnd(4, 56), s.rnd(-70, 70), s.rnd(-140, -20), s.rnd(0.4, 0.9), 3, col, 160)
	check_doors(s)


static func coil_by(s, id: String) -> Dictionary:
	for c in s.coils:
		if c.id == id:
			return c
	return {}


## A door opens for the OPPOSITE sign, and once it is open it stays open —
## the puzzle is opening it, not standing there holding it.
static func check_doors(s) -> void:
	for d in s.doors:
		if d.open:
			continue
		var cs: Array = d.want.map(func(id): return coil_by(s, id))
		var ok: bool
		if d.sign == 0:
			ok = cs.all(func(c): return c.charge != 0) and cs[0].charge != cs[1].charge
		else:
			ok = cs[0].charge == -d.sign
		if not ok:
			continue
		d.open = true
		d.flash = 1.0
		s.sfx("gate")
		s.shake_it(10, 0.35)
		s.ring(d.x + d.w / 2, d.y + d.h / 2, "#8fd3ff", 10, 140, 0.6)
		s.toast("the door lets go")


static func update_charge(s, dt: float) -> void:
	var p = s.player
	if p.carry_t > 0:
		p.carry_t -= dt
		if s.fxr() < dt * 12:
			s.P(p.x + 11, p.y - 6, s.rnd(-30, 30), s.rnd(-30, 10), 0.5, 2, "#ffb36b" if p.carry > 0 else "#8fd3ff", 40)
		if p.carry_t <= 0:
			p.carry = 0
			s.sfx("slipped")
			s.toast("it slipped away")
	for c in s.coils:
		if c.t > 0:
			c.t -= dt
			if c.t <= 0:
				c.charge = 0
	for d in s.doors:
		d.flash = maxf(0.0, d.get("flash", 0.0) - dt * 1.6)


static func reset_charge(s) -> void:
	s.player.carry = 0
	s.player.carry_t = 0.0
	for c in s.coils:
		c.charge = 0
		c.t = 0.0


# ═══ the E key ════════════════════════════════════════════════════════════

static func add_terminal(s, o: Dictionary) -> void:
	for t in s.terminals:
		if t.id == o.id:
			return
	var t := {"y": s.WORKS_Y, "read": false, "ph": s.rnd(0, 6.3)}
	t.merge(o, true)
	if s.read_logs.has(o.id):
		t.read = true
	s.terminals.append(t)


static func interactables(s) -> Array:
	var list: Array = []
	if s.works_open:
		for t in s.taps:
			list.append({"kind": "tap", "x": t.x, "y": t.y, "hint": "draw", "ref": t})
		for c in s.coils:
			list.append({"kind": "coil", "x": c.x, "y": c.y, "hint": "charge the coil", "ref": c})
	for t in s.terminals:
		list.append({"kind": "log", "x": t.x, "y": t.y, "hint": "read again" if t.read else "read", "ref": t})
	return list


static func update_interact(s) -> void:
	var p = s.player
	s.near_thing = null
	if s.dlg_active or p.dead > 0:
		return
	var best := 1e9
	for it in interactables(s):
		var d := hypot(p.x + 11 - it.x, p.y + 13 - (it.y - 20))
		if d < 68 and d < best:
			best = d
			s.near_thing = it
	if s.near_thing != null and s.input.just("talk"):
		var it: Dictionary = s.near_thing
		if it.kind == "tap":
			use_tap(s)
		elif it.kind == "coil":
			use_coil(s, it.ref)
		else:
			read_terminal(s, it.ref)


static func read_terminal(s, t: Dictionary) -> void:
	t.read = true
	s.read_logs[t.id] = true
	s.sfx("terminal")
	say(s, t.lines, t.get("after", null))


# ═══ the map ══════════════════════════════════════════════════════════════
# What you buy is the SHEET — where you have actually walked is your own
# business, and it is recorded from the first step whether you have bought
# anything or not. Anywhere you have not been is simply not drawn.

static func mark_explored(s, dt: float) -> void:
	s.explore_t -= dt
	if s.explore_t > 0:
		return
	s.explore_t = 0.2
	var px: float = s.player.x + 11
	var py: float = s.player.y + 13
	var cell: float = s.MAP_CELL
	var c0 := int(floorf((px - 420) / cell))
	var c1 := int(floorf((px + 420) / cell))
	var r0 := int(floorf((py - 250) / cell))
	var r1 := int(floorf((py + 250) / cell))
	for c in range(c0, c1 + 1):
		for r in range(r0, r1 + 1):
			s.explored["%d,%d" % [c, r]] = true


# ═══ the memory ═══════════════════════════════════════════════════════════
# Not a cutscene — the room stays where it is and something else comes over
# the top of it. Red, loud, and gone before he can hold on to it.

static func start_memory(s) -> void:
	s.memory = {"t": 0.0, "alarm": 0.0}
	s.shake_it(9, 0.5)
	s.flash_screen(0.55)


static func end_memory(s) -> void:
	s.memory = null
	s.flash_screen(0.9)
	s.sfx("memory_end")
	s.shake_it(14, 0.5)


static func update_memory(s, dt: float) -> void:
	if s.memory == null:
		return
	s.memory.t += dt
	s.memory.alarm -= dt
	if s.memory.alarm <= 0:
		s.memory.alarm = 0.92
		s.sfx("alarm")
		s.later(0.19, func(s2):
			if s2.memory != null:
				s2.sfx("alarm2"))


# ═══ talking ══════════════════════════════════════════════════════════════
# The queue, the typing and the advancing are the prototype's say / nextLine /
# updateDialogue. Dialogue is a hard lock: while somebody is talking the
# player is frozen outright and the world waits. (How it looks is the HUD's.)

static func say(s, lines: Array, after: Variant = null) -> void:
	if s.loading:
		if after is Callable:
			after.call(s)
		return                        # restoring a file: skip the talking
	s.dq = lines.duplicate() if s.faithful else lines.map(func(l): return [l[0], decode(l[1])])
	s.dq_after = after
	s.dlg_active = true
	next_line(s)


## AMENDMENT — H⁺ on screen as H⁺. Six of the prototype's lines say
## "H&#8314;" — the HTML way of writing a superscript plus — and its dialogue
## box set them as plain text, so the player read the code itself: "They are
## called H&#8314; ions." (Prompts and toasts were HTML or the real character,
## and read fine.) Here a line's character codes are turned into characters
## when it is queued.
static var _entity: RegEx


static func decode(text: String) -> String:
	if not text.contains("&#"):
		return text
	if _entity == null:
		_entity = RegEx.create_from_string("&#(\\d+);")
	var out := text
	for m in _entity.search_all(text):
		out = out.replace(m.get_string(0), String.chr(int(m.get_string(1))))
	return out


static func next_line(s) -> void:
	if s.dq.is_empty():
		s.dlg_active = false
		s.d_line = null
		var a: Variant = s.dq_after
		s.dq_after = null
		if a is Callable:
			a.call(s)
		return
	s.d_line = s.dq.pop_front()
	s.d_chars = 0
	s.d_timer = 0.0
	s.d_done = false


## the prototype's K.any(): a click, J, Z, Space or Enter
static func any_key(s) -> bool:
	return s.input.just("light") or s.input.just("jump") or s.input.just("confirm")


static func update_dialogue(s, dt: float) -> void:
	if not s.dlg_active or s.d_line == null:
		return
	var text: String = s.d_line[1]
	if not s.d_done:
		s.d_timer += dt
		var want := int(floorf(s.d_timer * 52))
		if want > s.d_chars:
			if want % 2 == 0:
				s.sfx("type")
			s.d_chars = mini(want, text.length())
		if s.d_chars >= text.length():
			s.d_done = true
		if any_key(s):
			s.d_chars = text.length()
			s.d_done = true
			return
	elif any_key(s):
		next_line(s)
