extends RefCounted
## The HUD — the prototype's #hud, laid out from its CSS rule by rule:
## the health tile, the XP and form bars, the electron count and H⁺, the three
## move boxes, the party switcher, the boss bar, the prompt, the toast, the
## place's name, the dialogue box, the map and mute keys — and, between the
## name and the dialogue, the three menus (ui/menus_view.gd), as the HTML had
## them. Every box is recorded under the prototype's key for it.
##
## What the prototype's syncHud() wrote into the page each frame is read
## straight from the simulation here; what its CSS animated (fades, the tile
## shaking when you're hit, a party tile popping in) runs on the view's clock.

const Css := preload("res://ui/css.gd")
const Html := preload("res://ui/html.gd")
const MenusView := preload("res://ui/menus_view.gd")
const F := Css.F

const INK := "#cfe3f2"
const INK_DIM := "#6f8399"
const HYDROGEN := "#8fe7ff"
const HYDROGEN_HOT := "#eafdff"
const ELECTRON := "#4fd6e0"
const PROTON := "#ff7a59"

# which of #hud's children each of its classes fades out — the CSS's own lists
const DIM := ["tl", "bossbar", "prompt", "dlg", "mute", "mapkey"]
const MEM := ["tl", "bossbar", "prompt", "mute", "area", "toast"]


static func paint(ui) -> void:
	var s = ui.sim
	_events(ui)
	ui.css.record("#hud", Rect2(0, 0, ui.W, ui.H))
	_tl(ui, s)
	_bossbar(ui, s)
	_prompt(ui, s)
	_toast(ui, s)
	_area(ui, s)
	MenusView.paint(ui)
	_dialogue(ui, s)
	_mapkey(ui, s)
	_mute(ui, s)


## the HUD's one-off animations, as the simulation asked for them
static func _events(ui) -> void:
	for e in ui.sim.hud_events:
		match e:
			"hurt":
				ui.anim.tile_hurt = ui.now
			"gain", "loss":
				ui.anim.ecount = [e, ui.now]
	ui.sim.hud_events.clear()


## how opaque one of #hud's children is: its own state, then what the HUD's
## classes (dim: a menu is up; mem: the memory or a pull; map) do to it — with
## the transition each rule gives it, as the CSS has them
static func _child(ui, name: String, on: bool, own_dur: float) -> float:
	var s = ui.sim
	var to := 1.0 if on else 0.0
	var dur := own_dur
	if s.hud_dim() and name in DIM:
		to = 0.0
		dur = 0.25
	if s.hud_mem() and name in MEM:
		to = 0.0
		dur = 0.3
	if s.map_open:
		to = 1.0 if name == "toast" else 0.0
		dur = 0.18
	return ui.fade("hud:" + name, to, dur)


static func _ls(f: F, em: float) -> F:
	return f.with_ls_px(em * f.size)


# ═══ the top left: tile, bars, readouts, party ════════════════════════════

static func _tl(ui, s) -> void:
	var op := _child(ui, "tl", true, 0.0)
	# (the fades move on even while it's hidden: a CSS transition runs whether
	# you can see it or not, so the tile comes back showing who you are now,
	# not sliding over from who you were)
	_tl_fades(ui, s)
	if op <= 0.0:
		return
	_tl_draw(ui, s, op)
	# the electron going round the orb moves every frame, so it isn't kept
	var css: Css = ui.css
	css.push_opacity(op)
	var eh := 23.0 if _hplus_on(s) else 22.0
	_orb_dot(ui, 16.0 + 78 + 12, 16.0 + (eh - 17) / 2)
	css.pop_opacity()


## every fade the top left runs, moved on whether it's showing or not; and the
## party switcher's pop, which starts again whenever it's rebuilt: the lineup,
## who's active, who's down, anyone's level, or bonding, changing
static func _tl_fades(ui, s) -> void:
	var p = s.player
	var cf = s.compound_now()
	var id: String = s.char_now().id
	var lv: int = s.lvl_of(id)
	var wet: bool = cf != null
	ui.fade("tile:fill", clampf(p.hp / p.maxhp, 0, 1) if p.maxhp > 0 else 0.0, 0.18)
	ui.fade("xp:fill", 1.0 if lv >= s.MAX_LEVEL else minf(1, float(s.xp_of(id)) / s.xp_need(lv)), 0.25)
	ui.fade("form:op", 1.0 if wet else 0.0, 0.3)
	ui.fade("party:op", 0.32 if wet else 1.0, 0.25)
	for pid in s.party:
		ui.fade("ph:" + pid, clampf(s.hp_pool[pid] / float(s.CHARS[pid].maxhp), 0, 1), 0.18)
	var psig := ",".join(s.party) + "|%d|" % s.active + "".join(s.party.map(func(i): return "x" if s.hp_pool[i] <= 0 else "o")) \
		+ "|" + ".".join(s.party.map(func(i): return str(s.lvl_of(i)))) + "|" + ("w" if wet else "")
	if ui.anim.get("party_sig", "") != psig:
		ui.anim.party_sig = psig
		ui.anim.party_at = ui.now


## The top left, in the prototype's order. It used to be one kept drawing with
## everything it shows in its signature - so every hit, every kill, every
## frame of a cooldown drew all of it again, 4.7ms on a laptop. Now the words
## and the glows are kept in parts, each drawn again only when what it says
## changes, and the bars, the fills and the borders that move are drawn live
## in their places, where nothing kept is drawn over them. The whole of it
## fades (a menu up, the memory) as each kept part's opacity (Screen.block).
static func _tl_draw(ui, s, op: float) -> void:
	var css: Css = ui.css
	var x0 := 16.0
	var y0 := 14.0
	# the readouts' width is their widest row: the moves, the electron line, the party
	var er := _eread_width(ui, s)
	var pw := _party_width(ui, s)
	var rw := maxf(324.0, maxf(er, pw))
	var eh := 23.0 if _hplus_on(s) else 22.0
	var rh := 2 + eh + 7 + 42 + 7 + 44
	css.push_opacity(op)
	css.record("#hud>hud-tl", Rect2(x0, y0, 78 + 12 + rw, maxf(122, rh)))
	css.record("#hud>hud-tl>tilewrap", Rect2(x0, y0, 78, 122))
	css.pop_opacity()
	_tile(ui, s, x0, y0, op)
	var id: String = s.char_now().id
	var lv: int = s.lvl_of(id)
	ui.block("tl:xp", [lv >= s.MAX_LEVEL, s.xp_of(id), s.xp_need(lv), roundi(ui.faded("xp:fill") * 76 * 4)],
		func(): _xpbar(ui, s, x0, y0 + 88 + 5), op)
	var cf = s.compound_now()
	var p = s.player
	ui.block("tl:form", [snappedf(ui.faded("form:op"), 0.01), cf.key if cf else "",
		roundi(p.form_t * 10) if cf else 0, roundi(clampf(p.form_t / (cf.dur if cf else 22.0), 0, 1) * 76 * 4)],
		func(): _formbar(ui, s, x0, y0 + 88 + 5 + 11 + 5), op)
	var rx := x0 + 78 + 12
	css.push_opacity(op)
	css.record("#hud>hud-tl>readouts", Rect2(rx, y0, rw, rh))
	css.pop_opacity()
	# the electron count pops on a gain and shudders on a loss: while it does,
	# it's drawn again each frame
	var ev: Array = ui.anim.get("ecount", ["", -10.0])
	var since: float = ui.now - ev[1]
	ui.block("tl:eread", [s.electrons, s.hplus, _hplus_on(s), rx, rw, eh,
		[ev[0], snappedf(since, 1.0 / 60)] if since < 0.4 else -1.0], func(): _eread(ui, s, rx, y0 + 2, rw, eh), op)
	_moves(ui, s, rx, y0 + 2 + eh + 7, rw, op)
	_party(ui, s, rx, y0 + 2 + eh + 7 + 42 + 7, rw, op)


