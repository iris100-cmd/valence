extends RefCounted
## The painted look's scenery, drawn in more detail than the prototype's and
## each piece of it different from the next - what you asked for after the
## first pass: "each tree looks the same, as do the stalactites", "make the
## edges more round (not too round)", "more colours", "houses in Firstlight
## more detailed". Only ever drawn in the painted look (render/look.gd); the
## prototype's own drawing is untouched.
##
## Everything here is placed and varied by seeded(), so the same tree is the
## same tree every time you pass it.

const View := preload("res://render/view.gd")
const Look := preload("res://render/look.gd")


# ── rounded ground ────────────────────────────────────────────────────────

## The clip a piece of ground is drawn through in the painted look: its
## rectangle with its corners rounded - but only the corners that are out in
## the open. Where another piece of ground meets it, a rounded corner would
## open a notch between the two, so a corner with a neighbour beside it or
## over it stays square. The clip reaches 30px above the top, for the fringe
## and the tufts the ground draws over its edge.
static func ground_clip(v: View, s: Dictionary) -> PackedVector2Array:
	var x: float = s.x - v.cam
	var y: float = s.y
	var w: float = s.w
	var h: float = s.h
	var r: float = minf(9.0, minf(w, h) / 3.0)
	var all: Array = v.sim.all_solids()
	var open := func(px: float, py: float, qx: float, qy: float) -> bool:
		for o in all:
			if o == s:
				continue
			if (px > o.x and px < o.x + o.w and py > o.y and py < o.y + o.h) \
					or (qx > o.x and qx < o.x + o.w and qy > o.y and qy < o.y + o.h):
				return false
		return true
	var tl: bool = open.call(s.x - 1, s.y + 1, s.x + 1, s.y - 1)
	var tr: bool = open.call(s.x + w + 1, s.y + 1, s.x + w - 1, s.y - 1)
	var br: bool = open.call(s.x + w + 1, s.y + h - 1, s.x + w - 1, s.y + h + 1)
	var bl: bool = open.call(s.x - 1, s.y + h - 1, s.x + 1, s.y + h + 1)
	var pts := PackedVector2Array()
	_corner(pts, Vector2(x, y + h), bl, r, PI * 0.5, PI)
	_corner(pts, Vector2(x, y), tl, r, PI, PI * 1.5)
	pts.append(Vector2(x + (r if tl else 0.0), y - 30))
	pts.append(Vector2(x + w - (r if tr else 0.0), y - 30))
	_corner(pts, Vector2(x + w, y), tr, r, PI * 1.5, TAU)
	_corner(pts, Vector2(x + w, y + h), br, r, 0.0, PI * 0.5)
	return pts


## a corner at `p`: the point itself, or a quarter circle of radius r inside it
static func _corner(pts: PackedVector2Array, p: Vector2, round: bool, r: float, a0: float, a1: float) -> void:
	if not round:
		pts.append(p)
		return
	# the circle's centre is r in from both edges
	var cx := p.x + (r if a0 >= PI * 0.5 and a0 < PI * 1.5 else -r)
	var cy := p.y + (r if a0 >= PI else -r)
	for i in 5:
		var a := lerpf(a0, a1, i / 4.0)
		pts.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))


# ── stalactites ───────────────────────────────────────────────────────────

## The cave roof's stalactites, the painted way: thin, rounded and a little
## lumpy, lined in a deeper shade of themselves, banded with mineral, lit
## down one side, and no two alike - each its own shade of the roof's teal,
## some leaning violet, some carrying a crystal that glows, some dripping.
## They never move but for the drips, so each depth of them (the prototype
## hangs them at two parallaxes) is drawn once and kept, and slides at its
## own; the drips are drawn live.
static func draw_stalactites(v: View, roof_lift: float, alpha: float) -> void:
	for par in [0.34, 0.56]:
		v.kept_parallax("stalactites %s" % par, par, func(): _stalactite_layer(v, par), alpha, -roof_lift)
	var c = v.c
	c.save()
	c.global_alpha = alpha
	var stals: Array = v.sc.stals
	for i in stals.size():
		var st: Dictionary = stals[i]
		var sx: float = st.x - v.cam * st.par
		if sx < -120 or sx > v.W + 120:
			continue
		_drip(v, i, st, sx, st.top - roof_lift - v.cam_y * st.par)
	c.restore()


