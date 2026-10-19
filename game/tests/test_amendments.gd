extends "res://tests/lib/case.gd"
## The deliberate differences from the prototype — bugs found while porting
## and fixed on purpose (PLAN.md, "Deliberate differences"). Each one is
## checked both ways: the bug is there in faithful mode, which is the
## prototype exactly, and gone in the game as shipped. A fix that can't show
## the bug it fixed hasn't been shown to fix anything.

const Dev := preload("res://dev/dev.gd")
const Falls := preload("res://tests/lib/falls.gd")
const FoesPaint := preload("res://render/paint/foes.gd")


func world(faithful: bool) -> Dev:
	var dev := Dev.new(null, faithful)
	dev.sandbox()
	return dev


# ── the summit's east end ─────────────────────────────────────────────────

## the trap search that reach.js couldn't be: it finds the ground east of
## the Spine in the prototype's world, and nothing in ours
func test_no_traps_in_the_world_as_shipped() -> void:
	for faithful in [true, false]:
		var dev := Dev.new(null, faithful)
		for d in dev.sim.doors:
			d.open = false                 # the world at beat 41, as reach.js sees it
		var traps: Array = Falls.new(dev.geom()).traps().map(func(s): return "%d..%d @ %d" % [s.x0, s.x1, s.y])
		if faithful:
			eq(traps, ["9800..13800 @ 460"], "the prototype's world: one trap, the ground east of the Spine")
		else:
			eq(traps, [], "the world as shipped: none")


## what the playtester did: stand on the summit and keep walking right
func test_walking_off_the_summit() -> void:
	for faithful in [true, false]:
		var dev := world(faithful)
		dev.become("aqua")
		dev.warp(9900, -640)
		dev.tick(30)
		dev.sim.input.set_action("right", true, true)
		dev.tick(240)
		dev.sim.input.set_action("right", false, false)
		dev.tick(120)
		var me := dev.me()
		if faithful:
			check(me.y > 400 and me.x > 10020, "prototype: you fall to the ground east of the Spine (%d,%d)" % [me.x, me.y])
			# and no jump there gets you back up
			dev.reset_peak()
			var best: float = me.y
			for id in ["wick", "lume", "aqua"]:
				dev.become(id)
				for k in 6:
					dev.warp(9805 + k * 40, 430)
					dev.tick(20)
					dev.sim.input.set_action("jump", true, true)
					dev.tick(12)
					dev.sim.input.set_action("jump", true, true)        # Wick's second
					dev.tick(50)
					dev.sim.input.set_action("jump", false, false)
					dev.tick(30)
					best = minf(best, dev.peak_y())
			check(best > 230 - 26, "and nobody jumps back up to the shelf (highest %d, the shelf is at 230)" % best)
		else:
			check(me.y < -600 and me.x < 10000, "shipped: the crag stops you on the summit (%d,%d)" % [me.x, me.y])


## The crag is tall enough for anything the party can do — swept, not
## assumed: every character, a jump, a second press on every frame that
## matters (Wick's air jump), and their heavy on every frame after that, all
## from right beside it. (A first version swept a swap into Lume's updraft —
## but her named move, Stabilisation, replaces the updraft, so nobody has one;
## and it started the jumps on TOP of the crag, which is how it found a jump
## that cleared it.)
func test_nothing_clears_the_crag() -> void:
	var dev := world(false)
	var crag: Dictionary = dev.sim.AMENDED_SOLIDS[0]
	var highest := INF
	var who := ""
	for id in dev.sim.CHARS:
		dev.become(id)
		for second in range(4, 31, 3):
			for heavy_at in range(second, second + 31, 5):
				dev.god()
				dev.sim.player.form = "H"
				dev.warp(crag.x - 40, -640)
				dev.sim.player.face = 1
				dev.tick(30)
				dev.ready_heavy()
				dev.reset_peak()
				for f in 120:
					if f == 0 or f == second:
						dev.sim.input.set_action("jump", true, true)
					if f == heavy_at:
						dev.sim.input.set_action("heavy", true, true)
					dev.sim.input.set_action("right", true, false)
					dev.tick()
					dev.sim.input.set_action("heavy", false, false)
				dev.sim.input.set_action("jump", false, false)
				dev.sim.input.set_action("right", false, false)
				dev.sim.player.flask = null
				if dev.peak_y() < highest:
					highest = dev.peak_y()
					who = id
	# to get over, the player's feet (y + 26) would have to clear the crag's top
	check(highest + 26 > crag.y + 40, "the best anyone reaches is y %d (%s); the crag's top is %d" % [highest, who, crag.y])
	check(highest < -640 - 150, "and the sweep really did jump (best rise %d, by %s)" % [-640 - highest, who])
	check(dev.me().x < crag.x, "and nobody ended up past it")