## the colour the tile is wearing — whoever you are, or the compound
static func _tile_col(s) -> String:
	var cf = s.compound_now()
	return cf.tint if cf else s.char_now().color


static func _tile(ui, s, x: float, y: float, op: float) -> void:
	var css: Css = ui.css
	var cf = s.compound_now()
	var ch: Dictionary = s.char_now()
	var col := _tile_col(s)
	# hit: .34s of the border flashing red and the tile shaking
	var shake := 0.0
	var bcol: Variant = col
	var since: float = ui.now - ui.anim.get("tile_hurt", -10.0)
	if since < 0.34:
		var k := since / 0.34
		shake = (-3 * k / 0.25) if k < 0.25 else (-3 + 5 * (k - 0.25) / 0.35) if k < 0.6 else (2 - 2 * (k - 0.6) / 0.4)
		var e: float = ui.ease_out(k)
		bcol = Color("#ff4d6d").lerp(Color(143 / 255.0, 231 / 255.0, 1.0, 0.55), e)
	x += shake
	# the fill drains: a .18s ease-out on its height
	var frac := clampf(s.player.hp / s.player.maxhp, 0, 1) if s.player.maxhp > 0 else 0.0
	var fh: float = 86 * ui.fade("tile:fill", frac, 0.18)
	var box := func():
		css.box(x, y, 78, 88, "rgba(8,16,26,.72)", 1, bcol)
		css.record("#tile", Rect2(x, y, 78, 88))
		if fh > 0:
			var fy := y + 1 + 86 - fh
			css.gradient(x + 1, fy, 76, fh, 180, [[0, Color(col, 0x44 / 255.0)], [1, Color(col, 0x18 / 255.0)]])
			css.fill(x + 1, fy, 76, 1, col)
			css.record("#tileFill", Rect2(x + 1, fy, 76, fh))
	ui.block("tl:tilebox", [x, bcol, col, roundi(fh * 4)], box, op)
	# the words and the glowing symbol over the fill: kept, and shaken with the tile
	ui.block("tl:tile", [ch.id, cf.key if cf else "", s.lvl_of(ch.id)], func(): _tile_words(ui, s, x - shake, y), op,
		Vector2(shake, 0))


static func _tile_words(ui, s, x: float, y: float) -> void:
	var css: Css = ui.css
	var cf = s.compound_now()
	var ch: Dictionary = s.char_now()
	var col := _tile_col(s)
	var num := "—" if cf else str(int(ch.num))
	var fnum := F.new("plex-mono", 400, 11)
	css.text_box("#tileNum", fnum, num, x + 1 + 6, y + 1 + 4, col)
	var lvl := "Lv %d" % s.lvl_of(ch.id)
	var flv := _ls(F.new("plex-mono", 400, 9), 0.04)
	css.text_box("#tileLvl", flv, lvl, x + 1 + 76 - 5 - Css.width(flv, lvl), y + 1 + 4, "#ffd08a")
	# the symbol, one line tall, centred, glowing; a compound's formula shrinks to fit
	var sym: String = Html.decode(cf.sym) if cf else ch.sym
	var sz := 40.0
	if cf:
		var n := sym.length()
		sz = 12.0 if n > 7 else 16.0 if n > 4 else 22.0 if n > 3 else 30.0
	var fs := F.new("chakra", 700, sz)
	var sw := Css.width(fs, sym)
	var scol: String = HYDROGEN_HOT if cf else ch.core
	var bx := x + 1 + 2
	var top := y + 1 + 20
	var base := Css.baseline(fs, top, sz)
	css.text_shadow(fs, sym, bx + (72 - sw) / 2, base, 0, 0, 14, "rgba(143,231,255,.55)")
	css.text_at(fs, sym, bx + (72 - sw) / 2, base, scol)
	css.record("#tileSym", Rect2(bx, top, 72, sz), sym, scol, fs)
	var name: String = cf.name if cf else ch.name
	_centred(css, "#tileName", _ls(F.new("chakra", 400, 10), 0.16), name, x + 1, 76, y + 1 + 86 - 22, col, true)
	var cl: Dictionary = s.class_of(ch.id)
	_centred(css, "#tileCls", _ls(F.new("chakra", 400, 7), 0.2), "COMPOUND" if cf else cl.name, x + 1, 76,
		y + 1 + 86 - 13, "#8ea5b8" if cf else cl.tint, true)
	_centred(css, "#tileMass", F.new("plex-mono", 400, 9), cf.mass if cf else ch.mass, x + 1, 76, y + 1 + 86 - 3, INK_DIM, true)


## a block of text centred across [x, x + w]; from_bottom puts the bottom of
## its line box at y, otherwise its top
static func _centred(css: Css, key: String, f: F, text: String, x: float, w: float, y: float, col: Variant,
		from_bottom := false, indent := 0.0) -> Rect2:
	var lh := Css.line_height(f)
	var top := y - lh if from_bottom else y
	var tw := Css.width(f, text)
	css.text_at(f, text, x + indent + (w - indent - tw) / 2, Css.baseline(f, top), col)
	var r := Rect2(x, top, w, lh)
	css.record(key, r, text, col, f)
	return r