static func _stalactite_layer(v: View, par: float) -> void:
	var stals: Array = v.sc.stals
	for i in stals.size():
		var st: Dictionary = stals[i]
		if absf(st.par - par) > 0.001:
			continue
		var sx: float = st.x - v.cam * par
		if sx < -120 or sx > v.W + 120:
			continue
		_stalactite(v, i, st, sx, st.top - v.cam_y * par)


## its shape, the same every time it's asked for
static func _stal_shape(v: View, i: int, s: Dictionary, sx: float, ty: float) -> Dictionary:
	# (seeds a few apart give this generator alike first numbers - most of
	# them came out the same violet - so each is scrambled first)
	var r := v.seeded(hash(9001 + i * 17))
	var w: float = s.w * 0.52                 # thinner than the prototype's
	var x0: float = sx + s.w * 0.24          # about the same middle
	var L: float = s.len * 1.05
	var lean: float = (r.next() - 0.5) * w * 0.5
	var bulge: float = 0.85 + r.next() * 0.35
	return {"x": x0, "w": w, "L": L, "lean": lean, "bulge": bulge,
		"tip": Vector2(x0 + w * 0.5 + lean, ty + L), "tr": maxf(1.2, w * 0.09)}


static func _stalactite(v: View, i: int, s: Dictionary, sx: float, ty: float) -> void:
	var c = v.c
	var f := _stal_shape(v, i, s, sx, ty)
	var r := v.seeded(hash(9301 + i * 29))
	var base := Color(Look.COLOURS.get(s.col, s.col))
	var tint := r.next()
	if tint < 0.26:
		base = base.lerp(Color("#5b4f9e"), 0.55)          # some lean violet
	elif tint < 0.38:
		base = base.lerp(Color("#3f8f86"), 0.4)           # some green with damp
	base = base.lightened((r.next() - 0.5) * 0.3) if r.next() < 0.5 else base.darkened(r.next() * 0.15)
	var x0: float = f.x
	var w: float = f.w
	var L: float = f.L
	var tip: Vector2 = f.tip
	var tr: float = f.tr
	var bulge: float = f.bulge
	c.fill_style = base
	c.begin_path()
	c.move_to(x0 - 2, ty - 6)
	c.line_to(x0 + w + 2, ty - 6)
	c.quadratic_curve_to(x0 + w * (0.86 + 0.1 * bulge), ty + L * 0.45, tip.x + tr, tip.y - tr * 1.2)
	c.quadratic_curve_to(tip.x, tip.y + tr * 0.9, tip.x - tr, tip.y - tr * 1.2)
	c.quadratic_curve_to(x0 + w * (0.14 - 0.1 * bulge), ty + L * 0.45, x0 - 2, ty - 6)
	c.close_path()
	c.fill_lined(View.ink(base), 1.0)
	# the lit side
	c.fill_style = Color(base.lightened(0.3), 0.85)
	c.begin_path()
	c.move_to(x0 + w * 0.62, ty)
	c.quadratic_curve_to(x0 + w * 0.8, ty + L * 0.45, tip.x + tr * 0.3, tip.y - tr * 1.8)
	c.quadratic_curve_to(x0 + w * 0.62, ty + L * 0.5, x0 + w * 0.5, ty)
	c.close_path()
	c.fill()
	# mineral bands, and a few short strokes of texture
	c.fill_style = Color(View.ink(base), 0.45)
	for b in 1 + int(r.next() * 3):
		var k: float = 0.15 + r.next() * 0.55
		v.blob(x0 + w * 0.5 + f.lean * k, ty + L * k, w * 0.5 * (1.0 - k) * bulge, 0.9 + r.next() * 0.8)
	for m in 2:
		var k2: float = 0.2 + r.next() * 0.5
		c.fill_rect(x0 + w * (0.3 + r.next() * 0.2) + f.lean * k2, ty + L * k2, 0.8, L * 0.12)
	if r.next() < 0.22:
		# a crystal growing out of it, glowing
		var col := Color("#b98cff") if r.next() < 0.5 else Color("#7ff6ff")
		var cp := Vector2(x0 + w * (0.3 + r.next() * 0.4), ty + L * (0.3 + r.next() * 0.4))
		v.glow(cp.x, cp.y, 14, col, 0.35)
		c.fill_style = col
		c.fill_points_lined(PackedVector2Array([cp + Vector2(0, -5), cp + Vector2(2.5, 0), cp + Vector2(0, 5),
			cp + Vector2(-2.5, 0)]), View.ink(col), 0.8)
		c.fill_style = Color(1, 1, 1, 0.7)
		c.fill_points(PackedVector2Array([cp + Vector2(0, -5), cp + Vector2(2.5, 0), cp]))


