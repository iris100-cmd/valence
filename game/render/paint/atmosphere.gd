extends RefCounted
## The painted look's air (render/look.gd), in three parts:
##
##   draw_sky - outside, behind the hills: a sky that deepens upward from
##     warm light at the horizon, and two far tree lines, paler with distance
##     (the board's forests, said in flat shapes)
##   draw_grade - over the places, under the people: one colour multiplied
##     over the view, cave-cool and darkest at the floor, warm in the open,
##     green in the Ionworks, crossfading between them (by the same measures
##     the background fades its own layers by); then the lights put back,
##     added so they glow through it - the caps, the crystals in the rock.
##     The cast, the enemies and the fighting are drawn after it, ungraded,
##     so they stand out the way a painter keeps a figure in the light.
##   draw_air - over everything but the map and the vignette: fog on the
##     cave floor, spores drifting up in the dark, and outside, slanting
##     light with dust turning in it
##
## Nothing here touches the simulation. Spores, shafts and trees are placed by
## seeded(), so they're the same every time you pass.

const View := preload("res://render/view.gd")
const Look := preload("res://render/look.gd")


## how much of the view is cave, open air, and Ionworks, and how near
## Firstlight it is: [cave, open, works, town]
static func _where(v: View) -> Array:
	var K: Dictionary = v.K
	var player = v.sim.player
	var out: float = View.clamp((v.cam - 5150) / 330, 0, 1)
	var inside: float = View.clamp((player.x - (K.WORKS_X0 - 30)) / 220, 0, 1) if player.y < K.WORKS_Y + 110 else 0.0
	# under the road (the Underside, the Sump) is cave again, wherever it is
	var under: float = View.clamp((v.cam_y - 250) / 250, 0, 1)
	var works: float = inside * (1 - under)
	var open: float = out * (1 - under) * (1 - inside)
	# Firstlight: the town's stretch of the shelf, fading over 500px either side
	var mid: float = v.cam + v.W / 2
	var off: float = maxf(K.TOWN_X0 - mid, mid - K.TOWN_X1)
	var level: float = View.clamp(1 - absf(v.cam_y + 100) / 300, 0, 1)
	var town: float = open * View.clamp(1 - off / 500, 0, 1) * level
	return [maxf(0, 1 - open - works), open, works, town]


static func draw_sky(v: View, out: float) -> void:
	var c = v.c
	var W := v.W
	var H := v.H
	var camY := v.cam_y
	var FLOOR_Y: float = v.K.FLOOR_Y
	var horizon: float = FLOOR_Y - camY * 0.3 - 40
	c.save()
	c.global_alpha = out
	var g := c.create_linear_gradient(0, horizon - 520, 0, horizon + 40)
	g.add_color_stop(0, "#6fa9a6")
	g.add_color_stop(0.55, "#bcdcc4")
	g.add_color_stop(1, "#fff1cf")
	c.fill_style = g
	c.fill_rect(0, 0, W, H)
	_clouds(v)
	c.restore()
	# the far forest, two lines of crowns - kept, sliding at their parallax
	v.kept_parallax("trees far", 0.12, func(): _trees(v, 0.12, FLOOR_Y - 70, 26, 60, "#a9cfae", 9101), out)
	v.kept_parallax("trees near", 0.2, func(): _trees(v, 0.2, FLOOR_Y - 40, 34, 90, "#86b993", 9203), out)


static var _tree_lines := {}


## a line of rounded crowns across the world at parallax `par`, its base at
## `base0` above the camera's height at parallax (scenery that starts
## nowhere and ends nowhere)
static func _trees(v: View, par: float, base0: float, step: float, tall: float, col: String, seed: int) -> void:
	var c = v.c
	var base: float = base0 - v.cam_y * par
	if not _tree_lines.has(seed):
		var r := v.seeded(seed)
		var pts: Array = []
		var x := -600.0
		var world: float = v.K.WORLD_W
		while x < world + 1200:
			pts.append({"x": x, "y": -tall * (0.45 + r.next() * 0.55)})
			x += step * (0.7 + r.next() * 0.6)
		_tree_lines[seed] = pts
	var pts: Array = _tree_lines[seed]
	var line: Array = []
	for p in pts:
		var sx: float = p.x - v.cam * par
		if sx < -200 or sx > v.W + 200:
			continue
		line.append({"x": sx, "y": base + p.y})
	if line.size() < 2:
		return
	c.fill_style = col
	c.begin_path()
	c.move_to(line[0].x, base + 400)
	v.smooth_through(line)
	c.line_to(line[line.size() - 1].x, base + 400)
	c.close_path()
	c.fill()


