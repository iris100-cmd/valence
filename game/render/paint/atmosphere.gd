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
const Scenery := preload("res://render/paint/scenery.gd")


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
	g.add_color_stop(0, "#5f8cc0")
	g.add_color_stop(0.4, "#a9a8d8")
	g.add_color_stop(0.72, "#f0c4b8")
	g.add_color_stop(1, "#ffe7bc")
	c.fill_style = g
	c.fill_rect(0, 0, W, H)
	_clouds(v)
	c.restore()
	# the far forest, two lines of crowns - kept, sliding at their parallax
	v.kept_parallax("trees far", 0.12, func(): _trees(v, 0.12, FLOOR_Y - 70, 26, 60, "#a6bccb", 9101), out)
	v.kept_parallax("trees near", 0.2, func(): _trees(v, 0.2, FLOOR_Y - 40, 34, 90, "#7fa894", 9203), out)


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
	if open > 0.02:
		_butterflies(v, open)
		# Only over the forest road - between the cave's mouth and Firstlight,
		# down at the road's height - and held to the top of the view. (Placed
		# at one height in the world, it floated across the cliff at the Spine,
		# leaves and vines in the middle of the sky.)
		var mid_x: float = v.cam + W / 2
		var forest: float = View.clamp(minf(mid_x - (v.K.CAVE_MOUTH + 100), (v.K.TOWN_X0 - 250) - mid_x) / 300, 0, 1)
		var level: float = View.clamp(1 - absf(v.cam_y + 50) / 250, 0, 1)
		var canopy: float = open * forest * level * (1.0 - w[3])
		if canopy > 0.01:
			v.kept_parallax("canopy", 1.15, func(): _canopy(v), canopy, v.cam_y * 1.15)
		v.kept_parallax("foreground open", 1.25, func(): Scenery.foreground(v, false), open)
	if cave > 0.02:
		v.kept_parallax("cave vines", 0.95, func(): _cave_vines(v), cave)
		v.kept_parallax("foreground cave", 1.25, func(): Scenery.foreground(v, true), cave)
	# the corners pressed darker, as the board's scenes are
	var vg := c.create_radial_gradient(W / 2, H * 0.55, H * 0.45, W / 2, H * 0.55, H * 1.0)
	vg.add_color_stop(0, "rgba(0,0,0,0)")
	vg.add_color_stop(1, "rgba(8,4,20,0.32)")
	c.fill_style = vg
	c.fill_rect(0, 0, W, H)
	c.save()
	c.global_composite_operation = "lighter"
	_orbs(v, cave, open, w[2])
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
	var K: Dictionary = v.K
	var r := v.seeded(7341)
	var x: float = K.TOWN_X0 - 320
	while x < K.TOWN_X1 + 320:
		var rr := v.seeded(hash(int(x) + 3))
		# (no willows: in autumn one looked like a mushroom, dripping)
		Scenery.tree(v, x - v.cam, K.TOWN_Y + 2, rr, Scenery.AUTUMN_LEAVES, 0.36 + r.next() * 0.14, 0.0,
			Scenery.BARK, false)
		x += 80 + r.next() * 80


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
		var a: float = (0.16 + r.next() * 0.1) * (0.85 + 0.15 * sin(v.time * 0.3 + cell))
		var lean := 0.38 * H
		var g := c.create_linear_gradient(0, -20, 0, H)
		g.add_color_stop(0, Color(1.0, 0.95, 0.7, a * k))
		g.add_color_stop(0.75, Color(1.0, 0.92, 0.62, a * k * 0.45))
		g.add_color_stop(1, Color(1.0, 0.92, 0.62, 0.0))
		c.fill_style = g
		c.begin_path()
		c.move_to(x, -20)
		c.line_to(x + wide, -20)
		c.line_to(x + wide * 1.6 + lean, H)
		c.line_to(x + lean, H)
		c.close_path()
		c.fill()
		# and the ground it lands on, lit
		var gy: float = v.K.FLOOR_Y - v.cam_y
		var gx: float = x + lean * (gy + 20) / (H + 20) + wide * 0.8
		v.glow(gx, gy, wide * 1.3, "#fff0b8", 0.35 * a * k / 0.2)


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
	# roots hanging from under a ledge of earth (not stone: under the Spine's
	# rock ledges they made no sense)
	if s.h < 80 and s.y < K.FLOOR_Y - 20 and not s.rock and not s.oneway:
		var rx: float = s.x + 4 + r.next() * 20
		while rx < s.x + s.w - 4:
			var rl: float = 8 + r.next() * 30
			var cave_r: bool = rx < K.CAVE_MOUTH or s.y > K.FLOOR_Y + 10
			c.fill_style = "#0f4a4a" if cave_r else "#3a2a1e"
			c.fill_rect(rx - v.cam, s.y + s.h - 2, 1.5, rl)
			v.blob(rx - v.cam + 1, s.y + s.h + rl, 2.0, 1.4)
			rx += 10 + r.next() * 26
	# bushes and ferns along the top edge, in front of it
	if not s.rock and not s.grate and s.w > 60:
		var bx: float = s.x + 20 + r.next() * 80
		while bx < s.x + s.w - 20:
			var cave_b: bool = bx < K.CAVE_MOUTH or s.y > K.FLOOR_Y + 10
			var size: float = 7 + r.next() * 10
			var tones: Array = ["#14423f", "#1d5a52", "#2f7a6a"] if cave_b else ["#2e6b34", "#4a9440", "#8cc75a"]
			for tone in 3:
				c.fill_style = tones[tone]
				var rr := v.seeded(int(bx) * 3 + tone)
				for i in 4 - tone:
					v.blob(bx - v.cam + (rr.next() - 0.5) * size * 1.6, s.y + 2 - size * 0.35 - tone * size * 0.18 + rr.next() * 3,
						size * (0.5 + rr.next() * 0.3) * (1.0 - tone * 0.2), size * (0.38 + rr.next() * 0.2) * (1.0 - tone * 0.2))
			if cave_b:
				c.fill_style = Color(0.55, 1.0, 0.95, 0.8)
				v.blob(bx - v.cam + (r.next() - 0.5) * size, s.y - size * 0.6, 1.2, 1.2)
				var extra := r.next()
				if extra < 0.35:
					# a cluster of violet crystal, as the board's purple caves have
					var cx0: float = bx - v.cam + size * 1.2
					for q in 3:
						var ch: float = 6 + r.next() * 10
						var cw: float = 2.5 + r.next() * 2
						var lean2: float = (q - 1) * 3.0
						c.fill_style = ["#7a5ac8", "#9a7ae0", "#c4a8ff"][q]
						c.begin_path()
						c.move_to(cx0 + q * 4 - cw, s.y + 1)
						c.line_to(cx0 + q * 4 + lean2, s.y - ch)
						c.line_to(cx0 + q * 4 + cw, s.y + 1)
						c.close_path()
						c.fill()
					c.fill_style = Color(0.75, 0.6, 1.0, 0.25)
					v.blob(cx0 + 4, s.y - 5, 12, 9)
				elif extra < 0.6:
					# little pink mushrooms
					for q in 2 + int(r.next() * 2):
						var mx: float = bx - v.cam - size + q * 5
						var mh: float = 3 + r.next() * 4
						c.fill_style = "#e8d8e0"
						c.fill_rect(mx - 0.6, s.y - mh, 1.2, mh)
						c.fill_style = "#ff7ab8"
						v.blob(mx, s.y - mh, 2.6, 1.6)
						c.fill_style = Color(1, 0.6, 0.85, 0.25)
						v.blob(mx, s.y - mh, 5, 4)
			bx += 90 + r.next() * 220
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
		c.fill_style = "rgba(226,170,200,0.6)"
		for p in puffs:
			v.blob(p[0], p[1] + p[2] * 0.25, p[2], p[2] * 0.6)
		c.fill_style = "rgba(255,250,238,0.85)"
		for p in puffs:
			v.blob(p[0], p[1], p[2] * 0.92, p[2] * 0.55)


