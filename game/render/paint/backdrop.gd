extends RefCounted
## The background, the Ionworks backdrop and the vignette — ports of the
## prototype's drawBackground(), drawWorksBackdrop() and drawVignette().
##
## The background is painted BEFORE ctx.translate(0, -camY), so it does its
## own parallax against camY here, exactly as the original does.
##
## Where the original pulls numbers from seeded() inside a loop that can
## `continue` past an off-screen item, the port keeps the calls in the same
## order — including the ones that only happen when an item is on screen —
## because that order is what decides every later item's shape.


const Atmosphere := preload("res://render/paint/atmosphere.gd")
const Scenery := preload("res://render/paint/scenery.gd")


static func draw_works_backdrop(v, a: float) -> void:
	var c = v.c
	var cam: float = v.cam
	var camY: float = v.cam_y
	var time: float = v.time
	var W: float = v.W
	var H: float = v.H
	var K: Dictionary = v.K
	var WORKS_TOP: float = K.WORKS_TOP
	var WORKS_Y: float = K.WORKS_Y
	var WORKS_X0: float = K.WORKS_X0

	c.save()
	c.global_alpha = a
	c.fill_style = "#141a22"
	c.fill_rect(0, 0, W, H)

	var top := WORKS_TOP - camY
	var bot := WORKS_Y - camY

	# far wall
	c.fill_style = "#19212b"
	c.fill_rect(0, top - 40, W, (bot - top) + 90)

	# upright conduit, parallaxed
	var r = v.seeded(5150)
	for i in 40:
		var wx: float = WORKS_X0 - 200 + i * 96 + r.next() * 40
		var sx: float = wx - cam * 0.82
		if sx < -60 or sx > W + 60:
			continue
		var w2: float = 10 + r.next() * 16
		c.fill_style = "#202935" if i % 3 != 0 else "#1b232e"
		c.fill_rect(sx, top - 30, w2, (bot - top) + 40)
		c.fill_style = "#2a3543"
		c.fill_rect(sx, top - 30, 3, (bot - top) + 40)

	# horizontal bus-bars
	c.fill_style = "#222c39"
	for k in 13:
		var yy: float = top + 34 + k * 52
		c.fill_rect(0, yy, W, 9)
		c.fill_style = "#2c3846"
		c.fill_rect(0, yy, W, 2)
		c.fill_style = "#222c39"

	# The channels: a few still carry a bead of light, most are dark. This is
	# the whole area's argument, said with pixels.
	var cr = v.seeded(918)
	for i in 60:
		var wx: float = WORKS_X0 - 300 + i * 150 + cr.next() * 60
		var sx: float = wx - cam * 0.9
		if sx < -40 or sx > W + 40:
			continue
		var lane: float = top + 30 + int(cr.next() * 13) * 52
		var alive: bool = cr.next() < 0.28
		c.fill_style = "#3a5d6b" if alive else "#1f2833"
		c.fill_rect(sx, lane + 2, 120, 5)
		if alive:
			var t2: float = fmod(time * 46 + i * 90, 260.0) - 60
			if t2 > 0 and t2 < 120:
				v.glow(sx + t2, lane + 4, 14, "#9fe8ff", 0.3)
				c.fill_style = "#cdf1ff"
				c.fill_rect(sx + t2 - 5, lane + 2, 10, 5)
	c.restore()


