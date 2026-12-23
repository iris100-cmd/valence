extends RefCounted
## A stand-in for the browser's CanvasRenderingContext2D, drawing through
## Godot's RenderingServer.
##
## Why: the prototype's look is ~1,200 lines of canvas calls. With this, they
## port nearly line for line — ctx.fillRect(...) becomes c.fill_rect(...) —
## which keeps the port faithful and lets anyone hold the two side by side.
## Only what the prototype actually uses is here:
##
##   paths     begin_path move_to line_to quadratic_curve_to arc ellipse rect close_path
##   painting  fill stroke fill_rect stroke_rect fill_text, clip
##   state     save restore translate rotate scale, fill_style stroke_style
##             line_width line_cap global_alpha font text_align shadow_color shadow_blur
##             global_composite_operation ('source-over', 'lighter', 'saturation')
##   gradients create_linear_gradient create_radial_gradient (add_color_stop)
##
## Semantics follow the canvas spec where it matters: path points are fixed
## by the transform in force when they're added; save/restore covers the
## transform, styles, alpha and clip; arcs sweep clockwise unless told otherwise.
## Known differences: edges aren't antialiased, canvas shadows are a soft
## radial halo here rather than a true blur, and a fill with several
## overlapping subpaths paints the overlap twice.
##
## Blend modes: one canvas item can only blend one way, so changing
## global_composite_operation moves drawing onto a fresh child item that
## blends the new way, and changing it back moves on again (back onto the
## node's own item would draw *under* what the child holds). Only the memory
## uses this - 'saturation' to drain the room, 'lighter' for the light behind
## her. begin_frame() empties the children; the node's own item Godot empties.
##
## Fills go out together. Every fill used to be its own triangle array, and
## the renderer makes a vertex buffer and a draw call for each one: 700 to 850
## a frame at Firstlight and on the roads, which is what made drawing with a
## real window cost twice what it costs headless. Now plain fills that follow
## one another are gathered into one array (triangles in one array paint in
## the order they're listed, so nothing changes on screen) and handed over
## when anything else is drawn, the item changes, or the frame ends - so a
## frame must end with flush(), which Frame.paint and Screen.paint do.
##
## Kept drawing: keep() draws something once into a canvas item of its own and
## from then on only puts that item back in its place in the order, moved.
## The world's ground is drawn this way (View.kept); see there for why.
##
## A radial gradient whose two circles don't share a centre (every atom's
## highlight) is worked out per pixel by a shader (TWO_CIRCLE below) on an
## item of its own. Doing it on the CPU - cutting the shape into 4px
## triangles and colouring every corner by the canvas spec's formula - cost
## 2.6ms of the player's 3 every frame.

const Gradient2D := preload("res://render/gradient2d.gd")
const Fonts := preload("res://render/fonts.gd")

## switches for measuring each saving against the drawing without it
## (tools/shots.js photographs both ways): kept drawing, and the gradient shader
static var keeping := true
static var shading := true

var _item: CanvasItem
var _rid: RID                   # where drawing goes now
var _base: RID                  # the node's own item
var _layers: Array[RID] = []    # child items for composite changes, reused frame to frame
var _layer_i := 0               # how many are in use this frame
var order := 0                  # the next child item's place in the drawing order, this frame
var _on := "plain"              # what the item drawing goes to is for: "plain", or "two-circle" gradients
var _fresh := false             # something kept was put in the order after it: draw on a new one

# the fills waiting to go out together (see above)
var _bp := PackedVector2Array()
var _bc := PackedColorArray()
var _bi := PackedInt32Array()

# kept drawing
var _kept := {}                 # key -> {rid, movable, last}
var _placed: Array[RID] = []    # what was put in the order this frame
var _frame := 0
var _recording := false         # drawing into a kept item: everything stays on it
var _movable := true            # and nothing drawn so far depends on where it lands on the pixel grid

## The painted look's recolouring (render/look.gd): rgb → Color. A colour
## drawn that's in it, by its rgb, is drawn as the map says, with its own
## alpha. Empty for the prototype's look.
var recolour := {}

## counted for the tests, since begin_frame: commands handed to the
## RenderingServer, and shapes drawn into the frame (not into a kept item)
var commands := 0
var drawn := 0

# state
var fill_style: Variant = Color.BLACK     # Color, "#rrggbb", "rgba(...)" or a Gradient2D
var stroke_style: Variant = Color.BLACK
var line_width := 1.0
var line_cap := "butt"
var global_alpha := 1.0
var _dash: Array = []          # setLineDash: on, off, on, off … in user units
## a test's probe: when an Array, every fill and stroke adds [what, device-space bounds, colour]
var trace: Variant = null
var font := "10px sans-serif"
var text_align := "left"
var shadow_color: Variant = Color(0, 0, 0, 0)
var shadow_blur := 0.0
var shadow_offset_x := 0.0         # (device pixels, as the canvas has them: the transform doesn't move a shadow)
var shadow_offset_y := 0.0
var global_composite_operation: String:
	get:
		return _op
	set(v):
		if v != _op:
			_op = v
			if _recording:
				push_error("canvas2d: a kept drawing can't change how it blends")
				return
			_on = "plain"
			_next_layer()