## the stalactites that drip: a drop gathering at the tip, and falling
static func _drip(v: View, i: int, s: Dictionary, sx: float, ty: float) -> void:
	var r := v.seeded(hash(9501 + i * 13))
	if r.next() > 0.2:
		return
	var c = v.c
	var f := _stal_shape(v, i, s, sx, ty)
	var cycle: float = fmod(v.time * 0.45 + r.next() * 7.0, 1.0)
	var drop: Vector2 = f.tip + Vector2(0, f.tr)
	if cycle < 0.7:
		c.fill_style = Color(0.75, 0.97, 1.0, 0.8)
		v.blob(drop.x, drop.y + cycle * 2.0, 1.0 + cycle * 1.2, 1.2 + cycle * 1.6)
	else:
		var k := (cycle - 0.7) / 0.3
		c.fill_style = Color(0.75, 0.97, 1.0, 0.8 * (1.0 - k))
		v.blob(drop.x, drop.y + 4 + k * k * 120, 1.2, 2.4)


# ── trees ─────────────────────────────────────────────────────────────────

## the crowns trees can have: their tones, darkest first
const LEAVES := [
	["#3f6f47", "#568f55", "#86b673"],     # green
	["#356a4f", "#4c8a62", "#7bbf86"],     # cool green
	["#4a6f2f", "#6f9a3a", "#a8cc5a"],     # yellow-green
	["#3a5f72", "#4f8296", "#86b8c4"],     # blue-teal
	["#7a3a5e", "#b0507a", "#e590b0"],     # pink, as the pink trees on the board
	["#4f4686", "#6a5fb0", "#a596e0"],     # violet, as the mushroom forest
]
const AUTUMN_LEAVES := [
	["#8a2f18", "#c94a24", "#f08a3a"],
	["#a8401f", "#e07a2c", "#f6c04a"],
	["#8f5a16", "#d39a2a", "#ffd66b"],
	["#4f6f2f", "#7a9a3a", "#c8c45a"],     # one not turned yet
]
const BARK := ["#3d3a40", "#4e3a2c", "#5c4a3c", "#c8c2b8"]


