extends RefCounted
## The title and end cards — #title and #end — laid out from the prototype's
## CSS: a flex column, centred, that at 960×540 doesn't fit. The title's
## content is 40px taller than the stage, and flexbox takes it out of the one
## item with nothing in it — the atom mark, which shrinks from 104 to 64 and
## loses the top of its orbit off the top of the screen. That is what the
## prototype looks like, so it is what this looks like.
##
## The title's buttons, its list of files and the name field act through the
## screen's `title` callbacks (main.gd starts the game they ask for).

const Css := preload("res://ui/css.gd")
const Html := preload("res://ui/html.gd")
const Saves := preload("res://core/sim/saves.gd")
const F := Css.F

const INK := "#cfe3f2"
const INK_DIM := "#6f8399"

const TITLE_P := "A hydrogen atom wakes up in a cave with no memory and one electron. Everything here is made of atoms — including the things trying to take his."
const END_P := "They came for a way off the shelf and found a building with his name in it. Aqua still cannot remember the room in the memory, or the woman standing in the doorway with all the light behind her. He has stopped saying he is fine."
const END_NEXT := "The trace points at Site Three, Saltmarch — group one, the Alkali Kingdom, Kess's people. Somebody there wrote PROJECT AQUA on a plate and then scratched out everything under it. Brine is still in the Sink, waiting to be come back for. And at the foot of the first cliff they ever climbed there is a seam packed with rock, and the Alkali Kingdom is where you learn the reaction that opens it."
const KEYS := [["<b>A D</b> / <b>← →</b> MOVE"], ["<b>SPACE</b> JUMP"], ["<b>LEFT CLICK</b> ATTACK"], ["<b>RIGHT CLICK</b> HEAVY"],
	["<b>1-4</b> SWAP"], ["<b>P</b> PARTY"], ["<b>G</b> SUMMON"], ["<b>B</b> BOND"]]


static func _ls(f: F, em: float) -> F:
	return f.with_ls_px(em * f.size)


static func paint(ui) -> void:
	var s = ui.sim
	# each card is drawn once and kept while nothing on it changes; only the
	# title's orbit and the end card's blinking line are drawn every frame
	var t: float = ui.fade("card:title", 1.0 if s.state == "title" else 0.0, 0.6)
	if t > 0:
		var files: Array = Saves.profiles(s)
		var focus: bool = ui.anim.get("name_focus", false)
		ui.block("title", [snappedf(t, 0.01), files.map(func(f): return [f.name, f.chapter, f.named, f.file.get("ts", 0)]),
			ui.anim.get("name", ""), focus, focus and fmod(ui.now, 1.0) < 0.5, ui.mouse.round()],
			func(): _title(ui, s, t, files))
		_title_orbit(ui, t)
	var e: float = ui.fade("card:end", 1.0 if s.state == "end" else 0.0, 1.2)
	if e > 0:
		ui.block("end", [snappedf(e, 0.01)], func(): _end(ui, s, e))
		_end_blink(ui, e)


## a card's background: radial-gradient(120% 90% at 50% <cy>, inner, outer <stop>)
static func _bg(ui, cy: float, inner: String, outer: String, stop: float) -> void:
	ui.css.radial_ellipse(Rect2(0, 0, ui.W, ui.H), ui.W / 2, cy * ui.H, 1.2 * ui.W, 0.9 * ui.H,
		[[0.0, inner], [stop, outer]])


## a block of centred prose: [lines, height]
static func _prose(f: F, text: String, width_: float, lh: float) -> Array:
	var lines: Array = Css.wrap(f, text, width_)
	return [lines, lines.size() * lh]


# ═══ the title ════════════════════════════════════════════════════════════