var _op := "source-over"
var _xf := Transform2D.IDENTITY
var _clip: PackedVector2Array = PackedVector2Array()   # device space; empty = none
var _clip_box := Rect2()          # its bounds
var _clip_is_box := false         # and whether it IS that box (every clip the prototype makes is a rect)
var _stack: Array = []

# the path being built, in device space
var _subpaths: Array = []       # of {"pts": PackedVector2Array, "closed": bool}
var _cur: Dictionary = {}

static var _colors := {}        # parsed color strings
static var _font_cache := {}
static var _blends := {}        # composite op -> ShaderMaterial


func _init(item: CanvasItem) -> void:
	_item = item
	_base = item.get_canvas_item()
	_rid = _base


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for r in _layers:
			RenderingServer.free_rid(r)
		for k in _kept:
			RenderingServer.free_rid(_kept[k].rid)


## start a frame: back on the node's own item, the composite children empty,
## nothing kept in the order yet
func begin_frame() -> void:
	_op = "source-over"
	order = 0
	for i in _layer_i:
		RenderingServer.canvas_item_clear(_layers[i])
	_layer_i = 0
	_rid = _base
	_on = "plain"
	_fresh = false
	commands = 0
	drawn = 0
	_bp.clear()
	_bc.clear()
	_bi.clear()
	for r in _placed:
		RenderingServer.canvas_item_set_visible(r, false)
	_placed.clear()
	_frame += 1
	# what hasn't been on screen for ten seconds goes (the map editor makes a
	# new piece of ground for every change you make); looked at once a second
	if _frame % 60 == 0:
		for k in _kept.keys():
			if _kept[k].last < _frame - 600:
				RenderingServer.free_rid(_kept[k].rid)
				_kept.erase(k)


## the frame is drawn: hand over the fills still waiting
func flush() -> void:
	_flush()


## carry on drawing in a fresh child item, after whatever was just placed
func next_layer() -> void:
	_next_layer()


func _next_layer() -> void:
	_flush()
	_fresh = false
	if _layer_i == _layers.size():
		var r := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(r, _base)
		_layers.append(r)
	_rid = _layers[_layer_i]
	RenderingServer.canvas_item_set_draw_index(_rid, order)
	order += 1
	_layer_i += 1
	RenderingServer.canvas_item_set_material(_rid, _two_circle().get_rid() if _on == "two-circle" else _blend(_op))


## The item the next thing drawn goes on, for anything that isn't a plain
## fill: the fills waiting go out first, so the order holds. (ui/css.gd draws
## its glyphs through this too.)
func out(kind := "plain") -> RID:
	var r := _target(kind)
	_flush()
	commands += 1
	return r


func _target(kind: String) -> RID:
	if not _recording and (_fresh or kind != _on):
		_on = kind
		_next_layer()
	return _rid


func _flush() -> void:
	if _bi.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(_rid, _bi, _bp, _bc)
	commands += 1
	_bp.clear()
	_bc.clear()
	_bi.clear()


## a plain fill joins the ones waiting
func _batch(pts: PackedVector2Array, idx: PackedInt32Array, col: Color) -> void:
	_target("plain")
	if _bp.size() > 60000:
		_flush()
	var base := _bp.size()
	_bp.append_array(pts)
	var cs := PackedColorArray()
	cs.resize(pts.size())
	cs.fill(col)
	_bc.append_array(cs)
	if base == 0:
		_bi.append_array(idx)
		return
	var at := _bi.size()
	_bi.resize(at + idx.size())
	for i in idx.size():
		_bi[at + i] = idx[i] + base


# ═══ kept drawing ═════════════════════════════════════════════════════════

## Draw `fn` into `rid` instead of the frame, with nothing leaving it for a
## layer of its own. Returns whether what was drawn can be moved off the
## pixel grid it was drawn on and still be what the canvas would have drawn
## there: lines drawn as exact pixel coverage, and text, can't.
func record(rid: RID, fn: Callable) -> bool:
	_flush()
	var keep := [_rid, _on, _fresh, _recording, _movable]
	_rid = rid
	_recording = true
	_movable = true
	fn.call()
	_flush()
	var movable := _movable
	_rid = keep[0]; _on = keep[1]; _fresh = keep[2]; _recording = keep[3]; _movable = keep[4]
	return movable