static func _xpbar(ui, s, x: float, y: float) -> void:
	var css: Css = ui.css
	var id: String = s.char_now().id
	var lv: int = s.lvl_of(id)
	var maxed: bool = lv >= s.MAX_LEVEL
	var need: int = s.xp_need(lv)
	var got: int = s.xp_of(id)
	css.box(x, y, 78, 11, "rgba(8,16,26,.7)", 1, "rgba(255,208,138,.4)")
	css.record("#xpbar", Rect2(x, y, 78, 11))
	var k: float = 1.0 if maxed else minf(1, float(got) / need)
	var w: float = 76 * ui.fade("xp:fill", k, 0.25)
	if w > 0:
		if maxed:
			css.fill(x + 1, y + 1, w, 9, "rgba(255,208,138,.3)")
		else:
			css.gradient(x + 1, y + 1, w, 9, 90, [[0, "rgba(255,208,138,.55)"], [1, "rgba(255,240,210,.4)"]])
		css.record("#xpFill", Rect2(x + 1, y + 1, w, 9))
	var f := _ls(F.new("plex-mono", 400, 7), 0.06)
	var label := "MAX" if maxed else "%d / %d" % [got, need]
	_flex_centred(css, "#xpLabel", f, label, Rect2(x + 1, y + 1, 76, 9), "#ffe8c4")


## a span filling a box (inset 0), its text centred both ways (display flex)
static func _flex_centred(css: Css, key: String, f: F, text: String, r: Rect2, col: Variant) -> void:
	var lh := Css.line_height(f)
	var tw := Css.width(f, text)
	css.text_at(f, text, r.position.x + (r.size.x - tw) / 2, Css.baseline(f, r.position.y + (r.size.y - lh) / 2), col)
	css.record(key, r, text, col, f)


static func _formbar(ui, s, x: float, y: float) -> void:
	var cf = s.compound_now()
	var op: float = ui.fade("form:op", 1.0 if cf else 0.0, 0.3)
	if op <= 0.0:
		return
	var css: Css = ui.css
	css.push_opacity(op)
	css.box(x, y, 78, 13, "rgba(8,16,26,.7)", 1, "rgba(107,231,245,.5)")
	css.record("#formbar", Rect2(x, y, 78, 13))
	var p = s.player
	var k: float = clampf(p.form_t / (cf.dur if cf else 22.0), 0, 1)
	var low: bool = p.form_t < 5
	if k > 0:
		css.gradient(x + 1, y + 1, 76 * k, 11, 90, [[0, "rgba(255,122,89,.6)"], [1, "rgba(255,180,150,.4)"]] if low
			else [[0, "rgba(107,231,245,.5)"], [1, "rgba(234,253,255,.35)"]])
		css.record("#formFill", Rect2(x + 1, y + 1, 76 * k, 11))
	_flex_centred(css, "#formLabel", _ls(F.new("chakra", 400, 8), 0.14), "%.1fs" % p.form_t if cf else "BONDED",
		Rect2(x + 1, y + 1, 76, 11), "#eafdff")
	css.pop_opacity()


# ── the electron line ──

static func _hplus_on(s) -> bool:
	return s.hplus > 0 or s.summon_unlocked


static func _eread_width(ui, s) -> float:
	var w := 17 + 10 + Css.width(_ls(F.new("plex-mono", 600, 17), 0.03), str(s.electrons)) + 10 \
		+ Css.width(_ls(F.new("chakra", 400, 9), 0.2), "ELECTRONS")
	if _hplus_on(s):
		w += 10 + 6 + _hplus_width(s)
	return w


static func _hplus_width(s) -> float:
	return 2 + 14 + Css.width(F.new("chakra", 700, 10), "+") + 4 + Css.width(F.new("plex-mono", 600, 13), str(s.hplus)) \
		+ 4 + Css.width(_ls(F.new("chakra", 400, 9), 0.12), "H⁺")


static func _eread(ui, s, x: float, y: float, w: float, h: float) -> void:
	var css: Css = ui.css
	var c = ui.c
	css.record("#hud>hud-tl>readouts>eread", Rect2(x, y, w, h))
	# the orb: a dashed ring with an electron going round it every 2.4s
	var oy := y + (h - 17) / 2
	_dashed_circle(ui, x + 8.5, oy + 8.5, 8, "rgba(79,214,224,.55)")
	css.record("#hud>hud-tl>readouts>eread>eorb", Rect2(x, oy, 17, 17))
	var fe := _ls(F.new("plex-mono", 600, 17), 0.03)
	var et := str(s.electrons)
	var ew := Css.width(fe, et)
	var ex2 := x + 17 + 10
	var etop := y + (h - Css.line_height(fe)) / 2
	# pop on a gain (.3s: 1.28× and bright at 40%), drain on a loss (.4s: red, a shudder)
	var ecol: Variant = ELECTRON
	var sc := 1.0
	var dx := 0.0
	var ev: Array = ui.anim.get("ecount", ["", -10.0])
	var since: float = ui.now - ev[1]
	if ev[0] == "gain" and since < 0.3:
		var k := since / 0.3
		sc = (1 + 0.28 * k / 0.4) if k < 0.4 else (1.28 - 0.28 * (k - 0.4) / 0.6)
		ecol = Color(ELECTRON).lerp(Color(HYDROGEN_HOT), (k / 0.4) if k < 0.4 else (1 - (k - 0.4) / 0.6))
	elif ev[0] == "loss" and since < 0.4:
		var k := since / 0.4
		var red := (k / 0.3) if k < 0.3 else (1 - (k - 0.3) / 0.7)
		ecol = Color(ELECTRON).lerp(Color("#ff4d6d"), clampf(red, 0, 1))
		dx = (-3 * k / 0.3) if k < 0.3 else (-3 + 5 * (k - 0.3) / 0.4) if k < 0.7 else (2 - 2 * (k - 0.7) / 0.3)
	if sc != 1.0:
		c.save()
		var mid := Vector2(ex2 + ew / 2, etop + Css.line_height(fe) / 2.0)
		c.translate(mid.x, mid.y)
		c.scale(sc, sc)
		c.translate(-mid.x, -mid.y)
		css.text_at(fe, et, ex2, Css.baseline(fe, etop), ecol)
		c.restore()
	else:
		css.text_at(fe, et, ex2 + dx, Css.baseline(fe, etop), ecol)
	css.record("#ecount", Rect2(ex2, etop, ew, Css.line_height(fe)), et, ELECTRON, fe)
	var fl := _ls(F.new("chakra", 400, 9), 0.2)
	var lx := ex2 + ew + 10
	css.text_box("#hud>hud-tl>readouts>eread>elabel", fl, "ELECTRONS", lx, y + (h - Css.line_height(fl)) / 2, INK_DIM)
	if _hplus_on(s):
		var hx := lx + Css.width(fl, "ELECTRONS") + 10 + 6
		var hw := _hplus_width(s)
		css.box(hx, y, hw, h, null, 1, "rgba(255,122,89,.4)")
		css.record("#hplusRead", Rect2(hx, y, hw, h))
		var cy2 := y + 1 + 2
		var ch2 := h - 6
		var fb := F.new("chakra", 700, 10)
		var bx := hx + 1 + 7
		css.text_box("#hplusRead>b", fb, "+", bx, cy2 + (ch2 - Css.line_height(fb)) / 2, PROTON)
		var fn := F.new("plex-mono", 600, 13)
		var nx := bx + Css.width(fb, "+") + 4
		css.text_box("#hpcount", fn, str(s.hplus), nx, cy2 + (ch2 - Css.line_height(fn)) / 2, "#ffb098")
		var fm := _ls(F.new("chakra", 400, 9), 0.12)
		var mx := nx + Css.width(fn, str(s.hplus)) + 4
		css.text_box("#hplusRead>em", fm, "H⁺", mx, cy2 + (ch2 - Css.line_height(fm)) / 2, INK_DIM)


