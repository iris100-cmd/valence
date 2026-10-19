extends RefCounted
## The map editor — F2 or ` stops the game and lets you draw the level with
## the mouse. The prototype's, line for line (its THE MAP EDITOR section).
##
## Whatever you draw is yours: it is kept apart from the save files (the
## store's read_map / write_map — the prototype's valence.usermap.v1), it
## loads every time, and COPY THE MAP hands you a block of text you can send
## to Claude to have it folded into the game properly. Nothing you draw can
## break the story: the built-in map is never edited, yours is laid on top of
## it. An erase is a note in YOUR layer saying "not that one" — erase the same
## spot again, or clear your edits, and the piece is straight back.
##
## The keys are the prototype's: drag to draw, 1-8 the brushes, 8 the eraser,
## right-click (or ctrl+click) erases with any brush, WASD or the arrows pan,
## [ ] change the grid.

const Machinery := preload("res://core/sim/machinery.gd")

const BRUSHES := [
	{"k": "solid", "label": "1 ground", "col": "#6b4a2a"},
	{"k": "oneway", "label": "2 platform", "col": "#418f2b"},
	{"k": "rock", "label": "3 stone", "col": "#5c5c66"},
	{"k": "crumble", "label": "4 cracked", "col": "#80808d"},
	{"k": "works", "label": "5 metal", "col": "#2b3340"},
	{"k": "spike", "label": "6 spikes", "col": "#b9d6df"},
	{"k": "deposit", "label": "7 deposit", "col": "#9fe8ff"},
	{"k": "erase", "label": "8 eraser", "col": "#ff7a7a"},
]


static func load_user_map(s) -> void:
	var m: Variant = s.store.read_map() if s.store.has_method("read_map") else []
	s.user_map = m if m is Array else []
	apply_user_map(s)


static func save_user_map(s) -> void:
	if s.store.has_method("write_map"):
		s.store.write_map(s.user_map)


## lay your layer over the built-in map again, from scratch
static func apply_user_map(s) -> void:
	s.user_solids.clear()
	for i in range(s.hazards.size() - 1, -1, -1):
		if s.hazards[i].get("user", false):
			s.hazards.remove_at(i)
	for i in range(s.deposits.size() - 1, -1, -1):
		if s.deposits[i].get("user", false):
			s.deposits.remove_at(i)
	s.erase_keys = {}
	for m in s.user_map:
		if m.t == "erase":
			s.erase_keys[s.rect_key(m)] = true
	for m in s.user_map:
		match m.t:
			"erase":
				continue
			"spike":
				s.hazards.append({"x": m.x, "y": m.y + m.h - 16, "w": m.w, "h": 16.0, "user": true})
			"deposit":
				Machinery.add_deposit(s, {"x": m.x, "y": m.y, "w": 34.0, "h": 34.0, "hp": 3, "maxhp": 3, "yield": 8,
					"user": true})
			_:
				s.user_solids.append(s._solid({"x": m.x, "y": m.y, "w": m.w, "h": m.h, "user": true,
					"oneway": m.t == "oneway" or m.t == "crumble",
					"rock": m.t == "rock" or m.t == "crumble",
					"works": m.t == "works",
					"crumble": m.t == "crumble", "gone": 0.0, "t": 0.0}))


## the prototype's #edCount: "3 pieces · 1 erased"
static func count_text(s) -> String:
	var drawn: int = s.user_map.size() - s.erase_keys.size()
	return "%d piece%s%s" % [drawn, "" if drawn == 1 else "s",
		(" · %d erased" % s.erase_keys.size()) if s.erase_keys.size() else ""]


## and #edPos (whose runs of spaces the page showed as one)
static func pos_text(s) -> String:
	var w := world(s)
	return "x %d y %d grid %d" % [_round(w.x), _round(w.y), s.grid]


static func toggle(s, on: Variant = null) -> void:
	s.editing = (not s.editing) if on == null else bool(on)
	if s.editing:
		s.ed_drag = null
	else:
		s.ed_out = null
		s.ed_out_focus = false
	s.sfx("editor_on" if s.editing else "editor_off")


static func world(s) -> Vector2:
	return Vector2(s.ed_mouse.x + s.cam, s.ed_mouse.y + s.cam_y)


static func snap(s, v: float) -> float:
	return _round(v / s.grid) * s.grid


## JavaScript's Math.round: halves go up, negative ones too
static func _round(v: float) -> int:
	return int(floorf(v + 0.5))


## the drag in progress, as the rectangle it would make
static func drag_rect(s) -> Rect2:
	var w := world(s)
	var x := minf(s.ed_drag.x0, snap(s, w.x))
	var y := minf(s.ed_drag.y0, snap(s, w.y))
	var ww := maxf(s.grid, absf(snap(s, w.x) - s.ed_drag.x0))
	var hh := maxf(s.grid, absf(snap(s, w.y) - s.ed_drag.y0))
	return Rect2(x, y, ww, hh)


