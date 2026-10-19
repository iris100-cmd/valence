extends RefCounted
## The three menus — #bondmenu, #partymenu and #summon — laid out from the
## prototype's CSS and drawn from the same data its renderBondMenu,
## renderPartyMenu and renderSummon wrote into HTML. Their clicks call what
## the prototype's click handlers called (Gacha.nav_bond, party_toggle,
## summon_pull …), through hit regions registered as each button is drawn.

const Css := preload("res://ui/css.gd")
const Html := preload("res://ui/html.gd")
const Gacha := preload("res://core/sim/gacha.gd")
const F := Css.F

const INK := "#cfe3f2"
const INK_DIM := "#6f8399"


static func _ls(f: F, em: float) -> F:
	return f.with_ls_px(em * f.size)


static func paint(ui) -> void:
	var s = ui.sim
	var map: bool = s.map_open
	# each menu is drawn once and kept while nothing it shows changes (ui/screen.gd's
	# block) — the mouse included, for what's lit under it
	var mouse: Vector2 = ui.mouse.round()
	var op: float = ui.fade("menu:bond", 0.0 if map else (1.0 if s.bond_open else 0.0), 0.18)
	if op > 0:
		ui.block("bond", [snappedf(op, 0.01), s.bond_index, s.discovered.keys(), s.stock, s.roster.size(), s.electrons, mouse],
			func(): _bond(ui, s, op))
	var pop: float = ui.fade("menu:party", 0.0 if map else (1.0 if s.party_menu_open else 0.0), 0.18)
	if pop > 0:
		ui.block("party", [snappedf(pop, 0.01), s.party, s.active, s.roster, s.stock,
			s.roster.map(func(id): return [roundi(s.hp_pool[id]), s.lvl_of(id), s.xp_of(id)]), mouse],
			func(): _party(ui, s, pop))
	# the summon screen hides while a pull plays over it (the prototype took its
	# .on off for the animation and put it back after)
	var sop: float = ui.fade("menu:summon", 0.0 if map else (1.0 if s.summon_open and s.gacha == null else 0.0), 0.18)
	if sop > 0:
		# a ten-pull's cards pop in, a .07s stagger, .38s each
		if ui.anim.get("smres", null) != s.multi_results:
			ui.anim.smres = s.multi_results
			ui.anim.smres_at = ui.now
		var since: float = ui.now - ui.anim.get("smres_at", -10.0)
		ui.block("summon", [snappedf(sop, 0.01), s.hplus, s.forced_pulls.size(), Gacha.named_remaining(s),
			s.multi_results.map(func(q): return q.sym) if s.multi_results != null else null,
			snappedf(since, 1.0 / 60) if since < 1.1 else -1.0, mouse],
			func(): _summon(ui, s, sop))


## runs from a bit of the prototype's HTML, in a container's font, with
## per-tag fonts and colours
static func _runs(html: String, base: F, col: Variant, fonts: Dictionary, cols: Dictionary, margins := {}) -> Array:
	var out: Array = []
	for r in Html.collapse(Html.runs(html)):
		var tag: String = r.tag
		out.append({"text": r.text, "f": fonts.get(tag, base), "col": r.color if r.color != "" else cols.get(tag, col),
			"tag": tag, "ml": margins.get(tag, 0.0) if r.text != "" else 0.0})
	return out


# ═══ the bond menu ════════════════════════════════════════════════════════