## the orb's ::after — a 5px dot centred on the ring's top, turning (2.4s,
## linear) about a point 11px below its own top: 1px below the ring's centre,
## so its orbit is 8.5 round and a pixel low, as the prototype's is
static func _orb_dot(ui, x: float, oy: float) -> void:
	var c = ui.c
	var a: float = fmod(ui.now / 2.4, 1.0) * TAU
	var dot := Vector2(x + 8.5, oy + 9.5) + Vector2(0, -8.5).rotated(a)
	c.save()
	c.shadow_color = ELECTRON
	c.shadow_blur = 7
	c.fill_style = Color(ELECTRON, ui.css.opacity)
	c.begin_path()
	c.arc(dot.x, dot.y, 2.5, 0, TAU)
	c.fill()
	c.restore()


## a dashed circle (CSS border: 1px dashed), centred at x, y
static func _dashed_circle(ui, x: float, y: float, r: float, col: Variant, phase := 0.0) -> void:
	var c = ui.c
	var k := Css.Canvas2D.color(col)
	k.a *= ui.css.opacity
	c.stroke_style = k
	c.line_width = 1
	var n := maxi(8, int(r * TAU / 6))
	for i in n:
		var a0 := phase + TAU * i / n
		var a1 := a0 + TAU / n * 0.5
		c.begin_path()
		c.arc(x, y, r, a0, a1)
		c.stroke()


# ── the move boxes ──

static func _moves(ui, s, x: float, y: float, w: float, op: float) -> void:
	var css: Css = ui.css
	var cf = s.compound_now()
	var ch: Dictionary = s.char_now()
	var p = s.player
	var light: String = cf.lightName if cf else ch.lightName
	var heavy: String = cf.heavyName if cf else ch.heavyName
	var k: float = (1.0 - p.cd / p.cd_max) if s.flare_unlocked and p.cd_max > 0 else 1.0
	var moves := [
		["#mv1", "#mv1name", "#mv1>move-cd>i", x, "LEFT CLICK", light, true, 1.0, true],
		["#mv2", "#mv2name", "#cdBar", x + 110, "RIGHT CLICK", heavy, s.flare_unlocked, k, s.flare_unlocked and p.cd <= 0],
		["#mv3", "#mv3>move-name", "#mv3>move-cd>i", x + 220, "B", "Bond", s.bond_unlocked, 1.0, false],
	]
	# The boxes and their words are kept, and so is a bar that's full. A bar
	# filling through a cooldown changes every frame: it's drawn live, over
	# its own box's track (nothing kept after it reaches that far).
	var full := moves.map(func(m): return m[7] >= 1.0)
	var words := func():
		css.record("#hud>hud-tl>readouts>moves", Rect2(x, y, w, 42))
		for i in moves.size():
			var m: Array = moves[i]
			_move(ui, m[0], m[1], m[3], y, m[4], m[5], m[6])
			if full[i]:
				_move_bar(ui, m[0], m[2], m[3], y, m[6], m[7], m[8])
	ui.block("tl:moves", [x, y, w, light, heavy, s.flare_unlocked, s.bond_unlocked, full, moves.map(func(m): return m[8])],
		words, op)
	css.push_opacity(op)
	for i in moves.size():
		var m: Array = moves[i]
		if not full[i]:
			_move_bar(ui, m[0], m[2], m[3], y, m[6], m[7], m[8])
	css.pop_opacity()


static func _move(ui, key: String, name_key: String, x: float, y: float, keytext: String, name: String,
		unlocked: bool) -> void:
	var css: Css = ui.css
	css.push_opacity(1.0 if unlocked else 0.28)
	css.box(x, y, 104, 42, "rgba(8,16,26,.6)", 1, "rgba(79,214,224,.2)")
	css.record(key, Rect2(x, y, 104, 42))
	var fk := _ls(F.new("chakra", 400, 9), 0.14)
	css.text_at(fk, keytext, x + 7, Css.baseline(fk, y + 5), ELECTRON)
	css.record(key + ">move-key", Rect2(x + 7, y + 5, 90, 12), keytext, ELECTRON, fk)
	var fn := _ls(F.new("chakra", 600, 11), 0.02)
	css.text_at(fn, name, x + 7, Css.baseline(fn, y + 17), INK)
	css.record(name_key, Rect2(x + 7, y + 17, 90, 14), name, INK, fn)
	css.fill(x + 7, y + 34, 90, 2, "rgba(79,214,224,.16)")
	css.record(key + ">move-cd", Rect2(x + 7, y + 34, 90, 2))
	css.pop_opacity()


static func _move_bar(ui, key: String, bar_key: String, x: float, y: float, unlocked: bool, k: float,
		ready: bool) -> void:
	var css: Css = ui.css
	css.push_opacity(1.0 if unlocked else 0.28)
	var bw := 90.0 * clampf(k, 0, 1)
	if bw > 0:
		if ready:
			css.box_shadow(x + 7, y + 34, bw, 2, 0, 0, 6, 0, HYDROGEN)
		css.fill(x + 7, y + 34, bw, 2, HYDROGEN if ready else PROTON)
		css.record(bar_key, Rect2(x + 7, y + 34, bw, 2))
	css.pop_opacity()


