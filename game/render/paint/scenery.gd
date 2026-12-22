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

## One of the cave roof's stalactites, the painted way: rounded and a little
## lumpy, banded with mineral, lit down one side, and no two alike - each
## takes its own shade of the roof's teal, some lean violet, some carry a
## crystal that glows, and some drip.
static func stalactite(v: View, i: int, s: Dictionary, sx: float, ty: float) -> void:
	var c = v.c
	var r := v.seeded(9001 + i * 17)
	var base := Color(Look.COLOURS.get(s.col, s.col))
	var tint := r.next()
	if tint < 0.26:
		base = base.lerp(Color("#5b4f9e"), 0.55)          # some lean violet
	elif tint < 0.38:
		base = base.lerp(Color("#3f8f86"), 0.4)           # some green with damp
	base = base.lightened((r.next() - 0.5) * 0.3) if r.next() < 0.5 else base.darkened(r.next() * 0.15)
	var w: float = s.w
	var L: float = s.len
	var lean: float = (r.next() - 0.5) * w * 0.5
	var bulge: float = 0.85 + r.next() * 0.35
	var tip := Vector2(sx + w * 0.5 + lean, ty + L)
	var tr := maxf(1.2, w * 0.09)
	c.fill_style = base
	c.begin_path()
	c.move_to(sx - 2, ty - 4)
	c.line_to(sx + w + 2, ty - 4)
	c.quadratic_curve_to(sx + w * (0.86 + 0.1 * bulge), ty + L * 0.45, tip.x + tr, tip.y - tr * 1.2)
	c.quadratic_curve_to(tip.x, tip.y + tr * 0.9, tip.x - tr, tip.y - tr * 1.2)
	c.quadratic_curve_to(sx + w * (0.14 - 0.1 * bulge), ty + L * 0.45, sx - 2, ty - 4)
	c.close_path()
	c.fill()
	# the lit side
	c.fill_style = Color(base.lightened(0.28), 0.8)
	c.begin_path()
	c.move_to(sx + w * 0.62, ty)
	c.quadratic_curve_to(sx + w * 0.8, ty + L * 0.45, tip.x + tr * 0.4, tip.y - tr * 1.6)
	c.quadratic_curve_to(sx + w * 0.62, ty + L * 0.5, sx + w * 0.5, ty)
	c.close_path()
	c.fill()
	# mineral bands across it
	c.fill_style = Color(base.darkened(0.25), 0.55)
	for b in 1 + int(r.next() * 3):
		var k: float = 0.15 + r.next() * 0.55
		var half: float = w * 0.5 * (1.0 - k) * bulge
		var cxb: float = sx + w * 0.5 + lean * k
		v.blob(cxb, ty + L * k, half, 1.2 + r.next() * 1.0)
	var feature := r.next()
	if feature < 0.22:
		# a crystal growing out of it, glowing
		var col := Color("#b98cff") if r.next() < 0.5 else Color("#7ff6ff")
		var cp := Vector2(sx + w * (0.3 + r.next() * 0.4), ty + L * (0.3 + r.next() * 0.4))
		v.glow(cp.x, cp.y, 14, col, 0.35)
		c.fill_style = col
		c.begin_path()
		c.move_to(cp.x, cp.y - 5)
		c.line_to(cp.x + 2.5, cp.y)
		c.line_to(cp.x, cp.y + 5)
		c.line_to(cp.x - 2.5, cp.y)
		c.close_path()
		c.fill()
		c.fill_style = Color(1, 1, 1, 0.7)
		c.begin_path()
		c.move_to(cp.x, cp.y - 5)
		c.line_to(cp.x + 2.5, cp.y)
		c.line_to(cp.x, cp.y)
		c.close_path()
		c.fill()
	elif feature < 0.4:
		# a drip, gathering at the tip and falling
		var cycle: float = fmod(v.time * 0.45 + r.next() * 7.0, 1.0)
		var drop := tip + Vector2(0, tr)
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
## willow - its colours from `palettes`, standing on `ground` at x
static func tree(v: View, x: float, ground: float, r, palettes: Array, scale := 1.0) -> void:
	var c = v.c
	var kind: float = r.next()
	var leaves: Array = palettes[int(r.next() * palettes.size()) % palettes.size()]
	var bark: String = BARK[int(r.next() * 3)]
	var tall: float = (200 + r.next() * 160) * scale
	var w: float = (12 + r.next() * 14) * scale
	var top: float = ground - tall
	if kind < 0.3:
		# a layered pine: tiers drooping at the ends, narrowing upward
		_trunk(c, x, ground, top + tall * 0.2, w * 0.7, bark)
		var tiers := 4 + int(r.next() * 3)
		for t in tiers:
			var k := float(t) / tiers
			var ty: float = ground - tall * (0.25 + 0.75 * k)
			var half: float = tall * (0.36 - 0.27 * k)
			for tone in 3:
				c.fill_style = leaves[tone]
				var dy: float = -tone * 4.0 * scale
				var hw: float = half * (1.0 - tone * 0.18)
				c.begin_path()
				c.move_to(x - hw, ty + 8 * scale + dy)
				c.quadratic_curve_to(x - hw * 0.5, ty - 6 * scale + dy, x, ty - tall * 0.16 + dy)
				c.quadratic_curve_to(x + hw * 0.5, ty - 6 * scale + dy, x + hw, ty + 8 * scale + dy)
				c.quadratic_curve_to(x, ty + dy, x - hw, ty + 8 * scale + dy)
				c.close_path()
				c.fill()
	elif kind < 0.5:
		# a slender birch: pale and marked, a small airy crown
		_trunk(c, x, ground, top + 30, w * 0.55, BARK[3])
		c.fill_style = "#3d3a40"
		for m in 6:
			c.fill_rect(x - w * 0.25, ground - tall * (0.1 + m * 0.13), w * 0.3, 2)
		for tone in 3:
			c.fill_style = leaves[tone]
			var rr := v.seeded(int(x) * 5 + tone)
			for i in 7 - tone * 2:
				v.blob(x + (rr.next() - 0.5) * tall * 0.32, top + (rr.next() - 0.3) * tall * 0.25 - tone * 6 * scale,
					tall * (0.07 + rr.next() * 0.05), tall * (0.06 + rr.next() * 0.04))
	elif kind < 0.7:
		# a willow: a round head with a curtain hanging from it
		_trunk(c, x, ground, top + 40, w, bark)
		var crown: float = tall * 0.3
		c.fill_style = leaves[0]
		for i in 9:
			var vx: float = x - crown + i * crown * 0.25
			var vl: float = crown * (0.9 + 0.5 * sin(i * 1.7))
			c.fill_rect(vx, top, 3 * scale, vl)
			v.blob(vx + 1.5 * scale, top + vl, 3 * scale, 4 * scale)
		for tone in 3:
			c.fill_style = leaves[tone]
			v.blob(x, top - tone * 6 * scale, crown * (1.0 - tone * 0.22), crown * (0.55 - tone * 0.12))
	else:
		# round: a heavy crown in clumps, dark underneath, lit on top
		_trunk(c, x, ground, top + 40, w, bark)
		var crown: float = tall * 0.28
		for tone in 3:
			c.fill_style = leaves[tone]
			var rr := v.seeded(int(x) * 7 + tone)
			for i in 6:
				var ox: float = (rr.next() - 0.5) * crown * 1.5 + tone * crown * 0.1
				var oy: float = (rr.next() - 0.6) * crown * 0.6 - tone * crown * 0.18
				v.blob(x + ox, top + oy, crown * (0.42 + rr.next() * 0.2) * (1.0 - tone * 0.18),
					crown * (0.34 + rr.next() * 0.15) * (1.0 - tone * 0.18))
		c.fill_style = leaves[0]
		for i in 3:
			c.fill_rect(x + (r.next() - 0.5) * crown * 1.2, top + crown * 0.2, 2, 30 + r.next() * 60)