static func draw_grade(v: View) -> void:
	var c = v.c
	var W := v.W
	var H := v.H
	var w := _where(v)
	var cave: float = w[0]
	c.save()
	c.set_transform_identity()
	c.global_composite_operation = "multiply"
	var top := Color(Look.GRADE_CAVE).lerp(Color(Look.GRADE_OUT), w[1]).lerp(Color(Look.GRADE_WORKS), w[2])
	top = top.lerp(Color(Look.GRADE_TOWN), w[3])
	# the cave floor lies in shadow; only what glows lights it
	var floor_col := top.lerp(Color(Look.GRADE_CAVE_FLOOR), cave)
	var fy: float = v.K.FLOOR_Y - v.cam_y
	var g := c.create_linear_gradient(0, fy - 260, 0, fy + 10)
	g.add_color_stop(0, top)
	g.add_color_stop(1, floor_col)
	c.fill_style = g
	c.fill_rect(0, 0, W, H)
	c.global_composite_operation = "lighter"
	if cave > 0.02:
		_caps(v, cave)
		_crystals(v, cave)
	c.restore()


static func draw_air(v: View) -> void:
	var c = v.c
	var W := v.W
	var H := v.H
	var w := _where(v)
	var cave: float = w[0]
	var open: float = w[1]
	# fog on the cave floor
	if cave > 0.02:
		var fy: float = v.K.FLOOR_Y - v.cam_y
		if fy > -60 and fy < H + 140:
			var fog := c.create_linear_gradient(0, fy - 130, 0, fy + 30)
			fog.add_color_stop(0, "rgba(70,190,205,0)")
			fog.add_color_stop(1, Color(70 / 255.0, 190 / 255.0, 205 / 255.0, 0.18 * cave))
			c.fill_style = fog
			c.fill_rect(0, fy - 130, W, 160)
	if w[3] > 0.02:
		_leaves(v, w[3])
	c.save()
	c.global_composite_operation = "lighter"
	if cave > 0.02:
		_mouth(v, cave)
		_spores(v, cave, "#6ff6ff", 0.9, 900, 2)
	if open > 0.02:
		_shafts(v, open)
		_spores(v, open, "#ffe9a8", 0.95, 700, 7)
	c.restore()


## Daylight at the cave's mouth, pouring in along the floor from the way out
## - the board's cave with the light coming through its arch. Brightest from
## just inside, gone once you're out in it.
static func _mouth(v: View, k: float) -> void:
	var c = v.c
	var mx: float = v.K.CAVE_MOUTH - v.cam
	var fy: float = v.K.FLOOR_Y - v.cam_y
	if mx < -200 or mx > v.W + 900 or fy < -200 or fy > v.H + 300:
		return
	var a := 0.9 * k
	# where it comes in
	v.glow(mx, fy - 120, 260, "#fff1c8", 0.38 * a)
	# the beam, leaning in and down to the floor
	# (its near end fades in under the glow, so there's no edge where it starts)
	var g := c.create_linear_gradient(mx + 20, fy - 150, mx - 760, fy)
	g.add_color_stop(0, Color(1.0, 0.95, 0.78, 0.0))
	g.add_color_stop(0.12, Color(1.0, 0.95, 0.78, 0.24 * a))
	g.add_color_stop(0.6, Color(1.0, 0.93, 0.72, 0.09 * a))
	g.add_color_stop(1, Color(1.0, 0.93, 0.72, 0.0))
	c.fill_style = g
	c.begin_path()
	c.move_to(mx + 60, fy - 280)
	c.line_to(mx - 10, fy - 10)
	c.line_to(mx - 760, fy + 6)
	c.line_to(mx - 520, fy - 70)
	c.close_path()
	c.fill()
	# and the floor it lights
	c.save()
	c.global_alpha = 0.5 * a
	var pool := c.create_radial_gradient(mx - 260, fy + 2, 0, mx - 260, fy + 2, 320)
	pool.add_color_stop(0, "rgba(255,236,190,0.55)")
	pool.add_color_stop(1, "rgba(255,236,190,0)")
	c.fill_style = pool
	c.begin_path()
	c.ellipse(mx - 260, fy + 2, 320, 26, 0, 0, TAU)
	c.fill()
	c.restore()