# ── the board's "general art style": a forest in layers, foliage framing the
# view, the ground overgrown, things alive in the air ───────────────────────

## the middle distance outside: big trunks under heavy crowns, between the
## far tree lines and the ground you stand on. Kept, at its parallax.
static func draw_midground(v: View, out: float) -> void:
	if out <= 0.02:
		return
	v.kept_parallax("forest middle", 0.62, func(): _midground(v), out)


static func _midground(v: View) -> void:
	var par := 0.62
	var span: float = v.cam * par
	var ground: float = v.K.FLOOR_Y - v.cam_y * par + 30
	var spacing := 190.0
	var first := int(floorf((span - 300) / spacing))
	for cell in range(first, first + int(ceilf((v.W + 600) / spacing)) + 1):
		var r := v.seeded(hash(6151 + cell * 23))       # (scrambled: neighbouring seeds draw alike)
		if r.next() < 0.25:
			continue
		var x: float = cell * spacing + r.next() * spacing * 0.7 - span
		# mostly greens, now and then blue-teal, pink or violet
		var pick := r.next()
		var palettes: Array = Scenery.LEAVES.slice(0, 3) if pick < 0.72 else [Scenery.LEAVES[3 + int(r.next() * 3) % 3]]
		Scenery.tree(v, x, ground, r, palettes, 0.85 + r.next() * 0.35)


