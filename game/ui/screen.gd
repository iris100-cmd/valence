extends Node2D
## The interface over the game: the HUD, the dialogue box, the prompts, the
## bond, party and summon menus, the title and end cards, the white flash —
## everything the prototype built in HTML over its canvas (#hud, #title,
## #end, #flash), painted in the same order through the canvas stand-in.
##
## Each part is laid out from the prototype's CSS by hand (ui/hud_view.gd,
## ui/menus_view.gd, ui/cards_view.gd) and records its boxes under the
## prototype's keys (ui/css.gd); tests/test_ui.gd holds those boxes to the
## ones the prototype's browser reported. Clicks, taps and (later) a
## controller's focus go through hit regions the views register as they
## draw — so what you can press is exactly what you can see.
##
## The simulation is never changed from here except through the functions a
## click in the prototype called (Gacha.summon_pull, party_toggle …).

const Canvas2D := preload("res://render/canvas2d.gd")
const Css := preload("res://ui/css.gd")
const HudView := preload("res://ui/hud_view.gd")
const MenusView := preload("res://ui/menus_view.gd")
const CardsView := preload("res://ui/cards_view.gd")
const EditorView := preload("res://ui/editor_view.gd")

var sim
var c: Canvas2D
var css: Css
var W := 960.0
var H := 540.0
var now := 0.0           # this view's own clock: CSS transitions and animations run on it
var mouse := Vector2(-1e4, -1e4)

## what the title card's buttons do — main.gd connects these
var on_new := Callable()          # (name: String)
var on_sandbox := Callable()
var on_load := Callable()         # (name: String)

var _fades := {}         # key → {v, from, to, t, dur}
var _blocks := {}        # key → {rid, sig, boxes, hits, used}: parts drawn once and kept
var _hits: Array = []    # [Rect2, Callable], drawn order: later ones are on top
var anim := {}           # the views' own keyed state (animation start times, signatures)


func _init() -> void:
	c = Canvas2D.new(self)
	css = Css.new(c)


func attach(s) -> void:
	sim = s


# ═══ transitions ══════════════════════════════════════════════════════════

## The value of an animated property: it heads for `to`, taking `dur` seconds
## on CSS's `ease` curve whenever the target changes. dur 0 snaps. Called
## every frame with the target the element's classes give it.
## where a fade is now, without asking anything of it
func faded(key: String) -> float:
	var f: Variant = _fades.get(key)
	return 0.0 if f == null else f.v


func fade(key: String, to: float, dur: float, start := -1.0) -> float:
	var f: Variant = _fades.get(key)
	if f == null:
		f = {"v": to if start < 0 else start, "from": to, "to": to, "t": 0.0, "dur": 0.0}
		if start >= 0:
			f.from = start
			f.dur = dur
		_fades[key] = f
	if f.to != to:
		f.from = f.v
		f.to = to
		f.t = 0.0
		f.dur = dur
	return f.v


func _advance(dt: float) -> void:
	for k in _fades:
		var f: Dictionary = _fades[k]
		if f.v == f.to:
			continue
		f.t += dt
		if f.dur <= 0 or f.t >= f.dur:
			f.v = f.to
		else:
			f.v = f.from + (f.to - f.from) * ease_css(f.t / f.dur)


## CSS `ease`: cubic-bezier(.25, .1, .25, 1)
static func ease_css(x: float) -> float:
	return bezier(x, 0.25, 0.1, 0.25, 1.0)


## CSS `ease-out`: cubic-bezier(0, 0, .58, 1)
static func ease_out(x: float) -> float:
	return bezier(x, 0.0, 0.0, 0.58, 1.0)


static func bezier(x: float, x1: float, y1: float, x2: float, y2: float) -> float:
	if x <= 0:
		return 0.0
	if x >= 1:
		return 1.0
	# solve x(t) = x for t, then y(t)
	var t := x
	for i in 8:
		var xt := 3 * (1 - t) * (1 - t) * t * x1 + 3 * (1 - t) * t * t * x2 + t * t * t - x
		var dx := 3 * (1 - t) * (1 - t) * x1 + 6 * (1 - t) * t * (x2 - x1) + 3 * t * t * (1 - x2)
		if absf(dx) < 1e-6:
			break
		t = clampf(t - xt / dx, 0, 1)
	return 3 * (1 - t) * (1 - t) * t * y1 + 3 * (1 - t) * t * t * y2 + t * t * t


# ═══ hit regions ══════════════════════════════════════════════════════════

## something pressable, where it was just drawn
func hit(r: Rect2, fn: Callable) -> void:
	_hits.append([c.get_transform() * r, fn])


func hovering(r: Rect2) -> bool:
	return (c.get_transform() * r).has_point(mouse)


## a click at a point: the topmost region under it, if any. Returns whether
## anything took it (the prototype's menus swallowed clicks on themselves).
func click(p: Vector2) -> bool:
	# a click anywhere takes the focus off the map editor's copied text (a
	# click on the text itself gives it back, without the selection)
	if sim != null:
		sim.ed_out_focus = false
	for i in range(_hits.size() - 1, -1, -1):
		var h: Array = _hits[i]
		if (h[0] as Rect2).has_point(p):
			h[1].call()
			return true
	return false