static func _title(ui, s, op: float, files: Array) -> void:
	var css: Css = ui.css
	var c = ui.c
	css.push_opacity(op)
	_bg(ui, 0.46, "#2a1d13", "#120c08", 0.7)
	css.record("#title", Rect2(0, 0, ui.W, ui.H))
	var W: float = ui.W
	var fh := _ls(F.new("chakra", 700, 62), 0.3)
	var fwt := _ls(F.new("plex-mono", 400, 10), 0.28)
	var fp := F.new("plex-sans", 400, 14)
	var pw := 46 * Css.width(fp, "0")
	var p := _prose(fp, TITLE_P, pw, 14 * 1.7)
	var prof_h := files.size() * 38 + maxi(0, files.size() - 1) * 6
	var row := _newrow(ui)
	var fnote := F.new("plex-sans", 400, 10)
	var note_text := "Progress saves at every stable node. Files live in this browser only." if files.size() > 0 \
		else "Progress saves at every stable node, on this browser."
	var nw := 44 * Css.width(fnote, "0")
	var note := _prose(fnote, note_text, nw, 15)
	var fk := _ls(F.new("plex-mono", 400, 10), 0.08)
	var hh := Css.line_height(fh)
	# the column, and how far it runs over
	var rest: float = 22 + hh + 6 + 13 + 30 + p[1] + 26 + prof_h + 10 + row.h + 14 + note[1] + 26 + 13
	var mark := clampf(104 - maxf(0, rest + 104 - ui.H), 0, 104)
	var total := rest + mark
	var y: float = (ui.H - total) / 2
	# the mark: a nucleus, and a dashed orbit (drawn by _title_orbit, every frame)
	css.record("#title>card-mark", Rect2(W / 2 - 52, y, 104, mark))
	var cx := W / 2
	var cy := y + mark / 2
	ui.anim.title_mark = [cx, cy, mark, y]
	c.save()
	c.shadow_color = "#8fe7ff"
	c.shadow_blur = 26
	c.fill_style = Color("#eafdff", css.opacity)
	c.begin_path()
	c.arc(cx, cy, 12, 0, TAU)
	c.fill()
	c.shadow_color = "rgba(143,231,255,.5)"
	c.shadow_blur = 60
	c.fill()
	c.restore()
	css.record("#title>card-mark>nuc", Rect2(cx - 12, cy - 12, 24, 24))
	y += mark + 22
	# VALENCE
	var tw := Css.width(fh, "VALENCE")
	var indent := 0.3 * 62
	var hx := W / 2 - (tw + indent) / 2
	var base := Css.baseline(fh, y)
	css.text_shadow(fh, "VALENCE", hx + indent, base, 0, 0, 34, "rgba(143,231,255,.4)")
	css.text_at(fh, "VALENCE", hx + indent, base, "#eafdff")
	css.record("#title>h1", Rect2(hx, y, tw + indent, hh), "VALENCE", "#eafdff", fh)
	y += hh + 6
	var wt := "WORKING TITLE · VERTICAL SLICE 0.6 · THE CAVE"
	var ww := Css.width(fwt, wt)
	css.text_box("#title>wt", fwt, wt, W / 2 - ww / 2, y, INK_DIM)
	y += 13 + 30
	_draw_prose(css, "#title>p", fp, TITLE_P, p[0], W / 2 - pw / 2, y, pw, 14 * 1.7, INK_DIM)
	y += p[1] + 26
	# the files
	var px := W / 2 - 170
	css.record("#profiles", Rect2(px, y, 340, prof_h))
	for i in files.size():
		_pfile(ui, s, "#profiles>pfile" + ("" if i == 0 else "[%d]" % i), files[i], px, y + i * 44)
	y += prof_h + 10
	_draw_newrow(ui, row, px, y)
	y += row.h + 14
	_draw_prose(css, "#savenote", fnote, note_text, note[0], W / 2 - nw / 2, y, nw, 15, "#4b5c6b")
	y += note[1] + 26
	_keys(ui, fk, y)
	css.pop_opacity()


## the title's orbit: dashed, turning every 7s, an electron on it
static func _title_orbit(ui, op: float) -> void:
	var m: Variant = ui.anim.get("title_mark")
	if m == null:
		return
	var css: Css = ui.css
	var c = ui.c
	css.push_opacity(op)
	var cx: float = m[0]
	var cy: float = m[1]
	var mark: float = m[2]
	var rot: float = fmod(ui.now / 7.0, 1.0) * TAU
	c.save()
	c.translate(cx, cy)
	c.rotate(rot)
	var dash := Css.Canvas2D.color("rgba(143,231,255,.32)")
	dash.a *= css.opacity
	c.stroke_style = dash
	c.line_width = 1
	var n := 40
	for i in n:
		c.begin_path()
		c.ellipse(0, 0, 51.5, maxf(0.5, mark / 2 - 0.5), 0, TAU * i / n, TAU * (i + 0.5) / n)
		c.stroke()
	c.save()
	c.shadow_color = "#4fd6e0"
	c.shadow_blur = 14
	c.fill_style = Color("#4fd6e0", css.opacity)
	c.begin_path()
	c.arc(0, -mark / 2, 4, 0, TAU)
	c.fill()
	c.restore()
	c.restore()
	css.record("#title>card-mark>ring", Rect2(cx - 52, m[3], 104, mark))
	css.pop_opacity()


