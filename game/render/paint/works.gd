extends RefCounted
## The Ionworks: its metal decks, the shutters, the taps and coils of the redox
## puzzle, and the record terminals. Line-for-line ports of the prototype's
## drawWorksSolid(), chargeGlyph() and drawWorks().
##
## World-layer functions: they run inside translate(0, -camY), so they
## subtract `cam` from x and never subtract camY.
##
## The puzzle's moving parts aren't in the simulation until stage 3, so the
## taps and coils are drawn from their layout in world.json in their resting
## state — every coil empty — and terminals from the sim once it has them.
## Each of those spots is marked `stage 3:`.

const Data := preload("res://core/data.gd")

## how long a coil holds its charge (the prototype's COIL_SECS)
const COIL_SECS := 17.0


## one deck of the building: a plate, ribbed, with a rivet line under it
static func draw_works_solid(v, s2: Dictionary, sx: float) -> void:
	var c = v.c
	var WPAL: Dictionary = v.WPAL
	c.fill_style = WPAL.shell
	c.fill_rect(sx, s2.y, s2.w, s2.h)
	c.fill_style = WPAL.shellDk
	var y: float = s2.y + 14
	while y < s2.y + s2.h:
		c.fill_rect(sx, y, s2.w, 6)
		y += 34
	c.fill_style = WPAL.shellLt
	c.fill_rect(sx, s2.y, s2.w, 4)
	c.fill_rect(sx, s2.y + s2.h - 4, s2.w, 4)
	# rivet line
	c.fill_style = WPAL.trim
	var x: float = sx + 10
	while x < sx + s2.w - 6:
		c.fill_rect(x, s2.y + s2.h - 12, 4, 4)
		x += 40


## a + or a −, in the colour of its charge; grey for nothing
static func charge_glyph(v, x: float, y: float, sgn: float, a: float, size: float) -> void:
	var c = v.c
	var WPAL: Dictionary = v.WPAL
	c.save()
	c.global_alpha = a
	c.fill_style = WPAL.pos if sgn > 0 else (WPAL.neg if sgn < 0 else WPAL.dead)
	var t := maxf(2, size * 0.22)
	c.fill_rect(x - size / 2, y - t / 2, size, t)              # the bar of - and +
	if sgn > 0:
		c.fill_rect(x - t / 2, y - size / 2, t, size)
	c.restore()