# ── drops land on the ground ──────────────────────────────────────────────

func test_electrons_land_where_they_were_dropped() -> void:
	# a kill on each floor, the player well clear on the same floor
	var floors := [["the Underside", 4700, 1040], ["the Ionworks", 7000, -1120], ["the road", 3000, 420]]
	for faithful in [true, false]:
		for f in floors:
			var dev := world(faithful)
			dev.sim.enemies = []
			dev.warp(f[1] - 300, f[2] - 40)
			dev.tick(60)
			var e: Dictionary = dev.sim.Foes.make_radical(dev.sim, f[1], f[2] - 24)
			dev.sim.enemies.append(e)
			dev.sim.Combat.damage_enemy(dev.sim, e, 999, 1)
			dev.tick(150)
			var ys: Array = dev.sim.drops.map(func(d): return int(round(d.y)))
			if faithful:
				# what the prototype does (measured on it): the road's height, everywhere
				if f[0] == "the Ionworks":
					check(ys.all(func(y): return y > -1000), "prototype, %s: its electrons fall through the floor — %s" % [f[0], ys])
				else:
					check(ys.all(func(y): return y == 454), "prototype, %s: its electrons end at y 454 — %s" % [f[0], ys])
				continue
			# every one is resting on the top of whatever solid is under it
			var resting := dev.sim.drops.filter(func(d):
				return absf(d.vy) < 40 and dev.sim.all_solids().any(func(t):
					return d.x >= t.x and d.x <= t.x + t.w and absf(d.y + 6 - t.y) < 1))
			check(ys.size() == 3 and resting.size() == 3, "%s: its 3 electrons rest on what's under them — %s" % [f[0], ys])
			# and each can be had where it lies: stand on what it rests on, a
			# little way off, and walk over it. (Walking the floor below isn't
			# the claim — the first version did that, and when the scatter
			# changed, two landed on the one-way ledge over the Ionworks floor.)
			var before: int = dev.sim.electrons
			for d in dev.sim.drops.duplicate():
				if d.got:
					continue
				dev.warp(d.x - 70, d.y + 6 - 26 - 2)
				dev.tick(20)
				dev.sim.input.set_action("right", true, true)
				dev.tick(40)
				dev.sim.input.set_action("right", false, false)
				dev.tick(20)
			eq(dev.sim.electrons - before, 3, "%s: all three can be picked up where they lie" % f[0])


## the one the bug cost most: Brine's 24, in the Ionworks
func test_brines_electrons_can_be_had() -> void:
	var dev := world(false)
	dev.warp(7940, -1140)
	dev.tick(20)
	dev.summon_boss("brine")
	dev.tick(10)
	dev.sim.Combat.damage_enemy(dev.sim, dev.sim.boss, 999, 1)
	dev.tick(120)
	var on_floor: Array = dev.sim.drops.filter(func(d): return absf(d.y - (dev.sim.WORKS_Y - 6)) < 1)
	eq(on_floor.size(), 24, "all 24 rest on the Ionworks floor")


# ── Brine's gap faces you ─────────────────────────────────────────────────

## the world direction of the middle of the gap, for a gap parameter
static func gap_direction(face: float, rot: float) -> float:
	var x := cos(face)
	var y := 0.82 * sin(face)
	return atan2(x * sin(rot) + y * cos(rot), x * cos(rot) - y * sin(rot))