static func _draw_prose(css: Css, key: String, f: F, text: String, lines: Array, x: float, y: float, w: float, lh: float, col: Variant) -> void:
	var l := Css.line(f)
	for i in lines.size():
		var lw := Css.width(f, lines[i])
		css.text_at(f, lines[i], x + (w - lw) / 2, Css.line_baseline(f, y, lh, i), col)
	css.record(key, Rect2(x, y, w, lines.size() * lh), text, col, f)


static func _pfile(ui, s, key: String, file: Dictionary, x: float, y: float) -> void:
	var css: Css = ui.css
	var c = ui.c
	var r := Rect2(x, y, 340, 38)
	var hov: bool = ui.hovering(r)
	c.save()
	if hov:
		c.translate(0, -1)
	css.box(x, y, 340, 38, "rgba(20,44,58,.95)" if hov else "rgba(8,18,28,.85)", 1, "#8fe7ff" if hov else "rgba(107,231,245,.4)")
	css.record(key, r)
	var fb := _ls(F.new("chakra", 600, 13), 0.1)
	var fs := F.new("plex-mono", 400, 9)
	var fi := _ls(F.new("chakra", 400, 14), 0.1)
	var name: String = file.name
	var when := _date(float(file.file.get("ts", 0)))
	var info := "%s  ·  %d named  ·  %s" % [file.chapter, file.named, when]
	var bw := Css.width(fb, name)
	var sw := Css.width(fs, info)
	var iw := Css.width(fi, "×") + 4
	var inner := 340 - 2 - 24
	var gap := (inner - bw - sw - iw) / 2
	var cy := y + 1 + 9
	var lh := 18.0
	css.text_at(fb, name, x + 13, cy + (lh - Css.line_height(fb)) / 2 + Css.line(fb)[0], "#eafdff")
	css.record(key + ">b", Rect2(x + 13, cy + (lh - Css.line_height(fb)) / 2, bw, Css.line_height(fb)), name, "#eafdff", fb)
	var sx := x + 13 + bw + gap
	css.text_at(fs, info, sx, cy + (lh - Css.line_height(fs)) / 2 + Css.line(fs)[0], INK_DIM)
	css.record(key + ">span", Rect2(sx, cy + (lh - Css.line_height(fs)) / 2, sw, Css.line_height(fs)), Html.own_text([{"text": info, "tag": ""}]), INK_DIM, fs)
	var ix := x + 340 - 1 - 12 - iw
	var xr := Rect2(ix, cy, iw, lh)
	var xhov: bool = ui.hovering(xr)
	css.text_at(fi, "×", ix + 2, cy + Css.line(fi)[0], "#ff4d6d" if xhov else "#5b6e80")
	css.record(key + ">i", xr, "×", "#5b6e80", fi)
	c.restore()
	ui.hit(r, func(): ui.title_load(name))
	ui.hit(xr, func(): ui.title_delete(name))


## M/D/YYYY, the way the prototype's browser wrote a date (toLocaleDateString, en-US)
static func _date(ts_ms: float) -> String:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	var d := Time.get_datetime_dict_from_unix_time(int(ts_ms / 1000) + bias * 60)
	return "%d/%d/%d" % [d.month, d.day, d.year]