static func _trunk(c, x: float, ground: float, top: float, w: float, col: String) -> void:
	c.fill_style = col
	c.begin_path()
	c.move_to(x - w * 1.3, ground)
	c.quadratic_curve_to(x - w * 0.5, ground - 30, x - w * 0.5, ground - 60)
	c.line_to(x - w * 0.4, top)
	c.line_to(x + w * 0.4, top)
	c.line_to(x + w * 0.5, ground - 60)
	c.quadratic_curve_to(x + w * 0.5, ground - 30, x + w * 1.4, ground)
	c.close_path()
	c.fill()
	# the shadowed side of it
	c.fill_style = Color(0, 0, 0, 0.18)
	c.begin_path()
	c.move_to(x - w * 1.3, ground)
	c.quadratic_curve_to(x - w * 0.5, ground - 30, x - w * 0.5, ground - 60)
	c.line_to(x - w * 0.4, top)
	c.line_to(x - w * 0.05, top)
	c.line_to(x - w * 0.1, ground)
	c.close_path()
	c.fill()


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
	c.fill()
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
		c.fill()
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
	c.fill()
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
	c.fill_style = "#061a1e" if cave else "#14261a"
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
			c.begin_path()
			c.move_to(bx - 4, ground)
			c.quadratic_curve_to(bx + lean * 0.3, ground - hgt * 0.6, bx + lean, ground - hgt)
			c.quadratic_curve_to(bx + lean * 0.3 + 3, ground - hgt * 0.5, bx + 4, ground)
			c.close_path()
			c.fill()
		v.blob(x, ground + 10, 50, 22)
