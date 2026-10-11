extends RefCounted
## Everything a drawing function needs for one frame, plus the shape helpers
## the prototype's drawing functions share (blobPath, smoothThrough, bandPts,
## tuftPts, wavyBand, tufts, plugPath, beam, glow).
##
## The drawing modules in render/paint/ are line-for-line ports of the
## prototype's draw functions. Each starts by unpacking what it uses —
##   var c = v.c; var cam = v.cam; var camY = v.cam_y; var time = v.time ...
## — so the body reads like the original. The same camera convention holds:
## the frame is drawn with ctx.translate(sxo, syo), the background, then
## ctx.translate(0, -camY) for the world, and every world function subtracts
## `cam` from x itself. Anything inside that transform must NOT subtract camY
## again — that's how 37 laser cutters went invisible once.

const Canvas2D := preload("res://render/canvas2d.gd")
const Seeded := preload("res://core/seeded.gd")
const Data := preload("res://core/data.gd")

var c: Canvas2D
var sim                  # core/sim/sim.gd
var cam := 0.0
var cam_y := 0.0
var time := 0.0
var W := 960.0
var H := 540.0
var PAL: Dictionary
var WPAL: Dictionary
var sc: Dictionary       # scenery.json: ceilBands, stals, stalags, mounds, houses, pools, caps, pods, shafts, crystals, motes
var K: Dictionary        # world.json constants: FLOOR_Y, LEDGE_Y, WORKS_Y, TOWN_X0 ...

# Ground detail is generated ONCE in world coordinates and cached, then drawn
# with the camera subtracted — otherwise the grass crawls along with you
# instead of staying put.
static var _band_cache := {}
static var _tuft_cache := {}


func _init(canvas: Canvas2D, s) -> void:
	c = canvas
	sim = s
	sc = Data.scenery()
	PAL = sc.PAL
	WPAL = sc.WPAL
	K = Data.world().constants


## take this frame's camera and clock from the simulation
func frame() -> void:
	cam = sim.cam
	cam_y = sim.cam_y
	time = sim.time
	W = sim.W
	H = sim.H


# ═══ the prototype's little helpers ═══════════════════════════════════════

func seeded(seed: int) -> Seeded:
	return Seeded.new(seed)


## cosmetic randomness (the prototype's rnd, where it only ever moved paint)
func rnd(a: float, b: float) -> float:
	return sim.fx.randf_range(a, b)


static func clamp(v: float, a: float, b: float) -> float:
	return a if v < a else (b if v > b else v)


static func lerp(a: float, b: float, t: float) -> float:
	return a + (b - a) * t


func glow(x: float, y: float, r: float, color: Variant, alpha: float) -> void:
	var g := c.create_radial_gradient(x, y, 0, x, y, r)
	g.add_color_stop(0, color)
	g.add_color_stop(1, "rgba(0,0,0,0)")
	c.save()
	c.global_alpha = alpha
	c.fill_style = g
	c.begin_path()
	c.arc(x, y, r, 0, 6.283)
	c.fill()
	c.restore()


func smooth_through(pts: Array) -> void:
	if pts.is_empty():
		return
	c.line_to(pts[0].x, pts[0].y)
	for i in range(1, pts.size()):
		var a = pts[i - 1]
		var b = pts[i]
		c.quadratic_curve_to(a.x, a.y, (a.x + b.x) / 2, (a.y + b.y) / 2)
	var last = pts[pts.size() - 1]
	c.line_to(last.x, last.y)


## a rounded, blobby silhouette through a set of points
func blob_path(pts: Array, par: float, base_y: float, dy := 0.0) -> void:
	var line: Array = []
	for p in pts:
		var sx: float = p.x - cam * par
		if sx < -420 or sx > W + 420:
			continue
		line.append({"x": sx, "y": p.y - cam_y * par + dy})
	c.begin_path()
	c.move_to(-200, base_y)
	smooth_through(line)
	c.line_to(W + 300, base_y)
	c.close_path()


