extends RefCounted
## As much CSS as the prototype's interface uses, drawn through the canvas
## stand-in: text placed in CSS line boxes, letter-spacing, text-shadow,
## boxes with borders, rounded corners and box-shadows, linear gradients.
##
## The interface was HTML laid out by the browser; here it is laid out by hand
## from the same CSS, rule by rule, and tests/test_ui.gd holds every box to
## what the prototype's browser reported for it (reference/ui-runs.json).
## Two numbers had to come from the browser's own way of doing things:
##   - a line box is the font's hhea ascent and descent, each scaled to the
##     size and rounded on its own — Plex Mono at 11px is 11 + 3 = 14 tall.
##     (Godot's own ascent and descent come from other tables and round up.)
##   - a run of text is as wide as the font says, to the hundredth of a pixel.
##     Godot rounds each glyph's advance to a quarter pixel when it draws, so
##     widths are measured at 1000px and scaled, and glyphs placed by hand.
##   - outside plain ASCII, a character is as wide as the browser made it:
##     Google Fonts serves the faces in subsets, so a subscript digit, an arrow
##     or a superscript plus came from a system font, with its own width (and,
##     for ◀, a taller line). reference/extract.js measured every one in every
##     face (data/glyphs.json); those widths are used here, and a glyph wider
##     than its slot is drawn small enough to fit it.
##
## Every element drawn is recorded under the prototype's key for it (an id
## like "#tileNum", or the parent's key, ">", its first class and an index),
## with its box, real opacity, own text, colour and font, so the layout test
## can compare. The registry is `boxes`, cleared each frame by begin().

const Fonts := preload("res://render/fonts.gd")
const Canvas2D := preload("res://render/canvas2d.gd")
const Data := preload("res://core/data.gd")

## hhea ascender and descender per 1000 units — read out of game/fonts/*.ttf
const METRICS := {"chakra": [992, 308], "plex-mono": [1025, 275], "plex-sans": [1025, 275]}

var c: Canvas2D
var boxes := {}           # key → {x, y, w, h, op, text, color, font}
var opacity := 1.0        # the running product of opacities, as a stack
var _op_stack: Array = []
var recording := true

static var _widths := {}  # "face|weight|italic|text" → prefix widths at 1000px


func _init(canvas: Canvas2D) -> void:
	c = canvas


func begin() -> void:
	boxes.clear()
	opacity = 1.0
	_op_stack.clear()


# ═══ fonts ════════════════════════════════════════════════════════════════

## a CSS font: family ("chakra", "plex-mono", "plex-sans"), weight, px size, italic
class F:
	extends RefCounted
	var family := "plex-sans"
	var weight := 400
	var size := 16.0
	var italic := false
	var ls := 0.0                # letter-spacing, px

	func _init(fam := "plex-sans", w := 400, sz := 16.0, ls_em := 0.0, ital := false) -> void:
		family = fam
		weight = w
		size = sz
		ls = ls_em * sz
		italic = ital

	func with_ls_px(px: float) -> F:
		var f := F.new(family, weight, size, 0.0, italic)
		f.ls = px
		return f

	func face_name() -> String:
		match family:
			"chakra":
				return "chakra-%d" % (700 if weight >= 700 else 600 if weight >= 600 else 400)
			"plex-mono":
				return "plex-mono-%d" % (600 if weight >= 600 else 400)
		return "plex-sans"

	func css() -> String:
		var fam: String = {"chakra": "Chakra Petch", "plex-mono": "IBM Plex Mono", "plex-sans": "IBM Plex Sans"}[family]
		return "%d %spx %s" % [weight, _num(size), fam]

	static func _num(v: float) -> String:
		return str(int(v)) if v == floorf(v) else str(v)


static func font(f: F, at := 1000) -> Font:
	return Fonts.face(f.face_name(), at, 0.0, f.weight, f.italic)


static var _glyphs := {}