## Draw `fn` once - from the origin, with no clip - into an item of its own,
## and from then on put that item in the order wherever it's asked for,
## moved by `at` on top of the transform in force. Returns false if it can't
## be kept (see record), or keeping is off: the caller draws it as it is.
func keep(key: Variant, fn: Callable, at: Transform2D, alpha := 1.0) -> bool:
	if not keeping or trace != null or _recording:
		return false
	var k: Variant = _kept.get(key)
	if k == null:
		var r := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(r, _base)
		RenderingServer.canvas_item_set_visible(r, false)
		save()
		_xf = Transform2D.IDENTITY
		global_alpha = 1.0
		_clip = PackedVector2Array()
		_clip_box = Rect2()
		_clip_is_box = false
		var movable := record(r, fn)
		restore()
		if not movable:
			RenderingServer.canvas_item_clear(r)
		k = {"rid": r, "movable": movable, "last": 0}
		_kept[key] = k
	k.last = _frame
	if not k.movable:
		return false
	place(k.rid, _xf * at)
	# (`alpha` fades it as a whole: drawn at full, shown at this)
	RenderingServer.canvas_item_set_modulate(k.rid, Color(1, 1, 1, alpha))
	return true


## put a kept item in the order here, where `xf` puts it; anything drawn
## after goes in front of it
func place(rid: RID, xf := Transform2D.IDENTITY) -> void:
	_flush()
	RenderingServer.canvas_item_set_transform(rid, xf)
	RenderingServer.canvas_item_set_visible(rid, true)
	RenderingServer.canvas_item_set_draw_index(rid, order)
	order += 1
	_placed.append(rid)
	_fresh = true


## the canvas spec's blends over an opaque backdrop: mix(backdrop,
## B(backdrop, source), source alpha). 'lighter' is plain addition;
## 'saturation' is SetLum(SetSat(backdrop, Sat(source)), Lum(backdrop)) -
## with the grey the prototype uses, the backdrop's luminosity and no colour.
static func _blend(op: String) -> RID:
	if op == "source-over":
		return RID()
	if not _blends.has(op):
		var code := ""
		match op:
			"lighter":
				code = "shader_type canvas_item;\nrender_mode blend_add;\n"
			"multiply":
				# (the painted look's grades: the source's rgb times what's there)
				code = "shader_type canvas_item;\nrender_mode blend_mul;\n"
			"saturation":
				code = SATURATION
			_:
				push_error("canvas2d: no composite op %s" % op)
				return RID()
		# resources rather than bare RIDs, so they're freed with the script
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = code
		_blends[op] = m
	return _blends[op].get_rid()


static var _two_circle_mat: ShaderMaterial


static func _two_circle() -> ShaderMaterial:
	if _two_circle_mat == null:
		_two_circle_mat = ShaderMaterial.new()
		_two_circle_mat.shader = Shader.new()
		_two_circle_mat.shader.code = TWO_CIRCLE
	return _two_circle_mat


## The canvas spec's radial gradient between two circles, for every pixel:
## the largest w for which the pixel lies on the circle w of the way from the
## first to the second, with a radius that isn't negative; nothing where there
## is none. (Gradient2D.t_at is the same formula, on the CPU.) Each vertex
## brings its point in a frame where the first circle's centre is 0 and the
## second's is (1, 0) as UV, and in its colour the first radius, the change
## in radius - both in that frame's units - and the alpha. Vertex colours
## reach a shader as floats, unclamped: measured, in the Compatibility
## renderer. TEXTURE is the stops, 256 across, texel i at offset i / 255.
const TWO_CIRCLE := """shader_type canvas_item;
varying vec4 g;
void vertex() {
	g = COLOR;
}
void fragment() {
	float r0 = g.r;
	float dr = g.g;
	vec2 p = UV;
	float a = 1.0 - dr * dr;
	float b = p.x + r0 * dr;
	float c = dot(p, p) - r0 * r0;
	float w = 0.0;
	bool paint = true;
	if (abs(a) < 1e-9) {
		paint = abs(b) > 1e-12;
		w = paint ? c / (2.0 * b) : 0.0;
	} else {
		float disc = b * b - a * c;
		paint = disc >= 0.0;
		float s = sqrt(max(disc, 0.0));
		float wa = (b + s) / a;
		float wb = (b - s) / a;
		w = max(wa, wb);
		if (r0 + w * dr < 0.0) {
			w = min(wa, wb);
		}
	}
	paint = paint && r0 + w * dr >= 0.0;
	float px = TEXTURE_PIXEL_SIZE.x;
	vec4 col = texture(TEXTURE, vec2(clamp(w, 0.0, 1.0) * (1.0 - px) + 0.5 * px, 0.5));
	COLOR = paint ? vec4(col.rgb, col.a * g.b) : vec4(0.0);
}
"""


const SATURATION := """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
void fragment() {
	vec3 b = texture(screen, SCREEN_UV).rgb;
	vec3 s = COLOR.rgb;
	float sat = max(max(s.r, s.g), s.b) - min(min(s.r, s.g), s.b);
	float bmin = min(min(b.r, b.g), b.b);
	float bsat = max(max(b.r, b.g), b.b) - bmin;
	vec3 c = bsat > 0.0 ? (b - bmin) * sat / bsat : vec3(0.0);
	c += dot(b, vec3(0.3, 0.59, 0.11)) - dot(c, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(clamp(c, 0.0, 1.0), COLOR.a);
}
"""