## a tree of one of four kinds - round, a layered pine, a slender birch, a
## willow - its colours from `palettes`, standing on `ground` at x. Drawn as
## the board's illustrations draw: each shape lined in a deeper shade of
## itself, flat colour with a lit side, and marks for texture - bark
## strokes, moss, leaf ticks.
static func tree(v: View, x: float, ground: float, r, palettes: Array, scale := 1.0, pines := 0.0,
		barks: Array = BARK, willows := true) -> void:
	var c = v.c
	var kind: float = r.next()
	if r.next() < pines:
		kind = 0.0
	if not willows and kind >= 0.5 and kind < 0.7:
		kind = 0.85
	var leaves: Array = palettes[int(r.next() * palettes.size()) % palettes.size()]
	var bark: String = barks[int(r.next() * mini(3, barks.size())) % barks.size()]
	var tall: float = (200 + r.next() * 160) * scale
	var w: float = (12 + r.next() * 14) * scale
	var top: float = ground - tall
	var lw: float = 1.0 + 0.6 * clampf(scale, 0.3, 1.5)
	var ink := View.ink(leaves[0])
	if kind < 0.3:
		# a layered pine: tiers with ragged, drooping lower edges, each lined,
		# stacked from the bottom up so each sits over the one below
		_trunk(v, x, ground, top + tall * 0.2, w * 0.7, bark, lw)
		var tiers := 4 + int(r.next() * 3)
		for t in tiers:
			var k := float(t) / tiers
			var ty: float = ground - tall * (0.3 + 0.7 * k)
			var hw: float = tall * (0.42 - 0.3 * k)
			var th: float = tall * 0.15
			var droop: float = 10 * scale
			var rt := v.seeded(int(x) * 13 + t * 7)
			var pts := PackedVector2Array([Vector2(x - hw, ty + droop)])
			for q in range(1, 6):
				var e := float(q) / 6.0
				pts.append(Vector2(x - hw + hw * e, ty + droop - (th + droop) * sin(e * PI / 2) * (0.6 + 0.4 * e)))
			pts.append(Vector2(x, ty - th))
			for q in range(5, 0, -1):
				var e := float(q) / 6.0
				pts.append(Vector2(x + hw - hw * e, ty + droop - (th + droop) * sin(e * PI / 2) * (0.6 + 0.4 * e)))
			pts.append(Vector2(x + hw, ty + droop))
			var n := 5 + int(rt.next() * 3)
			for j in n:
				pts.append(Vector2(x + hw - hw * 2 * (j + 0.5) / n, ty + 3 * scale + rt.next() * 2 * scale))
				pts.append(Vector2(x + hw - hw * 2 * (j + 1.0) / n, ty + droop * (0.6 + rt.next() * 0.5)))
			pts.remove_at(pts.size() - 1)
			c.fill_style = leaves[1]
			c.fill_points_lined(pts, ink, lw)
			# the dark under each tier, the lit edge along its top
			c.fill_style = Color(leaves[0])
			c.fill_points(PackedVector2Array([Vector2(x - hw * 0.8, ty + droop * 0.5), Vector2(x + hw * 0.8, ty + droop * 0.5),
				Vector2(x + hw * 0.55, ty + 2 * scale), Vector2(x - hw * 0.55, ty + 2 * scale)]))
			c.fill_style = leaves[2]
			c.fill_points(PackedVector2Array([Vector2(x + 1 * scale, ty - th + 2 * scale), Vector2(x + hw * 0.55, ty - th * 0.2),
				Vector2(x + hw * 0.45, ty - th * 0.05), Vector2(x + 1 * scale, ty - th * 0.6)]))
	elif kind < 0.5:
		# a slender birch: pale and marked, a small airy crown in clumps
		var rr := v.seeded(int(x) * 5)
		var clumps: Array = []
		for i in 6:
			clumps.append([x + (rr.next() - 0.5) * tall * 0.32, top + (rr.next() - 0.3) * tall * 0.25,
				tall * (0.07 + rr.next() * 0.05), tall * (0.06 + rr.next() * 0.04)])
		_trunk(v, x, ground, _into(clumps), w * 0.55, BARK[3], lw)
		c.fill_style = "#3d3a40"
		for m in 6:
			c.fill_rect(x - w * 0.25, ground - tall * (0.1 + m * 0.13), w * 0.3, 2)
		_clump(v, clumps, leaves, ink, lw)
	elif kind < 0.7:
		# a willow: a round head, and a curtain hanging from it, each strand lined
		_trunk(v, x, ground, top, w, bark, lw)
		var crown: float = tall * 0.3
		for i in 9:
			var vx: float = x - crown + i * crown * 0.25
			var vl: float = crown * (0.9 + 0.5 * sin(i * 1.7))
			c.fill_style = ink
			c.fill_rect(vx - lw, top, 3 * scale + lw * 2, vl + lw)
			c.fill_style = leaves[1]
			c.fill_rect(vx, top, 3 * scale, vl)
			v.blob_lined(vx + 1.5 * scale, top + vl, 3 * scale, 4 * scale, ink, lw * 0.8)
		_clump(v, [[x, top, crown, crown * 0.55], [x - crown * 0.5, top + crown * 0.1, crown * 0.6, crown * 0.4],
			[x + crown * 0.5, top + crown * 0.1, crown * 0.6, crown * 0.4]], leaves, ink, lw)
	else:
		# round: a heavy crown in clumps, dark underneath, lit on top
		var crown: float = tall * 0.28
		var rr := v.seeded(int(x) * 7)
		var clumps: Array = []
		for i in 7:
			clumps.append([x + (rr.next() - 0.5) * crown * 1.5, top + (rr.next() - 0.6) * crown * 0.6,
				crown * (0.42 + rr.next() * 0.2), crown * (0.34 + rr.next() * 0.15)])
		_trunk(v, x, ground, _into(clumps), w, bark, lw)
		_clump(v, clumps, leaves, ink, lw)
		# vines hanging from it - on a big tree; on a small one they read as drips
		if scale > 0.7:
			c.fill_style = leaves[0]
			for i in 3:
				c.fill_rect(x + (r.next() - 0.5) * crown * 1.2, top + crown * 0.2, 2, (30 + r.next() * 60) * scale)