## foliage hanging into the top of the view outside, nearest of all, dark
## against the sky - the board's forests are seen from under their canopy
static func _canopy(v: View) -> void:
	var c = v.c
	var par := 1.15
	var span: float = v.cam * par
	var spacing := 260.0
	var top: float = v.K.FLOOR_Y - 500 - v.cam_y * par
	var first := int(floorf((span - 200) / spacing))
	for cell in range(first, first + int(ceilf((v.W + 400) / spacing)) + 1):
		var r := v.seeded(7019 + cell * 41)
		if r.next() < 0.4:
			continue
		var x: float = cell * spacing + r.next() * spacing - span
		var size: float = 50 + r.next() * 60
		c.fill_style = "#1d3324"
		for i in 7:
			v.blob(x + (r.next() - 0.5) * size * 2.2, top + r.next() * size * 0.7, size * (0.35 + r.next() * 0.25),
				size * (0.25 + r.next() * 0.2))
		# leaves and vines trailing down from it
		for i in 4:
			var vx: float = x + (r.next() - 0.5) * size * 1.8
			var vl: float = 40 + r.next() * 120
			c.fill_rect(vx, top, 2, vl)
			for k in int(vl / 14):
				v.blob(vx + (2.5 if k % 2 else -1.5), top + 8 + k * 14, 3.5, 2.0, 0.5 if k % 2 else -0.5)


## vines down from the cave's roof, tips glowing
static func _cave_vines(v: View) -> void:
	var c = v.c
	var par := 0.95
	var span: float = v.cam * par
	var spacing := 140.0
	var top: float = 30 - v.cam_y * par
	var first := int(floorf((span - 100) / spacing))
	for cell in range(first, first + int(ceilf((v.W + 200) / spacing)) + 1):
		var r := v.seeded(3307 + cell * 19)
		if r.next() < 0.35:
			continue
		var x: float = cell * spacing + r.next() * spacing - span
		var vl: float = 40 + r.next() * 150
		c.fill_style = "#0f4a4a"
		c.fill_rect(x, top - 40, 2, vl + 40)
		for k in int(vl / 12):
			c.fill_style = "#12605c" if k % 2 else "#0f4a4a"
			v.blob(x + (3.0 if k % 2 else -2.0), top + k * 12, 3.2, 1.8, 0.6 if k % 2 else -0.6)
		c.fill_style = Color(0.55, 1.0, 0.95, 0.85)
		v.blob(x + 1, top + vl, 2.2, 2.6)
		c.fill_style = Color(0.55, 1.0, 0.95, 0.22)
		v.blob(x + 1, top + vl, 6.0, 6.0)


## butterflies in the open: pale, wandering, wings opening and closing
static func _butterflies(v: View, k: float) -> void:
	var c = v.c
	var t := v.time
	var spacing := 520.0
	var first := int(floorf((v.cam - 60) / spacing))
	for cell in range(first, first + int(ceilf((v.W + 120) / spacing)) + 1):
		var r := v.seeded(5501 + cell * 53)
		for i in 2:
			var hx: float = cell * spacing + r.next() * spacing
			var hy: float = v.K.FLOOR_Y - 60 - r.next() * 160
			var ph: float = r.next() * TAU
			var col: String = ["#fff6d8", "#ffe08a", "#cfe8ff"][int(r.next() * 3)]
			var x: float = hx + sin(t * 0.6 + ph) * 60 + sin(t * 1.7 + ph * 2) * 12 - v.cam
			var y: float = hy + sin(t * 0.9 + ph) * 26 - v.cam_y
			var flap: float = absf(sin(t * 14.0 + ph))
			c.fill_style = Color(Color(col), 0.9 * k)
			v.blob(x - 2.2 * flap, y, 2.4 * flap + 0.3, 2.0)
			v.blob(x + 2.2 * flap, y, 2.4 * flap + 0.3, 2.0)


## Hollow Knight's drifting orbs: big soft discs of light, out of focus,
## floating slowly through the near air - cyan in the cave, warm in the open,
## pale green in the Ionworks
static func _orbs(v: View, cave: float, open: float, works: float) -> void:
	var c = v.c
	var t := v.time
	var col := Color("#9ff8ff") * cave + Color("#fff0c8") * open + Color("#d8ffe0") * works
	var spacing := 360.0
	var par := 1.1
	var span: float = v.cam * par
	var first := int(floorf((span - 80) / spacing))
	for cell in range(first, first + int(ceilf((v.W + 160) / spacing)) + 1):
		var r := v.seeded(hash(2203 + cell))
		for i in 2:
			var x: float = cell * spacing + r.next() * spacing - span + sin(t * 0.2 + i * 2.0 + cell) * 30
			var y: float = 40 + r.next() * (v.H - 80) + sin(t * 0.3 + cell * 1.3 + i) * 20
			var rad: float = 10 + r.next() * 22
			var a: float = (0.05 + r.next() * 0.07) * (0.7 + 0.3 * sin(t * 0.8 + cell + i))
			c.fill_style = Color(col, a * 0.6)
			v.blob(x, y, rad * 1.4, rad * 1.4)
			c.fill_style = Color(col, a)
			v.blob(x, y, rad, rad)
