extends "res://tests/lib/case.gd"
## The world's geometry, and what you can and can't get to in it.

const Ref := preload("res://tests/lib/reference.gd")
const Dev := preload("res://dev/dev.gd")
const Reach := preload("res://tests/lib/reach.gd")


## the port's world, put into the state the prototype's was in at beat 41
func world_at_beat_41() -> Dev:
	var r: Dictionary = Ref.json("reach.json")
	var dev := Dev.new(null, true)      # faithful: the prototype's own geometry
	for d in dev.sim.doors:
		for want in r.doors:
			if want.id == d.id:
				d.open = want.open
	for b in dev.sim.breakables:
		for want in r.breakables:
			if want.id == b.id:
				b.broken = want.broken
	dev.sim.gate_closed = r.gateClosed
	dev.sim.works_gate = r.worksGate
	return dev


static func key(s: Dictionary) -> String:
	return "%s,%s,%s,%s,%s,%s" % [s.x, s.y, s.w, s.h, s.oneway, s.works]


## Every rectangle the prototype had in play at beat 41, and no others. If
## this fails, everything the trap search says below is about a different map.
func test_the_same_rectangles_as_the_prototype() -> void:
	var r: Variant = Ref.json("reach.json")
	if not check(r != null, "reference/reach.json reads"):
		return
	var ours: Array = world_at_beat_41().geom().map(key)
	var theirs: Array = r.geom.map(key)
	eq(ours.size(), theirs.size(), "number of solids in play")
	ours.sort()
	theirs.sort()
	var missing := theirs.filter(func(k): return not ours.has(k))
	var extra := ours.filter(func(k): return not theirs.has(k))
	check(missing.is_empty(), "solids the prototype has and the port doesn't: %s" % [missing])
	check(extra.is_empty(), "solids the port has and the prototype doesn't: %s" % [extra])
	eq(world_at_beat_41().geom().map(key), r.geom.map(key), "in the same order (the trap search's report lists them in order)")


## reach.js, on the port's geometry, has to say exactly what it said on the prototype's
func test_no_traps_and_the_puzzle_holds() -> void:
	var g: Variant = Ref.json("golden.json")
	if not check(g != null, "reference/golden.json reads"):
		return
	var dev := world_at_beat_41()
	var got := Reach.new(dev.geom(), dev.door_rects()).run()
	var want: Dictionary = g.reach
	eq(got.surfaces, int(want.surfaces), "surfaces")
	eq(got.reachable, int(want.reachable), "reachable surfaces")
	check(got.traps.is_empty(), "no traps — nowhere you can get into and not out of: %s" % [got.traps])
	check(got.puzzleHolds, "with the shutters shut, the record floor can't be reached without opening them")
	for name in want.areas:
		if not check(got.areas.has(name), "%s is checked" % name):
			continue
		eq(got.areas[name].surfaces, int(want.areas[name].surfaces), "%s: surfaces" % name)
		check(got.areas[name].allReachable, "%s: all reachable" % name)
	var unreachable: Array = want.unreachable.map(func(u): return [float(u[0]), float(u[1]), float(u[2])])
	eq(got.unreachable, unreachable, "the same surfaces are unreachable, in the same order")


## and the search itself can still see a trap when there is one: wall a
## surface in on both sides, high, and it has to be reported
func test_the_trap_search_can_see_a_trap() -> void:
	var dev := world_at_beat_41()
	var geom := dev.geom()
	# a pit off the cave floor west of the start: a 200px drop with walls you can't climb out of
	geom.append({"x": 600.0, "y": 300.0, "w": 40.0, "h": 400.0, "oneway": false, "works": false})
	geom.append({"x": 600.0, "y": 640.0, "w": 120.0, "h": 20.0, "oneway": false, "works": false})
	var got := Reach.new(geom, dev.door_rects()).run()
	check(not got.traps.is_empty(), "a pocket you can drop into and not climb out of is reported as a trap")