## how high a trunk reaches: up to the middle of its crown's lowest clump -
## inside the crown, whatever the tree's size. (It stopped a fixed 30 or
## 40px under the crown's top, and on Firstlight's small trees the whole
## crown sat higher than that: you saw trunks that didn't touch their trees.)
static func _into(clumps: Array) -> float:
	var y := -INF
	for k in clumps:
		y = maxf(y, k[1])
	return y


## a crown of clumps: their lines all first and their fills after, so the
## crown has one outline, scalloped where the clumps bulge; then each clump
## dark beneath and lit on its upper side, and a scatter of leaf ticks
static func _clump(v: View, clumps: Array, leaves: Array, ink: Color, lw: float) -> void:
	var c = v.c
	c.fill_style = ink
	for k in clumps:
		v.blob(k[0], k[1], k[2] + lw, k[3] + lw)
	c.fill_style = leaves[1]
	for k in clumps:
		v.blob(k[0], k[1], k[2], k[3])
	c.fill_style = leaves[0]
	for k in clumps:
		v.blob(k[0] - k[2] * 0.12, k[1] + k[3] * 0.35, k[2] * 0.8, k[3] * 0.45)
	c.fill_style = leaves[2]
	for k in clumps:
		v.blob(k[0] + k[2] * 0.15, k[1] - k[3] * 0.35, k[2] * 0.55, k[3] * 0.4)
	c.fill_style = Color(ink, 0.55)
	var rr := v.seeded(int(clumps[0][0] * 3.0))
	for k in clumps:
		for m in 3:
			v.blob(k[0] + (rr.next() - 0.5) * k[2] * 1.2, k[1] + (rr.next() - 0.3) * k[3], 2.2, 0.7, (rr.next() - 0.5) * 1.2)


static func _trunk(v: View, x: float, ground: float, top: float, w: float, col: String, lw := 1.4) -> void:
	var c = v.c
	c.fill_style = col
	c.begin_path()
	c.move_to(x - w * 1.3, ground)
	c.quadratic_curve_to(x - w * 0.5, ground - 30, x - w * 0.5, ground - 60)
	c.line_to(x - w * 0.4, top)
	c.line_to(x + w * 0.4, top)
	c.line_to(x + w * 0.5, ground - 60)
	c.quadratic_curve_to(x + w * 0.5, ground - 30, x + w * 1.4, ground)
	c.close_path()
	c.fill_lined(View.ink(col), lw)
	# the shadowed side of it
	c.fill_style = Color(0, 0, 0, 0.2)
	c.begin_path()
	c.move_to(x - w * 1.3, ground)
	c.quadratic_curve_to(x - w * 0.5, ground - 30, x - w * 0.5, ground - 60)
	c.line_to(x - w * 0.4, top)
	c.line_to(x - w * 0.05, top)
	c.line_to(x - w * 0.1, ground)
	c.close_path()
	c.fill()
	# bark: a few long strokes, and moss up one side of some
	var r := v.seeded(int(x * 3.0))
	c.fill_style = Color(View.ink(col), 0.55)
	for m in 3:
		var bx: float = x + (r.next() - 0.5) * w * 0.6
		var by: float = top + (ground - top) * (0.15 + r.next() * 0.5)
		c.fill_rect(bx, by, 1.0, (ground - top) * (0.1 + r.next() * 0.2))
	if r.next() < 0.5:
		c.fill_style = Color("#6f9a4a", 0.75)
		v.blob(x - w * 0.25, ground - (ground - top) * (0.2 + r.next() * 0.3), w * 0.3, w * 0.6)


# ── Firstlight ────────────────────────────────────────────────────────────

## the walls, the roofs, the shutters each hut can have
const WALLS := ["#f0dbb6", "#f3d2b0", "#efe0c0", "#e9cfa8"]
const ROOFS := [["#a8452a", "#c9542f", "#e0744a"], ["#8f3a2a", "#b4502e", "#d87048"], ["#9a5a2a", "#c47a36", "#e09a52"]]
const SHUTTERS := ["#3f7a8a", "#8a3a3a", "#4a6a3a", "#5a4a8a"]
const TIMBER := "#5a3a22"