static func _bond(ui, s, op: float) -> void:
	if op <= 0.0:
		return
	var css: Css = ui.css
	var c = ui.c
	css.push_opacity(op)
	css.fill(0, 0, ui.W, ui.H, "rgba(3,6,12,.78)")
	css.record("#bondmenu", Rect2(0, 0, ui.W, ui.H))
	var cp: Dictionary = s.COMPOUNDS[s.bond_index]
	var known: bool = s.discovered.has(cp.key)
	var ok := Gacha.can_bond(s, cp)
	var enough := Gacha.have_all(s, cp)
	var pw := 380.0
	var px: float = (ui.W - pw) / 2
	# heights first, to centre the panel
	var fh := _ls(F.new("chakra", 400, 10), 0.3)
	var chips := _chips(s, cp, known)
	var blurb_f := F.new("plex-sans", 400, 12)
	var blurb_html: String = cp.blurb if known else ("You are holding everything this needs. It has a name — you just have not seen it yet."
		if enough else "Something bonds here. The pieces you are missing are the ones marked <b>?</b>")
	var blurb_w := 36 * Css.width(blurb_f, "0")
	var blurb_text := Html.own_text(Html.collapse(Html.runs(blurb_html))) if not blurb_html.contains("<") else \
		"".join(Html.collapse(Html.runs(blurb_html)).map(func(r): return r.text))
	var blurb_lines: Array = Css.wrap(blurb_f, blurb_text, blurb_w)
	var blurb_h := maxf(38.0, blurb_lines.size() * 12 * 1.55)
	var card_h := 1 + 18 + 60 + 14 + 27 + 12 + blurb_h + 14 + 34 + 16 + 1
	var foot_html := ("<b>ENTER</b> bond &nbsp;·&nbsp; " if ok else ("missing reagents &nbsp;·&nbsp; " if not enough
		else ("not enough electrons &nbsp;·&nbsp; " if s.electrons < cp.cost else ""))) \
		+ "<b>&#9664; &#9654;</b> browse &nbsp;·&nbsp; <b>B</b> close"
	var ff := _ls(F.new("chakra", 400, 10), 0.14)
	var foot := _runs(foot_html, ff, INK_DIM, {"b": _ls(F.new("chakra", 700, 10), 0.14)}, {"b": "#8fe7ff"})
	var foot_m := Css.measure_line(foot, ff)
	var ph: float = 13 + 12 + card_h + 12 + 6 + 12 + foot_m[1] + foot_m[2]
	var py: float = (ui.H - ph) / 2
	css.record("#bondmenu>bm-panel", Rect2(px, py, pw, ph))

	# CHEMICAL REACTION 1 / 7
	var head := [{"text": "CHEMICAL REACTION ", "f": fh, "col": INK_DIM, "tag": ""},
		{"text": "%d / %d" % [s.bond_index + 1, s.COMPOUNDS.size()], "f": _ls(F.new("plex-mono", 400, 10), 0.1),
			"col": "#4b5c6b", "tag": "em", "ml": 8.0}]
	var hr := css.draw_line("#bondmenu>bm-panel>bm-head", head, fh, px, py, pw)
	css.record("#bondmenu>bm-panel>bm-head", Rect2(px, py, pw, hr.size.y), "CHEMICAL REACTION", INK_DIM, fh)

	# the card
	var cy: float = py + 13 + 12
	var card := "#bondmenu>bm-panel>bm-card"
	css.box(px, cy, pw, card_h, "rgba(8,18,28,.94)", 1, "rgba(107,231,245,.55)" if ok else "rgba(111,131,153,.35)")
	css.record(card, Rect2(px, cy, pw, card_h))
	var ix := px + 1 + 20
	var iw := pw - 2 - 40
	var ry := cy + 1 + 18
	css.record(card + ">bm-row", Rect2(ix, ry, iw, 60))
	_arrow(ui, card + ">bm-row>bm-arrow", "◀", ix, ry + 10, func(): Gacha.nav_bond(s, -1))
	_arrow(ui, card + ">bm-row>bm-arrow[1]", "▶", ix + iw - 28, ry + 10, func(): Gacha.nav_bond(s, 1))
	var mx := ix + 28 + 10
	var mw := iw - 76
	css.record(card + ">bm-row>bm-mid", Rect2(mx, ry, mw, 60))
	var formula: String = Html.decode(cp.sym) if known else "???"
	var fform := F.new("chakra", 700, 40)
	if not known:
		fform = _ls(fform, 0.08)
	var fcol: String = "#eafdff" if ok and known else ("#5b6e80" if not known else "#7d94a8")
	var fw := Css.width(fform, formula)
	var fbase := Css.baseline(fform, ry, 42)
	if ok and known:
		css.text_shadow(fform, formula, mx + (mw - fw) / 2, fbase, 0, 0, 26, "rgba(107,231,245,.45)")
	css.text_at(fform, formula, mx + (mw - fw) / 2, fbase, fcol)
	css.record(card + ">bm-row>bm-mid>bm-formula", Rect2(mx, ry, mw, 42), formula, fcol, fform)
	var fname := _ls(F.new("chakra", 400, 11), 0.28)
	var nm: String = cp.name if known else "UNIDENTIFIED"
	var nw := Css.width(fname, nm)
	css.text_at(fname, nm, mx + (mw - nw) / 2, Css.baseline(fname, ry + 46), "#6be7f5")
	css.record(card + ">bm-row>bm-mid>bm-name", Rect2(mx, ry + 46, mw, 14), nm, "#6be7f5", fname)

	# reagent chips
	var chy := ry + 60 + 14
	css.record(card + ">bm-chips", Rect2(ix, chy, iw, 27))
	var total := 0.0
	for ch in chips:
		total += ch.w
	total += 7 * (chips.size() - 1)
	var chx := ix + (iw - total) / 2
	for i in chips.size():
		_chip(ui, card + ">bm-chips>chip" + ("" if i == 0 else "[%d]" % i), chips[i], chx, chy)
		chx += chips[i].w + 7

	# the blurb
	var by := chy + 27 + 12
	var bx := ix + (iw - blurb_w) / 2
	var blh := 12 * 1.55
	for i in blurb_lines.size():
		var ln: String = blurb_lines[i]
		_blurb_line(css, card + ">bm-blurb", ln, blurb_f, bx, by + i * Css.lu(blh), blurb_w, blh)
	css.record(card + ">bm-blurb", Rect2(bx, by, blurb_w, blurb_h), blurb_text.replace("?", "?") if known else
		Html.own_text(Html.collapse(Html.runs(blurb_html))), "#8ea5b8", blurb_f)

	# BOND COST
	var coy := by + blurb_h + 14
	css.fill(ix, coy, iw, 1, "rgba(79,214,224,.18)")
	css.record(card + ">bm-cost", Rect2(ix, coy, iw, 34))
	var fc := _ls(F.new("chakra", 400, 10), 0.16)
	var cost_runs := [
		{"text": "BOND COST", "f": fc, "col": INK_DIM, "tag": "span"},
		{"text": ("%d e⁻" % cp.cost) if known else "?? e⁻", "f": F.new("plex-mono", 700, 17),
			"col": "#4fd6e0" if s.electrons >= cp.cost else "#ff7a59", "tag": "b", "ml": 8.0},
		{"text": "you have %d" % s.electrons, "f": F.new("plex-mono", 400, 10), "col": INK_DIM, "tag": "i", "ml": 8.0}]
	css.draw_line(card + ">bm-cost", cost_runs, fc, ix, coy + 1 + 11, iw)

	# the dots
	var dy := cy + card_h + 12
	var n: int = s.COMPOUNDS.size()
	var dw := n * 6 + (n - 1) * 5
	var dx := px + (pw - dw) / 2
	css.record("#bondmenu>bm-panel>bm-dots", Rect2(px, dy, pw, 6))
	for i in n:
		var on: bool = i == s.bond_index
		var kn: bool = s.discovered.has(s.COMPOUNDS[i].key)
		var bg: Variant = "#eafdff" if on else ("rgba(107,231,245,.45)" if kn else null)
		var bc := "#eafdff" if on else ("rgba(107,231,245,.6)" if kn else "rgba(120,150,175,.45)")
		css.box(dx + i * 11, dy, 6, 6, bg, 1, bc)
		css.record("#bondmenu>bm-panel>bm-dots>bdot" + ("" if i == 0 else "[%d]" % i), Rect2(dx + i * 11, dy, 6, 6))

	# the foot
	var foy := dy + 6 + 12
	var fr := css.draw_line("#bondmenu>bm-panel>bm-foot", foot, ff, px, foy, pw)
	css.record("#bondmenu>bm-panel>bm-foot", Rect2(px, foy, pw, fr.size.y),
		Html.own_text(Html.collapse(Html.runs(foot_html))), INK_DIM, ff)
	css.pop_opacity()