# ── the party switcher ──

static func _party_width(ui, s) -> float:
	if s.party.size() < 2:
		return 0.0
	return s.party.size() * 64 + (s.party.size() - 1) * 5 + 5 + 2 + _swaphint_width(s)


static func _swaphint_lines(s) -> Array:
	var keys: Array = []
	for i in s.party.size():
		keys.append(str(i + 1))
	return [" ".join(keys) + " / TAB", "P · party" if s.roster.size() > 1 else ""]


static func _swaphint_width(s) -> float:
	var f := _ls(F.new("plex-mono", 400, 8), 0.1)
	var lines := _swaphint_lines(s)
	return maxf(Css.width(f, lines[0]), Css.width(f, lines[1]))


static func _party(ui, s, x: float, y: float, w: float, op: float) -> void:
	var css: Css = ui.css
	var wet: bool = s.compound_now() != null
	var pop: float = ui.fade("party:op", 0.32 if wet else 1.0, 0.25)
	css.push_opacity(op * pop)
	css.record("#party", Rect2(x, y, w, 44))
	css.pop_opacity()
	if s.party.size() >= 2:
		# the tiles pop in (.45s) whenever the switcher is rebuilt: the lineup,
		# who's active, who's down, anyone's level, or bonding, changing
		var since: float = ui.now - ui.anim.get("party_at", -10.0)
		var px := x
		for i in s.party.size():
			# each tile kept, then its health and XP lines - kept apart, as they
			# change far more often - before the next tile, whose glow reaches
			# over this one's end
			var id: String = s.party[i]
			var look := _ptile_look(ui, s, i, since)
			# drawn as it rests (dimmed if down), and popped in as a whole
			var mid := Vector2(px + 32, y + 22)
			ui.block("tl:ptile:%d" % i, [id, i == s.active, s.hp_pool[id] <= 0, s.lvl_of(id), px, y],
				func(): _ptile(ui, s, i, px, y, [look[1], 1.0]), op * pop * look[0], Vector2.ZERO,
				Transform2D(0.0, mid) * Transform2D(0.0, Vector2(look[2], look[2]), 0.0, Vector2.ZERO) * Transform2D(0.0, -mid))
			var lines_look := [look[0] * look[1], look[2]]
			ui.block("tl:plines:%d" % i, [px, y, lines_look, roundi(ui.faded("ph:" + id) * 54 * 4), s.xp_of(id),
				s.lvl_of(id), id], func(): _ptile_lines(ui, s, i, px, y, lines_look), op * pop)
			px += 64 + 5
		var lines := _swaphint_lines(s)
		var hx := px + 2
		var hy := y + (44 - 24) / 2.0
		var hint := func():
			var f := _ls(F.new("plex-mono", 400, 8), 0.1)
			css.text_at(f, lines[0], hx, Css.baseline(f, hy, 12), "#5b6e80")
			css.text_at(f, lines[1], hx, Css.baseline(f, hy + 12, 12), "#5b6e80")
			css.record("#party>swaphint", Rect2(hx, hy, _swaphint_width(s), 24 if lines[1] != "" else 12),
				lines[0] + lines[1], "#5b6e80", f)
		ui.block("tl:swaphint", [lines, hx, hy], hint, op * pop)


## a party tile popping in - ptileIn: from .55 scale and invisible, past 1.1
## at 60%, to 1 - and dimmed while that one is down: [the pop's opacity, the
## dimming, the pop's scale]
static func _ptile_look(ui, s, i: int, since: float) -> Array:
	var a := 1.0
	var sc := 1.0
	if since < 0.45:
		var k: float = ui.ease_css(since / 0.45)
		a = minf(1, k / 0.6)
		sc = (0.55 + (1.1 - 0.55) * k / 0.6) if k < 0.6 else (1.1 - 0.1 * (k - 0.6) / 0.4)
	return [a, 0.3 if s.hp_pool[s.party[i]] <= 0 else 1.0, sc]


## (an opacity and a scale about the tile's middle, around a tile's drawing)
static func _ptile_begin(ui, x: float, y: float, look: Array) -> void:
	ui.css.push_opacity(look[0])
	var c = ui.c
	c.save()
	if look[1] != 1.0:
		c.translate(x + 32, y + 22)
		c.scale(look[1], look[1])
		c.translate(-x - 32, -y - 22)


static func _ptile_end(ui) -> void:
	ui.c.restore()
	ui.css.pop_opacity()


static func _ptile(ui, s, i: int, x: float, y: float, look: Array) -> void:
	var css: Css = ui.css
	var id: String = s.party[i]
	var ch: Dictionary = s.CHARS[id]
	var col: String = ch.color
	var on: bool = i == s.active
	var key := "#party>ptile" + ("" if i == 0 else "[%d]" % i)
	_ptile_begin(ui, x, y, look)
	if on:
		css.box_shadow(x, y, 64, 44, 0, 0, 14, -3, col)
	css.box(x, y, 64, 44, "rgba(8,16,26,.66)", 1, col if on else "rgba(120,150,175,.3)")
	if on:
		css.box_shadow(x + 1, y + 1, 62, 42, 0, 0, 18, -10, col, true)
	css.record(key, Rect2(x, y, 64, 44))
	var fk := F.new("plex-mono", 400, 8)
	css.text_box(key + ">pk", fk, str(i + 1), x + 1 + 4, y + 1 + 2, INK_DIM)
	var lv := str(s.lvl_of(id))
	css.text_box(key + ">plv", fk, lv, x + 1 + 62 - 4 - Css.width(fk, lv), y + 1 + 2, "#ffd08a")
	var fs := F.new("chakra", 700, 18)
	var sw := Css.width(fs, ch.sym)
	var base := Css.baseline(fs, y + 1 + 8, 18)
	if on:
		css.text_shadow(fs, ch.sym, x + 1 + (62 - sw) / 2, base, 0, 0, 12, col)
	css.text_at(fs, ch.sym, x + 1 + (62 - sw) / 2, base, col)
	css.record(key + ">ps", Rect2(x + 1, y + 1 + 8, 62, 18), ch.sym, col, fs)
	_centred(css, key + ">pn", _ls(F.new("chakra", 400, 7), 0.14), ch.name, x + 1, 62, y + 1 + 42 - 13, "#8ea5b8", true)
	var cl: Dictionary = s.class_of(id)
	css.push_opacity(0.95)
	_centred(css, key + ">pc", _ls(F.new("chakra", 400, 6), 0.18), cl.name, x + 1, 62, y + 1 + 42 - 6, cl.tint, true)
	css.pop_opacity()
	# the tracks the two lines run in
	css.fill(x + 5, y + 1 + 42 - 3 - 2, 54, 2, "rgba(255,255,255,.12)")
	css.record(key + ">ph", Rect2(x + 5, y + 38, 54, 2))
	css.fill(x + 5, y + 42, 54, 1, "rgba(255,208,138,.15)")
	css.record(key + ">pxp", Rect2(x + 5, y + 42, 54, 1))
	_ptile_end(ui)