# ═══ the title card's actions ═════════════════════════════════════════════

func title_new() -> void:
	if on_new.is_valid():
		on_new.call(anim.get("name", ""))


func title_sandbox() -> void:
	if on_sandbox.is_valid():
		on_sandbox.call()


func title_load(name: String) -> void:
	if on_load.is_valid():
		on_load.call(name)


func title_delete(name: String) -> void:
	sim.Saves.delete_save(sim, name)


## Typing into the name field, and the keys the title card answers. The field
## isn't focused until you click it (as in the prototype); unfocused, SPACE
## or ENTER starts a new file, and focused, SPACE types a space.
func title_key(e: InputEventKey) -> bool:
	if sim == null or sim.state != "title" or not e.pressed or e.echo:
		return false
	var focus: bool = anim.get("name_focus", false)
	if e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER or (e.keycode == KEY_SPACE and not focus):
		title_new()
		return true
	if not focus:
		return false
	var name: String = anim.get("name", "")
	if e.keycode == KEY_BACKSPACE:
		anim.name = name.substr(0, maxi(0, name.length() - 1))
		return true
	if e.unicode >= 32 and name.length() < 14:
		anim.name = name + String.chr(e.unicode)
		return true
	return false


# ═══ kept drawing ═════════════════════════════════════════════════════════

## Draw a part of the interface once and keep it: `fn` draws into a canvas
## item of its own, which is put back in its place in the order every frame
## for as long as `sig` (everything it shows) hasn't changed — its recorded
## boxes and its hit regions with it. Text and its blurred shadows are the
## expensive part of the interface, and almost none of it changes from one
## frame to the next. (Drawing all of it every frame cost 4ms for the HUD and
## 14 for the party menu, on a laptop.)
##
## A part that fades or slides as a whole is drawn at full opacity where it
## rests, and `opacity` and `offset` are applied to the kept item - which is
## what drawing it at that opacity, there, comes to: the canvas stand-in
## multiplies each shape's alpha by the opacity, and so does an item's
## modulate. The place names fade in and out over 0.8s with their glow, and
## drawing them fresh for every frame of it cost 17ms a frame on a laptop.
## `around` is a transform on the canvas around the part (a party tile popping
## in scales about its middle): it moves the drawing and, as a canvas
## transform doesn't move the boxes the layout test reads, not the boxes.
func block(key: String, sig: Variant, fn: Callable, opacity := 1.0, offset := Vector2.ZERO,
		around := Transform2D.IDENTITY) -> void:
	# a wider or narrower view moves everything centred; and a new game (the
	# end card's R) is a new sim, which the kept buttons must act on, not the old
	sig = [W, H, sim.get_instance_id() if sim != null else 0, sig]
	var b: Variant = _blocks.get(key)
	if b == null:
		var r := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(r, c._base)
		b = {"rid": r, "sig": null, "boxes": {}, "hits": [], "used": false}
		_blocks[key] = b
	if b.sig != sig or b.sig == null:
		RenderingServer.canvas_item_clear(b.rid)
		var keep_boxes: Dictionary = css.boxes
		var hits_from := _hits.size()
		css.boxes = {}
		c.record(b.rid, fn)
		b.boxes = css.boxes
		css.boxes = keep_boxes
		b.hits = _hits.slice(hits_from)
		_hits.resize(hits_from)
		b.sig = sig
	if opacity == 1.0 and offset == Vector2.ZERO:
		css.boxes.merge(b.boxes)
		_hits.append_array(b.hits)
	else:
		# the boxes as the layout test would read them at this opacity, here
		for k in b.boxes:
			if css.boxes.has(k) or b.boxes[k].op * opacity < 0.02:
				continue
			var bx: Dictionary = b.boxes[k].duplicate()
			bx.x += offset.x
			bx.y += offset.y
			bx.op *= opacity
			css.boxes[k] = bx
		for h in b.hits:
			_hits.append([Rect2(h[0].position + offset, h[0].size), h[1]])
	RenderingServer.canvas_item_set_modulate(b.rid, Color(1, 1, 1, opacity))
	b.used = true
	c.place(b.rid, around * Transform2D(0.0, offset))     # and anything drawn after this goes in front of it


func _end_blocks() -> void:
	for k in _blocks:
		var b: Dictionary = _blocks[k]
		if not b.used:
			RenderingServer.canvas_item_set_visible(b.rid, false)
		b.used = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for k in _blocks:
			RenderingServer.free_rid(_blocks[k].rid)


# ═══ the frame ════════════════════════════════════════════════════════════

## lay out and draw everything, for this frame. dt moves the transitions on.
func paint(dt: float) -> void:
	now += dt
	_advance(dt)
	_hits.clear()
	c.begin_frame()
	c.set_transform_identity()
	css.begin()
	if sim == null:
		return
	W = sim.W
	H = sim.H
	HudView.paint(self)
	CardsView.paint(self)
	HudView.paint_flash(self)
	EditorView.paint(self)            # #edit: z-index 40, over everything
	_end_blocks()
	c.flush()


## what the last frame's interface cost to draw (µs), for dev/bench.gd
var paint_us := 0


func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	paint(get_process_delta_time())
	paint_us = Time.get_ticks_usec() - t0


func _process(_delta: float) -> void:
	queue_redraw()