# ═══ state ════════════════════════════════════════════════════════════════

func save() -> void:
	_stack.append([fill_style, stroke_style, line_width, line_cap, global_alpha, font, text_align,
		shadow_color, shadow_blur, _xf, _clip, _clip_box, _clip_is_box, global_composite_operation,
		shadow_offset_x, shadow_offset_y, _dash])


func restore() -> void:
	if _stack.is_empty():
		return
	var s: Array = _stack.pop_back()
	fill_style = s[0]; stroke_style = s[1]; line_width = s[2]; line_cap = s[3]
	global_alpha = s[4]; font = s[5]; text_align = s[6]; shadow_color = s[7]
	shadow_blur = s[8]; _xf = s[9]; _clip = s[10]; _clip_box = s[11]; _clip_is_box = s[12]
	global_composite_operation = s[13]
	shadow_offset_x = s[14]
	shadow_offset_y = s[15]
	_dash = s[16]


## the canvas's setLineDash: an odd list is used twice over, as the spec says
func set_line_dash(segments: Array) -> void:
	for v in segments:
		if v < 0 or is_nan(v) or is_inf(v):
			return                  # the spec ignores the whole call
	_dash = segments + segments if segments.size() % 2 else segments.duplicate()
	if _dash.reduce(func(a, b): return a + b, 0.0) <= 0:
		_dash = []


func translate(x: float, y: float) -> void:
	_xf = _xf * Transform2D(0.0, Vector2(x, y))


func rotate(a: float) -> void:
	_xf = _xf * Transform2D(a, Vector2.ZERO)


func scale(sx: float, sy: float) -> void:
	_xf = _xf * Transform2D(Vector2(sx, 0), Vector2(0, sy), Vector2.ZERO)


func set_transform_identity() -> void:
	_xf = Transform2D.IDENTITY


func get_transform() -> Transform2D:
	return _xf


# ═══ colours ══════════════════════════════════════════════════════════════

static func color(v: Variant) -> Color:
	if v is Color:
		return v
	var s: String = v
	if _colors.has(s):
		return _colors[s]
	var c := Color.BLACK
	if s.begins_with("#"):
		c = Color.html(s)
	elif s.begins_with("rgb"):
		var inner := s.substr(s.find("(") + 1, s.rfind(")") - s.find("(") - 1)
		var p := inner.split(",")
		c = Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0,
			float(p[3]) if p.size() > 3 else 1.0)
	else:
		c = Color.from_string(s, Color.BLACK)
	_colors[s] = c
	return c


static func rgba(r: float, g: float, b: float, a: float) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


# ═══ paths ════════════════════════════════════════════════════════════════

func begin_path() -> void:
	_subpaths = []
	_cur = {}


func _start(p: Vector2) -> void:
	_cur = {"pts": PackedVector2Array([p]), "closed": false}
	_subpaths.append(_cur)


func _add(p: Vector2) -> void:
	if _cur.is_empty():
		_start(p)
	else:
		_cur.pts.append(p)


func move_to(x: float, y: float) -> void:
	_start(_xf * Vector2(x, y))


func line_to(x: float, y: float) -> void:
	_add(_xf * Vector2(x, y))


func close_path() -> void:
	if _cur.is_empty():
		return
	_cur.closed = true
	var first: Vector2 = _cur.pts[0]
	_start(first)
	# a closed subpath's restart point is not a shape of its own
	_cur.pts = PackedVector2Array([first])


func quadratic_curve_to(cpx: float, cpy: float, x: float, y: float) -> void:
	var p1 := _xf * Vector2(cpx, cpy)
	var p2 := _xf * Vector2(x, y)
	if _cur.is_empty():
		_start(p1)
	var p0: Vector2 = _cur.pts[_cur.pts.size() - 1]
	# as many segments as the bend needs to stay within a quarter pixel of the
	# true curve: a quadratic strays |p0 - 2p1 + p2| / 4n² from its chords.
	# (Splitting by length instead put thousands of points into a gentle hill.)
	var bend := (p0 - 2.0 * p1 + p2).length()
	var n := clampi(int(ceil(sqrt(bend))), 1, 32)
	for i in range(1, n + 1):
		var t := float(i) / n
		var u := 1.0 - t
		_cur.pts.append(p0 * (u * u) + p1 * (2.0 * u * t) + p2 * (t * t))


func rect(x: float, y: float, w: float, h: float) -> void:
	move_to(x, y)
	line_to(x + w, y)
	line_to(x + w, y + h)
	line_to(x, y + h)
	close_path()


func arc(x: float, y: float, r: float, a0: float, a1: float, ccw := false) -> void:
	ellipse(x, y, r, r, 0.0, a0, a1, ccw)