## a run of the blurb, which can hold a <b>? — drawn centred in its line
static func _blurb_line(css: Css, key: String, ln: String, f: F, x: float, top: float, w: float, lh: float) -> void:
	var lw := Css.width(f, ln)
	var base: float = Css.baseline(f, top, lh)
	var sx := x + (w - lw) / 2
	var q := ln.find("?")
	if q >= 0 and ln.ends_with("?"):
		# "marked ?" — the ? is <b>, bright and bold
		css.text_at(f, ln.substr(0, q), sx, base, "#8ea5b8")
		var fb := F.new("plex-sans", 700, 12)
		var bx := sx + Css.width(f, ln.substr(0, q))
		css.text_at(fb, "?", bx, base, "#8fe7ff")
		css.record(key + ">b", Rect2(bx, base - Css.line(fb)[0], Css.width(fb, "?"), Css.line_height(fb)), "?", "#8fe7ff", fb)
	else:
		css.text_at(f, ln, sx, base, "#8ea5b8")


## the chips: [{w, html-ish parts}] for each atom the compound needs
static func _chips(s, cp: Dictionary, known: bool) -> Array:
	var out: Array = []
	var fm := F.new("plex-mono", 400, 11)
	for part in cp.formula:
		var sym: String = part[0]
		var n := int(part[1])
		var have := Gacha.count(s, sym)
		var met := have >= n
		if not known and not met:
			var fq := F.new("plex-mono", 400, 13)
			# min-width 30, and box-sizing is border-box: 30 is the whole chip
			out.append({"unk": true, "f": fq, "w": maxf(30.0, Css.width(fq, "?") + 18 + 2)})
			continue
		var runs := [{"text": "%d " % n, "f": fm, "col": "#eafdff" if met else "#ffb098", "tag": ""},
			{"text": sym, "f": F.new("chakra", 700, 13), "col": "#eafdff" if met else "#ffb098", "tag": "b"},
			{"text": " ", "f": fm, "col": "", "tag": ""},
			{"text": "%d/%d" % [have, n], "f": fm, "col": INK_DIM, "tag": "i", "ml": 3.0}]
		var m := Css.measure_line(runs, fm)
		out.append({"unk": false, "met": met, "runs": runs, "w": m[0] + 18 + 2, "own": "%d" % n})
	return out


static func _chip(ui, key: String, ch: Dictionary, x: float, y: float) -> void:
	var css: Css = ui.css
	if ch.unk:
		css.box(x, y, ch.w, 27, null, 1, "rgba(120,150,175,.35)")
		var fq: F = ch.f
		css.text_at(fq, "?", x + (ch.w - Css.width(fq, "?")) / 2, Css.baseline(fq, y + 5), "#5b6e80")
		css.record(key, Rect2(x, y, ch.w, 27), "?", "#5b6e80", fq)
		return
	css.box(x, y, ch.w, 27, null, 1, "rgba(107,231,245,.7)" if ch.met else "rgba(255,122,89,.5)")
	css.record(key, Rect2(x, y, ch.w, 27), ch.own, "#eafdff" if ch.met else "#ffb098", F.new("plex-mono", 400, 11))
	css.draw_line(key, ch.runs, F.new("plex-mono", 400, 11), x + 1 + 9, y + 1 + 4)


## the bond menu's ◀ ▶: 28 by 40, a thin border that lights on hover
static func _arrow(ui, key: String, glyph: String, x: float, y: float, fn: Callable) -> void:
	var css: Css = ui.css
	var hov: bool = ui.hovering(Rect2(x, y, 28, 40))
	css.box(x, y, 28, 40, null, 1, "#8fe7ff" if hov else "rgba(120,150,175,.3)")
	var f := F.new("plex-sans", 400, 12)
	var gw := Css.width(f, glyph)
	css.text_at(f, glyph, x + (28 - gw) / 2, Css.baseline(f, y + (40 - Css.line_height(f, glyph)) / 2.0), "#eafdff" if hov else "#8ea5b8")
	css.record(key, Rect2(x, y, 28, 40), glyph, "#8ea5b8", null)
	ui.hit(Rect2(x, y, 28, 40), fn)


# ═══ the party menu ═══════════════════════════════════════════════════════

const PM_HEADS := [["ACTIVE PARTY", "— who you fight as, mapped to 1–4"],
	["CHARACTERS", "— named, playable, part of the story"],
	["LOOSE ATOMS", "— unnamed reagents, every bit as bondable"]]


static func _pmhead(css: Css, key: String, i: int, x: float, y: float) -> void:
	var f := _ls(F.new("chakra", 400, 10), 0.28)
	var runs := [{"text": PM_HEADS[i][0] + " ", "f": f, "col": "#8fe7ff", "tag": ""},
		{"text": PM_HEADS[i][1], "f": _ls(F.new("chakra", 400, 10), 0.06), "col": "#5b6e80", "tag": "em"}]
	var r := css.draw_line(key, runs, f, x, y)
	css.record(key, Rect2(x, y, 780, r.size.y), PM_HEADS[i][0], "#8fe7ff", f)