## Firstlight in the painted look: each hut built in detail - a stone
## footing, plaster in a timber frame, a tiled roof, a chimney, windows with
## frames, shutters and flower boxes, a planked door. The huts never change,
## so each is kept (View.kept); their windows' light, the lanterns and the
## smoke move, and are drawn live over them.
static func draw_town(v: View) -> void:
	var c = v.c
	var K: Dictionary = v.K
	if v.cam > K.TOWN_X1 + 200 or v.cam + v.W < K.TOWN_X0 - 200:
		return
	var houses: Array = v.sc.houses
	for i in houses.size():
		var hh: Dictionary = houses[i]
		var sx: float = hh.x - v.cam
		if sx < -300 or sx > v.W + 300:
			continue
		v.kept("firstlight house %d" % i, func(): _house(v, i, hh))
		_house_lights(v, i, hh, hh.x - v.cam)


static func _house(v: View, i: int, hh: Dictionary) -> void:
	var c = v.c
	var r := v.seeded(4400 + i * 31)
	var sx: float = hh.x - v.cam
	var base: float = v.K.TOWN_Y
	var w: float = hh.w
	var top: float = base - hh.h
	var wall: String = WALLS[i % WALLS.size()]
	var roof: Array = ROOFS[int(r.next() * ROOFS.size())]
	var shutter: String = SHUTTERS[int(r.next() * SHUTTERS.size())]
	# the chimney, behind the roof
	var chx: float = sx + w * (0.22 if r.next() < 0.5 else 0.68)
	c.fill_style = "#8a4a36"
	c.fill_rect(chx, top - hh.h * 0.32, 12, hh.h * 0.4)
	c.fill_style = "#6a3a2a"
	for b in 5:
		c.fill_rect(chx + (0.0 if b % 2 else 6.0), top - hh.h * 0.32 + b * 7 + 3, 6, 1.5)
	c.fill_style = "#5a2f22"
	c.fill_rect(chx - 2, top - hh.h * 0.32 - 3, 16, 4)
	# the walls: plaster, rounded at the top like the prototype's huts
	c.fill_style = wall
	c.begin_path()
	c.move_to(sx, base)
	c.line_to(sx, top + 16)
	c.quadratic_curve_to(sx, top, sx + 16, top)
	c.line_to(sx + w - 16, top)
	c.quadratic_curve_to(sx + w, top, sx + w, top + 16)
	c.line_to(sx + w, base)
	c.close_path()
	c.fill_lined(View.ink(TIMBER), 1.2)
	# shade down the far side
	c.fill_style = Color(0.45, 0.25, 0.15, 0.16)
	c.fill_rect(sx + w * 0.8, top + 10, w * 0.2, hh.h - 10)
	# the timber frame: posts, a rail, braces
	c.fill_style = TIMBER
	c.fill_rect(sx + 2, top + 12, 5, hh.h - 12)
	c.fill_rect(sx + w - 7, top + 12, 5, hh.h - 12)
	c.fill_rect(sx + 2, top + hh.h * 0.5, w - 4, 4)
	c.fill_rect(sx + 6, top + 12, w - 12, 4)
	for side in [0, 1]:
		var x0: float = sx + 7 if side == 0 else sx + w - 7
		var dir: float = 1.0 if side == 0 else -1.0
		c.begin_path()
		c.move_to(x0, top + hh.h * 0.5)
		c.line_to(x0 + dir * 4, top + hh.h * 0.5)
		c.line_to(x0 + dir * 22, top + 16)
		c.line_to(x0 + dir * 18, top + 16)
		c.close_path()
		c.fill()
	# the stone footing
	var stones: int = int(w / 14)
	for k in stones:
		c.fill_style = "#8a8580" if k % 2 else "#9d978f"
		v.blob(sx + 7 + k * (w - 14) / maxf(1, stones - 1), base - 4, 7.5, 4.5)
	# the roof: a dome in rows of tiles, the eave shadowed beneath it
	c.fill_style = Color(0, 0, 0, 0.25)
	c.fill_rect(sx, top + 4, w, 6)
	var rows := 4
	for row in rows:
		var k := float(row) / rows
		var ry: float = top + 6 - hh.h * 0.42 * k * 0.95
		var half: float = (w / 2 + 12) * (1.0 - k * k * 0.85)
		c.fill_style = roof[row % 3]
		c.begin_path()
		c.move_to(sx + w / 2 - half, ry)
		c.quadratic_curve_to(sx + w / 2, ry - hh.h * 0.42 * (1.0 - k) * 0.95 - 6, sx + w / 2 + half, ry)
		c.quadratic_curve_to(sx + w / 2, ry - 6, sx + w / 2 - half, ry)
		c.close_path()
		c.fill_lined(View.ink(roof[0]), 1.1)
		# scalloped tile edges along the row
		c.fill_style = roof[(row + 1) % 3]
		var n: int = int(half * 2 / 9)
		for t in n:
			var tx: float = sx + w / 2 - half + 4 + t * (half * 2 - 8) / maxf(1, n - 1)
			v.blob(tx, ry - 1, 4.2, 2.6)
	# windows: framed, with a cross, shutters and a box of flowers
	var win: int = int(hh.win)
	for k in win:
		var wx: float = sx + w * (k + 1) / (win + 1) - 11
		var wy: float = top + 30
		c.fill_style = shutter
		c.fill_rect(wx - 8, wy - 2, 7, 26)
		c.fill_rect(wx + 23, wy - 2, 7, 26)
		c.fill_style = TIMBER
		c.begin_path()
		c.move_to(wx - 2, wy + 24)
		c.line_to(wx - 2, wy + 7)
		c.quadratic_curve_to(wx - 2, wy - 7, wx + 11, wy - 7)
		c.quadratic_curve_to(wx + 24, wy - 7, wx + 24, wy + 7)
		c.line_to(wx + 24, wy + 24)
		c.close_path()
		c.fill()
		# (the glass is lit live: _house_lights)
		c.fill_style = "#6e3e22"
		c.fill_rect(wx - 4, wy + 24, 30, 5)
		var fr := v.seeded(i * 97 + k)
		for f in 6:
			c.fill_style = "#3f7a3a"
			v.blob(wx + f * 4.6, wy + 22, 3.0, 2.4)
			c.fill_style = ["#ff8fb0", "#ffe08a", "#c9b8ff", "#ff6b5a"][int(fr.next() * 4)]
			v.blob(wx + f * 4.6 + 1, wy + 20 + fr.next() * 2, 1.6, 1.6)
	# the door: arched, planked, framed, a knob, a step
	var dx: float = sx + w / 2
	c.fill_style = TIMBER
	c.begin_path()
	c.move_to(dx - 18, base)
	c.line_to(dx - 18, base - 26)
	c.quadratic_curve_to(dx, base - 50, dx + 18, base - 26)
	c.line_to(dx + 18, base)
	c.close_path()
	c.fill()
	c.fill_style = "#7a4a2a"
	c.begin_path()
	c.move_to(dx - 14, base)
	c.line_to(dx - 14, base - 25)
	c.quadratic_curve_to(dx, base - 44, dx + 14, base - 25)
	c.line_to(dx + 14, base)
	c.close_path()
	c.fill_lined(View.ink("#7a4a2a"), 1.0)
	c.fill_style = "#5a3418"
	for p in 3:
		c.fill_rect(dx - 7 + p * 7, base - 36, 1, 36)
	c.fill_style = "#ffd66b"
	v.blob(dx + 8, base - 16, 1.6, 1.6)
	c.fill_style = "#8a8580"
	c.fill_rect(dx - 20, base - 3, 40, 3)
	if r.next() < 0.5:
		# a hanging sign
		c.fill_style = TIMBER
		c.fill_rect(sx + w + 2, top + 40, 18, 2)
		c.fill_style = "#c99a5a"
		c.fill_rect(sx + w + 6, top + 44, 14, 10)
		c.fill_style = "#5a3a22"
		c.fill_rect(sx + w + 9, top + 48, 8, 2)