## Firstlight's leaves, coming down
static func _leaves(v: View, k: float) -> void:
	var c = v.c
	var t := v.time
	var spacing := 420.0
	var first := int(floorf((v.cam - 60) / spacing))
	for cell in range(first, first + int(ceilf((v.W + 120) / spacing)) + 1):
		var r := v.seeded(6029 + cell * 37)
		for i in 7:
			var wx: float = cell * spacing + r.next() * spacing
			var fall: float = 22 + r.next() * 26
			var y0: float = r.next() * (v.H + 40)
			var ph: float = r.next() * TAU
			var col: String = Look.AUTUMN[int(r.next() * 3)]
			var sx: float = wx - v.cam + sin(t * 1.3 + ph) * 14
			var sy: float = fposmod(y0 + t * fall, v.H + 40) - 20
			c.fill_style = Color(Color(col), 0.85 * k)
			v.blob(sx, sy, 3.2, 1.6, t * 2.0 + ph)


## Firstlight's trees, behind the huts: dark trunks and round crowns in three
## autumn tones, the sunlit side up and to the right. They never move, so
## they're drawn once and kept (View.kept) - see draw_town_trees.
static func _town_trees(v: View) -> void:
	var c = v.c
	var K: Dictionary = v.K
	var base: float = K.TOWN_Y
	var r := v.seeded(7341)
	var x: float = K.TOWN_X0 - 320
	while x < K.TOWN_X1 + 320:
		var h: float = 70 + r.next() * 60
		var crown: float = 26 + r.next() * 14
		var sx: float = x - v.cam
		var top: float = base - h
		c.fill_style = "#4e3020"
		c.begin_path()
		c.move_to(sx - 5, base + 2)
		c.line_to(sx - 3, top + crown * 0.4)
		c.line_to(sx + 3, top + crown * 0.4)
		c.line_to(sx + 6, base + 2)
		c.close_path()
		c.fill()
		for tone in 3:
			c.fill_style = Look.AUTUMN[tone]
			var rr := v.seeded(int(x) + tone * 11)
			for i in 5 - tone:
				var ox: float = (rr.next() - 0.5) * crown * 1.3 + tone * crown * 0.18
				var oy: float = (rr.next() - 0.5) * crown * 0.8 - tone * crown * 0.22
				var rad: float = crown * (0.55 + rr.next() * 0.3) * (1.0 - tone * 0.18)
				c.begin_path()
				c.arc(sx + ox, top + oy, rad, 0, TAU)
				c.fill()
		x += 90 + r.next() * 70


## behind the huts, in the world's own layer (so inside translate(0, -camY))
static func draw_town_trees(v: View) -> void:
	var K: Dictionary = v.K
	if v.cam > K.TOWN_X1 + 600 or v.cam + v.W < K.TOWN_X0 - 600:
		return
	v.kept("firstlight trees", func(): _town_trees(v))


## each cap on the cave floor lights the ground round it
static func _caps(v: View, k: float) -> void:
	var cam := v.cam
	var camY := v.cam_y
	var FLOOR_Y: float = v.K.FLOOR_Y
	if FLOOR_Y - camY < -120 or FLOOR_Y - camY > v.H + 120:
		return
	for cp in v.sc.caps:
		var sx: float = cp.x - cam
		if sx < -80 or sx > v.W + 80:
			continue
		var sway := sin(v.time * 0.9 + cp.ph) * 1.6
		var pulse := 0.75 + 0.25 * sin(v.time * 2 + cp.ph)
		v.glow(sx + sway, FLOOR_Y - cp.h - camY, cp.r * 7, cp.col, 0.22 * k * pulse)
		v.glow(sx, FLOOR_Y - camY, cp.r * 5, cp.col, 0.12 * k)