## the name field and the two buttons: a flex row, 340 wide, gap 6. The
## field grows but won't go under its natural 150; the buttons shrink in
## proportion to their width until a word won't break, and NEW FILE wraps.
static func _newrow(ui) -> Dictionary:
	var fbtn := _ls(F.new("chakra", 600, 12), 0.14)
	var nw := Css.width(fbtn, "NEW FILE") + 32 + 2
	var sw := Css.width(fbtn, "SANDBOX") + 28 + 2
	var n_min := maxf(Css.width(fbtn, "NEW"), Css.width(fbtn, "FILE")) + 32 + 2
	var avail := 340.0 - 12 - 150
	var deficit := nw + sw - avail
	var n := nw
	var sb := sw
	if deficit > 0:
		n = nw - deficit * nw / (nw + sw)
		sb = sw - deficit * sw / (nw + sw)
		if sb < sw:
			# SANDBOX is one word: it can't go under itself, so NEW FILE gives the rest
			sb = sw
			n = maxf(n_min, avail - sb)
	var lines := 1 if Css.width(fbtn, "NEW FILE") <= n - 34 + 0.01 else 2
	var h := 9 + lines * Css.line_height(fbtn) + 9 + 2
	return {"f": fbtn, "name": 340.0 - 12 - n - sb, "new": n, "sandbox": sb, "lines": lines, "h": float(h)}


static func _draw_newrow(ui, row: Dictionary, x: float, y: float) -> void:
	var css: Css = ui.css
	var h: float = row.h
	css.record("#title>newrow", Rect2(x, y, 340, h))
	# the field: what's typed, or the placeholder
	var fr := Rect2(x, y, row.name, h)
	var focus: bool = ui.anim.get("name_focus", false)
	css.box(x, y, row.name, h, "rgba(8,18,28,.85)", 1, "#8fe7ff" if focus else "rgba(120,150,175,.35)")
	var fname := _ls(F.new("chakra", 400, 12), 0.1)
	var typed: String = ui.anim.get("name", "")
	var ty := y + (h - Css.line_height(fname)) / 2
	if typed == "":
		css.text_at(_ls(F.new("chakra", 400, 12), 0.06), "name your file", x + 1 + 11, Css.baseline(fname, ty), "#4b5c6b")
	else:
		css.text_at(fname, typed, x + 1 + 11, Css.baseline(fname, ty), "#eafdff")
	if focus and fmod(ui.now, 1.0) < 0.5:
		css.fill(x + 1 + 11 + Css.width(fname, typed), ty + 1, 1, Css.line_height(fname) - 2, "#eafdff")
	css.record("#pname", fr)
	ui.hit(fr, func(): ui.anim.name_focus = true)
	var f: F = row.f
	var nx: float = x + row.name + 6
	_button(ui, "#newgame", "NEW FILE", f, Rect2(nx, y, row.new, h), row.lines, "#8fe7ff", "rgba(8,18,28,.85)",
		"rgba(107,231,245,.45)", "rgba(20,44,58,.95)", "#8fe7ff", func(): ui.title_new())
	_button(ui, "#sandbox", "SANDBOX", f, Rect2(nx + row.new + 6, y, row.sandbox, h), 1, "#d8a9ff", "rgba(28,16,30,.85)",
		"rgba(201,169,255,.45)", "rgba(44,24,56,.95)", "#c9a9ff", func(): ui.title_sandbox())


static func _button(ui, key: String, label: String, f: F, r: Rect2, lines: int, col: String, bg: String, bc: String,
		bg_hov: String, bc_hov: String, fn: Callable) -> void:
	var css: Css = ui.css
	var hov: bool = ui.hovering(r)
	css.box(r.position.x, r.position.y, r.size.x, r.size.y, bg_hov if hov else bg, 1, bc_hov if hov else bc)
	var words := [label] if lines == 1 else Array(label.split(" "))
	var lh := Css.line_height(f)
	var top := r.position.y + (r.size.y - words.size() * lh) / 2
	for i in words.size():
		var ww := Css.width(f, words[i])
		css.text_at(f, words[i], r.position.x + (r.size.x - ww) / 2, Css.baseline(f, top + i * lh), col)
	css.record(key, r, label, col, f)
	ui.hit(r, fn)


