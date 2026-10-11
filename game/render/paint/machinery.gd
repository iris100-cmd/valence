extends RefCounted
## The world's machinery: deposits, stable nodes, the High Road's cutters,
## the charge you carry, and the E over whatever you can use. Line-for-line
## ports of the prototype's drawDeposits, drawNodes, drawCutters, drawCarry
## and drawInteractHint. World layer — these run inside translate(0, -camY),
## so they subtract cam from x and never camY.

const View := preload("res://render/view.gd")
const Works := preload("res://render/paint/works.gd")

## how long a carried charge lasts (the prototype's CARRY_SECS)
const CARRY_SECS := 15.0


## A deposit: a knot of pale crystal set into the rock, brightest when it is
## whole and a scar once it has let go.
static func draw_deposits(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var W := v.W
	for d in v.sim.deposits:
		var sx: float = d.x - cam
		if sx > W + 60 or sx + d.w < -60:
			continue
		var cx: float = sx + d.w / 2
		var cy: float = d.y + d.h / 2
		if d.gone > 0:
			# the socket it came out of
			c.save()
			c.global_alpha = 0.5
			c.fill_style = "#0f1620"
			c.begin_path()
			c.ellipse(cx, cy, d.w * 0.36, d.h * 0.3, 0, 0, 6.283)
			c.fill()
			c.restore()
			continue
		var hurt: float = 1 - d.hp / d.maxhp
		var b: float = 0.6 + 0.3 * sin(d.ph * 1.8)
		v.glow(cx, cy, d.w * 1.5, "#9fe8ff", (0.16 + 0.1 * b) * (1 - hurt * 0.5))
		# a cluster of shards
		var r := v.seeded(int(floorf(d.x)) + 17)
		c.save()
		if d.flash > 0:
			c.fill_style = "#ffffff"
		for i in 5:
			var a: float = i / 5.0 * 6.283 + 0.4
			var rr: float = d.w * (0.16 + r.next() * 0.2)
			var px: float = cx + cos(a) * d.w * 0.22
			var py: float = cy + sin(a) * d.h * 0.2
			if d.flash <= 0:
				var t := r.next()
				c.fill_style = "#7fc7e8" if t < 0.4 else ("#a8e4f7" if t < 0.8 else "#d8f4ff")
			c.begin_path()
			c.move_to(px, py - rr * 1.5)
			c.line_to(px + rr * 0.8, py)
			c.line_to(px, py + rr * 0.9)
			c.line_to(px - rr * 0.8, py)
			c.close_path()
			c.fill()
		# the cracks it has taken so far
		if hurt > 0 and d.flash <= 0:
			c.stroke_style = "#12202c"
			c.line_width = 2
			c.line_cap = "round"
			var cr := v.seeded(int(floorf(d.x)) + 91)
			for i in int(floorf(hurt * 4 + 0.5)):
				var a: float = cr.next() * 6.283
				c.begin_path()
				c.move_to(cx, cy)
				c.line_to(cx + cos(a) * d.w * 0.42, cy + sin(a) * d.h * 0.42)
				c.stroke()
		# and the beads still in it
		c.global_alpha = 0.7 + 0.3 * sin(d.ph * 3)
		c.fill_style = "#eafdff"
		for i in 3:
			var a: float = d.ph * 0.7 + i * 2.1
			c.begin_path()
			c.arc(cx + cos(a) * d.w * 0.2, cy + sin(a) * d.h * 0.16, 1.8, 0, 6.283)
			c.fill()
		c.restore()


static func draw_nodes(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var W := v.W
	for n in v.sim.nodes:
		var sx: float = n.x - cam
		if sx < -60 or sx > W + 60:
			continue
		var cy: float = n.y - 44
		var pulse: float = 0.5 + 0.5 * sin(n.ph * (2.4 if n.lit else 1.1))

		# post
		c.fill_style = "#4a331e"
		c.fill_rect(sx - 4, cy + 12, 8, n.y - cy - 12)
		c.fill_style = "#3a2716"
		c.fill_rect(sx - 13, n.y - 7, 26, 7)

		if n.lit:
			v.glow(sx, cy, 62 + pulse * 14, "#8fe7ff", 0.22 + pulse * 0.16)

		# the lattice: a flat hexagon, six points, none of them loose
		var R2 := 16.0
		var body: String = "#6be7f5" if n.lit else "#3d4d52"
		var face: String = "#d6fbff" if n.lit else "#54686e"
		c.save()
		c.translate(sx, cy)
		c.begin_path()
		for i in 6:
			var a: float = i / 6.0 * 6.283 - PI / 2
			c.line_to(cos(a) * R2, sin(a) * R2)
		c.close_path()
		c.fill_style = body
		c.fill()
		# upper facet
		c.begin_path()
		for i in range(4, 8):
			var a: float = i / 6.0 * 6.283 - PI / 2
			c.line_to(cos(a) * R2, sin(a) * R2)
		c.close_path()
		c.fill_style = face
		c.fill()
		# the six corner points
		c.fill_style = "#ffffff" if n.lit else "#6b8189"
		for i in 6:
			var a: float = i / 6.0 * 6.283 - PI / 2
			c.begin_path()
			c.arc(cos(a) * R2, sin(a) * R2, 3, 0, 6.283)
			c.fill()
		c.restore()


static func draw_cutters(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var camY := v.cam_y
	var time := v.time
	var W := v.W
	var H := v.H
	var CATWALK_Y: float = v.K.CATWALK_Y
	for ct in v.sim.cutters:
		var loX: float = minf(ct.ax, ct.bx)
		var hiX: float = maxf(ct.ax, ct.bx)
		var loY: float = minf(ct.ay, ct.by)
		var hiY: float = maxf(ct.ay, ct.by)
		if hiX - cam < -70 or loX - cam > W + 70 or hiY < camY - 50 or loY > camY + H + 50:
			continue
		c.save()
		c.translate(ct.ax - cam, ct.ay)
		c.rotate(ct.ang)
		var L: float = ct.len
		# the heads at both ends, square to the beam
		c.fill_style = "#2b3340"
		c.fill_rect(-16, -13, 22, 26)
		c.fill_rect(L - 6, -13, 22, 26)
		c.fill_style = "#3e4a5a"
		c.fill_rect(-16, -13, 22, 4)
		c.fill_rect(L - 6, 9, 22, 4)
		c.fill_style = "#1b222c"
		c.fill_rect(-2, -6, 10, 12)
		c.fill_rect(L - 8, -6, 10, 12)

		if ct.on:
			var flick: float = 0.82 + 0.18 * sin(time * 54 + ct.ph)
			c.global_alpha = 0.3 * flick
			c.fill_style = "#4fd6e0"
			c.fill_rect(0, -8, L, 16)
			c.global_alpha = 0.95 * flick
			c.fill_style = "#cdf1ff"
			c.fill_rect(0, -2.4, L, 4.8)
			c.global_alpha = 1
			c.fill_style = "#eafdff"
			c.fill_rect(0, -1, L, 2)
			c.restore()
			# the glow goes on outside the rotation, so it stays round
			v.glow(ct.cx - cam, CATWALK_Y, 26, "#cdf1ff", 0.26 * flick)
			v.glow((ct.ax + ct.bx) / 2 - cam, (ct.ay + ct.by) / 2, 70, "#9fe8ff", 0.16 * flick)
			continue
		if ct.warn:
			var fire_at: float = ct.period - ct.onFor
			var k: float = 1 - (fire_at - ct.t) / ct.warnFor          # 0 → 1 as it closes
			c.global_alpha = 0.25 + 0.55 * k * (0.5 + 0.5 * sin(time * (16 + 40 * k)))
			c.fill_style = "#9fe8ff"
			c.fill_rect(0, -0.7, L, 1.4)
			c.restore()
			v.glow(ct.ax - cam, ct.ay, 16 + 14 * k, "#9fe8ff", 0.18 + 0.3 * k)
			v.glow(ct.bx - cam, ct.by, 12 + 12 * k, "#9fe8ff", 0.14 + 0.24 * k)
			continue
		# dormant, but you can see exactly where it will be
		c.global_alpha = 0.14
		c.fill_style = "#5f7f96"
		c.fill_rect(0, -0.6, L, 1.2)
		c.restore()


## what the player is carrying, over their head
static func draw_carry(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var player = v.sim.player
	if not player.carry:
		return
	var sx: float = player.x + 11 - cam
	var sy: float = player.y - 22
	var col: String = v.WPAL.pos if player.carry > 0 else v.WPAL.neg
	v.glow(sx, sy, 26, col, 0.3)
	# (no save/restore round this in the prototype either — the stroke style
	# and width are left set, as they were there)
	c.stroke_style = col
	c.line_width = 2
	c.global_alpha = 0.8
	c.begin_path()
	c.arc(sx, sy, 11, -PI / 2, -PI / 2 + 6.283 * (player.carry_t / CARRY_SECS))
	c.stroke()
	c.global_alpha = 1
	Works.charge_glyph(v, sx, sy, player.carry, 1, 12)


## the E bubble over whatever you are standing next to
static func draw_interact_hint(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	var near_thing: Variant = v.sim.near_thing
	if near_thing == null:
		return
	var sx: float = near_thing.x - cam
	var sy: float = near_thing.y - 78
	c.save()
	c.text_align = "center"
	c.global_alpha = 0.55 + 0.25 * sin(time * 4)
	c.fill_style = "#0d1620"
	c.fill_rect(sx - 13, sy - 12, 26, 24)
	c.stroke_style = "#8fd3ff"
	c.line_width = 1.4
	c.stroke_rect(sx - 13, sy - 12, 26, 24)
	c.fill_style = "#cdf1ff"
	c.font = "700 14px \"IBM Plex Mono\", monospace"
	c.fill_text("E", sx, sy + 5)
	c.restore()