static func draw_background(v) -> void:
	var c = v.c
	var cam: float = v.cam
	var camY: float = v.cam_y
	var time: float = v.time
	var W: float = v.W
	var H: float = v.H
	var PAL: Dictionary = v.PAL
	var K: Dictionary = v.K
	var sc: Dictionary = v.sc
	var player = v.sim.player
	var FLOOR_Y: float = K.FLOOR_Y
	var WORLD_W: float = K.WORLD_W
	var WORKS_Y: float = K.WORKS_Y
	var WORKS_X0: float = K.WORKS_X0
	var UNDER_Y: float = K.UNDER_Y
	var CAVE_MOUTH: float = K.CAVE_MOUTH

	var out: float = v.clamp((cam - 5150) / 330, 0, 1)
	var inside: float = v.clamp((player.x - (WORKS_X0 - 30)) / 220, 0, 1) if player.y < WORKS_Y + 110 else 0.0

	c.fill_style = PAL["void"]
	c.fill_rect(0, 0, W, H)

	if out > 0:
		c.save()
		c.global_alpha = out
		c.fill_style = PAL.sky
		c.fill_rect(0, 0, W, H)
		c.restore()
		# the painted look's sky and far forest (render/paint/atmosphere.gd) - not the prototype's
		if v.look == "painted":
			Atmosphere.draw_sky(v, out)

	# the painted look's far cave rock, behind the roof - not the prototype's
	if v.look == "painted":
		Atmosphere.draw_cave_back(v, 1 - out)

	# rolling green hills once you are outside
	if out > 0.02:
		c.save()
		c.global_alpha = out
		var r2 = v.seeded(777)
		var far: Array = []
		var x := -400.0
		while x < WORLD_W + 800:
			far.append({"x": x, "y": FLOOR_Y - 34 - r2.next() * 72})
			x += 380
		var g_line: float = FLOOR_Y - camY + 6
		c.fill_style = PAL.hillFar
		v.blob_path(far, 0.3, g_line, 0)
		c.fill()
		var near: Array = []
		x = -400.0
		while x < WORLD_W + 800:
			near.append({"x": x, "y": FLOOR_Y - 6 - r2.next() * 40})
			x += 300
		c.fill_style = PAL.hillNear
		v.blob_path(near, 0.5, g_line, 0)
		c.fill()
		c.restore()

	# the painted look's forest in the middle distance - not the prototype's
	if v.look == "painted":
		Atmosphere.draw_midground(v, out)

	# ── roof ──
	var roof_lift: float = out * 340
	if roof_lift < 330:
		c.save()
		c.global_alpha = 1 - out
		for L in sc.ceilBands:
			c.fill_style = L.col
			var line: Array = []
			for p in L.pts:
				var sx: float = p.x - cam * L.par
				if sx < -360 or sx > W + 360:
					continue
				line.append({"x": sx, "y": p.y - roof_lift - camY * L.par})
			c.begin_path()
			c.move_to(-200, -400)
			v.smooth_through(line)
			c.line_to(W + 300, -400)
			c.close_path()
			c.fill()
		# the painted look's: thin, lined, banded, each its own, kept (Scenery) - not the prototype's
		if v.look == "painted":
			c.restore()
			Scenery.draw_stalactites(v, roof_lift, 1 - out)
			c.save()
			c.global_alpha = 1 - out
		for si in sc.stals.size():
			if v.look == "painted":
				break
			var s: Dictionary = sc.stals[si]
			var sx: float = s.x - cam * s.par
			if sx < -120 or sx > W + 120:
				continue
			var ty: float = s.top - roof_lift - camY * s.par
			c.fill_style = s.col
			c.begin_path()
			c.move_to(sx, ty)
			c.line_to(sx + s.w, ty)
			c.quadratic_curve_to(sx + s.w * 0.80, ty + s.len * 0.52, sx + s.w * 0.5, ty + s.len)
			c.quadratic_curve_to(sx + s.w * 0.20, ty + s.len * 0.52, sx, ty)
			c.close_path()
			c.fill()
		c.restore()

	if inside > 0:
		draw_works_backdrop(v, inside)

	# ── the drop ──
	# Up on the high road there is nothing under you but a very long way
	# down, and an empty blue screen does not say that. So: the land, at a
	# parallax slow enough to read as distance, with Firstlight's windows
	# still lit on it.
	if camY < -620 and inside < 0.8:
		var par := 0.12
		var gl: float = FLOOR_Y - camY * par - 245
		c.save()
		c.global_alpha = (1 - inside) * v.clamp((-620 - camY) / 260, 0, 1)
		var r = v.seeded(8123)
		var far: Array = []
		var x := -400.0
		while x < WORLD_W + 800:
			far.append({"x": x, "y": gl - 20 - r.next() * 70})
			x += 420
		c.fill_style = "#5d7f93"
		v.blob_path(far, par, gl + 300, 0)
		c.fill()
		var near: Array = []
		x = -400.0
		while x < WORLD_W + 800:
			near.append({"x": x, "y": gl + 14 - r.next() * 36})
			x += 300
		c.fill_style = "#4a6a7d"
		v.blob_path(near, par + 0.06, gl + 300, 0)
		c.fill()
		# the town, a smudge of warm windows a thousand below
		c.global_alpha *= 0.9
		for hh in sc.houses:
			# parallaxed about the middle of the screen, so the town slides past
			# underneath you instead of sitting a mile off to one side
			var sx: float = W / 2 + (hh.x - (cam + W / 2)) * par
			if sx < -60 or sx > W + 60:
				continue
			var hy: float = gl + 104 - hh.h * 0.18
			c.fill_style = "#3d5567"
			c.fill_rect(sx, hy, hh.w * 0.5, hh.h * 0.24)
			c.fill_style = Color(255 / 255.0, 207 / 255.0, 122 / 255.0, 0.5 + 0.3 * sin(time * 1.2 + hh.ph))
			c.fill_rect(sx + hh.w * 0.16, hy + 3, 3, 3)
		c.restore()

	# ── mid-distance mossy mounds ──
	# cave-floor backdrop only — outside has its own hills
	if out < 0.35:
		c.save()
		c.global_alpha = 1 - out / 0.35
		c.fill_style = PAL.grassDk
		v.blob_path(sc.mounds, 0.78, FLOOR_Y - camY + 6, 0)
		c.fill()
		c.restore()

	# ── flat crystals in the rock ──
	if out < 0.55:
		for cr in sc.crystals:
			var sx: float = cr.x - cam * 0.5
			var cy: float = cr.y - camY * 0.5
			if sx < -30 or sx > W + 30:
				continue
			var pulse: float = 0.55 + 0.45 * sin(time * 1.6 + cr.ph)
			c.save()
			c.global_alpha = (1 - out / 0.55) * (0.5 + pulse * 0.5)
			c.fill_style = cr.col
			c.begin_path()
			c.move_to(sx, cy - cr.s * 1.5)
			c.line_to(sx + cr.s * 0.7, cy)
			c.line_to(sx, cy + cr.s * 1.5)
			c.line_to(sx - cr.s * 0.7, cy)
			c.close_path()
			c.fill()
			c.global_alpha = (1 - out / 0.55) * 0.5
			c.fill_style = "#ffffff"
			c.begin_path()
			c.move_to(sx, cy - cr.s * 1.5)
			c.line_to(sx + cr.s * 0.7, cy)
			c.line_to(sx, cy)
			c.close_path()
			c.fill()
			c.restore()

	# ── light through the roof ──
	if out < 0.8:
		for sh in sc.shafts:
			var sx: float = sh.x - cam * 0.8
			if sx < -300 or sx > W + 300:
				continue
			var top_y: float = 40 - camY * 0.8
			var bot_y: float = FLOOR_Y + 30 - camY
			c.save()
			c.global_alpha = (1 - out) * (0.055 + 0.02 * sin(time * 0.8 + sh.ph))
			c.fill_style = "#dff0ff"
			c.begin_path()
			c.move_to(sx, top_y)
			c.line_to(sx + sh.w, top_y)
			c.line_to(sx + sh.w + sh.spread, bot_y)
			c.line_to(sx - sh.spread, bot_y)
			c.close_path()
			c.fill()
			c.restore()

	# ── pods on the ceiling ──
	if out < 0.7:
		for pd in sc.pods:
			var sx: float = pd.x - cam * 0.6
			var py: float = pd.drop - camY * 0.6
			if sx < -30 or sx > W + 30:
				continue
			var bob: float = sin(time * 1.1 + pd.ph) * 4
			c.save()
			c.global_alpha = 1 - out / 0.7
			c.stroke_style = "rgba(120,96,66,.6)"
			c.line_width = 1.4
			c.begin_path()
			c.move_to(sx, py - 40)
			c.line_to(sx, py + bob)
			c.stroke()
			v.glow(sx, py + bob + pd.s, pd.s * 5, pd.col, 0.3 + 0.12 * sin(time * 2 + pd.ph))
			c.fill_style = pd.col
			c.begin_path()
			c.ellipse(sx, py + bob + pd.s, pd.s * 0.8, pd.s, 0, 0, 6.283)
			c.fill()
			c.restore()

	# drifting motes
	c.save()
	for m in sc.motes:
		var sx: float = m.x - cam * m.par
		if sx < -10 or sx > W + 10:
			continue
		# JavaScript's % keeps the dividend's sign, like fmod — hence the +540, %540 again
		var yy: float = fmod(fmod(m.y - time * m.sp - camY * m.par, 540.0) + 540, 540.0)
		c.global_alpha = 0.10 + 0.16 * absf(sin(time + m.ph))
		c.fill_style = "#ffffff" if out > 0.5 else "#8fd9c8"
		c.fill_rect(sx, yy, m.s, m.s)
	c.restore()

	# ── under the road it is not sky, it is rock ──
	# Painted over everything below the floor slab, so the Underside reads as
	# a different world rather than a hole cut in a sunny afternoon.
	var uy: float = FLOOR_Y + 40 - camY
	if uy < H:
		var top: float = maxf(0, uy)
		c.save()
		c.fill_style = "#0e1016"
		c.fill_rect(0, top, W, H - top)
		var r = v.seeded(4242)
		for i in 42:
			var wy: float = FLOOR_Y + 120 + i * 42 + r.next() * 26
			var sy: float = wy - camY
			if sy < top or sy > H:
				continue
			c.fill_style = "#141821" if i % 3 != 0 else "#11141c"
			c.fill_rect(0, sy, W, 8 + r.next() * 14)
		# the old water line, well above where the water is now
		var wl: float = 700 - camY
		if wl > top and wl < H:
			c.fill_style = "rgba(120,190,205,.10)"
			c.fill_rect(0, wl, W, 4)
			c.fill_style = "rgba(120,190,205,.05)"
			c.fill_rect(0, wl + 4, W, 22)
		# a little standing water at the very bottom of the gallery
		var gw: float = UNDER_Y - camY
		if gw < H and gw > top - 200:
			c.fill_style = "rgba(90,160,180,.07)"
			c.fill_rect(0, gw, W, maxf(0, H - gw))
		c.restore()

	# ── the shaft at the cave mouth ──
	var ex: float = CAVE_MOUTH - cam
	if ex > -420 and ex < W + 260:
		var top_y: float = -60 - camY * 0.8
		var bot_y: float = FLOOR_Y + 40 - camY
		c.save()
		c.fill_style = "rgba(214,238,255,.16)"
		c.begin_path()
		c.move_to(ex - 60, top_y)
		c.line_to(ex + 40, top_y)
		c.line_to(ex + 150, bot_y)
		c.line_to(ex - 190, bot_y)
		c.close_path()
		c.fill()
		c.fill_style = "rgba(196,230,250,.9)"
		c.begin_path()
		c.ellipse(ex - 10, top_y + 30, 74, 22, 0, 0, 6.283)
		c.fill()
		c.restore()


## flat art wants almost none of this — just enough to seat the HUD
static func draw_vignette(v) -> void:
	var c = v.c
	var W: float = v.W
	var H: float = v.H
	var g = c.create_radial_gradient(W / 2, H / 2, H * 0.52, W / 2, H / 2, H * 1.05)
	g.add_color_stop(0, "rgba(0,0,0,0)")
	g.add_color_stop(1, "rgba(0,0,0,.30)")
	c.fill_style = g
	c.fill_rect(0, 0, W, H)