static func _party(ui, s, op: float) -> void:
	if op <= 0.0:
		return
	var css: Css = ui.css
	css.push_opacity(op)
	css.fill(0, 0, ui.W, ui.H, "rgba(3,6,12,.965)")
	css.record("#partymenu", Rect2(0, 0, ui.W, ui.H))
	var pw := 780.0
	var px: float = (ui.W - pw) / 2
	# the tiles' rows, and the loose atoms', decide the panel's height
	var nt: int = s.roster.size()
	var rows := int(ceilf(nt / 5.0))
	var grid_h := rows * 166 + (rows - 1) * 8
	var loose: Array = s.stock.keys().filter(func(k): return s.stock[k] > 0 and s.ELEMENTS.has(k))
	var stock_h := _stock_height(s, loose, pw)
	# the foot's line has ◀ in it, which the browser drew from a taller font
	var foot_lh := float(Css.line_height(_ls(F.new("chakra", 400, 10), 0.14), "◀"))
	var ph: float = 13 + 9 + 84 + 20 + 13 + 9 + grid_h + 16 + 13 + 9 - 6 + stock_h + 16 + 1 + 11 + foot_lh
	var py: float = (ui.H - ph) / 2
	var pk := "#partymenu>pmpanel"
	css.record(pk, Rect2(px, py, pw, ph))
	_pmhead(css, pk + ">pmhead", 0, px, py)
	var sy := py + 13 + 9
	css.record(pk + ">pmslots", Rect2(px, sy, pw, 84))
	for i in s.MAX_PARTY:
		_pmslot(ui, s, i, px + i * (189 + 8), sy)
	var gy := sy + 84 + 20
	_pmhead(css, pk + ">pmhead[1]", 1, px, gy)
	var ty := gy + 13 + 9
	css.record(pk + ">pmgrid", Rect2(px, ty, pw, grid_h))
	for i in nt:
		_pmtile(ui, s, i, px + (i % 5) * (148 + 8), ty + int(i / 5) * (166 + 8))
	var ly := ty + grid_h + 16
	_pmhead(css, pk + ">pmhead[2]", 2, px, ly)
	var sty := ly + 13 + 9 - 6
	_stock(ui, s, loose, px, sty, pw, stock_h)
	var foy := sty + stock_h + 16
	_pmfoot(ui, s, px, foy, pw)
	css.pop_opacity()


static func _pmslot(ui, s, i: int, x: float, y: float) -> void:
	var css: Css = ui.css
	var key := "#partymenu>pmpanel>pmslots>pmslot" + ("" if i == 0 else "[%d]" % i)
	var fkey := F.new("plex-mono", 400, 9)
	if i >= s.party.size():
		_dashed_box(ui, x, y, 189, 84, "rgba(120,150,175,.2)")
		css.fill(x + 1, y + 1, 187, 82, "rgba(8,16,26,.7)")
		css.record(key, Rect2(x, y, 189, 84))
		css.text_box(key + ">pmkey", fkey, str(i + 1), x + 1 + 6, y + 1 + 4, INK_DIM)
		var fe := _ls(F.new("chakra", 400, 9), 0.2)
		var ew := Css.width(fe, "empty")
		css.text_at(fe, "empty", x + 1 + (187 - ew) / 2, Css.baseline(fe, y + 1 + (82 - Css.line_height(fe)) / 2.0), "#3f4f5e")
		css.record(key + ">pmempty", Rect2(x + 1, y + 1, 187, 82), "empty", "#3f4f5e", fe)
		return
	var id: String = s.party[i]
	var ch: Dictionary = s.CHARS[id]
	var col: String = ch.color
	var cur: bool = i == s.active
	if cur:
		css.box_shadow(x, y, 189, 84, 0, 0, 16, -4, col)
	css.box(x, y, 189, 84, "rgba(8,16,26,.7)", 1, col if cur else "rgba(120,150,175,.28)")
	css.record(key, Rect2(x, y, 189, 84))
	css.text_box(key + ">pmkey", fkey, str(i + 1), x + 1 + 6, y + 1 + 4, INK_DIM)
	# × benches them — not the last one standing
	var fx := F.new("chakra", 400, 13)
	var xw := Css.width(fx, "×") + 8
	var can_rm: bool = s.party.size() >= 2
	var xr := Rect2(x + 1 + 187 - 3 - xw, y + 1 + 2, xw, 17)
	_text_button(ui, key + ">pmx", "×", fx, xr, can_rm, func(): Gacha.party_remove(s, id), 13.0)
	var fs := F.new("chakra", 700, 26)
	var sw := Css.width(fs, ch.sym)
	css.text_at(fs, ch.sym, x + 1 + (187 - sw) / 2, Css.baseline(fs, y + 1 + 18, 26), col)
	css.record(key + ">pmsym", Rect2(x + 1, y + 1 + 18, 187, 26), ch.sym, col, fs)
	var fn := _ls(F.new("chakra", 400, 8), 0.16)
	var nw := Css.width(fn, ch.name)
	css.text_at(fn, ch.name, x + 1 + (187 - nw) / 2, Css.baseline(fn, y + 1 + 50), "#8ea5b8")
	css.record(key + ">pmname", Rect2(x + 1, y + 1 + 50, 187, 10), ch.name, "#8ea5b8", fn)
	css.fill(x + 1 + 8, y + 1 + 64, 171, 2, "rgba(255,255,255,.12)")
	css.record(key + ">pmbar", Rect2(x + 9, y + 65, 171, 2))
	var pct := roundf(100 * clampf(s.hp_pool[id] / float(ch.maxhp), 0, 1)) / 100
	if pct > 0:
		css.fill(x + 9, y + 65, 171 * pct, 2, col)
		css.record(key + ">pmbar>i", Rect2(x + 9, y + 65, 171 * pct, 2))
	var flv := F.new("plex-mono", 400, 8)
	css.text_box(key + ">pmlv", flv, "Lv %d" % s.lvl_of(id), x + 1 + 5, y + 1 + 82 - 3 - Css.line_height(flv), "#ffd08a")
	# ◀ ▶ under it, reordering
	var fa := F.new("chakra", 400, 9)
	var lw := Css.width(fa, "◀") + 8
	var rw := Css.width(fa, "▶") + 8
	var ay := y + 1 + 82 - 3 - 13
	var ax := x + 1 + (187 - (lw + 14 + rw)) / 2
	css.record(key + ">pmarrows", Rect2(x + 1, ay, 187, 13))
	_text_button(ui, key + ">pmarrows>button", "◀", fa, Rect2(ax, ay, lw, 13), i > 0, func(): Gacha.party_move(s, i, -1), 9.0)
	_text_button(ui, key + ">pmarrows>button[1]", "▶", fa, Rect2(ax + lw + 14, ay, rw, 13), i < s.party.size() - 1,
		func(): Gacha.party_move(s, i, 1), 9.0)