## the crystals in the back rock (drawn by the background at half parallax)
static func _crystals(v: View, k: float) -> void:
	for cr in v.sc.crystals:
		var sx: float = cr.x - v.cam * 0.5
		var cy: float = cr.y - v.cam_y * 0.5
		if sx < -60 or sx > v.W + 60:
			continue
		var pulse: float = 0.55 + 0.45 * sin(v.time * 1.6 + cr.ph)
		v.glow(sx, cy, cr.s * 5, cr.col, 0.2 * k * pulse)


## motes drifting up through the view, each a soft dot with a bright middle;
## `par` is how far off they are, `spacing` how thinly they're spread
static func _spores(v: View, k: float, col: String, par: float, spacing: float, seed: int) -> void:
	var c = v.c
	var W := v.W
	var H := v.H
	var t := v.time
	var span := v.cam * par
	var first := int(floorf((span - 40) / spacing))
	var base := Color(col)
	for cell in range(first, first + int(ceilf((W + 80) / spacing)) + 1):
		var r := v.seeded(seed * 7919 + cell * 131)
		for i in 14:
			var wx: float = cell * spacing + r.next() * spacing
			var rise: float = 10 + r.next() * 16
			var y0: float = r.next() * (H + 60)
			var ph: float = r.next() * TAU
			var sz: float = 0.8 + r.next() * 1.4
			var sx: float = wx - span + sin(t * 0.7 + ph) * 6
			var sy: float = fposmod(y0 - t * rise, H + 60) - 30
			var tw := 0.55 + 0.45 * sin(t * 2.3 + ph)
			c.fill_style = Color(base, 0.10 * k * tw)
			v.blob(sx, sy, sz * 3.2, sz * 3.2)
			c.fill_style = Color(base, 0.55 * k * tw)
			v.blob(sx, sy, sz * 0.8, sz * 0.8)


## sunlight through the canopy: long pale wedges leaning one way, slow to move
static func _shafts(v: View, k: float) -> void:
	var c = v.c
	var W := v.W
	var H := v.H
	var span := v.cam * 0.6
	var spacing := 520.0
	var first := int(floorf((span - 400) / spacing))
	for cell in range(first, first + int(ceilf((W + 800) / spacing)) + 1):
		var r := v.seeded(4451 + cell * 17)
		if r.next() < 0.35:
			continue
		var x: float = cell * spacing + r.next() * spacing - span
		var wide: float = 40 + r.next() * 90
		var a: float = (0.10 + r.next() * 0.08) * (0.85 + 0.15 * sin(v.time * 0.3 + cell))
		var lean := 0.38 * H
		var g := c.create_linear_gradient(0, -20, 0, H)
		g.add_color_stop(0, Color(1.0, 0.93, 0.7, a * k))
		g.add_color_stop(0.75, Color(1.0, 0.93, 0.7, a * k * 0.35))
		g.add_color_stop(1, Color(1.0, 0.93, 0.7, 0.0))
		c.fill_style = g
		c.begin_path()
		c.move_to(x, -20)
		c.line_to(x + wide, -20)
		c.line_to(x + wide * 1.6 + lean, H)
		c.line_to(x + lean, H)
		c.close_path()
		c.fill()


# ── more rendered: depth in the ground, the cave's far rock, clouds ──────