## what moves at a hut: its windows' light, its lantern, its chimney smoke
static func _house_lights(v: View, i: int, hh: Dictionary, sx: float) -> void:
	var c = v.c
	var t := v.time
	var base: float = v.K.TOWN_Y
	var top: float = base - hh.h
	var glow2: float = 0.72 + 0.28 * sin(t * 1.3 + hh.ph)
	var win: int = int(hh.win)
	for k in win:
		var wx: float = sx + hh.w * (k + 1) / (win + 1) - 11
		var wy: float = top + 30
		v.glow(wx + 11, wy + 10, 36, "#ffcf7a", 0.3 * glow2)
		c.fill_style = Color(1.0, 0.85, 0.55, 0.75 + 0.25 * glow2)
		c.begin_path()
		c.move_to(wx + 1, wy + 21)
		c.line_to(wx + 1, wy + 7)
		c.quadratic_curve_to(wx + 1, wy - 4, wx + 11, wy - 4)
		c.quadratic_curve_to(wx + 21, wy - 4, wx + 21, wy + 7)
		c.line_to(wx + 21, wy + 21)
		c.close_path()
		c.fill()
		c.fill_style = TIMBER
		c.fill_rect(wx + 10, wy - 4, 2, 25)
		c.fill_rect(wx + 1, wy + 8, 20, 2)
	if hh.lantern:
		var lx: float = sx + hh.w + 22
		var ly: float = base - 62
		c.fill_style = "#3a2a1a"
		c.fill_rect(lx - 1.5, ly, 3, 62)
		c.fill_rect(lx, ly, 13, 3)
		var bob: float = sin(t * 1.1 + hh.ph) * 2
		v.glow(lx + 13, ly + 12 + bob, 46, "#ffcf7a", 0.34 + 0.1 * sin(t * 2 + hh.ph))
		c.fill_style = "#3a2a1a"
		c.fill_rect(lx + 7, ly + 3 + bob, 12, 3)
		c.fill_style = "#ffd88f"
		v.blob(lx + 13, ly + 12 + bob, 5.5, 7.5)
	# smoke from the chimney: puffs rising, swelling, fading
	var r := v.seeded(4400 + i * 31)
	r.next()
	r.next()
	var chx: float = sx + hh.w * (0.22 if r.next() < 0.5 else 0.68) + 6
	var chy: float = top - hh.h * 0.32 - 4
	for p in 5:
		var k: float = fmod(t * 0.25 + p * 0.2 + i * 0.13, 1.0)
		c.fill_style = Color(0.92, 0.9, 0.95, 0.45 * (1.0 - k))
		v.blob(chx + sin(k * 5 + i) * 6 + k * 18, chy - k * 70, 4 + k * 10, 3.5 + k * 8)