## the browser's [advance, lone line box] for a character, in em, or null
static func browser_glyph(f: F, ch: String) -> Variant:
	if ch.length() == 1 and ch.unicode_at(0) < 128:
		return null
	if _glyphs.is_empty():
		_glyphs = Data.load_json("glyphs").glyphs
	var weights: Array = {"chakra": [400, 600, 700], "plex-mono": [400, 600, 700], "plex-sans": [400, 500, 600, 700]}[f.family]
	var w: int = weights[0]
	for x in weights:
		if absi(x - f.weight) < absi(w - f.weight):
			w = x
	return _glyphs.get("%s|%d|%s|%s" % [f.family, w, "i" if f.italic else "n", ch])


## the line box CSS gives `normal`: [ascent, descent], each rounded. A
## character the browser drew from a taller fallback font makes the line
## taller: ◀ in Chakra Petch or Plex Sans stands 1.1em above the baseline and
## 0.4 below (a 15px line at 10px, the bond menu's footer)
static func line(f: F, text := "") -> Array:
	var m: Array = METRICS[f.family]
	var asc := roundi(m[0] * f.size / 1000.0)
	var desc := roundi(m[1] * f.size / 1000.0)
	if text.contains("◀"):
		var g: Variant = browser_glyph(f, "◀")
		if g != null and g[1] > 1.4:
			asc = maxi(asc, roundi(1.1 * f.size))
			desc = maxi(desc, roundi(0.4 * f.size))
	return [asc, desc]


static func line_height(f: F, text := "") -> int:
	var l := line(f, text)
	return l[0] + l[1]


## where each character of `text` starts, and the run's end, at this font and
## size, letter-spacing included (CSS adds it after every character, the last
## too). A character starts where the kerned run up to and including it ends,
## less its own advance — so a kerning pair pulls the second letter in (the
## first version put each letter where the run before it ended, and the V of
## CAVE sat a pixel off its A).
static func offsets(f: F, text: String) -> PackedFloat32Array:
	var key := "%s|%d|%s|%s" % [f.family, f.weight, f.italic, text]
	var pre: PackedFloat32Array = _widths.get(key, PackedFloat32Array())
	if pre.is_empty():
		var big := font(f)
		var n := text.length()
		var ends := PackedFloat32Array()       # the kerned run's end after each character
		var own := PackedFloat32Array()        # each character's own advance
		ends.resize(n)
		own.resize(n)
		for i in n:
			ends[i] = big.get_string_size(text.substr(0, i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 1000).x
			own[i] = big.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 1000).x
		# the browser's advance where it measured one, and what that shifts
		var shift := 0.0
		pre.resize(n + 1)
		for i in n:
			var adv := own[i]
			var g: Variant = browser_glyph(f, text[i])
			if g != null:
				adv = g[0] * 1000.0
				# a ▶ in the same run as a ◀ ("◀ ▶") stays in the font that drew
				# the ◀ — the browser measured "◀▶" at exactly twice "◀"
				if text[i] == "▶":
					var j := i - 1
					while j >= 0 and text[j] == " ":
						j -= 1
					if j >= 0 and text[j] == "◀":
						var back: Variant = browser_glyph(f, "◀")
						if back != null:
							adv = back[0] * 1000.0
			elif text[i] == " " and i > 0:
				# a space after a fallback character is set in the fallback font
				var pair: Variant = browser_glyph(f, text[i - 1] + " ")
				var lone: Variant = browser_glyph(f, text[i - 1])
				if pair != null and lone != null:
					adv = (pair[0] - lone[0]) * 1000.0
			pre[i] = ends[i] - own[i] + shift
			shift += adv - own[i]
		pre[n] = (ends[n - 1] if n > 0 else 0.0) + shift
		_widths[key] = pre
	var out := PackedFloat32Array()
	out.resize(pre.size())
	for i in pre.size():
		out[i] = pre[i] * f.size / 1000.0 + i * f.ls
	return out


static func width(f: F, text: String) -> float:
	var o := offsets(f, text)
	return o[o.size() - 1]


# ═══ drawing ══════════════════════════════════════════════════════════════