## a borderless text button (the party menu's × and ◀ ▶): dim, brighter on
## hover, a fifth as opaque when disabled; line-height 1
static func _text_button(ui, key: String, glyph: String, f: F, r: Rect2, enabled: bool, fn: Callable, lh: float) -> void:
	var css: Css = ui.css
	var hov: bool = enabled and ui.hovering(r)
	css.push_opacity(1.0 if enabled else 0.2)
	var gw := Css.width(f, glyph)
	css.text_at(f, glyph, r.position.x + (r.size.x - gw) / 2, Css.baseline(f, r.position.y + (r.size.y - lh) / 2, lh),
		"#eafdff" if hov else "#5b6e80")
	css.record(key, r, glyph, "#5b6e80", f)
	css.pop_opacity()
	if enabled:
		ui.hit(r, fn)


static func _dashed_box(ui, x: float, y: float, w: float, h: float, col: Variant) -> void:
	var css: Css = ui.css
	for i in range(0, int(w), 6):
		css.fill(x + i, y, minf(3, w - i), 1, col)
		css.fill(x + i, y + h - 1, minf(3, w - i), 1, col)
	for i in range(0, int(h), 6):
		css.fill(x, y + i, 1, minf(3, h - i), col)
		css.fill(x + w - 1, y + i, 1, minf(3, h - i), col)


static func _pmtile(ui, s, i: int, x: float, y: float) -> void:
	var css: Css = ui.css
	var c = ui.c
	var id: String = s.roster[i]
	var ch: Dictionary = s.CHARS[id]
	var col: String = ch.color
	var cl: Dictionary = s.class_of(id)
	var in_party: bool = s.party.has(id)
	var full: bool = s.party.size() >= s.MAX_PARTY
	var blocked := not in_party and full
	var key := "#partymenu>pmpanel>pmgrid>pmtile" + ("" if i == 0 else "[%d]" % i)
	var r := Rect2(x, y, 148, 166)
	var hov: bool = ui.hovering(r)
	var lift := -2.0 if hov and not blocked else 0.0
	css.push_opacity(0.55 if blocked else 1.0)
	c.save()
	c.translate(0, lift)
	var bcol: Variant = col if (in_party or hov) else "rgba(120,150,175,.24)"
	if blocked and hov:
		bcol = "rgba(255,122,89,.5)"
	css.box(x, y, 148, 166, "rgba(20,40,56,.7)" if in_party else "rgba(8,16,26,.62)", 1, bcol)
	css.record(key, Rect2(x, y, 148, 166))
	var fnum := F.new("plex-mono", 400, 10)
	var num := str(int(ch.num))
	css.text_box(key + ">pmnum", fnum, num, x + 148 - 1 - 8 - Css.width(fnum, num), y + 1 + 6, "#5b6e80")
	# the content, centred down the tile if it fits (a button centres what it holds)
	var cx := x + 1 + 10
	var cw := 126.0
	var fnote := F.new("plex-sans", 400, 10)
	var fhow := F.new("plex-sans", 400, 9, 0.0, true)
	var note_lines: Array = Css.wrap(fnote, ch.note, cw)
	var how_lines: Array = Css.wrap(fhow, cl.blurb, cw)
	var note_h := note_lines.size() * 13.5
	var how_h := how_lines.size() * 9 * 1.35
	var content_h := 24 + 2 + 13 + 17 + 4 + note_h + 3 + how_h
	var top := y + 1 + 8 + maxf(0.0, (134 - content_h) / 2)
	var fs := F.new("chakra", 700, 24)
	css.text_at(fs, ch.sym, cx, Css.baseline(fs, top, 24), col)
	css.record(key + ">pmtsym", Rect2(cx, top, cw, 24), ch.sym, col, fs)
	var fn := _ls(F.new("chakra", 400, 10), 0.18)
	css.text_at(fn, ch.name, cx, Css.baseline(fn, top + 26), INK)
	css.record(key + ">pmtname", Rect2(cx, top + 26, cw, 13), ch.name, INK, fn)
	# the class, a little rounded box
	var fc := _ls(F.new("chakra", 400, 7.5), 0.18)
	var clw := Css.width(fc, cl.name) + 10 + 2
	var cly := top + 26 + 13 + 4
	css.round_border(cx, cly, clw, 13, 3, 1, cl.tint)
	css.text_at(fc, cl.name, cx + 1 + 5, Css.baseline(fc, cly + 2), cl.tint)
	css.record(key + ">pmcls", Rect2(cx, cly, clw, 13), cl.name, cl.tint, fc)
	var ny := cly + 13 + 4
	for k in note_lines.size():
		css.text_at(fnote, note_lines[k], cx, Css.line_baseline(fnote, ny, 13.5, k), "#7f96aa")
	css.record(key + ">pmnote", Rect2(cx, ny, cw, note_h), ch.note, "#7f96aa", fnote)
	var hy := ny + note_h + 3
	var hlh := 9 * 1.35
	for k in how_lines.size():
		css.text_at(fhow, how_lines[k], cx, Css.line_baseline(fhow, hy, hlh, k), "#5b6e80")
	css.record(key + ">pmhow", Rect2(cx, hy, cw, how_h), cl.blurb, "#5b6e80", fhow)
	var ftag := _ls(F.new("chakra", 400, 8), 0.16)
	var tag := "IN PARTY" if in_party else ("PARTY FULL" if full else "BENCHED")
	css.text_box(key + ">pmtag", ftag, tag, x + 1 + 10, y + 166 - 1 - 6 - Css.line_height(ftag), col if in_party else "#5b6e80")
	# Lv, and xp under it in small
	var flv := F.new("plex-mono", 400, 9)
	var fxp := F.new("plex-mono", 400, 7)
	var lv: int = s.lvl_of(id)
	var lt := "Lv %d" % lv
	var xt := "MAX" if lv >= s.MAX_LEVEL else "%d / %d" % [s.xp_of(id), s.xp_need(lv)]
	var lvw := maxf(Css.width(flv, lt), Css.width(fxp, xt))
	var lx := x + 148 - 1 - 8 - lvw
	var lyy := y + 166 - 1 - 16 - 21
	css.text_at(flv, lt, lx + lvw - Css.width(flv, lt), Css.baseline(flv, lyy), "#ffd08a")
	css.record(key + ">pmlvl", Rect2(lx, lyy, lvw, 21), lt, "#ffd08a", flv)
	css.text_at(fxp, xt, lx + lvw - Css.width(fxp, xt), Css.baseline(fxp, lyy + 12), "#5b6e80")
	css.record(key + ">pmlvl>em", Rect2(lx, lyy + 12, lvw, 9), xt, "#5b6e80", fxp)
	css.fill(x + 1, y + 166 - 1 - 2, 146, 2, "rgba(255,208,138,.14)")
	css.record(key + ">pmxp", Rect2(x + 1, y + 163, 146, 2))
	var xk := minf(1, float(s.xp_of(id)) / s.xp_need(lv))
	if xk > 0:
		css.fill(x + 1, y + 163, roundf(100 * xk) / 100 * 146, 2, "rgba(255,208,138,.8)")
		css.record(key + ">pmxp>i", Rect2(x + 1, y + 163, roundf(100 * xk) / 100 * 146, 2))
	c.restore()
	css.pop_opacity()
	ui.hit(r, func(): Gacha.party_toggle(s, id))