# ── framing and light ─────────────────────────────────────────────────────

## the nearest things of all, dark across the bottom of the view: ferns and
## grass blades in the open, spiked fronds in the cave - the board's
## Hollow Knight scenes framed this way
static func foreground(v: View, cave: bool) -> void:
	var c = v.c
	var par := 1.25
	var span: float = v.cam * par
	var ground: float = v.K.FLOOR_Y - v.cam_y * par + 70
	var spacing := 180.0
	var first := int(floorf((span - 200) / spacing))
	var dark := "#061a1e" if cave else "#14261a"
	var rim := Color("#7ff6ff", 0.45) if cave else Color("#ffe9b0", 0.4)
	for cell in range(first, first + int(ceilf((v.W + 400) / spacing)) + 1):
		var r := v.seeded((3911 if cave else 3917) + cell * 7)
		if r.next() < 0.45:
			continue
		var x: float = cell * spacing + r.next() * spacing - span
		var n := 5 + int(r.next() * 6)
		for b in n:
			var bx: float = x + (r.next() - 0.5) * 70
			var hgt: float = 30 + r.next() * 70
			var lean: float = (r.next() - 0.5) * 30
			# each blade twice: a pale copy up and to the side, then the dark
			# blade over it, so its lit edge shows - Hollow Knight's rim light
			for pass_ in 2:
				var o: Vector2 = Vector2(1.6, -1.4) if pass_ == 0 else Vector2.ZERO
				c.fill_style = rim if pass_ == 0 else dark
				c.begin_path()
				c.move_to(bx - 4 + o.x, ground + o.y)
				c.quadratic_curve_to(bx + lean * 0.3 + o.x, ground - hgt * 0.6 + o.y, bx + lean + o.x, ground - hgt + o.y)
				c.quadratic_curve_to(bx + lean * 0.3 + 3 + o.x, ground - hgt * 0.5 + o.y, bx + 4 + o.x, ground + o.y)
				c.close_path()
				c.fill()
		c.fill_style = dark
		v.blob(x, ground + 10, 50, 22)
