extends RefCounted
## The map editor's panel (#edit): the brushes, where the pointer is, how
## many pieces you have, the help, COPY THE MAP and CLEAR MY EDITS, and the
## copied text. Laid out from the prototype's CSS (box-sizing border-box,
## 12px/1.5 Plex Mono, 430 wide at the bottom left) and recorded under its
## keys, so tests/test_ui.gd holds it to the prototype's browser.
##
## Only the buttons and the text box take a click, as in the prototype (the
## panel itself let clicks through to the world: you can draw under it).
##
## AMENDMENT — the brush you are using is lit. The prototype's stylesheet
## had `.ed-brushes button.sel` for it, but `#edit button` came later and
## outranks a class (an id beats any number of classes), so every brush
## looked the same and nothing said which one was in your hand. Faithful mode
## draws them all alike, as the prototype did.

const Css := preload("res://ui/css.gd")
const Html := preload("res://ui/html.gd")
const Editor := preload("res://core/sim/editor.gd")
const F := Css.F

const INK := "#bcd4e4"
const HELP := "drag to draw &nbsp;&middot;&nbsp; <b>8</b> is the eraser: click any block to remove it, click the red ghost to put it back &nbsp;&middot;&nbsp; right-click (or ctrl+click) erases with any brush &nbsp;&middot;&nbsp; WASD or arrows to pan &nbsp;&middot;&nbsp; [ ] change the grid"

const X0 := 12.0            # left: 12px
const W := 430.0
const PAD_X := 14.0
const PAD_Y := 12.0
const CW := W - 2 - 2 * PAD_X    # the content box: 400
const LH := 18.0                 # 12px at line-height 1.5


static func paint(ui) -> void:
	var s = ui.sim
	if not s.editing:
		return
	var mouse: Vector2 = ui.mouse.round()
	ui.block("edit", [s.ed_brush, s.ed_pos, Editor.count_text(s), s.ed_out, s.ed_out_focus, s.faithful, mouse],
		func(): _draw(ui, s))


static func _ls(f: F, em: float) -> F:
	return f.with_ls_px(em * f.size)


## the brushes as the flex-wrap row lays them out: [[x, w, label, k], …] per line
static func _brush_lines(fb: F) -> Array:
	var lines: Array = []
	var cur: Array = []
	var used := 0.0
	for b in Editor.BRUSHES:
		var basis := Css.width(fb, b.label) + 20 + 2       # padding 6px 10px, a 1px border
		if not cur.is_empty() and used + 5 + basis > CW + 0.01:
			lines.append(cur)
			cur = []
			used = 0.0
		used += (5 if not cur.is_empty() else 0) + basis
		cur.append([basis, b])
	if not cur.is_empty():
		lines.append(cur)
	# flex: 1 1 auto — what's left on each line is shared out evenly
	var out: Array = []
	for ln in lines:
		var total := 0.0
		for it in ln:
			total += it[0]
		var grow: float = (CW - total - 5 * (ln.size() - 1)) / ln.size()
		var x := 0.0
		var row: Array = []
		for it in ln:
			row.append([x, it[0] + grow, it[1]])
			x += it[0] + grow + 5
		out.append(row)
	return out


## the help: runs wrapped at ordinary spaces (a no-break space holds its
## neighbours together), each word in its own font. [[ [x, text, f, col, tag], … ], …]
static func _help_lines(fh: F, fb: F) -> Array:
	var words: Array = []          # each a list of [text, f, col, tag]
	var word: Array = []
	for r in Html.collapse(Html.runs(HELP)):
		var f: F = fb if r.tag == "b" else fh
		var col: String = "#8fe7ff" if r.tag == "b" else "#63849b"
		var seg := ""
		for ch in r.text:
			if ch == " ":
				if seg != "":
					word.append([seg, f, col, r.tag])
					seg = ""
				if not word.is_empty():
					words.append(word)
					word = []
			else:
				seg += ch
		if seg != "":
			word.append([seg, f, col, r.tag])
	if not word.is_empty():
		words.append(word)
	var space := Css.width(fh, " ")
	var lines: Array = []
	var cur: Array = []
	var x := 0.0
	for wd in words:
		var ww := 0.0
		for sg in wd:
			ww += Css.width(sg[1], sg[0])
		var at := x + (space if not cur.is_empty() else 0.0)
		if not cur.is_empty() and at + ww > CW + 0.01:
			lines.append(cur)
			cur = []
			at = 0.0
		for sg in wd:
			cur.append([at, sg[0], sg[1], sg[2], sg[3]])
			at += Css.width(sg[1], sg[0])
		x = at
	if not cur.is_empty():
		lines.append(cur)
	return lines