## a run of text with its baseline at `y`, starting at `x`
func text_at(f: F, text: String, x: float, y: float, col: Variant) -> void:
	if text == "":
		return
	var fnt := font(f, roundi(f.size))
	var o := offsets(f, text)
	var cc := Canvas2D.color(col)
	cc.a *= opacity * c.global_alpha
	if cc.a <= 0.0:
		return
	var size := roundi(f.size)
	var p := c.get_transform() * Vector2(x, y)
	# the browser sets a line's glyphs on a whole-pixel baseline
	p.y = roundf(p.y)
	for i in text.length():
		var ch := text.unicode_at(i)
		if ch == 32 or ch == 0xa0:
			continue
		var slot := o[i + 1] - o[i] - f.ls
		var own := fnt.get_char_size(ch, size).x
		var sz := size
		if ch >= 128 and own > slot * 1.03 and slot > 0:
			# the browser drew this from a narrower font: shrink ours into its slot
			sz = maxi(1, int(floorf(size * slot / own)))
		var at := p + Vector2(o[i], 0)
		if f.italic:
			# the browser's synthetic italic: the glyph leans a quarter of its
			# height to the right, about its own baseline
			var r: RID = c.out()
			RenderingServer.canvas_item_add_set_transform(r, Transform2D(Vector2(1, 0), Vector2(-0.25, 1), at))
			fnt.draw_char(r, Vector2.ZERO, ch, sz, cc)
			RenderingServer.canvas_item_add_set_transform(r, Transform2D.IDENTITY)
		else:
			fnt.draw_char(c.out(), at, ch, sz, cc)


## text-shadow: under the text, blurred (Gaussian, sigma = blur / 2), offset
func text_shadow(f: F, text: String, x: float, y: float, dx: float, dy: float, blur: float, col: Variant) -> void:
	var sc := Canvas2D.color(col)
	sc.a *= opacity
	if sc.a <= 0.0 or text == "":
		return
	if blur <= 0:
		text_at(f, text, x + dx, y + dy, sc)
		return
	var sigma := blur / 2.0
	var step := maxf(sigma / 3.0, 0.75)
	var reach := 2.2 * sigma
	var n := int(ceilf(reach / step))
	var taps: Array = []
	var total := 0.0
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var o := Vector2(i, j) * step
			if o.length() > reach:
				continue
			var w := exp(-o.length_squared() / (2 * sigma * sigma))
			taps.append([o, w])
			total += w
	var keep := opacity
	opacity = 1.0
	for t in taps:
		text_at(f, text, x + dx + t[0].x, y + dy + t[0].y, Color(sc, sc.a * t[1] / total))
	opacity = keep


## a text element laid out as an inline line box: `top` is the top of its
## line box (line-height `lh`, or normal), and it is drawn and recorded
func text_box(key: String, f: F, text: String, x: float, top: float, col: Variant, lh := -1.0) -> Rect2:
	var l := line(f, text)
	var h := float(l[0] + l[1]) if lh < 0 else lh
	var lead: float = (h - (l[0] + l[1])) / 2.0
	var w := width(f, text)
	text_at(f, text, x, top + lead + l[0], col)
	record(key, Rect2(x, top, w, h), text, col, f)
	return Rect2(x, top, w, h)


## the baseline of a line box of height h whose top is `top`
static func baseline(f: F, top: float, h := -1.0) -> float:
	var l := line(f)
	var hh := float(l[0] + l[1]) if h < 0 else lu(h)
	return top + lu((hh - (l[0] + l[1])) / 2.0) + l[0]


## the browser's layout unit: it measures in 64ths of a pixel, rounding down,
## so a 23.8px line is 23.796875 and its half-leading 2.890625 — which is the
## difference between a baseline at 155.48 (drawn on 155) and at 155.5 (156)
static func lu(v: float) -> float:
	return floorf(v * 64.0) / 64.0


## the baseline of line i of a block of lines, line-height lh, from `top`
static func line_baseline(f: F, top: float, lh: float, i: int) -> float:
	return baseline(f, top + i * lu(lh), lh)


