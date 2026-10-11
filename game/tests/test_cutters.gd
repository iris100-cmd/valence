extends "res://tests/lib/case.gd"
## The High Road's cutters and the top gallery — prototype/tests/cutters.js,
## ported. Its waits in milliseconds are ticks here (90ms ≈ 5 ticks).

const Dev := preload("res://dev/dev.gd")

var dev: Dev


func setup_road() -> void:
	dev = Dev.new()
	dev.sandbox()
	dev.set_party(["aqua", "wick", "oxa", "lume"])
	dev.sim.enemies = []
	dev.god()


func walk(action: String, ticks: int) -> void:
	dev.sim.input.set_action(action, true, true)
	dev.tick(ticks)
	dev.sim.input.set_action(action, false, false)


func test_the_cutters_cycle() -> void:
	setup_road()
	var bank: Array = dev.sim.cutters
	var periods := {}
	var phases := {}
	for c in bank:
		periods[c.period] = true
		phases[c.t] = true
	check(periods.size() >= bank.size() * 0.5, "each runs on its own clock: %d distinct periods, %d phases, of %d" % [periods.size(), phases.size(), bank.size()])
	var seen := {"on": 0, "warn": 0, "off": 0}
	var all_on := false
	for i in 70:
		for c in bank:
			seen["on" if c.on else "warn" if c.warn else "off"] += 1
		all_on = all_on or bank.all(func(c): return c.on)
		dev.tick(5)
	check(seen.on > 0 and seen.warn > 0 and seen.off > 0, "all three states happen — on %d, charging %d, dark %d" % [seen.on, seen.warn, seen.off])
	check(not all_on, "and they're never all live at once")


func test_a_beam_bites_for_exactly_a_spike() -> void:
	setup_road()
	dev.mortal()
	dev.tick(12)
	var maxhp: float = dev.sim.player.maxhp
	dev.cutter_all(true)
	dev.cutter_freeze(true)
	dev.tick(7)
	var mid := dev.cutter_mid(0)
	dev.warp(mid.x - 11, mid.y - 13)
	dev.tick(54)
	var bite: float = maxhp - dev.sim.player.hp
	var want := ceilf(maxhp * 0.5)
	check(absf(bite - want) <= 1, "beam 0 at its midpoint %s: took %d, a spike takes %d" % [mid, bite, want])


## a careful walker, with REAL health: back off if a beam lights on top of
## you, hold if one ahead is live or charging, otherwise go — what crossing
## costs somebody paying attention
func test_the_road_is_crossable_with_care() -> void:
	setup_road()
	dev.mortal()
	dev.warp(9440, -896)
	dev.tick(42)
	var start_hp: float = dev.sim.player.hp
	var fell := false
	var t := 0
	while t < 90 * 60:
		var p = dev.sim.player
		if p.y > -820:
			fell = true
			break
		if p.hp <= 0 or p.x < 6020:
			break
		var live: Array = dev.sim.cutters.filter(func(c): return c.on or c.warn).map(func(c): return c.cx)
		var on_me: bool = live.any(func(cx): return absf(cx - (p.x + 11)) < 56)
		var ahead: bool = live.any(func(cx): return cx < p.x + 20 and cx > p.x - 200)
		var step := 7
		if on_me:
			dev.sim.input.set_action("left", false, false)
			dev.sim.input.set_action("right", true, true)
			step = 8
		elif ahead:
			dev.sim.input.set_action("left", false, false)
			dev.sim.input.set_action("right", false, false)
		else:
			dev.sim.input.set_action("right", false, false)
			dev.sim.input.set_action("left", true, true)
		dev.tick(step)
		t += step
	dev.sim.input.release_all()
	var p = dev.sim.player
	check(p.x < 6100 and p.hp > 0 and not fell,
		"careful walk west ends at %d,%d in %.1fs, hp %d -> %d%s" % [p.x, p.y, t / 60.0, start_hp, p.hp, " — FELL OFF" if fell else ""])