## A piece of ground, rendered: shade deepening into the earth below its
## top, stones in the soil, and along the grass - flowers in the open, moss
## that glows in the cave. Static, so kept (Ground.draw_solids keeps it
## right after the piece it belongs to). Drawn as the rest of a kept
## drawing is: from cam, which View.kept sets.
static func solid_detail(v: View, s: Dictionary) -> void:
	var c = v.c
	var K: Dictionary = v.K
	var sx: float = s.x - v.cam
	var deep := minf(s.h, 240.0)
	# the earth darkening with depth
	var g := c.create_linear_gradient(0, s.y + 16, 0, s.y + deep)
	g.add_color_stop(0, "rgba(0,0,0,0)")
	g.add_color_stop(1, "rgba(0,0,0,0.42)")
	c.fill_style = g
	c.fill_rect(sx, s.y + 16, s.w, deep - 16)
	if s.h > deep:
		c.fill_style = "rgba(0,0,0,0.42)"
		c.fill_rect(sx, s.y + deep, s.w, s.h - deep)
	var r := v.seeded(int(floorf(s.x)) * 7 + int(floorf(s.y)))
	# stones bedded in the soil, near the top
	if not s.rock and s.h > 40:
		var x: float = s.x + 10 + r.next() * 60
		while x < s.x + s.w - 14:
			var sy: float = s.y + 28 + r.next() * minf(140, s.h - 40)
			var w: float = 6 + r.next() * 10
			c.fill_style = "rgba(20,14,12,0.55)"
			c.begin_path()
			c.ellipse(x - v.cam, sy, w, w * 0.6, 0, 0, TAU)
			c.fill()
			c.fill_style = "rgba(255,240,220,0.10)"
			c.begin_path()
			c.ellipse(x - v.cam - w * 0.2, sy - w * 0.22, w * 0.55, w * 0.25, 0, 0, TAU)
			c.fill()
			x += 70 + r.next() * 120
	# along the top: flowers outside, glowing moss in the cave
	if s.rock or s.grate:
		return
	var x2: float = s.x + 6 + r.next() * 30
	while x2 < s.x + s.w - 6:
		var px: float = x2 - v.cam
		var cave: bool = x2 < K.CAVE_MOUTH or s.y > K.FLOOR_Y + 10
		if cave:
			for i in 3:
				var dx: float = (r.next() - 0.5) * 10
				var a: float = 0.35 + r.next() * 0.4
				c.fill_style = Color(0.45, 1.0, 0.95, a * 0.35)
				c.begin_path()
				c.arc(px + dx, s.y + 1 + r.next() * 3, 2.4, 0, TAU)
				c.fill()
				c.fill_style = Color(0.7, 1.0, 0.98, a)
				c.begin_path()
				c.arc(px + dx, s.y + 1 + r.next() * 3, 0.9, 0, TAU)
				c.fill()
		else:
			var col: String = ["#fff6e0", "#ffd36b", "#ff9ab8", "#c9b8ff"][int(r.next() * 4)]
			var hgt: float = 4 + r.next() * 5
			c.fill_style = "#3f8a3a"
			c.fill_rect(px - 0.5, s.y - hgt, 1.0, hgt)
			c.fill_style = col
			for k in 4:
				var a2 := k * PI / 2 + 0.4
				c.begin_path()
				c.arc(px + cos(a2) * 1.5, s.y - hgt + sin(a2) * 1.5, 1.2, 0, TAU)
				c.fill()
			c.fill_style = "#ffe58a"
			c.begin_path()
			c.arc(px, s.y - hgt, 0.8, 0, TAU)
			c.fill()
		x2 += (26 if cave else 40) + r.next() * (60 if cave else 110)


## the cave's far rock: two ranks of columns and spires behind everything,
## paler with distance, fog lying at their feet
static func draw_cave_back(v: View, k: float) -> void:
	if k <= 0.01:
		return
	var c = v.c
	var W := v.W
	var H := v.H
	var FLOOR_Y: float = v.K.FLOOR_Y
	# the two ranks never change: kept, sliding at their parallax
	v.kept_parallax("cave rank far", 0.22, func(): _cave_rank(v, 0), k)
	v.kept_parallax("cave rank near", 0.42, func(): _cave_rank(v, 1), k)
	c.save()
	c.global_alpha = k
	# fog at their feet
	var fy: float = FLOOR_Y - v.cam_y * 0.42 + 40
	var fog := c.create_linear_gradient(0, fy - 160, 0, fy)
	fog.add_color_stop(0, "rgba(40,140,160,0)")
	fog.add_color_stop(1, "rgba(40,140,160,0.25)")
	c.fill_style = fog
	c.fill_rect(0, fy - 160, W, 160 + H)
	c.restore()