func ellipse(x: float, y: float, rx: float, ry: float, rot: float, a0: float, a1: float, ccw := false) -> void:
	var sweep := _sweep(a0, a1, ccw)
	var scale_k := sqrt(absf(_xf.determinant()))
	var r := maxf(rx, ry) * scale_k
	var n := 8
	if r > 0.5:
		var step := 2.0 * acos(clampf(1.0 - 0.25 / r, -1.0, 1.0))
		n = clampi(int(ceil(absf(sweep) / maxf(step, 0.02))), 4, 160)
	var cr := cos(rot)
	var sr := sin(rot)
	for i in range(n + 1):
		var a := a0 + sweep * float(i) / n
		var ex := cos(a) * rx
		var ey := sin(a) * ry
		var p := _xf * Vector2(x + ex * cr - ey * sr, y + ex * sr + ey * cr)
		# the canvas joins an arc to whatever came before it with a straight line
		if i == 0 and _cur.is_empty():
			_start(p)
		else:
			_add(p)


## how far an arc turns, per the canvas spec
static func _sweep(a0: float, a1: float, ccw: bool) -> float:
	if not ccw and a1 - a0 >= TAU:
		return TAU
	if ccw and a0 - a1 >= TAU:
		return -TAU
	var d := fmod(a1 - a0, TAU)
	if not ccw:
		return d + TAU if d < 0 else d
	return d - TAU if d > 0 else d


# ═══ painting ═════════════════════════════════════════════════════════════

func fill() -> void:
	for sp in _subpaths:
		if sp.pts.size() >= 3:
			_fill_poly(sp.pts, fill_style)


## a closed shape given whole, as points: one native transform instead of a
## move_to and a line_to per point (the painted look's people are built of
## a hundred-odd shapes a frame, and building them point by point in script
## cost 6ms)
func fill_points(pts: PackedVector2Array) -> void:
	if pts.size() >= 3:
		_fill_poly(_xf * pts, fill_style)


## The painted look's line work: the current path filled, with an ink line
## `width` wide round the outside of it - the shape grown by the width and
## filled in `ink` first, then the shape over it. (The board's illustrated
## forests and Hollow Knight both draw every shape this way.)
func fill_lined(ink: Variant, width: float) -> void:
	var k := sqrt(absf(_xf.determinant()))
	for sp in _subpaths:
		if sp.pts.size() < 3:
			continue
		for grown in Geometry2D.offset_polygon(sp.pts, width * k, Geometry2D.JOIN_ROUND):
			_fill_poly(grown, ink)
		_fill_poly(sp.pts, fill_style)


## fill_points with its ink line round it (see fill_lined)
func fill_points_lined(pts: PackedVector2Array, ink: Variant, width: float) -> void:
	if pts.size() < 3:
		return
	var dev := _xf * pts
	var k := sqrt(absf(_xf.determinant()))
	for grown in Geometry2D.offset_polygon(dev, width * k, Geometry2D.JOIN_ROUND):
		_fill_poly(grown, ink)
	_fill_poly(dev, fill_style)


func fill_rect(x: float, y: float, w: float, h: float) -> void:
	var poly := PackedVector2Array([_xf * Vector2(x, y), _xf * Vector2(x + w, y),
		_xf * Vector2(x + w, y + h), _xf * Vector2(x, y + h)])
	_fill_poly(poly, fill_style, true)


func stroke_rect(x: float, y: float, w: float, h: float) -> void:
	# axis-aligned and unclipped, the way every card and panel is: four bands,
	# each drawn with the canvas's exact pixel coverage (a 2.2px line on a
	# half-pixel is one solid pixel and two faint ones, not three solid)
	if _dash.is_empty() and _clip.is_empty() and _xf.x.y == 0 and _xf.y.x == 0 and not (stroke_style is Gradient2D):
		var col := _style_color(stroke_style)
		if col.a <= 0.0:
			return
		var a := _xf * Vector2(x, y)
		var b := _xf * Vector2(x + w, y + h)
		var lo := a.min(b)
		var hi := a.max(b)
		var hw := line_width * absf(_xf.x.x) / 2
		if trace != null:
			trace.append(["stroke", Rect2(lo, hi - lo), col])
		_cover_rect(lo.x - hw, lo.y - hw, hi.x + hw, lo.y + hw, col)          # top
		_cover_rect(lo.x - hw, hi.y - hw, hi.x + hw, hi.y + hw, col)          # bottom
		_cover_rect(lo.x - hw, lo.y + hw, lo.x + hw, hi.y - hw, col)          # left
		_cover_rect(hi.x - hw, lo.y + hw, hi.x + hw, hi.y - hw, col)          # right
		return
	var pts := PackedVector2Array([_xf * Vector2(x, y), _xf * Vector2(x + w, y),
		_xf * Vector2(x + w, y + h), _xf * Vector2(x, y + h), _xf * Vector2(x, y)])
	_stroke_pts(pts, true)