static func _stock_height(s, loose: Array, pw: float) -> float:
	if loose.is_empty():
		return 14.0
	var rows := 1
	var x := 0.0
	for sym in loose:
		var w := _stock_chip_w(s, sym)
		if x > 0 and x + w > pw:
			rows += 1
			x = 0.0
		x += w + 6
	return rows * 25 + (rows - 1) * 6


static func _stock_runs(s, sym: String) -> Array:
	var el: Dictionary = s.ELEMENTS[sym]
	var fm := F.new("plex-mono", 400, 11)
	return [{"text": sym, "f": F.new("chakra", 700, 13), "col": el.color, "tag": "b"},
		{"text": " ×%d " % s.stock[sym], "f": fm, "col": "#9fb3c8", "tag": ""},
		{"text": el.name, "f": fm, "col": "#5b6e80", "tag": "i"}]


static func _stock_chip_w(s, sym: String) -> float:
	return Css.measure_line(_stock_runs(s, sym), F.new("plex-mono", 400, 11))[0] + 16 + 2


static func _stock(ui, s, loose: Array, x: float, y: float, w: float, h: float) -> void:
	var css: Css = ui.css
	var key := "#partymenu>pmpanel>pmstock"
	css.record(key, Rect2(x, y, w, h))
	if loose.is_empty():
		var f := F.new("plex-sans", 400, 11)
		css.text_box(key + ">pmnone", f, "No loose atoms yet. Summon some — they have no names, but they bond just the same.", x, y, "#4b5c6b")
		return
	var cx := x
	var cy := y
	for i in loose.size():
		var sym: String = loose[i]
		var cw := _stock_chip_w(s, sym)
		if cx > x and cx + cw > x + w:
			cx = x
			cy += 25 + 6
		var k := key + ">pmchip" + ("" if i == 0 else "[%d]" % i)
		css.box(cx, cy, cw, 25, "rgba(8,16,26,.5)", 1, "rgba(120,150,175,.28)")
		css.record(k, Rect2(cx, cy, cw, 25), "×%d" % s.stock[sym], "#9fb3c8", F.new("plex-mono", 400, 11))
		css.draw_line(k, _stock_runs(s, sym), F.new("plex-mono", 400, 11), cx + 1 + 8, cy + 1 + 3)
		cx += cw + 6


static func _pmfoot(ui, s, x: float, y: float, w: float) -> void:
	var css: Css = ui.css
	var key := "#partymenu>pmpanel>pmfoot"
	css.fill(x, y, w, 1, "rgba(79,214,224,.16)")
	css.record(key, Rect2(x, y, w, 1 + 11 + Css.line_height(_ls(F.new("chakra", 400, 10), 0.14), "◀")))
	var ff := _ls(F.new("chakra", 400, 10), 0.14)
	# REAGENTS: how many of each symbol you own, named and loose
	var syms := {}
	for id in s.roster:
		var sy: String = s.CHARS[id].sym
		syms[sy] = syms.get(sy, 0) + 1
	for k in s.stock:
		if s.stock[k] > 0:
			syms[k] = syms.get(k, 0) + s.stock[k]
	var html := "REAGENTS &nbsp;" + "&nbsp; ".join(syms.keys().map(func(k): return "<b>%d</b>&thinsp;%s" % [syms[k], k]))
	var ft := _ls(F.new("chakra", 400, 10), 0.2)
	# (the <b>s are Plex Mono, but the tally's .2em letter-spacing carries into them)
	var tally := _runs(html, ft, INK_DIM, {"b": F.new("plex-mono", 700, 10).with_ls_px(2.0)}, {"b": "#4fd6e0"})
	var ty := y + 1 + 11
	var tr := css.draw_line(key + ">pmtally", tally, ft, x, ty)
	css.record(key + ">pmtally", tr, Html.own_text(Html.collapse(Html.runs(html))), INK_DIM, ft)
	var rhtml := "click to field or bench &nbsp;·&nbsp; <b>&#9664; &#9654;</b> reorder &nbsp;·&nbsp; <b>P</b> close"
	var right := _runs(rhtml, ff, "#5b6e80", {"b": _ls(F.new("chakra", 700, 10), 0.14)}, {"b": "#8fe7ff"})
	var rm := Css.measure_line(right, ff)
	var rx: float = x + w - rm[0]
	var rr := css.draw_line(key + ">span", right, ff, rx, ty)
	css.record(key + ">span", rr, Html.own_text(Html.collapse(Html.runs(rhtml))), "#5b6e80", ff)