## one tick in the editor (the prototype's editorInput)
static func input(s, dt: float) -> void:
	var inp = s.input
	var sp := 700 * dt
	if inp.held("left"):
		s.cam -= sp
	if inp.held("right"):
		s.cam += sp
	if inp.held("ed_up"):
		s.cam_y -= sp
	if inp.held("down"):
		s.cam_y += sp
	s.cam = clampf(s.cam, -400, s.WORLD_W)
	s.cam_y = clampf(s.cam_y, s.CAM_TOP - 200, s.CAM_BOT + 400)

	for i in BRUSHES.size():
		if inp.just("ed_%d" % (i + 1)):
			s.ed_brush = BRUSHES[i].k
	if inp.just("ed_grid_down"):
		s.grid = maxi(5, s.grid - 5)
	if inp.just("ed_grid_up"):
		s.grid = mini(80, s.grid + 5)

	var w := world(s)
	s.ed_pos = pos_text(s)
	if s.ed_brush == "erase":
		s.ed_drag = null
		if inp.just("ed_draw"):
			erase_at(s, w.x, w.y)
		if inp.just("ed_erase"):
			erase_at(s, w.x, w.y)
		return

	if inp.just("ed_draw") and s.ed_drag == null:
		s.ed_drag = {"x0": snap(s, w.x), "y0": snap(s, w.y)}
	if s.ed_drag != null and not inp.held("ed_draw"):
		var r := drag_rect(s)
		s.user_map.append({"t": s.ed_brush, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y})
		apply_user_map(s)
		save_user_map(s)
		s.sfx("ed_place")
		s.ed_drag = null
	if inp.just("ed_erase"):
		erase_at(s, w.x, w.y)


static func in_rect(x: float, y: float, r, pad := 0.0) -> bool:
	return x >= r.x - pad and x <= r.x + r.w + pad and y >= r.y - pad and y <= r.y + r.h + pad


## One click, one block. Yours go first, then a piece of the built-in map;
## clicking a block you already erased puts it back.
static func erase_at(s, x: float, y: float) -> bool:
	# 1. something you drew
	for i in range(s.user_map.size() - 1, -1, -1):
		var m: Dictionary = s.user_map[i]
		if m.t != "erase" and in_rect(x, y, m):
			s.user_map.remove_at(i)
			apply_user_map(s)
			save_user_map(s)
			s.sfx("ed_unplace")
			return true
	# 2. an erase you made earlier — undo it
	for i in range(s.user_map.size() - 1, -1, -1):
		var m: Dictionary = s.user_map[i]
		if m.t == "erase" and in_rect(x, y, m):
			s.user_map.remove_at(i)
			apply_user_map(s)
			save_user_map(s)
			s.sfx("ed_unerase")
			s.toast("the piece is back")
			return true
	# 3. the built-in map. Spikes sit on top of ledges, so they answer first,
	#    and where pieces overlap the smaller one is the one you meant.
	var best: Variant = null
	for hz in s.hazards:
		if hz.get("user", false) or s.erase_keys.has(s.rect_key(hz)):
			continue
		if in_rect(x, y, hz, 10) and (best == null or hz.w * hz.h < best.w * best.h):
			best = hz
	if best == null:
		for so in s.solids:
			if s.erase_keys.has(s.rect_key(so)):
				continue
			if in_rect(x, y, so) and (best == null or so.w * so.h < best.w * best.h):
				best = so
	if best == null:
		return false
	s.user_map.append({"t": "erase", "x": best.x, "y": best.y, "w": best.w, "h": best.h})
	apply_user_map(s)
	save_user_map(s)
	s.sfx("ed_erase")
	return true


## COPY THE MAP: the text, shown in the panel (the view puts it on the
## clipboard too)
static func copy_map(s) -> String:
	var parts: Array = []
	for m in s.user_map:
		parts.append("{\"t\":%s,\"x\":%s,\"y\":%s,\"w\":%s,\"h\":%s}" % [JSON.stringify(m.t), s.js_num(m.x),
			s.js_num(m.y), s.js_num(m.w), s.js_num(m.h)])
	s.ed_out = "/* %d pieces drawn, %d erased */\n[%s]" % [s.user_map.size() - s.erase_keys.size(),
		s.erase_keys.size(), ",".join(parts)]
	s.ed_out_focus = true             # (the prototype's out.focus(); out.select())
	s.toast("copied — paste it to Claude")
	return s.ed_out


static func clear_edits(s) -> void:
	if s.user_map.is_empty():
		return
	s.user_map = []
	apply_user_map(s)
	save_user_map(s)
	s.ed_out = null
	s.ed_out_focus = false
	s.toast("your edits are gone — the built-in map is untouched")