func test_brines_gap_faces_you() -> void:
	var bx := 8228.0
	var by := -1108.0
	var worst_fixed := 0.0
	var worst_proto := 0.0
	for k in 16:
		var a := TAU * k / 16
		var px := bx + cos(a) * 200
		var py := by + sin(a) * 120
		for rot in [0.0, 0.9, 2.4, 4.1]:
			for cam in [7800.0, 7900.0]:
				var want := atan2(py - by, px - bx)
				var fixed := gap_direction(FoesPaint.gap_face(false, px, py, bx, by, rot, cam), rot)
				var proto := gap_direction(FoesPaint.gap_face(true, px, py, bx, by, rot, cam), rot)
				worst_fixed = maxf(worst_fixed, absf(angle_difference(fixed, want)))
				worst_proto = maxf(worst_proto, absf(angle_difference(proto, want)))
	check(rad_to_deg(worst_fixed) < 0.01, "shipped: the gap points at you from every side (worst %.4f°)" % rad_to_deg(worst_fixed))
	check(rad_to_deg(worst_proto) > 90, "prototype: it points somewhere else (as far off as %.0f°)" % rad_to_deg(worst_proto))


# ── the Underside's drifters stay in the Underside ────────────────────────

func test_the_undersides_drifters_stay_down_there() -> void:
	for faithful in [true, false]:
		var dev := world(faithful)
		dev.warp(9000, 202)            # the player well away, on the shelf
		dev.tick(120)
		var drifters: Array = dev.sim.enemies.filter(func(e): return e.kind == "drifter" and e.get("under", false))
		if not check(drifters.size() == 2, "the Underside's two drifters are there"):
			continue
		var ys: Array = drifters.map(func(e): return int(round(e.y)))
		if faithful:
			# they bob, so not exactly 434 — but above the road, which is the bug
			check(ys.all(func(y): return y < dev.sim.FLOOR_Y), "prototype: both are up above the road, on the cave floor — %s" % [ys])
		else:
			check(ys.all(func(y): return y > dev.sim.FLOOR_Y + 200 and y < dev.sim.UNDER_Y), "shipped: both are under the road — %s" % [ys])
			check(drifters.all(func(e): return dev.sim.area_at(e.x + e.w / 2, e.y + e.h / 2).key in ["under", "sump"]),
				"and inside the Underside's areas — %s" % [drifters.map(func(e): return dev.sim.area_at(e.x + e.w / 2, e.y + e.h / 2).name)])


# ── E is "use", not also "swap" ───────────────────────────────────────────

## Oxa at a tap with Wick in the party: in the prototype, E (which was also
## "next") swaps to Wick before the tap is used, and Wick gives instead of
## Oxa taking. The game's own key bindings decide it, so this goes through them.
func test_e_at_a_tap_is_oxa_taking() -> void:
	const Controls := preload("res://core/controls.gd")
	Controls.install()
	var e_swaps: bool = InputMap.action_get_events("swap_next").any(func(ev): return ev is InputEventKey and ev.physical_keycode == KEY_E)
	check(not e_swaps, "E is not bound to swapping")
	check(InputMap.action_get_events("talk").any(func(ev): return ev is InputEventKey and ev.physical_keycode == KEY_E), "E is still 'use'")
	for faithful in [true, false]:
		var dev := world(faithful)
		for d in dev.sim.doors:
			d.open = false
		dev.set_party(["oxa", "wick"])
		dev.sim.active = 0
		dev.sim.sync_active()
		dev.warp(6489, -1110)
		dev.tick(20)
		# what E presses: in the prototype "talk" and "swap_next" both; in the game, "talk"
		dev.sim.input.set_action("talk", true, true)
		if faithful:
			dev.sim.input.set_action("swap_next", true, true)
		dev.tick(1)
		dev.sim.input.release_all()
		if faithful:
			eq([dev.active(), dev.sim.player.carry], ["wick", 1], "prototype: E swaps to Wick, who gives one (+1)")
		else:
			eq([dev.active(), dev.sim.player.carry], ["oxa", -1], "shipped: Oxa takes one (-1)")



# ── H⁺ reads as H⁺ ────────────────────────────────────────────────────────