## a device-space rectangle with fractional edges, filled the way the canvas
## rasterises it: whole pixels solid, the pixels an edge passes through at the
## fraction it covers (corners at the product)
func _cover_rect(x0: float, y0: float, x1: float, y1: float, col: Color) -> void:
	if x1 <= x0 or y1 <= y0:
		return
	_movable = false            # the coverage is worked out for these pixels, and only these
	var xs := _cover_spans(x0, x1)
	var ys := _cover_spans(y0, y1)
	for sx in xs:
		for sy in ys:
			var k: float = sx[2] * sy[2]
			if k <= 0.002:
				continue
			_batch(PackedVector2Array([Vector2(sx[0], sy[0]), Vector2(sx[1], sy[0]), Vector2(sx[1], sy[1]),
				Vector2(sx[0], sy[1])]), QUAD, Color(col, col.a * k))


static var QUAD := PackedInt32Array([0, 1, 2, 0, 2, 3])


## [from, to, coverage] runs along one axis: a partial pixel, the whole ones, a partial pixel
static func _cover_spans(a: float, b: float) -> Array:
	var fa := floorf(a)
	var cb := ceilf(b)
	if cb - fa <= 1.0:
		return [[fa, fa + 1.0, b - a]]
	var out: Array = []
	var ia := ceilf(a)
	var ib := floorf(b)
	if ia > a:
		out.append([fa, ia, ia - a])
	if ib > ia:
		out.append([ia, ib, 1.0])
	if b > ib:
		out.append([ib, ib + 1.0, b - ib])
	return out


func stroke() -> void:
	for sp in _subpaths:
		if sp.pts.size() < 2:
			continue
		var pts: PackedVector2Array = sp.pts
		if sp.closed:
			pts = pts.duplicate()
			pts.append(pts[0])
		_stroke_pts(pts, sp.closed)


## the current path becomes the clip, intersected with any clip already in force
func clip() -> void:
	var poly := PackedVector2Array()
	for sp in _subpaths:
		if sp.pts.size() >= 3:
			poly = sp.pts
			break
	if poly.is_empty():
		return
	if _clip.is_empty():
		_clip = poly
	else:
		var r := Geometry2D.intersect_polygons(_clip, poly)
		_clip = r[0] if r.size() else PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	_clip_box = _bounds(_clip)
	_clip_is_box = _clip.size() == 4 and _is_axis_rect(_clip)


static func _bounds(pts: PackedVector2Array) -> Rect2:
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	return Rect2(lo, hi - lo)


static func _is_axis_rect(q: PackedVector2Array) -> bool:
	for i in 4:
		var a := q[i]
		var b := q[(i + 1) % 4]
		if not (is_equal_approx(a.x, b.x) or is_equal_approx(a.y, b.y)):
			return false
	return true


func fill_text(text: String, x: float, y: float) -> void:
	var fs: Array = _font_of(font)
	var f: Font = fs[0]
	var size: int = fs[1]
	var p := _xf * Vector2(x, y)
	var width := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if text_align == "center":
		p.x -= width / 2
	elif text_align == "right" or text_align == "end":
		p.x -= width
	var col := _style_color(fill_style)
	_movable = false            # glyphs are placed on the pixel grid
	if shadow_blur > 0 and color(shadow_color).a > 0:
		_text_shadow(f, p, text, size)
	# straight to the canvas item, so it works outside a node's _draw() too
	f.draw_string(out(), p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## A blurred copy of the letters under them, as the canvas's shadowBlur draws
## one: the text convolved with a Gaussian (sigma = blur / 2), done by
## sampling the kernel — faint copies of the text on a grid a third of sigma
## apart, out to 2.2 sigma, each weighted by the kernel there. Neighbouring
## strokes add up under it into a cloud, as they do in the browser. (Rings of
## outlines made a thin halo; a few offset copies came out blotchy; the polygon
## shadow's round halo would put a disc behind a word.) Only the pull card's
## big symbol has one, so the hundred-odd draws cost nothing that matters.
func _text_shadow(f: Font, p: Vector2, text: String, size: int) -> void:
	var sc := color(shadow_color)
	var sigma := shadow_blur * sqrt(absf(_xf.determinant())) / 2
	var key := [sigma, sc.a]
	var taps: Array = _blur_taps.get(key, [])
	if taps.is_empty():
		var step := sigma / 3.0
		var reach := 2.2 * sigma
		var n := int(ceilf(reach / step))
		var total := 0.0
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var o := Vector2(i, j) * step
				if o.length() > reach:
					continue
				var w := exp(-o.length_squared() / (2 * sigma * sigma))
				taps.append([o, w])
				total += w
		for t in taps:
			t[1] /= total
		_blur_taps[key] = taps
	var a := sc.a * global_alpha
	var off := Vector2(shadow_offset_x, shadow_offset_y)
	var r := out()
	for t in taps:
		f.draw_string(r, p + off + t[0], text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(sc, a * t[1]))


static var _blur_taps := {}


static func _erf(x: float) -> float:
	return 1.0 - _erfc(x)


static func _erfc(x: float) -> float:
	# Abramowitz & Stegun 7.1.26, good to 1e-7 — plenty for a glow
	var t := 1.0 / (1.0 + 0.3275911 * absf(x))
	var y := t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429)))) * exp(-x * x)
	return y if x >= 0 else 2.0 - y