## a filled box, its edges snapped to whole pixels the way the browser paints
## boxes laid out at fractions (each edge rounded on its own)
func fill(x: float, y: float, w: float, h: float, col: Variant) -> void:
	var k := Canvas2D.color(col)
	k.a *= opacity
	if k.a <= 0.0 or w <= 0 or h <= 0:
		return
	var x0 := roundf(x)
	var y0 := roundf(y)
	var x1 := roundf(x + w)
	var y1 := roundf(y + h)
	if x1 <= x0 or y1 <= y0:
		# a hairline that rounds away: keep a pixel of it
		x1 = maxf(x1, x0 + 1)
		y1 = maxf(y1, y0 + 1)
	c.fill_style = k
	c.fill_rect(x0, y0, x1 - x0, y1 - y0)


## a CSS border, inside the box (box-sizing: border-box)
func border(x: float, y: float, w: float, h: float, bw: float, col: Variant) -> void:
	if bw <= 0:
		return
	fill(x, y, w, bw, col)
	fill(x, y + h - bw, w, bw, col)
	fill(x, y + bw, bw, h - 2 * bw, col)
	fill(x + w - bw, y + bw, bw, h - 2 * bw, col)


## a box: background, then its border
func box(x: float, y: float, w: float, h: float, bg: Variant, bw := 0.0, bc: Variant = null) -> void:
	if bg != null:
		fill(x + bw, y + bw, w - 2 * bw, h - 2 * bw, bg) if bc != null else fill(x, y, w, h, bg)
	if bc != null:
		border(x, y, w, h, bw, bc)


## a linear-gradient background, 180deg (top to bottom) or 90deg (left to right)
func gradient(x: float, y: float, w: float, h: float, deg: int, stops: Array) -> void:
	if w <= 0 or h <= 0:
		return
	var g = c.create_linear_gradient(x, y, x, y + h) if deg == 180 else c.create_linear_gradient(x, y, x + w, y)
	for s in stops:
		var k := Canvas2D.color(s[1])
		k.a *= opacity
		g.add_color_stop(s[0], k)
	c.fill_style = g
	c.fill_rect(x, y, w, h)


## radial-gradient(<rx> <ry> at <cx> <cy>, stops…) over a rectangle: an
## ellipse, which the canvas stand-in's gradients (circles) can't be — so it's
## drawn here as rings of the ellipse, coloured stop to stop, over the last
## stop's colour
func radial_ellipse(r: Rect2, cx: float, cy: float, rx: float, ry: float, stops: Array) -> void:
	var xf := c.get_transform()
	var last := Canvas2D.color(stops[stops.size() - 1][1])
	last.a *= opacity
	fill(r.position.x, r.position.y, r.size.x, r.size.y, last)
	var t_end: float = stops[stops.size() - 1][0]
	var n_rings := 48
	var n_seg := 72
	var col_at := func(t: float) -> Color:
		var prev: Array = stops[0]
		for s in stops:
			if t <= s[0]:
				var span: float = s[0] - prev[0]
				var u: float = 0.0 if span <= 0 else (t - prev[0]) / span
				var k := Canvas2D.color(prev[1]).lerp(Canvas2D.color(s[1]), u)
				k.a *= opacity
				return k
			prev = s
		return last
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for ri in n_rings + 1:
		var t := t_end * ri / n_rings
		var k: Color = col_at.call(t)
		for si in n_seg:
			var a := TAU * si / n_seg
			pts.append(xf * Vector2(cx + cos(a) * rx * t, cy + sin(a) * ry * t))
			cols.append(k)
	for ri in n_rings:
		for si in n_seg:
			var a0 := ri * n_seg + si
			var a1 := ri * n_seg + (si + 1) % n_seg
			var b0 := (ri + 1) * n_seg + si
			var b1 := (ri + 1) * n_seg + (si + 1) % n_seg
			idx.append_array([a0, a1, b1, a0, b1, b0])
	RenderingServer.canvas_item_add_triangle_array(c.out(), idx, pts, cols)