static func _cave_rank(v: View, which: int) -> void:
	var c = v.c
	var W := v.W
	var FLOOR_Y: float = v.K.FLOOR_Y
	var ranks := [[0.22, Color("#0f3a48", 0.55), 5171, 340.0], [0.42, Color("#11404f", 0.75), 5303, 250.0]]
	for rank in [ranks[which]]:
		var par: float = rank[0]
		var spacing: float = rank[3]
		var span: float = v.cam * par
		var floor_y: float = FLOOR_Y - v.cam_y * par + 40
		var roof_y: float = -40 - v.cam_y * par
		var first := int(floorf((span - 200) / spacing))
		c.fill_style = rank[1]
		for cell in range(first, first + int(ceilf((W + 400) / spacing)) + 1):
			var r := v.seeded(rank[2] + cell * 13)
			var x: float = cell * spacing + r.next() * spacing * 0.6 - span
			var w: float = 22 + r.next() * 40
			var kind := r.next()
			c.begin_path()
			if kind < 0.35:
				# a pillar where a stalactite met a stalagmite: flared at the roof and
				# the floor, thin where they joined
				var mid: float = lerpf(roof_y, floor_y, 0.35 + r.next() * 0.3)
				c.move_to(x - w * 1.1, roof_y)
				c.quadratic_curve_to(x - w * 0.15, roof_y + (mid - roof_y) * 0.55, x - w * 0.18, mid)
				c.quadratic_curve_to(x - w * 0.15, mid + (floor_y - mid) * 0.5, x - w * 1.2, floor_y)
				c.line_to(x + w * 1.2, floor_y)
				c.quadratic_curve_to(x + w * 0.15, mid + (floor_y - mid) * 0.5, x + w * 0.18, mid)
				c.quadratic_curve_to(x + w * 0.15, roof_y + (mid - roof_y) * 0.55, x + w * 1.1, roof_y)
			else:
				# a spire up from the floor and a fang down from the roof
				var up: float = 120 + r.next() * 200
				var down: float = 80 + r.next() * 160
				c.move_to(x - w * 0.5, floor_y)
				c.quadratic_curve_to(x - w * 0.15, floor_y - up * 0.6, x, floor_y - up)
				c.quadratic_curve_to(x + w * 0.15, floor_y - up * 0.6, x + w * 0.5, floor_y)
				c.close_path()
				c.move_to(x - w * 0.4 + 20, roof_y)
				c.quadratic_curve_to(x + 20 - w * 0.1, roof_y + down * 0.6, x + 20, roof_y + down)
				c.quadratic_curve_to(x + 20 + w * 0.1, roof_y + down * 0.6, x + w * 0.4 + 20, roof_y)
			c.close_path()
			c.fill()


## painted clouds, drifting: a few soft heaps, lit on top, lilac underneath
static func _clouds(v: View) -> void:
	var c = v.c
	var spacing := 700.0
	var drift := v.time * 4.0
	var span := v.cam * 0.06 - drift
	var first := int(floorf((span - 300) / spacing))
	for cell in range(first, first + int(ceilf((v.W + 600) / spacing)) + 1):
		var r := v.seeded(8807 + cell * 29)
		if r.next() < 0.3:
			continue
		var cx: float = cell * spacing + r.next() * spacing * 0.5 - span
		var cy: float = 60 + r.next() * 140 - v.cam_y * 0.05
		var size: float = 30 + r.next() * 30
		var puffs: Array = []
		for i in 6:
			puffs.append([cx + (i - 2.5) * size * 0.55 + (r.next() - 0.5) * 10, cy - absf(i - 2.5) * -size * 0.08 - r.next() * size * 0.35,
				size * (0.55 + r.next() * 0.35)])
		c.fill_style = "rgba(196,190,220,0.55)"
		for p in puffs:
			v.blob(p[0], p[1] + p[2] * 0.25, p[2], p[2] * 0.6)
		c.fill_style = "rgba(255,250,238,0.85)"
		for p in puffs:
			v.blob(p[0], p[1], p[2] * 0.92, p[2] * 0.55)