static func _keys(ui, fk: F, y: float) -> void:
	var css: Css = ui.css
	var fb := _ls(F.new("plex-mono", 600, 10), 0.08)
	var spans: Array = []
	var total := 0.0
	for k in KEYS:
		var runs: Array = []
		for r in Html.collapse(Html.runs(k[0])):
			runs.append({"text": r.text, "f": fb if r.tag == "b" else fk, "col": "#4fd6e0" if r.tag == "b" else INK_DIM, "tag": r.tag})
		var w: float = Css.measure_line(runs, fk)[0]
		spans.append([runs, w, Html.own_text(Html.collapse(Html.runs(k[0])))])
		total += w
	total += 20 * (spans.size() - 1)
	var x: float = (ui.W - total) / 2
	css.record("#title>keys", Rect2(x, y, total, 13))
	for i in spans.size():
		var key := "#title>keys>span" + ("" if i == 0 else "[%d]" % i)
		var r := css.draw_line(key, spans[i][0], fk, x, y)
		css.record(key, Rect2(x, y, spans[i][1], r.size.y), spans[i][2], INK_DIM, fk)
		x += spans[i][1] + 20


# ═══ the end ══════════════════════════════════════════════════════════════

static func _end(ui, s, op: float) -> void:
	var css: Css = ui.css
	css.push_opacity(op)
	_bg(ui, 0.40, "#2f4a2a", "#120c08", 0.72)
	css.record("#end", Rect2(0, 0, ui.W, ui.H))
	var W: float = ui.W
	var fh := _ls(F.new("chakra", 700, 34), 0.22)
	var fwt := _ls(F.new("plex-mono", 400, 10), 0.28)
	var fp := F.new("plex-sans", 400, 14)
	var pw := 46 * Css.width(fp, "0")
	var lh := 14 * 1.7
	var p := _prose(fp, END_P, pw, lh)
	var nx := _prose(fp, END_NEXT, pw, lh)
	var fs := _ls(F.new("chakra", 400, 13), 0.24)
	var hh := Css.line_height(fh)
	var total: float = hh + 6 + 13 + 30 + p[1] + 26 + 8 + 1 + 18 + nx[1] + 24 + Css.line_height(fs)
	var y: float = (ui.H - total) / 2
	var tw := Css.width(fh, "END OF SLICE")
	var indent := 0.3 * 34
	var hx := W / 2 - (tw + indent) / 2
	var base := Css.baseline(fh, y)
	css.text_shadow(fh, "END OF SLICE", hx + indent, base, 0, 0, 34, "rgba(143,231,255,.4)")
	css.text_at(fh, "END OF SLICE", hx + indent, base, "#eafdff")
	css.record("#end>h1", Rect2(hx, y, tw + indent, hh), "END OF SLICE", "#eafdff", fh)
	y += hh + 6
	var wt := "OUT THE FAR SIDE OF THE IONWORKS"
	css.text_box("#end>wt", fwt, wt, W / 2 - Css.width(fwt, wt) / 2, y, INK_DIM)
	y += 13 + 30
	_draw_prose(css, "#end>p", fp, END_P, p[0], W / 2 - pw / 2, y, pw, lh, INK_DIM)
	y += p[1] + 26 + 8
	css.fill(W / 2 - pw / 2, y, pw, 1, "rgba(79,214,224,.28)")
	css.record("#end>next", Rect2(W / 2 - pw / 2, y, pw, 1 + 18 + nx[1]))
	_draw_prose(css, "#end>next>p", fp, END_NEXT, nx[0], W / 2 - pw / 2, y + 1 + 18, pw, lh, INK_DIM)
	y += 1 + 18 + nx[1] + 24
	ui.anim.end_start = y          # PRESS R TO REPLAY goes here (_end_blink)
	css.pop_opacity()


## PRESS R TO REPLAY, blinking (1.8s)
static func _end_blink(ui, op: float) -> void:
	if not ui.anim.has("end_start"):
		return
	var css: Css = ui.css
	css.push_opacity(op)
	var fs := _ls(F.new("chakra", 400, 13), 0.24)
	var ph := fmod(ui.now, 1.8) / 1.8
	var blink: float = 1.0 - 0.7 * ui.ease_css(ph * 2 if ph < 0.5 else (1 - ph) * 2)
	css.push_opacity(blink)
	var st := "PRESS R TO REPLAY"
	css.text_box("#end>start", fs, st, ui.W / 2 - Css.width(fs, st) / 2, ui.anim.end_start, "#8fe7ff")
	css.pop_opacity()
	css.pop_opacity()