# ═══ the summon screen ════════════════════════════════════════════════════

static func _summon(ui, s, op: float) -> void:
	if op <= 0.0:
		return
	var css: Css = ui.css
	css.push_opacity(op)
	css.fill(0, 0, ui.W, ui.H, "rgba(3,6,12,.965)")
	css.record("#summon", Rect2(0, 0, ui.W, ui.H))
	var pw := 660.0
	var px: float = (ui.W - pw) / 2
	var results: Variant = s.multi_results
	# vertical margins collapse: the buttons' 4 on top of the 20 (or the cards' 18) above is no gap more
	var res_h := (2 * 86 + 7 + 18) if results != null else 0
	var ph: float = 13 + 16 + 40 + 8 + 12 + 6 + 14 + 20 + res_h + 64 + 14 + 13
	var py: float = (ui.H - ph) / 2
	var pk := "#summon>smpanel"
	css.record(pk, Rect2(px, py, pw, ph))
	var fh := _ls(F.new("chakra", 400, 10), 0.28)
	var head := [{"text": "SUMMON ", "f": fh, "col": "#8fe7ff", "tag": ""},
		{"text": "— every ion calls somebody who already exists", "f": _ls(F.new("chakra", 400, 10), 0.06), "col": "#5b6e80", "tag": "em"}]
	var hr := css.draw_line(pk + ">smhead", head, fh, px, py, pw)
	css.record(pk + ">smhead", Rect2(px, py, pw, hr.size.y), "SUMMON", "#8fe7ff", fh)
	# the balance: a big number, its label on the same baseline
	var by := py + 13 + 16
	css.record(pk + ">smbal", Rect2(px, by, pw, 40))
	var fb := F.new("plex-mono", 600, 40)
	var fs := _ls(F.new("chakra", 400, 10), 0.2)
	var bt := str(s.hplus)
	var bw := Css.width(fb, bt)
	var sw := Css.width(fs, "H⁺ BANKED")
	var bx := px + (pw - (bw + 9 + sw)) / 2
	var base: float = by + (40 - Css.line_height(fb)) / 2.0 + Css.line(fb)[0]
	css.text_at(fb, bt, bx, base, "#ffb098")
	css.record(pk + ">smbal>b", Rect2(bx, by, bw, 40), bt, "#ffb098", fb)
	css.text_at(fs, "H⁺ BANKED", bx + bw + 9, base, INK_DIM)
	css.record(pk + ">smbal>span", Rect2(bx + bw + 9, base - Css.line(fs)[0], sw, Css.line_height(fs)), "H⁺ BANKED", INK_DIM, fs)
	# the rates, rarest first
	var ry := by + 40 + 8
	var fr := _ls(F.new("chakra", 400, 9), 0.14)
	var rates: Array = []
	var order: Array = s.RARITY_ORDER.duplicate()
	order.reverse()
	for i in order.size():
		var R: Dictionary = s.RARITY[order[i]]
		if i > 0:
			rates.append({"text": "  ·  ", "f": fr, "col": INK, "tag": ""})
		rates.append({"text": "%s %d%%" % [R.label, int(R.rate * 100 + 0.5)], "f": fr, "col": R.color, "tag": "span"})
	var rr := css.draw_line(pk + ">smrates", rates, fr, px, ry, pw)
	css.record(pk + ">smrates", Rect2(px, ry, pw, rr.size.y), "· · ·", INK, fr)
	# named ones still out there
	var ny := ry + 12 + 6
	var fn := F.new("plex-sans", 400, 11)
	var left: int = Gacha.named_remaining(s)
	var named: Array
	if left > 0:
		named = [{"text": str(left), "f": F.new("plex-mono", 700, 11), "col": "#eafdff", "tag": "b"},
			{"text": " named atom%s still out there — %d%% of any tier that still has one" % ["" if left == 1 else "s", int(s.CHAR_SHARE * 100)],
				"f": fn, "col": INK_DIM, "tag": ""}]
	else:
		named = [{"text": "every named atom accounted for", "f": fn, "col": INK_DIM, "tag": ""}]
	var nr := css.draw_line(pk + ">smnamed", named, fn, px, ny, pw)
	css.record(pk + ">smnamed", Rect2(px, ny, pw, nr.size.y), Html.own_text([{"text": named[named.size() - 1].text, "tag": ""}]), INK_DIM, fn)
	var y := ny + 14 + 20
	if results != null:
		_results(ui, s, results, px, y, pw)
		y += 2 * 86 + 7 + 18
	# the two buttons: flex 1 and 1.5 of what's left after their padding and borders
	# (their margin-top of 4 collapses into the margin above it)
	css.record(pk + ">smbtns", Rect2(px, y, pw, 64))
	var free := pw - 10 - 2 * 22
	var w1 := free / 2.5 + 22
	var w2 := free * 1.5 / 2.5 + 22
	_smbtn(ui, s, pk + ">smbtns>smbtn", "PULL ×1", "1 H⁺", px, y, w1, 1, false)
	_smbtn(ui, s, pk + ">smbtns>smbtn[1]", "PULL ×10", "10 H⁺ · guarantees EPIC or better", px + w1 + 10, y, w2, 10, true)
	var fy := y + 64 + 14
	var ff := _ls(F.new("chakra", 400, 10), 0.14)
	var fhtml: String = ("<b>the next pull is spoken for</b> &nbsp;·&nbsp; " if not s.forced_pulls.is_empty() else "") + "<b>G</b> close"
	var foot := _runs(fhtml, ff, "#5b6e80", {"b": _ls(F.new("chakra", 700, 10), 0.14)}, {"b": "#8fe7ff"})
	var fr2 := css.draw_line(pk + ">smfoot", foot, ff, px, fy, pw)
	css.record(pk + ">smfoot", Rect2(px, fy, pw, fr2.size.y), Html.own_text(Html.collapse(Html.runs(fhtml))), "#5b6e80", ff)
	css.pop_opacity()