func test_the_west_end_has_a_stop() -> void:
	setup_road()
	dev.warp(6100, -896)
	dev.tick(54)
	walk("left", 180)
	dev.tick(24)
	check(dev.me().y < -820, "walked hard at the west end and still on the walkway (y %d)" % dev.me().y)


func test_barging_through_hurts() -> void:
	setup_road()
	dev.mortal()
	dev.warp(9440, -896)
	dev.tick(42)
	var mx: float = dev.sim.player.maxhp
	var low := mx
	dev.sim.input.set_action("left", true, true)
	for i in 30 * 60:
		dev.tick()
		low = minf(low, dev.sim.player.hp)
		if dev.sim.player.hp <= 0 or dev.sim.player.x < 6100:
			break
	dev.sim.input.release_all()
	check(low < mx, "barging west, health fell to %d of %d" % [low, mx])


func test_the_mezzanine_is_gone() -> void:
	setup_road()
	var mezz: Array = dev.geom().filter(func(s): return s.y > -1400 and s.y < -1300 and s.x >= 6200 and s.w > 300)
	eq(mezz.size(), 0, "no surfaces at the old mezzanine height")
	dev.warp(7000, -1386)
	dev.tick(72)
	check(dev.me().y > -1300, "standing where it used to be, you fall (y %d)" % dev.me().y)


## the top gallery has exactly one stair, at the far east end past the last
## shutter: three walks up it, a step at a time
func test_the_top_gallery_stair_is_walkable() -> void:
	setup_road()
	var pts := [[9505, -1176], [9505, -1246], [9505, -1316], [9505, -1386], [9505, -1456], [9505, -1526], [9505, -1596], [9340, -1666]]
	for attempt in 3:
		dev.warp(9500, -1106)
		dev.tick(27)
		var stuck: Variant = null
		for pt in pts:
			var ok := false
			var t := 0
			while t < 600:
				var p = dev.sim.player
				if absf(p.x + 11 - pt[0]) < 70 and p.y <= pt[1] + 18:
					ok = true
					break
				var dx: float = pt[0] - (p.x + 11)
				dev.sim.input.release_all()
				if p.y > pt[1] + 14 and p.grounded:
					dev.sim.input.set_action("jump", true, true)
					dev.tick(4)
					if absf(dx) >= 14:
						dev.sim.input.set_action("right" if dx > 0 else "left", true, true)
					dev.tick(11)
					dev.sim.input.set_action("jump", false, false)
					dev.tick(4)
					t += 19
					continue
				if absf(dx) >= 18:
					dev.sim.input.set_action("right" if dx > 0 else "left", true, true)
				dev.tick(4)
				t += 4
			dev.sim.input.release_all()
			if not ok:
				stuck = pt
				break
		check(stuck == null, "walk #%d up to the top walkway%s — ends at %d,%d" % [attempt + 1,
			"" if stuck == null else " STUCK before %s" % [stuck], dev.me().x, dev.me().y])
	# and west along it to the shutter
	dev.warp(9300, -1666)
	dev.tick(36)
	dev.sim.input.set_action("left", true, true)
	for i in 14 * 60:
		dev.tick()
		if dev.me().x < 6820:
			break
	dev.sim.input.release_all()
	check(dev.me().x < 6900 and dev.me().y < -1600, "walked west along it to %d,%d — reaches the shutter" % [dev.me().x, dev.me().y])


func test_the_three_plates_up_there_read() -> void:
	setup_road()
	for plate in [["m10", 9180], ["m11", 8100], ["m12", 6830]]:
		if dev.sim.dlg_active:
			dev.close_dlg()
		dev.warp(plate[1] - 30, -1666)
		dev.tick(25)
		dev.sim.input.set_action("talk", true, true)
		dev.tick(1)
		dev.sim.input.set_action("talk", false, false)
		dev.tick(24)
		check(dev.sim.dlg_active, "%s reads" % plate[0])