## a tile's health line, which drains over .18s, and its XP line. (The XP
## track is drawn before the health line in the prototype; the two don't
## touch, so the tracks are kept with the tile and the lines drawn after.)
static func _ptile_lines(ui, s, i: int, x: float, y: float, look: Array) -> void:
	var css: Css = ui.css
	var id: String = s.party[i]
	var ch: Dictionary = s.CHARS[id]
	var key := "#party>ptile" + ("" if i == 0 else "[%d]" % i)
	_ptile_begin(ui, x, y, look)
	var hk := clampf(s.hp_pool[id] / float(ch.maxhp), 0, 1)
	var hw: float = 54 * ui.fade("ph:" + id, hk, 0.18)
	if hw > 0:
		css.fill(x + 5, y + 38, hw, 2, ch.color)
		css.record(key + ">ph>i", Rect2(x + 5, y + 38, hw, 2))
	var xk := minf(1, float(s.xp_of(id)) / s.xp_need(s.lvl_of(id)))
	if xk > 0:
		css.fill(x + 5, y + 42, roundf(100 * xk) / 100 * 54, 1, "rgba(255,208,138,.75)")
		css.record(key + ">pxp>i", Rect2(x + 5, y + 42, roundf(100 * xk) / 100 * 54, 1))
	_ptile_end(ui)


# ═══ the boss bar ═════════════════════════════════════════════════════════

static func _bossbar(ui, s) -> void:
	var op := _child(ui, "bossbar", s.boss_bar.on, 0.4)
	var k := 0.0
	if s.boss != null:
		k = maxf(0, s.boss.hp) / s.boss.maxhp
	var fill: float = ui.fade("boss:fill", k, 0.2)
	if op <= 0.0:
		return
	ui.block("bossbar", [op, s.boss_bar.who, s.boss_bar.sub, s.boss_bar.lvl, roundi(fill * 418 * 4)],
		func(): _bossbar_draw(ui, s))


static func _bossbar_draw(ui, s) -> void:
	var op := _child(ui, "bossbar", s.boss_bar.on, 0.4)
	if op <= 0.0:
		return
	var css: Css = ui.css
	css.push_opacity(op)
	var x: float = ui.W / 2 - 210
	var y := 16.0
	var fw := _ls(F.new("chakra", 400, 11), 0.22)
	var fl := _ls(F.new("chakra", 400, 10), 0.08)
	var fs := _ls(F.new("plex-mono", 400, 9), 0.12)
	var who: String = s.boss_bar.who
	var lvl: String = s.boss_bar.lvl
	var sub: String = Html.decode(s.boss_bar.sub)
	var ww := Css.width(fw, who)
	var lw := Css.width(fl, lvl) + 12 + 2
	var sw := Css.width(fs, sub)
	var gap := (420 - (ww + 8 + lw + sw)) / 2
	# one baseline for the three: the name's and the level's are 11 down, the mono's 9
	var base := y + 11
	css.record("#bossbar", Rect2(x, y, 420, 25))
	css.record("#bossbar>bb-name", Rect2(x, y, 420, 15))
	css.text_at(fw, who, x, base, "#ffb4c1")
	css.record("#bbWho", Rect2(x, y, ww, 14), who, "#ffb4c1", fw)
	var lx := x + ww + gap + 8
	css.push_opacity(0.75)
	css.round_border(lx, y, lw, 15, 3, 1, "#ffb4c1")
	css.text_at(fl, lvl, lx + 1 + 6, base, "#ffb4c1")
	css.record("#bbLvl", Rect2(lx, y, lw, 15), lvl, "#ffb4c1", fl)
	css.pop_opacity()
	var sx := lx + lw + gap
	css.text_at(fs, sub, sx, base, "#8a6a86")
	css.record("#bbSub", Rect2(sx, base - 9, sw, 11), sub, "#8a6a86", fs)
	var ty := y + 15 + 4
	css.box(x, ty, 420, 6, "rgba(180,92,255,.14)", 1, "rgba(255,77,109,.32)")
	css.record("#bossbar>bb-track", Rect2(x, ty, 420, 6))
	var k := 0.0
	if s.boss != null:
		k = maxf(0, s.boss.hp) / s.boss.maxhp
	var fwid: float = 418 * ui.fade("boss:fill", k, 0.2)
	if fwid > 0:
		css.box_shadow(x + 1, ty + 1, fwid, 4, 0, 0, 12, 0, "rgba(255,77,109,.6)")
		css.gradient(x + 1, ty + 1, fwid, 4, 90, [[0, "#ff4d6d"], [1, "#b45cff"]])
		css.record("#bbFill", Rect2(x + 1, ty + 1, fwid, 4))
	css.pop_opacity()


# ═══ the prompt, the toast, the place's name ══════════════════════════════

static func _prompt(ui, s) -> void:
	var op := _child(ui, "prompt", s.prompt_on, 0.3)
	var y: float = ui.fade("prompt:y", 0.0 if s.prompt_on else -6.0, 0.3)
	if op <= 0.0:
		return
	ui.block("prompt", [snappedf(op, 0.01), snappedf(y, 0.05), s.prompt_html], func(): _prompt_draw(ui, s))


static func _toast(ui, s) -> void:
	var on: bool = s.toast_t > 0
	var op := _child(ui, "toast", on, 0.3)
	var y: float = ui.fade("toast:y", 0.0 if on else 6.0, 0.3)
	if op <= 0.0 or s.toast_text == "":
		return
	ui.block("toast", [snappedf(op, 0.01), snappedf(y, 0.05), s.toast_text], func(): _toast_draw(ui, s))


static func _area(ui, s) -> void:
	var a: Variant = s.area_now
	if a != null:
		ui.anim.area = a
	var on: bool = a != null
	var op := _child(ui, "area", on, 0.8)
	var y: float = ui.fade("area:y", 0.0 if on else 10.0, 0.8)
	var shown: Variant = ui.anim.get("area")
	if op <= 0.0 or shown == null:
		return
	# drawn at rest, and faded and slid as a whole (Screen.block)
	ui.block("area", [shown.name, String(shown.get("sub", ""))], func(): _area_draw(ui, shown), op, Vector2(0, y))