static func draw_works(v) -> void:
	var c = v.c
	var cam: float = v.cam
	var time: float = v.time
	var W: float = v.W
	var WPAL: Dictionary = v.WPAL
	var w: Dictionary = Data.world()
	# stage 3: taps and coils come from the simulation once the redox puzzle runs
	var taps: Array = w.taps
	var coils: Array = w.coils
	var doors: Array = v.sim.doors
	# stage 3: terminals are added as the story runs; the sim doesn't hold them yet
	var terminals: Array = v.sim.terminals if "terminals" in v.sim else w.terminals

	# taps: a socket in the floor with a bead of current still in it
	for t in taps:
		var sx: float = t.x - cam
		if sx < -80 or sx > W + 80:
			continue
		c.fill_style = WPAL.shellDk
		c.fill_rect(sx - 26, t.y - 46, 52, 46)
		c.fill_style = WPAL.shell
		c.fill_rect(sx - 21, t.y - 41, 42, 41)
		c.fill_style = WPAL.trim
		c.fill_rect(sx - 21, t.y - 46, 42, 5)
		# the bead
		var b: float = 0.5 + 0.3 * sin(time * 2 + t.x)
		v.glow(sx, t.y - 26, 20, "#9fe8ff", 0.22 * b)
		c.fill_style = "#cdf1ff"
		c.global_alpha = 0.55 + 0.35 * b
		c.begin_path()
		c.arc(sx, t.y - 26, 6, 0, 6.283)
		c.fill()
		c.global_alpha = 1

	# coils: a post with a ring, showing what it is holding
	for coil in coils:
		var sx: float = coil.x - cam
		if sx < -80 or sx > W + 80:
			continue
		c.fill_style = WPAL.shellDk
		c.fill_rect(sx - 9, coil.y - 58, 18, 58)
		c.fill_style = WPAL.shell
		c.fill_rect(sx - 6, coil.y - 56, 12, 54)
		# stage 3: charge and t are the resting values from world.json (0) until the puzzle runs
		var charge: float = coil.get("charge", 0)
		var ct: float = coil.get("t", 0)
		var on := charge != 0
		var col: String = WPAL.pos if charge > 0 else (WPAL.neg if charge < 0 else WPAL.dead)
		if on:
			v.glow(sx, coil.y - 66, 34, col, 0.3)
		c.stroke_style = col
		c.line_width = 3
		c.global_alpha = 0.9 if on else 0.45
		c.begin_path()
		c.arc(sx, coil.y - 66, 15, 0, 6.283)
		c.stroke()
		c.global_alpha = 1
		charge_glyph(v, sx, coil.y - 66, charge, 1.0 if on else 0.4, 15)
		# how long it will hold
		if on:
			c.stroke_style = col
			c.line_width = 2.4
			c.global_alpha = 0.7
			c.begin_path()
			c.arc(sx, coil.y - 66, 21, -PI / 2, -PI / 2 + 6.283 * (ct / COIL_SECS))
			c.stroke()
			c.global_alpha = 1

	# doors: a shutter, with the sign it is looking for
	for d in doors:
		var sx: float = d.x - cam
		if sx < -80 or sx > W + 80:
			continue
		if d.open:
			# the housing it went up into
			c.fill_style = WPAL.shellDk
			c.fill_rect(sx - 4, d.y, d.w + 8, 16)
			var flash: float = d.get("flash", 0)
			if flash > 0:
				c.global_alpha = flash * 0.5
				c.fill_style = WPAL.neg
				c.fill_rect(sx, d.y, d.w, d.h)
				c.global_alpha = 1
			continue
		c.fill_style = WPAL.shell
		c.fill_rect(sx, d.y, d.w, d.h)
		c.fill_style = WPAL.shellDk
		var y: float = d.y + 6
		while y < d.y + d.h:
			c.fill_rect(sx, y, d.w, 7)
			y += 22
		c.fill_style = WPAL.trim
		c.fill_rect(sx - 3, d.y, 3, d.h)
		c.fill_rect(sx + d.w, d.y, 3, d.h)
		# what it is waiting for: its own sign, and it opens for the opposite
		var mid_y: float = d.y + d.h * 0.42
		var sgn: float = d.get("sign", 0)
		if sgn == 0:
			charge_glyph(v, sx + d.w / 2, mid_y - 16, 1, 0.85, 14)
			charge_glyph(v, sx + d.w / 2, mid_y + 16, -1, 0.85, 14)
		else:
			charge_glyph(v, sx + d.w / 2, mid_y, sgn, 0.9, 16)

	# record terminals, and things scratched into rock
	for t in terminals:
		var sx: float = t.x - cam
		if sx < -80 or sx > W + 80:
			continue
		var read: bool = t.get("read", false)
		var dead: bool = t.get("dead", false)
		var ph: float = t.get("ph", 0)
		if t.get("kind", "") == "mark":
			# a patch of wall somebody wrote on, and a lamp-flicker of light on it
			var a: float = 0.3 if read else 0.62 + 0.16 * sin(time * 2.2 + ph)
			c.save()
			c.global_alpha = a * 0.5
			c.fill_style = "#0e1119"
			c.begin_path()
			c.ellipse(sx, t.y - 30, 26, 30, 0, 0, 6.283)
			c.fill()
			c.global_alpha = a
			c.stroke_style = "#ffb0a0" if dead else "#dfe6e4"
			c.line_width = 2
			c.line_cap = "round"
			var r = v.seeded(int(floorf(t.x)) + 61)
			for i in 7:
				var yy: float = t.y - 52 + i * 6.5
				var w0: float = 8 + r.next() * 22
				c.begin_path()
				c.move_to(sx - w0 / 2, yy)
				# the prototype evaluates lineTo's arguments left to right: x first, then y
				var lx: float = sx - w0 / 2 + w0 * (0.5 + r.next() * 0.5)
				var ly: float = yy + (r.next() - 0.5) * 2.4
				c.line_to(lx, ly)
				c.stroke()
			c.restore()
			if not read:
				v.glow(sx, t.y - 30, 26, "#ffb0a0" if dead else "#dfe6e4", 0.1)
			continue
		c.fill_style = WPAL.shellDk
		c.fill_rect(sx - 22, t.y - 64, 44, 64)
		c.fill_style = "#232b36" if read else WPAL.shell
		c.fill_rect(sx - 18, t.y - 60, 36, 46)
		c.fill_style = WPAL.trim
		c.fill_rect(sx - 22, t.y - 68, 44, 6)
		# scan lines, dimmer once you have read it
		var a2: float = 0.18 if read else 0.5 + 0.2 * sin(time * 3 + ph)
		c.global_alpha = a2
		c.fill_style = "#ff7b7b" if dead else "#9fe8ff"
		for i in 5:
			c.fill_rect(sx - 13, t.y - 55 + i * 8, 12 + fmod(i * 7 + t.x, 14), 3)
		c.global_alpha = 1
		if not read:
			v.glow(sx, t.y - 38, 26, "#ff7b7b" if dead else "#9fe8ff", 0.16)
