extends RefCounted
## The ground: every solid, the seam in the cliff, and the spikes.
## Line-for-line ports of the prototype's drawSolids, drawBreakables and
## drawHazards. World layer — these run inside translate(0, -camY), so they
## subtract cam from x and never camY.

const View := preload("res://render/view.gd")
const Works := preload("res://render/paint/works.gd")
const Atmosphere := preload("res://render/paint/atmosphere.gd")
const Scenery := preload("res://render/paint/scenery.gd")


static func draw_solids(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	var W := v.W
	var FLOOR_Y: float = v.K.FLOOR_Y
	for s in v.sim.all_solids():
		var sx: float = s.x - cam
		if sx > W + 80 or sx + s.w < -80:
			continue

		if s.gate:
			c.save()
			c.fill_style = "rgba(180,92,255,.18)"
			c.fill_rect(sx, s.y, s.w, s.h)
			c.fill_style = "#b45cff"
			c.global_alpha = 0.55 + 0.35 * sin(time * 5)
			c.fill_rect(sx, s.y, 2, s.h)
			c.fill_rect(sx + s.w - 2, s.y, 2, s.h)
			var gy: float = s.y
			while gy < s.y + s.h:
				c.global_alpha = 0.25 + 0.3 * sin(time * 6 + gy * 0.1)
				c.fill_rect(sx + 2, gy, s.w - 4, 3)
				gy += 22
			c.restore()
			continue

		if s.breakable:
			continue      # drawn by draw_breakables, over the recess
		if s.works:
			v.kept(solid_key(s), func(): Works.draw_works_solid(v, s, s.x - v.cam))
			continue
		if s.doorPanel:
			continue      # doors paint themselves in draw_works

		# A ledge that's crumbling shudders and fades, so it's drawn fresh every
		# frame. All the rest of the ground never changes: it's drawn once and
		# kept (View.kept), and only moved with the camera after that.
		if s.oneway and s.rock and s.crumble:
			_draw_solid(v, s, sx)
			continue
		var key := solid_key(s)
		if v.look == "painted" and not s.grate:
			# the painted look: drawn through a clip that rounds its open corners,
			# then rendered further - depth, stones, flowers or moss (Scenery,
			# Atmosphere) - not the prototype's
			v.kept(key, func(): _rounded(v, s, func(): _draw_solid(v, s, s.x - v.cam)))
			v.kept("detail " + key, func(): _rounded(v, s, func(): Atmosphere.solid_detail(v, s)))
		else:
			v.kept(key, func(): _draw_solid(v, s, s.x - v.cam))

		# ground furniture: only on the floor slab, and only where it actually sits.
		# The caps sway, so they're drawn live, between the stalagmites and the
		# pools as they always were - their glow reaches down over the pools'
		# rims. Whether the stalagmites show depends on the camera, so that
		# stays out here too.
		if not s.oneway and not s.rock and not s.nograss and s.y == FLOOR_Y and s.w > 1000:
			var in_cave := View.clamp((cam - 5150) / 330, 0, 1) < 0.5
			if in_cave:
				v.kept("stalagmites " + key, func(): _stalagmites(v, s))
			for cp in v.sc.caps:
				var cx2: float = cp.x - cam
				if cx2 < -30 or cx2 > W + 30:
					continue
				if cp.x < s.x + 8 or cp.x > s.x + s.w - 8:
					continue
				var sway := sin(time * 0.9 + cp.ph) * 1.6
				c.stroke_style = "#e8f6e0"
				c.line_width = 2.6
				c.line_cap = "round"
				c.begin_path()
				c.move_to(cx2, s.y + 4)
				c.line_to(cx2 + sway, s.y - cp.h)
				c.stroke()
				v.glow(cx2 + sway, s.y - cp.h, cp.r * 4.5, cp.col, 0.3 + 0.12 * sin(time * 2 + cp.ph))
				c.fill_style = cp.col
				c.begin_path()
				c.ellipse(cx2 + sway, s.y - cp.h, cp.r, cp.r * 0.8, 0, PI, 0)
				c.close_path()
				c.fill()
				c.fill_style = "rgba(255,255,255,.45)"
				c.begin_path()
				c.ellipse(cx2 + sway - cp.r * 0.3, s.y - cp.h - cp.r * 0.18, cp.r * 0.34, cp.r * 0.24, 0, 0, 6.283)
				c.fill()
			v.kept("pools " + key, func(): _pools(v, s))


## draw `fn` through the painted look's rounded clip for this piece of ground
static func _rounded(v: View, s: Dictionary, fn: Callable) -> void:
	var c = v.c
	var pts: PackedVector2Array = Scenery.ground_clip(v, s)
	c.save()
	c.begin_path()
	c.move_to(pts[0].x, pts[0].y)
	for i in range(1, pts.size()):
		c.line_to(pts[i].x, pts[i].y)
	c.close_path()
	c.clip()
	fn.call()
	c.restore()


## what a piece of ground's look depends on: the same key, the same picture
static func solid_key(s: Dictionary) -> String:
	return str([s.x, s.y, s.w, s.h, s.oneway, s.grate, s.rock, s.nograss, s.works])


## one piece of ground, drawn where `sx` puts it - the prototype's drawSolids,
## from the gratings down
static func _draw_solid(v: View, s: Dictionary, sx: float) -> void:
	var c = v.c
	var cam := v.cam
	var PAL := v.PAL
	if s.oneway:
		# a grating over a hole in the road: the dark of the shaft under it,
		# the broken lip of the road either side, and iron across the gap
		if s.grate:
			c.fill_style = "#080a0e"
			c.fill_rect(sx, s.y, s.w, 210)
			c.fill_style = PAL.soilDk
			c.fill_rect(sx - 8, s.y, 10, 30)
			c.fill_rect(sx + s.w - 2, s.y, 10, 30)
			c.fill_style = "#3b414d"
			var gx: float = sx + 4
			while gx < sx + s.w - 5:
				c.fill_rect(gx, s.y, 6, 11)
				gx += 14
			c.fill_style = "#5d6675"
			c.fill_rect(sx, s.y, s.w, 3)
			c.fill_style = "#7d8899"
			c.fill_rect(sx, s.y, s.w, 1)
			return
		if s.rock:
			c.save()
			var ox := 0.0
			var oy := 0.0
			if s.crumble:
				# it shudders harder the longer you stand on it
				var t: float = s.t / 0.55
				if t > 0:
					ox = v.rnd(-1, 1) * t * 2.6
					oy = v.rnd(-1, 1) * t * 2.2
				if s.reform > 0:
					c.global_alpha = 1 - s.reform / 0.45
				c.translate(ox, oy)
			c.fill_style = PAL.stoneDk
			c.fill_rect(sx, s.y + 4, s.w, s.h - 4)
			c.fill_style = PAL.stone
			c.fill_rect(sx, s.y, s.w, 6)
			c.fill_style = PAL.stoneLt
			c.fill_rect(sx, s.y, s.w, 2)
			# a chipped lip, so a rung reads as broken rock and not a shelf
			c.fill_style = PAL.stoneDk
			var rr := v.seeded(int(floorf(s.x)) + 71)
			for i in 4:
				var a := rr.next()
				var b := rr.next()
				c.fill_rect(sx + a * (s.w - 9), s.y + s.h - 3, 6 + b * 7, 5)
			if s.crumble:
				# split all the way through in four places — the tell that this one
				# is already broken and is only sitting there out of habit
				var cr := v.seeded(int(floorf(s.x)) + 191)
				c.stroke_style = "#1b1b22"
				c.line_width = 1.5
				c.line_cap = "round"
				for i in range(1, 5):
					var fx: float = sx + s.w * i / 5.0 + (cr.next() - 0.5) * 8
					c.begin_path()
					c.move_to(fx, s.y)
					c.line_to(fx + (cr.next() - 0.5) * 5, s.y + 7)
					c.line_to(fx + (cr.next() - 0.5) * 5, s.y + s.h)
					c.stroke()
					# a nick out of the top edge at each split
					c.fill_style = PAL.stoneDk
					c.fill_rect(fx - 1.5, s.y, 3, 3)
				var t2: float = s.t / 0.55
				if t2 > 0.1:
					c.global_alpha = (c.global_alpha if c.global_alpha != 0 else 1.0) * (0.25 + 0.55 * t2)
					c.fill_style = "#ffb36b"
					c.fill_rect(sx, s.y, s.w, 2)
			c.restore()
			return
		c.fill_style = PAL.soil
		c.fill_rect(sx, s.y + 5, s.w, s.h - 5)
		c.fill_style = PAL.grass
		c.fill_rect(sx, s.y, s.w, 6)
		c.fill_style = PAL.grassTop
		c.fill_rect(sx, s.y, s.w, 2)
		v.tufts(s.x, s.x + s.w, s.y, int(floorf(s.x)) + 5)
		return

	if s.rock:      # bare stone — no sward, no tufts
		c.fill_style = PAL.stoneDk
		c.fill_rect(sx, s.y, s.w, s.h)
		c.save()
		c.begin_path()
		c.rect(sx, s.y, s.w, s.h)
		c.clip()
		c.fill_style = PAL.stone
		v.wavy_band(s.x, s.x + s.w, s.y, s.y + 22, int(floorf(s.x)) + 13, 12)
		c.fill_style = PAL.stoneLt
		var r2 := v.seeded(int(floorf(s.x)) + 5)
		var ry: float = s.y + 40
		while ry < s.y + s.h:
			var a := r2.next()
			var b := r2.next()
			var d := r2.next()
			var e := r2.next()
			c.fill_rect(sx + a * maxf(1, s.w - 40), ry + b * 20, 22 + d * 30, 8 + e * 10)
			ry += 74
		c.restore()
		return

	# soil body, in two bands with a rolling boundary
	c.fill_style = PAL.soil
	c.fill_rect(sx, s.y, s.w, s.h)
	if s.h > 70:
		c.save()
		c.begin_path()
		c.rect(sx, s.y, s.w, s.h)
		c.clip()
		c.fill_style = PAL.soilDk
		v.wavy_band(s.x, s.x + s.w, s.y + s.h, s.y + minf(74, s.h * 0.5), int(floorf(s.x)) + 29, 30)
		c.restore()

	# the sward on top — thick, with an undulating underside
	if s.nograss:     # a block that is the middle of a cliff, not its top
		if s.h > 120:
			var r0 := v.seeded(int(floorf(s.x)) + 3)
			c.save()
			c.begin_path()
			c.rect(sx, s.y, s.w, s.h)
			c.clip()
			c.fill_style = PAL.soilDk
			var ny: float = s.y + 40
			while ny < s.y + s.h:
				var bw := 60 + r0.next() * 200
				var bx: float = sx + r0.next() * maxf(1, s.w - bw)
				c.fill_rect(bx, ny + r0.next() * 18, bw, 12 + r0.next() * 14)
				ny += 62
			c.restore()
		return
	var cap_h := 26.0 if s.h > 100 else 14.0
	c.save()
	c.begin_path()
	c.rect(sx, s.y, s.w, s.h)
	c.clip()
	c.fill_style = PAL.grass
	v.wavy_band(s.x, s.x + s.w, s.y, s.y + cap_h, int(floorf(s.x)) + 17, 18 if cap_h > 20 else 6)
	c.fill_style = PAL.grassTop
	c.fill_rect(sx, s.y, s.w, 6)
	c.restore()
	# fringe rising a little above the line, clipped to this block
	var fr := v.band_pts(s.x, s.x + s.w, s.y - 7, int(floorf(s.x)) + 43, 9)
	c.save()
	c.begin_path()
	c.rect(sx, s.y - 26, s.w, 30)
	c.clip()
	c.fill_style = PAL.grassTop
	c.begin_path()
	var fwin := v.window(fr)      # only the stretch near the screen — see View.wavy_band
	c.move_to((s.x if fwin.x == 0 else fr[fwin.x].x) - cam, s.y + 4)
	var fw: Array = []
	for qi in range(fwin.x, fwin.y + 1):
		fw.append({"x": fr[qi].x - cam, "y": fr[qi].y})
	v.smooth_through(fw)
	c.line_to((s.x + s.w if fwin.y == fr.size() - 1 else fr[fwin.y].x) - cam, s.y + 4)
	c.close_path()
	c.fill()
	c.restore()
	v.tufts(s.x, s.x + s.w, s.y - 4, int(floorf(s.x)) + 11)

	# a couple of darker strata down a tall face
	if s.h > 120:
		var r := v.seeded(int(floorf(s.x)) + 3)
		c.save()
		c.begin_path()
		c.rect(sx, s.y, s.w, s.h)
		c.clip()
		c.fill_style = PAL.soilDk
		var ty: float = s.y + 70
		while ty < s.y + s.h:
			var bw := 60 + r.next() * 200
			var bx: float = sx + r.next() * maxf(1, s.w - bw)
			c.fill_rect(bx, ty + r.next() * 18, bw, 12 + r.next() * 14)
			ty += 62
		c.restore()


static func _stalagmites(v: View, s: Dictionary) -> void:
	var c = v.c
	var cam := v.cam
	var W := v.W
	var PAL := v.PAL
	var TOWN_X0: float = v.K.TOWN_X0
	var TOWN_X1: float = v.K.TOWN_X1
	for g in v.sc.stalags:
		var gx: float = g.x - cam
		if gx < -40 or gx > W + 40:
			continue
		if g.x < s.x + 8 or g.x + g.w > s.x + s.w - 8:
			continue
		if g.x > TOWN_X0 - 60 and g.x < TOWN_X1 + 60:
			continue
		c.fill_style = PAL.stalDark if g.dark else PAL.stalMid
		c.begin_path()
		c.move_to(gx, s.y + 2)
		c.quadratic_curve_to(gx + g.w * 0.20, s.y - g.len * 0.52, gx + g.w * 0.5, s.y - g.len)
		c.quadratic_curve_to(gx + g.w * 0.80, s.y - g.len * 0.52, gx + g.w, s.y + 2)
		c.close_path()
		c.fill()


static func _pools(v: View, s: Dictionary) -> void:
	var c = v.c
	var cam := v.cam
	var W := v.W
	var PAL := v.PAL
	var TOWN_X0: float = v.K.TOWN_X0
	var TOWN_X1: float = v.K.TOWN_X1
	for p in v.sc.pools:
		var px: float = p.x - cam
		if px < -p.w - 40 or px > W + 40:
			continue
		if p.x < s.x + 40 or p.x + p.w > s.x + s.w - 40:
			continue
		if p.x + p.w > TOWN_X0 - 60 and p.x < TOWN_X1 + 60:
			continue
		c.fill_style = PAL.grassDk
		c.begin_path()
		c.ellipse(px + p.w / 2, s.y + 12, p.w / 2 + 7, 15, 0, 0, 6.283)
		c.fill()
		c.fill_style = PAL.water
		c.begin_path()
		c.ellipse(px + p.w / 2, s.y + 12, p.w / 2, 10, 0, 0, 6.283)
		c.fill()

## The recess behind a breakable, and the slab still filling it. Drawn after
## the solids so the slab sits inside its own hole.
## ── the seam ───────────────────────────────────────────────────────────────
## A hole at the foot of the cliff, filled flush with packed earth so the
## face stays flat. It is a shade lighter than the cliff, it is cracked right
## through, and there is LIGHT on the other side of it — you can see it
## squeezing along the cracks and spilling out into the open air. Nobody
## mentions it; the shape has to do all the work, quietly.
static func draw_breakables(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	var W := v.W
	for b in v.sim.breakables:
		var sx: float = b.x - cam
		if sx > W + 120 or sx + b.w < -120:
			continue

		if b.broken:
			# the hole it was filling, and what is left of it on the floor
			c.save()
			c.fill_style = "#100b07"
			c.fill_rect(sx, b.y + 2, b.w, b.h - 2)
			c.begin_path()
			c.rect(sx, b.y, b.w, b.h)
			c.clip()
			c.fill_style = "#241a12"
			for i in 7:
				var q := v.seeded(400 + i).next()
				var px: float = sx + (-2 + i * 11 if i < 4 else b.w - 16 - (i - 4) * 11)
				c.begin_path()
				c.move_to(px, b.y + b.h)
				c.line_to(px + 4, b.y + b.h - 10 - q * 10)
				c.line_to(px + 13 + q * 6, b.y + b.h - 4 - q * 6)
				c.line_to(px + 16, b.y + b.h)
				c.close_path()
				c.fill()
			c.restore()
			continue

		var glow := 0.74 + 0.12 * sin(time * 0.9)     # barely breathing

		# the fill — flush with the face, flat, a shade lighter than the cliff
		c.save()
		v.plug_path(sx, b)
		c.fill_style = "#96703f"
		c.fill()
		c.clip()

		# a darker skirt along the bottom, where it has been trodden on
		c.fill_style = "#7a5a31"
		c.begin_path()
		c.move_to(sx - 4, b.y + b.h - 16)
		v.smooth_through([{"x": sx + 6, "y": b.y + b.h - 21}, {"x": sx + b.w * 0.45, "y": b.y + b.h - 13},
			{"x": sx + b.w + 4, "y": b.y + b.h - 19}])
		c.line_to(sx + b.w + 6, b.y + b.h + 6)
		c.line_to(sx - 6, b.y + b.h + 6)
		c.close_path()
		c.fill()

		# ── cracked right through, with light in the cracks ──
		var cs := v.seeded(2207)
		c.line_cap = "round"
		for i in 4:
			var x0: float = sx + 2 + (i + cs.next() * 0.6) * (b.w / 4.2)
			var end := _crack(v, cs, glow, x0, b.y + 1 + cs.next() * 8, 5 + int(cs.next() * 3), 22)
			var y1: float = end.y - 14 - cs.next() * 10
			_crack(v, cs, glow, end.x, y1, 2 + int(cs.next() * 2), 24)
		for i in 7:
			var cx: float = sx + 3 + cs.next() * (b.w - 6)
			var cy: float = b.y + 14 + cs.next() * (b.h - 30)
			_crack(v, cs, glow, cx, cy, 2, 26)

		# gaps in the packing, where more of it gets through
		for i in 10:
			var px: float = sx + 4 + cs.next() * (b.w - 8)
			var py: float = b.y + 8 + cs.next() * (b.h - 16)
			var ln := 12 + cs.next() * 20
			var wd := 2.5 + cs.next() * 2
			var an := (cs.next() - 0.5) * 1.9
			v.beam(px, py, ln, wd, an, "#efe6cf", 0.55 * glow)
		c.restore()

		# and out into the open air on this side — soft, and easy to miss
		var os := v.seeded(8123)
		for i in 7:
			var py: float = b.y + 8 + os.next() * (b.h - 18)
			var ln := 26 + os.next() * 30
			var wd := 3 + os.next() * 2.2
			var an := (os.next() - 0.5) * 0.55
			# the inner tip starts at the face, so it reads as coming THROUGH
			v.beam(sx - ln * 0.5 + 7, py, ln, wd, an, "#e9efec", 0.42 * glow)

		# the line where the packing meets the rock
		c.save()
		c.global_alpha = 0.45
		c.stroke_style = "#3a2818"
		c.line_width = 2.2
		v.plug_path(sx, b)
		c.stroke()
		c.restore()


## one crack: a jagged line down through the packing, and the light in it.
## (The prototype's `crack` closure; the order it pulls numbers from `cs`
## is kept exactly — px before py, every step — so the cracks land where
## they did.)
static func _crack(v: View, cs, glow: float, x0: float, y0: float, steps: int, spread: float) -> Dictionary:
	var c = v.c
	var pts: Array = [[x0, y0]]
	var px := x0
	var py := y0
	for k in steps:
		px += (cs.next() - 0.45) * spread
		py += 7 + cs.next() * 13
		pts.append([px, py])
	for pass_ in [[3.4, "#3d2a17", 1.0], [1.2, "#efe6cf", 0.5 * glow]]:   # the split itself, then what is coming through it
		c.global_alpha = pass_[2]
		c.stroke_style = pass_[1]
		c.line_width = pass_[0]
		c.begin_path()
		c.move_to(pts[0][0], pts[0][1])
		for k in range(1, pts.size()):
			c.line_to(pts[k][0], pts[k][1])
		c.stroke()
	c.global_alpha = 1.0
	return {"x": px, "y": py}


## Broken lattice, pointing up. Chipped teal-white, the colour of something
## that used to be a structure.
static func draw_hazards(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var W := v.W
	for hz in v.sim.hazards:
		var sx: float = hz.x - cam
		if sx > W + 60 or sx + hz.w < -60 or v.sim.erased(hz):
			continue
		var n := maxi(2, int(floorf(hz.w / 17.0 + 0.5)))
		var step: float = hz.w / n
		c.fill_style = "#4d6470"
		c.fill_rect(sx, hz.y + hz.h - 5, hz.w, 5)
		for i in n:
			var x0: float = sx + i * step
			c.fill_style = "#b9d6df"
			c.begin_path()
			c.move_to(x0 + 1, hz.y + hz.h)
			c.quadratic_curve_to(x0 + step * 0.34, hz.y + hz.h * 0.42, x0 + step * 0.5, hz.y)
			c.quadratic_curve_to(x0 + step * 0.66, hz.y + hz.h * 0.42, x0 + step - 1, hz.y + hz.h)
			c.close_path()
			c.fill()
			c.fill_style = "#7d99a4"
			c.begin_path()
			c.move_to(x0 + step * 0.5, hz.y)
			c.quadratic_curve_to(x0 + step * 0.66, hz.y + hz.h * 0.42, x0 + step - 1, hz.y + hz.h)
			c.line_to(x0 + step * 0.5, hz.y + hz.h)
			c.close_path()
			c.fill()