## a line of inline runs (from Html.runs), laid out from x along baseline y;
## returns its width. Records the <b> and <em> elements under `key`.
static func _inline(ui, key: String, rs: Array, x: float, base: float, fonts: Dictionary, cols: Dictionary,
		draw := true) -> float:
	var css: Css = ui.css
	var counts := {}
	var cx := x
	for r in rs:
		if r.tag == "br":
			continue
		var tag: String = r.tag
		var f: F = fonts.get(tag, fonts[""])
		var col: Variant = r.color if r.color != "" else cols.get(tag, cols[""])
		var w := Css.width(f, r.text)
		if draw:
			css.text_at(f, r.text, cx, base, col)
		if tag != "" and draw:
			var n: int = counts.get(tag, 0)
			counts[tag] = n + 1
			var l := Css.line(f)
			css.record(key + ">" + tag + ("" if n == 0 else "[%d]" % n), Rect2(cx, base - l[0], w, l[0] + l[1]),
				Html.own_text([{"text": r.text, "tag": ""}]), col, f)
		cx += w
	return cx - x


static func _prompt_draw(ui, s) -> void:
	var op := _child(ui, "prompt", s.prompt_on, 0.3)
	if op <= 0.0:
		return
	var css: Css = ui.css
	css.push_opacity(op)
	var rs := Html.collapse(Html.runs(s.prompt_html))
	var f := _ls(F.new("chakra", 400, 12), 0.14)
	var fonts := {"": f, "b": _ls(F.new("chakra", 700, 12), 0.14), "em": _ls(F.new("chakra", 400, 12), 0.06)}
	var cols := {"": HYDROGEN, "b": HYDROGEN_HOT, "em": INK_DIM}
	var tw := _inline(ui, "", rs, 0, 0, fonts, cols, false)
	var w := tw + 32 + 2
	var h := 1 + 7 + Css.line_height(f) + 7 + 1
	var x: float = ui.W / 2 - w / 2
	var y: float = 178 + ui.fade("prompt:y", 0.0 if s.prompt_on else -6.0, 0.3)
	css.box(x, y, w, h, "rgba(8,16,26,.82)", 1, "rgba(143,231,255,.34)")
	css.record("#prompt", Rect2(x, y, w, h), Html.own_text(rs), HYDROGEN, f)
	_inline(ui, "#prompt", rs, x + 1 + 16, Css.baseline(f, y + 8), fonts, cols)
	css.pop_opacity()


static func _toast_draw(ui, s) -> void:
	var on: bool = s.toast_t > 0
	var op := _child(ui, "toast", on, 0.3)
	if op <= 0.0 or s.toast_text == "":
		return
	var css: Css = ui.css
	css.push_opacity(op)
	var f := _ls(F.new("chakra", 400, 11), 0.16)
	var w := Css.width(f, s.toast_text) + 28 + 2
	var h := 1 + 5 + Css.line_height(f) + 5 + 1
	var x: float = ui.W / 2 - w / 2
	var y: float = 222 + ui.fade("toast:y", 0.0 if on else 6.0, 0.3)
	css.box(x, y, w, h, "rgba(8,20,30,.9)", 1, "rgba(143,231,255,.4)")
	css.text_at(f, s.toast_text, x + 1 + 14, Css.baseline(f, y + 6), "#eafdff")
	css.record("#toast", Rect2(x, y, w, h), s.toast_text, "#eafdff", f)
	css.pop_opacity()


## the place's name, fully shown and where it rests; _area fades and slides it
static func _area_draw(ui, shown: Dictionary) -> void:
	var css: Css = ui.css
	var y := 296.0
	var fb := _ls(F.new("chakra", 700, 30), 0.34)
	var name := Html.decode(shown.name)
	var sub := Html.decode(String(shown.get("sub", "")))
	var hb := Css.line_height(fb)
	var bw := Css.width(fb, name)
	var indent := 0.34 * 30
	var bx: float = indent + (ui.W - indent - bw) / 2
	var base := Css.baseline(fb, y)
	css.text_shadow(fb, name, bx, base, 0, 0, 40, "rgba(143,231,255,.3)")
	css.text_shadow(fb, name, bx, base, 0, 3, 22, "rgba(0,0,0,.9)")
	css.text_at(fb, name, bx, base, "#eafdff")
	css.record("#area>b", Rect2(0, y, ui.W, hb), name, "#eafdff", fb)
	var h := hb
	if sub != "":
		var fsub := _ls(F.new("plex-sans", 400, 12), 0.1)
		var sy := y + hb + 8
		var sw := Css.width(fsub, sub)
		var sbase := Css.baseline(fsub, sy)
		css.text_shadow(fsub, sub, (ui.W - sw) / 2, sbase, 0, 2, 12, "rgba(0,0,0,.9)")
		css.text_at(fsub, sub, (ui.W - sw) / 2, sbase, INK)
		css.record("#area>span", Rect2(0, sy, ui.W, Css.line_height(fsub)), sub, INK, fsub)
		h += 8 + Css.line_height(fsub)
	css.record("#area", Rect2(0, y, ui.W, h))


# ═══ the dialogue box ═════════════════════════════════════════════════════

## the lines a body of text wraps into at `width`, breaking at spaces
static func wrap_lines(f: F, text: String, width: float) -> Array:
	var words := text.split(" ")
	var lines: Array = []
	var cur := ""
	for w in words:
		var tryl := w if cur == "" else cur + " " + w
		if cur != "" and Css.width(f, tryl) > width + 0.01:
			lines.append(cur)
			cur = w
		else:
			cur = tryl
	lines.append(cur)
	return lines


