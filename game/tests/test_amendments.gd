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
