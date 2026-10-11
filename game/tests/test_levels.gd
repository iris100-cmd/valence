extends "res://tests/lib/case.gd"
## Every enemy's level is fixed by where it stands — prototype/tests/levels.js,
## ported. The table has to give what the prototype gave, a spot has to give
## the same enemy whatever level the party is, and a respawn has to come back
## out of the same ground.

const Ref := preload("res://tests/lib/reference.gd")
const Dev := preload("res://dev/dev.gd")
const Sim := preload("res://core/sim/sim.gd")


func test_what_each_place_is_worth() -> void:
	var want: Dictionary = Ref.json("tables.json").levels.foeStats
	var sim := Sim.new()
	for i in sim.AREAS.size():
		var a: Dictionary = sim.AREAS[i]
		var w: Dictionary = want.areas[i]
		eq([Sim.at_hp(4, a.lvl), Sim.at_hp(3, a.lvl), Sim.at_dmg(14, a.lvl)], [int(w.radical), int(w.drifter), int(w.touch)],
			"%s (Lv %d): radical hp, drifter hp, a touch" % [a.name, a.lvl])
	var ox: Dictionary = Dev.Foes.make_boss(sim, 0, 0)
	var br: Dictionary = Dev.Foes.make_brine(sim, 0, 0)
	eq([float(ox.maxhp), float(ox.lvl), float(br.maxhp), float(br.lvl)], [float(want.ox), float(want.oxLvl), float(want.brine), float(want.brineLvl)],
		"the two bosses — hp and level")


func test_every_spawn_point_is_born_at_the_prototypes_level() -> void:
	var sim := Sim.new()
	for p in Ref.json("levels.json").spawns:
		var a: Variant = sim.area_at(p.x, p.y)
		var name: String = a.name if a else "?"
		eq([name, sim.level_at(p.x, p.y)], [p.area, int(p.lvl)], "(%d,%d)" % [p.x, p.y])


func test_a_spot_does_not_follow_the_party() -> void:
	var seen: Array = []
	for L in [1, 20]:
		var dev := Dev.new()
		dev.sandbox()
		dev.set_lvl(L)
		dev.clear()
		dev.spawn_at(4400, 280)
		var e: Dictionary = dev.sim.enemies[dev.sim.enemies.size() - 1]
		seen.append("%d hp at Lv%d" % [e.hp, e.lvl])
	eq(seen[0], seen[1], "the same spot with the party at Lv1 and Lv20")


func test_a_respawn_comes_back_out_of_the_same_ground() -> void:
	var dev := Dev.new()
	dev.sandbox()
	dev.spawn_at(2800, 280)
	var born: Dictionary = dev.sim.enemies[dev.sim.enemies.size() - 1]
	var lvl: int = born.lvl
	var hp: float = born.hp
	dev.clear()
	var q: Array = dev.sim.respawn_queue
	if not check(q.size() > 0, "the kill was queued to come back"):
		return
	var home: Dictionary = q[q.size() - 1]
	dev.spawn_at(home.x, home.y)
	var again: Dictionary = dev.sim.enemies[dev.sim.enemies.size() - 1]
	eq([again.lvl, again.hp], [lvl, hp], "killed a Lv%d (%d hp) at (%d,%d); it reforms the same" % [lvl, hp, home.x, home.y])