## A CSS font string — '600 20px "Chakra Petch", sans-serif' — as the face
## and size the prototype's browser drew it with. (Until the pull card, every
## canvas word was a tiny map label and the stand-in used Godot's own font for
## all of them; the card's line of prose came out 9% wider than the
## prototype's and the screenshot comparison failed it.)
static func _font_of(css: String) -> Array:
	if _font_cache.has(css):
		return _font_cache[css]
	var size := 10
	var m := RegEx.create_from_string("(\\d+(?:\\.\\d+)?)px").search(css)
	if m:
		size = int(float(m.get_string(1)))
	var weight := 400
	var w := RegEx.create_from_string("^\\s*(\\d{3}|bold)\\b").search(css)
	if w:
		weight = 700 if w.get_string(1) == "bold" else int(w.get_string(1))
	var name := "plex-sans"
	if css.contains("Chakra Petch"):
		name = "chakra-%d" % (700 if weight >= 700 else 600 if weight >= 600 else 400)
	elif css.contains("IBM Plex Mono") or css.contains("monospace"):
		name = "plex-mono-%d" % (600 if weight >= 600 else 400)
	var out := [Fonts.face(name, size, 0.0, weight), size]
	_font_cache[css] = out
	return out


# ═══ the work ═════════════════════════════════════════════════════════════

## a fill's colour for the trace: a gradient as its stops and where it lies
func _traced(style: Variant) -> Variant:
	if style is Gradient2D:
		var g: Gradient2D = style
		return [g.kind, g.x0, g.y0, g.r0, g.x1, g.y1, g.r1, g.offsets, g.colors, global_alpha]
	return _style_color(style)


func _style_color(style: Variant) -> Color:
	var c := _graded(color(style)) if not (style is Gradient2D) else Color.WHITE
	c.a *= global_alpha
	return c


func _graded(c: Color) -> Color:
	if recolour.is_empty():
		return c
	var to: Variant = recolour.get(Color(c.r, c.g, c.b).to_rgba32())
	return c if to == null else Color(to.r, to.g, to.b, c.a)


func _fill_poly(poly: PackedVector2Array, style: Variant, convex_quad := false) -> void:
	if not _recording:
		drawn += 1
	if trace != null:
		trace.append(["fill", _bounds(poly), _traced(style)])
	var polys: Array = [poly]
	if not _clip.is_empty():
		var box := _bounds(poly)
		if not box.intersects(_clip_box):
			return                                   # wholly outside the clip
		if not (_clip_is_box and _clip_box.grow(0.001).encloses(box)):
			polys = Geometry2D.intersect_polygons(poly, _clip)
			convex_quad = false
	for pg in polys:
		var pts: PackedVector2Array = pg
		if pts.size() < 3:
			continue
		var idx := QUAD if (convex_quad and pts.size() == 4) else Geometry2D.triangulate_polygon(pts)
		if idx.is_empty():
			# a self-touching outline: the canvas fills it anyway, so clean it up and try again
			for clean in Geometry2D.offset_polygon(pts, 0.0):
				var ci := Geometry2D.triangulate_polygon(clean)
				if not ci.is_empty():
					_emit(clean, ci, style)
			continue
		if shadow_blur > 0 and color(shadow_color).a > 0:
			_shadow(pts)
		_emit(pts, idx, style)


func _emit(pts: PackedVector2Array, idx: PackedInt32Array, style: Variant) -> void:
	if style is Gradient2D:
		var g: Gradient2D = style
		if not recolour.is_empty():
			g = g.graded(_graded)
		# on the shader's own item - except in a kept drawing, which is one
		# item and drawn once, so the CPU's way costs nothing that matters;
		# and in the memory's blends, which an item can't do as well
		if shading and not g.concentric() and not _recording and _op == "source-over":
			g.emit_two_circle(out("two-circle"), pts, idx, global_alpha)
		else:
			g.emit(out(), pts, idx, global_alpha)
		return
	var c := _style_color(style)
	if c.a <= 0.0:
		return
	_batch(pts, idx, c)


