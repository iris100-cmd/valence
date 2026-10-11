extends RefCounted
## A canvas gradient: createLinearGradient / createRadialGradient, with
## addColorStop, filled the way the canvas spec fills them.
##
## Linear gradients and radial ones whose two circles share a centre are
## painted with a cached gradient texture and computed UVs — exact, and two
## triangles for a whole screen. A radial gradient whose circles don't share a
## centre (every atom's highlight is one) has no texture equivalent, so its
## shape is subdivided finely and every vertex coloured by the spec's own
## two-circle formula.
##
## Colours interpolate unpremultiplied, which is what Chrome's canvas does:
## a fade to rgba(0,0,0,0) darkens on the way out, and so does this.

var kind := "linear"            # linear | radial
var x0 := 0.0
var y0 := 0.0
var r0 := 0.0
var x1 := 0.0
var y1 := 0.0
var r1 := 0.0
var offsets: Array[float] = []
var colors: Array[Color] = []

static var _textures := {}


static func linear(ax: float, ay: float, bx: float, by: float) -> RefCounted:
	var g = load("res://render/gradient2d.gd").new()
	g.kind = "linear"
	g.x0 = ax; g.y0 = ay; g.x1 = bx; g.y1 = by
	return g


static func radial(ax: float, ay: float, ar: float, bx: float, by: float, br: float) -> RefCounted:
	var g = load("res://render/gradient2d.gd").new()
	g.kind = "radial"
	g.x0 = ax; g.y0 = ay; g.r0 = ar; g.x1 = bx; g.y1 = by; g.r1 = br
	return g


func add_color_stop(t: float, c: Variant) -> void:
	var col: Color = c if c is Color else load("res://render/canvas2d.gd").color(c)
	# keep stops ordered; an equal offset goes after the ones already there
	var i := offsets.size()
	while i > 0 and offsets[i - 1] > t:
		i -= 1
	offsets.insert(i, t)
	colors.insert(i, col)


func concentric() -> bool:
	return kind == "linear" or (is_equal_approx(x0, x1) and is_equal_approx(y0, y1))


## the colour at gradient position t, padded beyond the ends
func sample(t: float) -> Color:
	if offsets.is_empty():
		return Color(0, 0, 0, 0)
	if t <= offsets[0]:
		return colors[0]
	for i in range(1, offsets.size()):
		if t <= offsets[i]:
			var span := offsets[i] - offsets[i - 1]
			var k := 0.0 if span <= 0 else (t - offsets[i - 1]) / span
			return colors[i - 1].lerp(colors[i], k)
	return colors[colors.size() - 1]


## where a point falls in the gradient, per the canvas spec; NAN where a
## two-circle gradient paints nothing
func t_at(p: Vector2) -> float:
	if kind == "linear":
		var d := Vector2(x1 - x0, y1 - y0)
		var dd := d.dot(d)
		return 0.0 if dd == 0 else (p - Vector2(x0, y0)).dot(d) / dd
	var cd := Vector2(x1 - x0, y1 - y0)
	var dr := r1 - r0
	var pd := p - Vector2(x0, y0)
	var a := cd.dot(cd) - dr * dr
	var b := pd.dot(cd) + r0 * dr
	var c := pd.dot(pd) - r0 * r0
	var w := NAN
	if absf(a) < 1e-9:
		if absf(b) > 1e-12:
			w = c / (2.0 * b)
	else:
		var disc := b * b - a * c
		if disc < 0:
			return NAN
		var s := sqrt(disc)
		var wa := (b + s) / a
		var wb := (b - s) / a
		w = maxf(wa, wb)
		if r0 + w * dr < 0:
			w = minf(wa, wb)
	if is_nan(w) or r0 + w * dr < 0:
		return NAN
	return w


func color_at(p: Vector2) -> Color:
	var t := t_at(p)
	return Color(0, 0, 0, 0) if is_nan(t) else sample(t)


# ═══ painting ═════════════════════════════════════════════════════════════

func emit(rid: RID, pts: PackedVector2Array, idx: PackedInt32Array, alpha: float) -> void:
	if concentric():
		_emit_textured(rid, pts, idx, alpha)
	else:
		_emit_subdivided(rid, pts, idx, alpha)


func _emit_textured(rid: RID, pts: PackedVector2Array, idx: PackedInt32Array, alpha: float) -> void:
	var uvs := PackedVector2Array()
	uvs.resize(pts.size())
	if kind == "linear":
		for i in pts.size():
			uvs[i] = Vector2(t_at(pts[i]), 0.5)
	else:
		var c := Vector2(x1, y1)
		var rr := maxf(r1, 1e-6)
		for i in pts.size():
			uvs[i] = Vector2(0.5, 0.5) + (pts[i] - c) / (2.0 * rr)
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(Color(1, 1, 1, alpha))
	RenderingServer.canvas_item_add_triangle_array(rid, idx, pts, cols, uvs, PackedInt32Array(),
		PackedFloat32Array(), _texture().get_rid())


## a texture for these stops, cached: the geometry lives in the UVs, so one
## texture serves every gradient with the same colours
func _texture() -> Texture2D:
	var offs: Array[float] = offsets.duplicate()
	var cols: Array[Color] = colors.duplicate()
	if kind == "radial" and r0 > 0 and r1 > 0:
		# an inner radius: stop t sits at radius r0 + t(r1 - r0), and inside r0
		# the first colour holds
		for i in offs.size():
			offs[i] = (r0 + offs[i] * (r1 - r0)) / r1
		offs.insert(0, 0.0)
		cols.insert(0, cols[0])
	# hashed, not formatted: building a string of every stop on every fill
	# was a measurable share of the frame
	var key := hash([kind, offs, cols])
	if _textures.has(key):
		return _textures[key]
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array(offs)
	grad.colors = PackedColorArray(cols)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	if kind == "linear":
		tex.width = 256
		tex.height = 1
		tex.fill = GradientTexture2D.FILL_LINEAR
		tex.fill_from = Vector2(0, 0.5)
		tex.fill_to = Vector2(1, 0.5)
	else:
		tex.width = 256
		tex.height = 256
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
	_textures[key] = tex
	return tex


func _emit_subdivided(rid: RID, pts: PackedVector2Array, idx: PackedInt32Array, alpha: float) -> void:
	var out_pts := PackedVector2Array()
	var out_idx := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		_split(pts[idx[t]], pts[idx[t + 1]], pts[idx[t + 2]], out_pts, out_idx, 0)
	var cols := PackedColorArray()
	cols.resize(out_pts.size())
	for i in out_pts.size():
		var c := color_at(out_pts[i])
		c.a *= alpha
		cols[i] = c
	RenderingServer.canvas_item_add_triangle_array(rid, out_idx, out_pts, cols)


const MAX_EDGE := 4.0


func _split(a: Vector2, b: Vector2, c: Vector2, pts: PackedVector2Array, idx: PackedInt32Array, depth: int) -> void:
	var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
	if longest <= MAX_EDGE or depth >= 6:
		var n := pts.size()
		pts.append(a)
		pts.append(b)
		pts.append(c)
		idx.append(n)
		idx.append(n + 1)
		idx.append(n + 2)
		return
	var ab := (a + b) / 2
	var bc := (b + c) / 2
	var ca := (c + a) / 2
	_split(a, ab, ca, pts, idx, depth + 1)
	_split(ab, b, bc, pts, idx, depth + 1)
	_split(ca, bc, c, pts, idx, depth + 1)
	_split(ab, bc, ca, pts, idx, depth + 1)