## beat 8's second line, as it comes up in play
func test_the_ions_are_called_h_plus() -> void:
	for faithful in [true, false]:
		var dev := Dev.new(null, faithful)
		dev.new_game("ENT")
		dev.skip_to(7)
		dev.tick(60)
		dev.close_dlg()
		dev.tick(3)
		var s = dev.sim
		eq(s.beat, 8, "beat 8 is talking")
		for k in 2:
			s.input.set_action("confirm", true, true)
			dev.tick(1)
			s.input.set_action("confirm", false, false)
			dev.tick(1)
		var text: String = s.d_line[1] if s.d_line != null else ""
		if faithful:
			check(text.contains("H&#8314; ions"), "prototype: the box says the code — %s" % text)
		else:
			check(text.contains("H⁺ ions") and not text.contains("&#"), "shipped: it says H⁺ — %s" % text)


# ── the bond menu's arrows browse ─────────────────────────────────────────

## The prototype's bond menu let every click through to the game (its CSS
## never turned pointer-events back on), and a click there means "bond": a
## real click on ▶ bonded you into whatever was showing — measured on the
## prototype with a real mouse, water, 10 electrons gone. The port's arrows
## are buttons, and a click a button takes stays out of the game. Through the
## game's own window, as a mouse would.
func test_the_bond_arrows_browse() -> void:
	var main = load("res://main.tscn").instantiate()
	main.store = preload("res://core/sim/saves.gd").MemoryStore.new()
	tree.root.add_child(main)
	await frames(2)
	main.sim.start_sandbox()
	main.sim.story_on = false
	await frames(10)
	main.sim.input.set_action("bond", true, true)
	await frames(1)
	main.sim.input.set_action("bond", false, false)
	await frames(3)
	var s = main.sim
	if not check(s.bond_open and s.bond_index == 0, "the bond menu is open on water, which can be made"):
		main.queue_free()
		return
	var b: Dictionary = main.screen.css.boxes.get("#bondmenu>bm-panel>bm-card>bm-row>bm-arrow[1]", {})
	var at: Vector2 = tree.root.get_final_transform() * Vector2(b.x + b.w / 2, b.y + b.h / 2)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = pressed
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await frames(2)
	await frames(6)
	eq([s.player.form, s.electrons, s.bond_index, s.bond_open], ["H", 999, 1, true],
		"▶ shows the next one, and nothing bonded (form, electrons, showing, menu)")
	main.queue_free()
	await frames(2)


# ── the map editor ────────────────────────────────────────────────────────

## the camera stays where you pan it — the prototype's followed the player
## all the while, so two seconds of D got you 105px of the 1400 you asked for
func test_the_editor_camera_stays_where_you_pan_it() -> void:
	for faithful in [true, false]:
		var dev := world(faithful)
		dev.tick(30)
		var s = dev.sim
		var cam0: float = s.cam
		s.Editor.toggle(s, true)
		s.input.set_action("right", true, true)
		dev.tick(120)
		s.input.set_action("right", false, false)
		var moved: float = s.cam - cam0
		s.input.set_action("ed_up", true, true)
		dev.tick(60)
		s.input.set_action("ed_up", false, false)
		var cam_y: float = s.cam_y
		dev.tick(120)
		if faithful:
			check(moved < 150, "the prototype: two seconds of panning moved the view %dpx" % moved)
			check(s.cam_y > cam_y + 50, "the prototype: let go, and the view drifts home (%d → %d)" % [cam_y, s.cam_y])
		else:
			near(moved, 1400, 1, "panned the full 700px a second for two seconds")
			near(s.cam_y, cam_y, 0.001, "and it stays there when you let go")
		# and leaving the editor brings the camera back to the player
		s.Editor.toggle(s, false)
		dev.tick(240)
		var p = s.player
		near(s.cam, clampf(p.x + 11 - s.W / 2 + p.face * 40, 0, s.WORLD_W - s.W), 2.0,
			"%s: out of the editor, the camera finds the player again" % ("faithful" if faithful else "shipped"))