static func _smbtn(ui, s, key: String, label: String, sub: String, x: float, y: float, w: float, n: int, big: bool) -> void:
	var css: Css = ui.css
	var c = ui.c
	var can: bool = s.hplus >= n
	var r := Rect2(x, y, w, 64)
	var hov: bool = can and ui.hovering(r)
	css.push_opacity(1.0 if can else 0.32)
	c.save()
	if hov:
		c.translate(0, -2)
	var bc := "rgba(120,150,175,.25)" if not can else ("#c9a9ff" if hov and big else "#8fe7ff" if hov else
		"rgba(201,169,255,.55)" if big else "rgba(107,231,245,.5)")
	css.box(x, y, w, 64, "rgba(20,44,58,.95)" if hov else "rgba(8,18,28,.9)", 1, bc)
	var fl := _ls(F.new("chakra", 600, 15), 0.14)
	var lw := Css.width(fl, label)
	css.text_at(fl, label, x + (w - lw) / 2, Css.baseline(fl, y + 14), "#eafdff")
	css.record(key, r, label, "#eafdff", fl)
	var fe := _ls(F.new("chakra", 600, 9), 0.12)
	var ew := Css.width(fe, sub)
	css.text_at(fe, sub, x + (w - ew) / 2, Css.baseline(fe, y + 14 + 20 + 4), INK_DIM)
	css.record(key + ">em", Rect2(x + 11, y + 38, w - 22, 12), sub, INK_DIM, fe)
	c.restore()
	css.pop_opacity()
	if can:
		ui.hit(r, func(): Gacha.summon_pull(s, n))


## a ten-pull's cards, two rows of five, each popping in (.38s, a .07s stagger)
static func _results(ui, s, ps: Array, x: float, y: float, w: float) -> void:
	var css: Css = ui.css
	var c = ui.c
	var key := "#summon>smpanel>smres"
	css.record(key, Rect2(x, y, w, 2 * 86 + 7))
	var cw := (w - 4 * 7) / 5
	var since: float = ui.now - ui.anim.get("smres_at", -10.0)
	for i in ps.size():
		var p: Dictionary = ps[i]
		var R: Dictionary = s.RARITY[p.rarity]
		var col: String = R.color
		var cx := x + (i % 5) * (cw + 7)
		var cy := y + int(i / 5) * (86 + 7)
		var t := since - i * 0.07
		if t <= 0:
			continue
		var k: float = ui.ease_out(minf(1, t / 0.38))
		var a: float = minf(1, k / 0.7) if k < 0.7 else 1.0
		var sc: float = (0.6 + 0.46 * k / 0.7) if k < 0.7 else (1.06 - 0.06 * (k - 0.7) / 0.3)
		var rot: float = -6.0 * (1 - minf(1, k / 0.7)) if k < 0.7 else 0.0
		var ck := key + ">smcard" + ("" if i == 0 else "[%d]" % i)
		css.push_opacity(a)
		c.save()
		c.translate(cx + cw / 2, cy + 43)
		c.rotate(deg_to_rad(rot))
		c.scale(sc, sc)
		c.translate(-(cx + cw / 2), -(cy + 43))
		var bw := 2.0 if p.rarity == "legendary" else 1.0
		if p.rarity == "epic":
			css.box_shadow(cx, cy, cw, 86, 0, 0, 14, -3, col)
		elif p.rarity == "legendary":
			css.box_shadow(cx, cy, cw, 86, 0, 0, 22, -2, col)
		css.box(cx, cy, cw, 86, "rgba(8,16,26,.8)", bw, col)
		css.record(ck, Rect2(cx, cy, cw, 86))
		var fnum := F.new("plex-mono", 400, 8)
		css.text_box(ck + ">smnum", fnum, str(p.num), cx + bw + 5 - 1 + 1, cy + bw + 3 - 1 + 1, "#5b6e80")
		var fs := F.new("chakra", 700, 24)
		var sw := Css.width(fs, p.sym)
		css.text_at(fs, p.sym, cx + (cw - sw) / 2, Css.baseline(fs, cy + bw + 16, 24), col)
		css.record(ck + ">smsym", Rect2(cx + bw, cy + bw + 16, cw - 2 * bw, 24), p.sym, col, fs)
		var fn := _ls(F.new("chakra", 400, 7), 0.08)
		var title: String = p.title
		var nw := Css.width(fn, title)
		var avail := cw - 2 * bw - 6
		if nw > avail:
			# text-overflow: ellipsis
			while title.length() > 1 and Css.width(fn, title + "…") > avail:
				title = title.substr(0, title.length() - 1)
			title += "…"
			nw = Css.width(fn, title)
		css.text_at(fn, title, cx + (cw - nw) / 2, Css.baseline(fn, cy + bw + 47), "#8ea5b8")
		css.record(ck + ">smname", Rect2(cx + bw, cy + bw + 47, cw - 2 * bw, 9), p.title, "#8ea5b8", fn)
		var fr := _ls(F.new("chakra", 400, 7), 0.14)
		var rw := Css.width(fr, R.label)
		css.text_at(fr, R.label, cx + (cw - rw) / 2, Css.baseline(fr, cy + 86 - bw - 5 - 9), col)
		css.record(ck + ">smrar", Rect2(cx + bw, cy + 86 - bw - 5 - 9, cw - 2 * bw, 9), R.label, col, fr)
		c.restore()
		css.pop_opacity()