static func _rbox(ui, r: Rect2, rad: float, bg: String, bc: String) -> void:
	var css: Css = ui.css
	var k := css.c.color(bg)
	k.a *= css.opacity
	css.c.fill_style = k
	css.round_path(r.position.x, r.position.y, r.size.x, r.size.y, rad)
	css.c.fill()
	css.round_border(r.position.x, r.position.y, r.size.x, r.size.y, rad, 1, bc)


## a button of the panel's (#edit button): its own size, its label centred
static func _button(ui, key: String, label: String, fb: F, r: Rect2, lit: bool, fn: Callable) -> void:
	var css: Css = ui.css
	var hov: bool = ui.hovering(r)
	var bg := "#1b3346" if hov else "#132433"
	var bc := "#2b4356"
	var col := "#9fd3ea"
	if lit:
		bg = "#173044"
		bc = "#4b7f9c"
		col = "#cdf1ff"
	_rbox(ui, r, 6, bg, bc)
	var tw := Css.width(fb, label)
	var top := r.position.y + 1 + 6
	css.text_at(fb, label, r.position.x + (r.size.x - tw) / 2, Css.baseline(fb, top), col)
	css.record(key, r, label, col, fb)
	ui.hit(r, fn)


static func _draw(ui, s) -> void:
	var css: Css = ui.css
	var f := F.new("plex-mono", 400, 12)
	var fbold := _ls(F.new("plex-mono", 700, 12), 0.16)
	var fb := F.new("plex-mono", 400, 11)                 # the buttons: 11px, line-height normal
	var fh := F.new("plex-mono", 400, 10.5)
	var fhb := _ls(F.new("plex-mono", 700, 10.5), 0.16)
	var bh := Css.line_height(fb) + 12 + 2               # 28
	var hlh := 10.5 * 1.5

	var brushes := _brush_lines(fb)
	var help := _help_lines(fh, fhb)
	var brushes_h: float = brushes.size() * bh + (brushes.size() - 1) * 5
	var help_h: float = help.size() * hlh
	var out_h := 74.0 if s.ed_out != null else 0.0
	var content_h: float = (LH + 8) + (brushes_h + 8) + (LH + 8) + (help_h + 8) + (bh + 8) + out_h
	var h: float = content_h + 2 * PAD_Y + 2
	var y0: float = ui.H - 12 - h
	var cx := X0 + 1 + PAD_X

	_rbox(ui, Rect2(X0, y0, W, h), 10, "rgba(8,14,22,.94)", "#2b4356")
	css.record("#edit", Rect2(X0, y0, W, h), "", INK, f)
	var y := y0 + 1 + PAD_Y

	# MAP EDITOR · F2 or ` to leave
	css.record("#edit>ed-row", Rect2(cx, y, CW, LH))
	css.text_box("#edit>ed-row>b", fbold, "MAP EDITOR", cx, y, "#8fe7ff", LH)
	var leave := "F2 or ` to leave"
	css.text_box("#edit>ed-row>span", f, leave, cx + CW - Css.width(f, leave), y, INK, LH)
	y += LH + 8

	# the brushes
	css.record("#edBrushes", Rect2(cx, y, CW, brushes_h))
	var n_plain := 0
	for li in brushes.size():
		for it in brushes[li]:
			var b: Dictionary = it[2]
			var sel: bool = b.k == s.ed_brush
			var key := "#edBrushes>sel" if sel else "#edBrushes>button" + ("" if n_plain == 0 else "[%d]" % n_plain)
			if not sel:
				n_plain += 1
			var k: String = b.k
			_button(ui, key, b.label, fb, Rect2(cx + it[0], y + li * (bh + 5), it[1], bh), sel and not s.faithful,
				func(): ui.sim.ed_brush = k)
	y += brushes_h + 8

	# where the pointer is, and how much you've drawn
	css.record("#edit>ed-row[1]", Rect2(cx, y, CW, LH))
	css.text_box("#edPos", f, s.ed_pos, cx, y, INK, LH)
	var count := Editor.count_text(s)
	css.text_box("#edCount", f, count, cx + CW - Css.width(f, count), y, INK, LH)
	y += LH + 8

	# the help
	css.record("#edit>ed-help", Rect2(cx, y, CW, help_h), Html.own_text(Html.collapse(Html.runs(HELP))), "#63849b", fh)
	for i in help.size():
		var base := Css.line_baseline(fh, y, hlh, i)
		for sg in help[i]:
			css.text_at(sg[2], sg[1], cx + sg[0], base, sg[3])
			if sg[4] == "b":
				var l := Css.line(sg[2])
				css.record("#edit>ed-help>b", Rect2(cx + sg[0], base - l[0], Css.width(sg[2], sg[1]), l[0] + l[1]),
					sg[1], sg[3], sg[2])
	y += help_h + 8

	# copy the map · clear my edits
	css.record("#edit>ed-row[2]", Rect2(cx, y, CW, bh))
	var cw := Css.width(fb, "copy the map") + 22
	_button(ui, "#edCopy", "copy the map", fb, Rect2(cx, y, cw, bh), false, func():
		DisplayServer.clipboard_set(Editor.copy_map(ui.sim)))
	var kw := Css.width(fb, "clear my edits") + 22
	_button(ui, "#edClear", "clear my edits", fb, Rect2(cx + CW - kw, y, kw, bh), false, func(): Editor.clear_edits(ui.sim))
	y += bh + 8

	# what COPY THE MAP copied, in a box you can select from
	if s.ed_out != null:
		var r := Rect2(cx, y, CW, 74)
		_rbox(ui, r, 6, "#060c13", "#22384a")
		var fo := F.new("plex-mono", 400, 10)
		var inner := CW - 2 - 12
		var per := maxi(1, int(inner / Css.width(fo, "0")))
		var lines: Array = []          # [text, ends a paragraph]
		for para in String(s.ed_out).split("\n"):
			while para.length() > per:
				lines.append([para.substr(0, per), false])
				para = para.substr(per)
			lines.append([para, true])
		lines[-1][1] = false
		var focus: bool = s.ed_out_focus
		# the box shows the four lines that fit and scrolls the rest (the
		# prototype's showed the top of a fifth, which text here can't be cut to)
		if focus:
			# just copied: all of it selected (Chrome's highlight, as it came
			# out over this background), a newline a character wide
			for i in mini(lines.size(), 4):
				var n: int = lines[i][0].length() + (1 if lines[i][1] else 0)
				css.fill(cx + 1 + 6, y + 1 + 6 + i * 14, mini(n * Css.width(fo, "0"), inner), 14, "#4f759f")
		for i in mini(lines.size(), 4):
			css.text_at(fo, lines[i][0], cx + 1 + 6, Css.line_baseline(fo, y + 1 + 6, 14, i), "#7fb9d4")
		if focus:
			# and Chrome's focus ring: 2px of its blue inside the border, 1px of white outside
			css.round_border(cx - 1, y - 1, CW + 2, 76, 7, 1, "#ffffff")
			css.round_border(cx, y, CW, 74, 6, 2, "#005fcc")
		css.record("#edOut", r)
		ui.hit(r, func(): pass)