## the editor's overlay is drawn where the world is — the prototype's took
## the camera's height off twice, and at the sandbox (camY -1320) drew all of
## it 1320px below the bottom of the screen
func test_the_editor_draws_on_the_screen() -> void:
	var Canvas2D := load("res://render/canvas2d.gd")
	var View := load("res://render/view.gd")
	var EditorPaint := load("res://render/paint/editor.gd")
	for faithful in [true, false]:
		var dev := world(faithful)
		dev.tick(30)
		var s = dev.sim
		s.Editor.toggle(s, true)
		s.ed_mouse = Vector2(480, 270)
		s.user_map = [{"t": "rock", "x": s.cam + 400, "y": s.cam_y + 200, "w": 60.0, "h": 40.0}]
		dev.tick(1)
		var node := Node2D.new()
		var c = Canvas2D.new(node)
		var v = View.new(c, s)
		v.frame()
		c.trace = []
		c.translate(0, -v.cam_y)                 # inside the world's transform, as frame.gd draws it
		EditorPaint.draw_editor(v)
		var screen := Rect2(0, 0, s.W, s.H)
		var fills: Array = c.trace.filter(func(t): return t[0] == "fill")
		var cell: Rect2 = fills[-1][1]           # the cell under the cursor, drawn last
		var outline: Array = c.trace.filter(func(t): return t[0] == "stroke" and t[1].size == Vector2(60, 40))
		if faithful:
			check(not screen.intersects(cell), "the prototype: the cursor's cell is off the screen (at y %d)" % cell.position.y)
		else:
			check(screen.encloses(cell), "the cursor's cell is on the screen")
			near(cell.position.y, Editor_snap(s, 270.0 + s.cam_y) - s.cam_y, 0.01, "under the cursor")
			check(outline.size() == 0 or screen.encloses(outline[0][1]), "and your piece's outline is too")
		node.free()


static func Editor_snap(s, v: float) -> float:
	return s.Editor.snap(s, v)


## the brush in your hand is lit — the prototype's .sel rule was outranked by
## #edit button, so all eight looked the same
func test_the_brush_in_hand_is_lit() -> void:
	var Screen := load("res://ui/screen.gd")
	for faithful in [true, false]:
		var dev := world(faithful)
		dev.tick(4)
		var s = dev.sim
		s.Editor.toggle(s, true)
		s.ed_brush = "rock"
		var ui = Screen.new()
		ui.attach(s)
		ui.paint(0.0)
		var sel: Dictionary = ui.css.boxes.get("#edBrushes>sel", {})
		var other: Dictionary = ui.css.boxes.get("#edBrushes>button", {})
		check(not sel.is_empty() and not other.is_empty(), "both kinds of brush button are drawn")
		if faithful:
			eq(sel.color, other.color, "the prototype: the brush in hand is the colour of the rest")
		else:
			check(sel.color != other.color, "the brush in hand is lit (%s, the rest %s)" % [sel.color, other.color])
		ui.free()


# ── the record floor ──────────────────────────────────────────────────────

## beat 41 asks you to read the terminals on the record floor — four logs. The
## prototype waited for every terminal in the world, the seventeen marks in
## the rock included (one behind spikes in the flooded pocket): read the four
## and the story never moved again.
func test_the_record_floor_asks_for_its_four() -> void:
	for faithful in [true, false]:
		var dev := Dev.new(null, faithful)
		dev.new_game("REF")
		dev.god()
		dev.skip_to(41)
		dev.warp(8840, -1106)
		dev.tick(30)
		dev.close_dlg()
		var s = dev.sim
		for t in s.terminals:
			if t.id in ["r1", "r2", "r3", "r4"]:
				s.Machinery.read_terminal(s, t)
				for i in 40:
					if not s.dlg_active:
						break
					dev.close_dlg()
					dev.tick(2)
		dev.tick(120)
		var unread: int = s.terminals.filter(func(t): return not t.read).size()
		if faithful:
			check(unread >= 17, "the prototype: %d terminals elsewhere still unread" % unread)
			eq(s.beat, 41, "the prototype: the four records read, and the story waits for ever")
		else:
			check(s.beat > 41, "the four records read, and the story goes on (beat %d)" % s.beat)