## a rounded rectangle path
func round_path(x: float, y: float, w: float, h: float, r: float) -> void:
	r = minf(r, minf(w, h) / 2)
	c.begin_path()
	c.move_to(x + r, y)
	c.line_to(x + w - r, y)
	c.quadratic_curve_to(x + w, y, x + w, y + r)
	c.line_to(x + w, y + h - r)
	c.quadratic_curve_to(x + w, y + h, x + w - r, y + h)
	c.line_to(x + r, y + h)
	c.quadratic_curve_to(x, y + h, x, y + h - r)
	c.line_to(x, y + r)
	c.quadratic_curve_to(x, y, x + r, y)
	c.close_path()


## a 1px border round a rounded box, drawn as the ring between two paths
func round_border(x: float, y: float, w: float, h: float, r: float, bw: float, col: Variant) -> void:
	var k := Canvas2D.color(col)
	k.a *= opacity
	c.stroke_style = k
	c.line_width = bw
	round_path(x + bw / 2, y + bw / 2, w - bw, h - bw, maxf(0, r - bw / 2))
	c.stroke()


## box-shadow: a rectangle's shadow, blurred (sigma = blur / 2) and grown by
## `spread`. Past a straight edge a Gaussian-blurred box fades as
## erfc(d / (sigma·√2)) / 2, d being how far out from the shadow's edge you
## are; so the shadow is drawn as nested rings whose alphas follow that, and —
## as CSS does — an outer shadow only outside the box, an inset one only inside
## it. (The first version filled the box too, and the party tile you're
## playing as glowed like a lamp.)
func box_shadow(x: float, y: float, w: float, h: float, dx: float, dy: float, blur: float, spread: float, col: Variant,
		inset := false) -> void:
	var k := Canvas2D.color(col)
	k.a *= opacity
	if k.a <= 0:
		return
	var sigma := maxf(blur / 2.0, 0.01)
	var root2 := sigma * sqrt(2.0)
	var steps := [0.0, 0.25, 0.55, 0.9, 1.3, 1.8, 2.4, 3.2]
	var rings: Array = []
	for st in steps:
		var t: float = st * sigma
		if inset:
			# t is how far in from the box's edge; the shadow is what lies outside
			# the box shrunk by `spread`
			if t > minf(w, h) / 2:
				break
			var a := 0.5 * _erfc((t - spread) / root2)
			rings.append([Rect2(x + dx + t, y + dy + t, w - 2 * t, h - 2 * t), a])
		else:
			var a := 0.5 * _erfc((t - spread) / root2)
			rings.append([Rect2(x + dx - t, y + dy - t, w + 2 * t, h + 2 * t), a])
	for i in rings.size() - 1:
		var ra: Rect2 = rings[i][0]
		var rb: Rect2 = rings[i + 1][0]
		if ra.size.x <= 0 or ra.size.y <= 0 or rb.size.x <= 0 or rb.size.y <= 0:
			continue
		_ring_mesh(ra, rb, Color(k, k.a * rings[i][1]), Color(k, k.a * rings[i + 1][1]), x, y, w, h, inset)


func _ring_mesh(a: Rect2, b: Rect2, ca: Color, cb: Color, bx: float, by: float, bw: float, bh: float, inset: bool) -> void:
	var xf := c.get_transform()
	var pa := [a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]
	var pb := [b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in 4:
		var j := (i + 1) % 4
		var base := pts.size()
		pts.append_array([xf * pa[i], xf * pa[j], xf * pb[j], xf * pb[i]])
		cols.append_array([ca, ca, cb, cb])
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	RenderingServer.canvas_item_add_triangle_array(c.out(), idx, pts, cols)


static func _erfc(x: float) -> float:
	var t := 1.0 / (1.0 + 0.3275911 * absf(x))
	var y := t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429)))) * exp(-x * x)
	return y if x >= 0 else 2.0 - y


# ═══ opacity, and the registry ════════════════════════════════════════════

func push_opacity(a: float) -> void:
	_op_stack.append(opacity)
	opacity *= a


func pop_opacity() -> void:
	opacity = _op_stack.pop_back()