static func _dialogue(ui, s) -> void:
	var on: bool = s.dlg_active and s.d_line != null
	if on:
		ui.anim.dlg_line = s.d_line
		ui.anim.dlg_chars = s.d_chars
		ui.anim.dlg_done = s.d_done
	var op := _child(ui, "dlg", on, 0.22)
	var dy: float = ui.fade("dlg:y", 0.0 if on else 8.0, 0.22)
	var nop: float = ui.fade("dlg:next", 1.0 if ui.anim.get("dlg_done", false) else 0.0, 0.2)
	var line: Variant = ui.anim.get("dlg_line")
	if op <= 0.0 or line == null:
		return
	var css: Css = ui.css
	var sp: Dictionary = s.SPEAKERS.get(line[0], s.SPEAKERS.narr)
	var narr: bool = line[0] == "narr"
	var fb := F.new("plex-sans", 400, 15, 0.0, narr)
	var shown := String(line[1]).substr(0, ui.anim.get("dlg_chars", 0))
	var body_w := 62 * Css.width(F.new("plex-sans", 400, 15), "0")
	var lines: Array = wrap_lines(fb, shown, body_w) if shown != "" else []
	var lh := 15 * 1.55
	var body_h := maxf(46.0, lines.size() * lh)
	# the head: the badge (26 tall) and the name; a narrator has neither, and an
	# empty head is no height at all
	var fw := _ls(F.new("chakra", 600, 11), 0.22)
	var head_h := 26.0 if sp.sym != "" else float(Css.line_height(fw)) if sp.name != "" else 0.0
	var h := 1 + 14 + head_h + 8 + body_h + 16 + 1
	var x: float = ui.W / 2 - 330
	var y: float = ui.H - 22 - h + dy
	var hx := x + 1 + 18
	var hy := y + 1 + 14
	ui.block("dlg", [snappedf(op, 0.01), snappedf(y, 0.05), line[0], shown],
		func(): _dialogue_draw(ui, s, sp, fb, fw, shown, lines, x, y, h, hx, hy, head_h, body_w, body_h, lh, narr, op))
	css.push_opacity(op)
	# the badge's dashed ring turns round it every 4s
	if sp.sym != "":
		css.push_opacity(0.4)
		_dashed_circle(ui, hx + 13, hy + 13, 16.5, sp.color, fmod(ui.now / 4.0, 1.0) * TAU)
		css.pop_opacity()
	# SPACE, once the line is all there, blinking (1.3s, down to .3 halfway)
	if nop > 0:
		var blink := 1.0
		if ui.anim.get("dlg_done", false):
			var ph := fmod(ui.now, 1.3) / 1.3
			var k: float = ui.ease_css(ph * 2) if ph < 0.5 else ui.ease_css((1 - ph) * 2)
			blink = 1.0 - 0.7 * k
		var fn := _ls(F.new("chakra", 400, 9), 0.18)
		var nw := Css.width(fn, "SPACE")
		var ny := y + h - 1 - 10 - Css.line_height(fn)
		css.push_opacity(nop * blink)
		css.text_box("#dlgNext", fn, "SPACE", x + 660 - 1 - 16 - nw, ny, INK_DIM)
		css.pop_opacity()
	css.pop_opacity()


static func _dialogue_draw(ui, s, sp: Dictionary, fb: F, fw: F, shown: String, lines: Array, x: float, y: float, h: float,
		hx: float, hy: float, head_h: float, body_w: float, body_h: float, lh: float, narr: bool, op: float) -> void:
	var css: Css = ui.css
	var c = ui.c
	css.push_opacity(op)
	css.box(x, y, 660, h, "rgba(6,12,20,.92)", 1, "rgba(79,214,224,.28)")
	css.record("#dlg", Rect2(x, y, 660, h))
	css.record("#dlg>dlg-head", Rect2(hx, hy, 622, head_h))
	var col: String = sp.color
	var wx := hx
	if sp.sym != "":
		# the badge: a disc with the speaker's symbol
		c.save()
		c.fill_style = Color(8 / 255.0, 16 / 255.0, 26 / 255.0, 0.8 * css.opacity)
		c.begin_path()
		c.arc(hx + 13, hy + 13, 13, 0, TAU)
		c.fill()
		c.restore()
		c.save()
		c.stroke_style = Color(col, css.opacity)
		c.line_width = 1
		c.begin_path()
		c.arc(hx + 13, hy + 13, 12.5, 0, TAU)
		c.stroke()
		c.restore()
		css.record("#dlgBadge", Rect2(hx, hy, 26, 26))
		var fbad := F.new("chakra", 700, 12)
		var bw := Css.width(fbad, sp.sym)
		css.text_box("#dlgBadge>span", fbad, sp.sym, hx + (26 - bw) / 2, hy + (26 - Css.line_height(fbad)) / 2, col)
		wx = hx + 26 + 9
	if sp.name != "":
		css.text_box("#dlgWho", fw, sp.name, wx, hy + (head_h - Css.line_height(fw)) / 2, col)
	var by := hy + head_h + 8
	var bcol := INK_DIM if narr else INK
	for i in lines.size():
		css.text_at(fb, lines[i], hx, Css.line_baseline(fb, by, lh, i), bcol)
	css.record("#dlgBody", Rect2(hx, by, body_w, body_h), shown, bcol, fb)
	css.pop_opacity()


# ═══ the map key, mute, the flash ═════════════════════════════════════════

static func _mapkey(ui, s) -> void:
	if not s.has_map:
		return
	var op := _child(ui, "mapkey", true, 0.0)
	if op <= 0.0:
		return
	var css: Css = ui.css
	css.push_opacity(op)
	var f := _ls(F.new("plex-mono", 400, 9), 0.14)
	var t := "N · MAP"
	var w := Css.width(f, t)
	css.text_box("#mapkey", f, t, ui.W - 14 - w, ui.H - 28 - Css.line_height(f), ELECTRON)
	css.pop_opacity()


static func _mute(ui, s) -> void:
	var op := _child(ui, "mute", true, 0.0)
	if op <= 0.0:
		return
	var css: Css = ui.css
	css.push_opacity(op)
	var f := _ls(F.new("plex-mono", 400, 9), 0.14)
	var t := "M · MUTED" if s.muted else "M · MUTE"
	var w := Css.width(f, t)
	css.text_box("#mute", f, t, ui.W - 14 - w, ui.H - 12 - Css.line_height(f), INK_DIM)
	css.pop_opacity()


## #flash: it jumps to the flash's brightness, holds a frame, then fades over
## .4s — a CSS transition, so on the interface's clock, not the game's
static func paint_flash(ui) -> void:
	var fl: Dictionary = ui.sim.flash
	if fl.at < 0:
		return
	if ui.anim.get("flash_at", -1.0) != fl.at:
		ui.anim.flash_at = fl.at
		ui.anim.flash_a = fl.a
		ui.anim.flash_t = ui.now
	var since: float = ui.now - ui.anim.flash_t
	var k := clampf((since - 1.0 / 60) / 0.4, 0, 1)
	if k >= 1:
		return
	var a: float = ui.anim.flash_a * (1.0 - ui.ease_css(k))
	ui.css.fill(0, 0, ui.W, ui.H, Color("#eafdff", a))
