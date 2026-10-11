extends "res://tests/lib/case.gd"
## Five classes, five basic attacks — prototype/tests/classes.js, ported. The
## point is that they are not the same verb with different numbers: a mage
## never touches anything, a tank hits behind itself, an assassin triples from
## behind, a support heals, a melee combos. Each by the thing only it can do.

const Dev := preload("res://dev/dev.gd")

var dev: Dev


func ms(n: float) -> int:
	return int(round(n * 60.0 / 1000.0))


func fresh(who: String) -> void:
	dev = Dev.new()
	dev.sandbox()
	dev.become(who)
	dev.clear()
	dev.god()
	dev.warp(4600, 420)
	dev.tick(ms(500))
	dev.face_right()


func swing(then_ms := 700.0) -> void:
	dev.sim.input.set_action("light", true, true)
	dev.tick(1)
	dev.sim.input.set_action("light", false, false)
	dev.tick(ms(then_ms))


## a dummy a fixed distance away, and one swing
func strike(who: String, gap: float, face_away: Variant = null) -> Array:
	fresh(who)
	dev.spawn(4600 + gap, 400, face_away)
	dev.tick(ms(700))
	dev.face_right()
	dev.tick(ms(120))
	var before := dev.enemy_hp()
	swing()
	return [before, dev.enemy_hp()]


func test_the_starting_five_are_one_of_each() -> void:
	var sim := Dev.new().sim
	var five: Array = ["aqua", "wick", "oxa", "lume", "kohl"].map(func(id): return sim.CHARS[id].cls)
	var unique := {}
	for c in five:
		unique[c] = true
	eq(unique.size(), 5, "the slice hands you one of every class: %s" % [five])


func test_a_mage_hits_what_it_is_nowhere_near() -> void:
	var r := strike("oxa", 300)
	check(r[0].size() and (r[1].is_empty() or r[1][0] < r[0][0]), "the mote travelled 300 and connected: %s -> %s" % r)
	var m := strike("aqua", 300)
	check(m[1].size() and m[1][0] == m[0][0], "a melee at the same distance reaches nothing: %s -> %s" % m)


func test_a_tank_swings_both_ways() -> void:
	fresh("kohl")
	dev.spawn(4660, 400)
	dev.spawn(4540, 400)
	dev.tick(ms(700))
	dev.face_right()
	dev.tick(ms(200))
	var b := dev.enemy_hp()
	swing()
	var a := dev.enemy_hp()
	# Kohl's Lattice Break can simply kill a 3hp dummy, and a dead one leaves the list
	check(a.is_empty() or a.size() < b.size() or range(a.size()).all(func(i): return a[i] < b[i]),
		"one in front, one behind, both hurt: %s -> %s" % [b, a])
	fresh("aqua")
	dev.spawn(4660, 400)
	dev.spawn(4540, 400)
	dev.tick(ms(700))
	dev.face_right()
	dev.tick(ms(200))
	var b2 := dev.enemy_hp()
	swing()
	var a2 := dev.enemy_hp()
	eq(range(a2.size()).filter(func(i): return a2[i] < b2[i]).size(), 1, "a melee swing reaches only the one in front: %s -> %s" % [b2, a2])


func test_a_tank_is_armoured_mid_swing() -> void:
	fresh("kohl")
	dev.mortal()
	var take := func() -> float:
		var h0: float = dev.sim.player.hp
		dev.sim.Combat.hurt_player(dev.sim, 40, dev.sim.player.x - 400)
		return h0 - dev.sim.player.hp
	dev.sim.player.iframe = 0.0
	var rest: float = take.call()
	dev.sim.player.iframe = 0.0
	dev.sim.player.guard = 0.3
	var mid: float = take.call()
	check(mid < rest, "the same 40 lands as %d at rest and %d mid-swing" % [rest, mid])


func test_an_assassin_triples_from_behind() -> void:
	var front := strike("wick", 40, false)
	var back := strike("wick", 40, true)
	# a backstab can simply kill it, and a dead dummy leaves the list
	var got := func(r): return (r[0][0] if r[0].size() else 0.0) - (r[1][0] if r[1].size() else 0.0)
	var d_front: float = got.call(front)
	var d_back: float = got.call(back)
	check(d_back >= d_front * 2, "facing you %d, back turned %d" % [d_front, d_back])


func test_a_support_heals_as_it_swings() -> void:
	fresh("lume")
	dev.hurt_all(0.4)
	dev.tick(ms(600))
	dev.spawn(4640, 400)
	dev.tick(ms(600))
	var b := dev.hps()
	for i in 4:
		swing(360)
	var a := dev.hps()
	check(a.keys().any(func(k): return a[k] > b[k]), "somebody came back up: %s -> %s" % [b, a])


## the window opens when a swing ENDS and stays .28s — a press mid-swing is
## ignored (a first version pressed at 150ms into Aqua's 300ms swing)
func test_a_melee_combos() -> void:
	fresh("aqua")
	swing(330)
	var first: int = dev.sim.player.atk_kind
	swing(50)
	var second: int = dev.sim.player.atk_kind
	swing(700)
	swing(50)
	eq([first, second, dev.sim.player.atk_kind], [1, 2, 1],
		"inside the window the next swing is the second beat; after it closes, a first again")