func band_pts(wx0: float, wx1: float, bottom: float, seed: int, amp: float) -> Array:
	var k := "%d|%d|%s" % [seed, int(floorf(bottom + 0.5)), amp]
	if not _band_cache.has(k):
		var r := seeded(seed)
		var a: Array = []
		var x := wx0
		while x < wx1:
			a.append({"x": x, "y": bottom + (r.next() - 0.5) * amp})
			x += 46
		a.append({"x": wx1, "y": bottom + (r.next() - 0.5) * amp})   # land exactly on the edge
		_band_cache[k] = a
	return _band_cache[k]


func tuft_pts(wx0: float, wx1: float, seed: int) -> Array:
	if not _tuft_cache.has(seed):
		var r := seeded(seed)
		var a: Array = []
		var x := wx0 + 6 + r.next() * 40
		while x < wx1 - 12:
			a.append({"x": x, "h": 4 + r.next() * 6, "w": 6 + r.next() * 5, "lean": (r.next() - 0.5) * 3})
			x += 20 + r.next() * 80
		_tuft_cache[seed] = a
	return _tuft_cache[seed]


## fill a band whose lower edge undulates (world coords in, screen out)
func wavy_band(wx0: float, wx1: float, top: float, bottom: float, seed: int, amp: float) -> void:
	var pts := band_pts(wx0, wx1, bottom, seed, amp)
	# Only the stretch near the screen. The floor of the world is one slab
	# 13,800 wide, and its band as a single shape cost tens of ms a frame.
	# Each piece of the curve depends only on the points either side of it,
	# so cutting three points (138px) beyond each edge of the view leaves
	# every visible pixel exactly where the whole band would put it.
	var w := window(pts)
	var rev: Array = []
	for i in range(w.y, w.x - 1, -1):
		rev.append({"x": pts[i].x - cam, "y": pts[i].y})
	c.begin_path()
	c.move_to((wx0 if w.x == 0 else pts[w.x].x) - cam, top)
	c.line_to((wx1 if w.y == pts.size() - 1 else pts[w.y].x) - cam, top)
	smooth_through(rev)
	c.close_path()
	c.fill()


## the indices of the points of a world-space run that matter to the view:
## everything on screen, and three more each side
func window(pts: Array) -> Vector2i:
	var lo := 0
	var hi := pts.size() - 1
	var left := cam - 140
	var right := cam + W + 140
	while lo < hi and pts[lo + 1].x < left:
		lo += 1
	while hi > lo and pts[hi - 1].x > right:
		hi -= 1
	return Vector2i(lo, hi)


## a run of little grass tufts along a top edge
func tufts(wx0: float, wx1: float, y: float, seed: int) -> void:
	c.fill_style = PAL.grassTop
	for t in tuft_pts(wx0, wx1, seed):
		var sx: float = t.x - cam
		if sx < -20 or sx > W + 20:
			continue
		var tip_x: float = sx + t.w / 2 + t.lean
		c.begin_path()
		c.move_to(sx, y + 1)
		c.quadratic_curve_to(sx + t.w * 0.16, y - t.h * 0.72, tip_x, y - t.h)
		c.quadratic_curve_to(sx + t.w * 0.84, y - t.h * 0.72, sx + t.w, y + 1)
		c.close_path()
		c.fill()


## the outline of the plug filling the seam (see draw_breakables)
func plug_path(sx: float, b: Dictionary) -> void:
	var L := sx
	var R: float = sx + b.w
	var T: float = b.y
	var B: float = b.y + b.h
	c.begin_path()
	c.move_to(L, T + 3)
	c.quadratic_curve_to(L + b.w * 0.3, T - 2, L + b.w * 0.62, T + 2)
	c.quadratic_curve_to(R - 6, T + 4, R, T)
	c.line_to(R, B)
	c.line_to(L, B)
	c.close_path()


## a thin sliver of light: bright in the middle, tapering to nothing
func beam(x: float, y: float, length: float, wid: float, ang: float, col: Variant, alpha: float) -> void:
	c.save()
	c.global_alpha = alpha
	c.translate(x, y)
	c.rotate(ang)
	c.fill_style = col
	c.begin_path()
	c.move_to(-length * 0.5, 0)
	c.quadratic_curve_to(0, -wid, length * 0.5, -wid * 0.16)
	c.quadratic_curve_to(0, wid * 0.5, -length * 0.5, 0)
	c.close_path()
	c.fill()
	c.restore()