## note an element's box for the layout test, as the prototype's browser would report it
func record(key: String, r: Rect2, text := "", col: Variant = null, f: F = null) -> void:
	if not recording or opacity < 0.02 or r.size.x <= 0 or r.size.y <= 0:
		return
	boxes[key] = {"x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y, "op": opacity,
		"text": text, "color": col, "font": f.css() if f != null else ""}


# ═══ inline formatting ════════════════════════════════════════════════════
# A line of runs in different fonts — a container's own text, its <b>, <em>,
# <i>, <span> — sitting on one baseline, as CSS lays out an inline formatting
# context. Each run is {text, f, col, tag, ml (margin-left)}; tag "" is the
# container's own text. The line box is the tallest ascent over the tallest
# descent among the runs and the container's own font (its strut).

## [width, ascent, descent] of a line of runs
static func measure_line(runs: Array, strut: F) -> Array:
	var w := 0.0
	var l := line(strut)
	var asc: int = l[0]
	var desc: int = l[1]
	for r in runs:
		w += r.get("ml", 0.0) + width(r.f, r.text)
		if r.text != "" or r.get("ml", 0.0) > 0:
			var rl := line(r.f, r.text)
			asc = maxi(asc, rl[0])
			desc = maxi(desc, rl[1])
	return [w, asc, desc]


## Draw a line of runs, its line box's top at `top`, starting at x (or
## centred in [x, x + box_w] when box_w > 0). Records each tagged run under
## `key` + ">" + tag + an index among its tag. Returns the line box.
func draw_line(key: String, runs: Array, strut: F, x: float, top: float, box_w := 0.0, draw := true) -> Rect2:
	var m := measure_line(runs, strut)
	var w: float = m[0]
	var asc: int = m[1]
	var desc: int = m[2]
	var sx := x + (box_w - w) / 2 if box_w > 0 else x
	var base := top + asc
	var counts := {}
	var cx := sx
	for r in runs:
		cx += r.get("ml", 0.0)
		var rw := width(r.f, r.text)
		if draw:
			text_at(r.f, r.text, cx, base, r.col)
		var tag: String = r.get("tag", "")
		if tag != "" and key != "":
			var n: int = counts.get(tag, 0)
			counts[tag] = n + 1
			# an inline element's own box is its font's line, whatever fallback
			# glyphs did to the line around it
			var rl := line(r.f)
			record(key + ">" + tag + ("" if n == 0 else "[%d]" % n), Rect2(cx, base - rl[0], rw, rl[0] + rl[1]),
				_trim(r.text), r.col, r.f)
		cx += rw
	return Rect2(sx, top, w, asc + desc)


static func _trim(t: String) -> String:
	var out := ""
	var sp := false
	for ch in t:
		if ch == " " or ch == "\u00a0" or ch == "\u2009" or ch == "\n":
			sp = true
			continue
		if sp and out != "":
			out += " "
		sp = false
		out += ch
	return out


## a block's text wrapped to `width` at spaces, line-height `lh` px: the
## lines, each drawn centred or from the left. Returns the block's height.
func paragraph(key: String, f: F, text: String, x: float, top: float, width_: float, lh: float, col: Variant,
		centre := false, min_h := 0.0, record_w := -1.0) -> float:
	var lines: Array = wrap(f, text, width_)
	var l := line(f)
	for i in lines.size():
		var lw := width(f, lines[i])
		var lx := x + (width_ - lw) / 2 if centre else x
		text_at(f, lines[i], lx, line_baseline(f, top, lh, i), col)
	var h := maxf(min_h, lines.size() * lh)
	record(key, Rect2(x, top, width_ if record_w < 0 else record_w, h), text, col, f)
	return h


## the lines text wraps into at `width`, breaking at spaces (greedy, as CSS)
static func wrap(f: F, text: String, width_: float) -> Array:
	if text == "":
		return []
	var words := text.split(" ")
	var lines: Array = []
	var cur := ""
	for w in words:
		var tryl := w if cur == "" else cur + " " + w
		# a trailing space hangs: it doesn't count against the width
		if cur != "" and width(f, tryl) > width_ + 0.01:
			lines.append(cur)
			cur = w
		else:
			cur = tryl
	lines.append(cur)
	return lines