func _stroke_pts(pts: PackedVector2Array, closed: bool) -> void:
	if not _recording:
		drawn += 1
	var c := _style_color(stroke_style)
	if c.a <= 0.0:
		return
	if trace != null and _dash.is_empty():
		trace.append(["stroke", _bounds(pts), c])
	var w := line_width * sqrt(absf(_xf.determinant()))
	if not _dash.is_empty():
		# each dash is a line of its own, butt-ended; the pattern runs on
		# round corners and starts again with every subpath
		var parts := _dashes(pts, sqrt(absf(_xf.determinant())))
		var keep := _dash
		_dash = []
		for part in parts:
			_stroke_pts(part, false)
		_dash = keep
		return
	# a straight line along x or y, the way the canvas covers pixels: a 1px
	# line on a whole coordinate is two pixels at half, not one solid (the
	# editor's grid came out a different picture until this)
	if pts.size() == 2 and _clip.is_empty() and not (stroke_style is Gradient2D) and pts[0] != pts[1] \
			and (pts[0].x == pts[1].x or pts[0].y == pts[1].y):
		var lo: Vector2 = pts[0].min(pts[1])
		var hi: Vector2 = pts[0].max(pts[1])
		var hw: float = w / 2
		var ext: float = hw if line_cap == "square" else 0.0
		if pts[0].x == pts[1].x:
			_cover_rect(lo.x - hw, lo.y - ext, lo.x + hw, hi.y + ext, c)
		else:
			_cover_rect(lo.x - ext, lo.y - hw, hi.x + ext, lo.y + hw, c)
		if line_cap == "round":
			# a half-disc beyond each end (a whole one would cover the line's
			# last half-width twice)
			var dir := (hi - lo).normalized()
			for end in [[lo, -dir], [hi, dir]]:
				var cap := PackedVector2Array()
				var a0: float = (end[1] as Vector2).angle() - PI / 2
				for i in 9:
					cap.append(end[0] + Vector2.from_angle(a0 + PI * i / 8.0) * hw)
				_fill_poly(cap, stroke_style)
		return
	var r := out()
	if not _clip.is_empty():
		for part in Geometry2D.intersect_polyline_with_polygon(pts, _clip):
			RenderingServer.canvas_item_add_polyline(r, part, PackedColorArray([c]), w)
		return
	RenderingServer.canvas_item_add_polyline(r, pts, PackedColorArray([c]), w)
	if line_cap == "round" and not closed:
		RenderingServer.canvas_item_add_circle(r, pts[0], w / 2, c)
		RenderingServer.canvas_item_add_circle(r, pts[pts.size() - 1], w / 2, c)


## a polyline cut into its dashes (device space; the pattern scaled with it)
func _dashes(pts: PackedVector2Array, k: float) -> Array:
	var out: Array = []
	var i := 0                       # which entry of the pattern
	var left: float = _dash[0] * k   # how much of it remains
	var on := true
	var cur := PackedVector2Array([pts[0]])
	for j in range(1, pts.size()):
		var a := pts[j - 1]
		var b := pts[j]
		var seg := a.distance_to(b)
		var t := 0.0
		while seg - t > left:
			t += left
			var p := a.lerp(b, t / seg)
			if on:
				cur.append(p)
				out.append(cur)
			cur = PackedVector2Array([p])
			on = not on
			i = (i + 1) % _dash.size()
			left = _dash[i] * k
		left -= seg - t
		if on:
			cur.append(b)
		else:
			cur = PackedVector2Array([b])
	if on and cur.size() >= 2:
		out.append(cur)
	return out


## A canvas shadow is the shape blurred by a Gaussian with σ = shadowBlur / 2.
## Every shadow the prototype draws is on a small dot, so this models the dot
## as a blob with the same total light — a disc of radius r spread by σ is
## close to a Gaussian with s² = σ² + r²/4 and peak r² / 2s² — and paints
## that falloff. A first version painted a bright disc instead, and the
## screenshot comparison (tools/shots.js) showed every electron smeared.
func _shadow(pts: PackedVector2Array) -> void:
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	var centre := (lo + hi) / 2 + Vector2(shadow_offset_x, shadow_offset_y)
	var r := maxf(hi.x - lo.x, hi.y - lo.y) / 2
	var sigma := shadow_blur * sqrt(absf(_xf.determinant())) / 2
	var s2 := sigma * sigma + r * r / 4
	var peak := minf(1.0, r * r / (2 * s2))
	var reach := 3.0 * sqrt(s2)
	var sc := _graded(color(shadow_color))
	var g := Gradient2D.radial(centre.x, centre.y, 0.0, centre.x, centre.y, reach)
	for i in 7:
		var t := i / 6.0
		var d := t * reach
		g.add_color_stop(t, Color(sc, sc.a * peak * exp(-d * d / (2 * s2))))
	var ring := PackedVector2Array()
	for i in 24:
		ring.append(centre + Vector2.from_angle(TAU * i / 24) * reach)
	g.emit(out(), ring, Geometry2D.triangulate_polygon(ring), global_alpha)


# ═══ gradients ════════════════════════════════════════════════════════════
# Coordinates are given in the current transform, as the canvas would use
# them at fill time; every fill in the prototype uses the transform it
# created the gradient under, so they're fixed at creation.

func create_linear_gradient(x0: float, y0: float, x1: float, y1: float) -> Gradient2D:
	var a := _xf * Vector2(x0, y0)
	var b := _xf * Vector2(x1, y1)
	return Gradient2D.linear(a.x, a.y, b.x, b.y)


func create_radial_gradient(x0: float, y0: float, r0: float, x1: float, y1: float, r1: float) -> Gradient2D:
	var k := sqrt(absf(_xf.determinant()))
	var a := _xf * Vector2(x0, y0)
	var b := _xf * Vector2(x1, y1)
	return Gradient2D.radial(a.x, a.y, r0 * k, b.x, b.y, r1 * k)
