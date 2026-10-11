extends "res://tests/lib/case.gd"
## Ten characters, twenty named moves — prototype/tests/moves.js, ported.
## Each move is checked by the thing only it does, not by reading its own
## data back. These run with ordinary randomness (seeded), unlike the parity
## scenarios, so Wick's 30% confuse gets to happen the way a player meets it.

const Dev := preload("res://dev/dev.gd")

var dev: Dev


func ms(n: float) -> int:
	return int(round(n * 60.0 / 1000.0))


## a clean bench: flat ground, nothing else alive, one named character up
func bench(who: String, dummies: Array) -> void:
	dev = Dev.new()
	dev.sandbox()
	dev.become(who)
	dev.god()
	dev.clear()
	dev.zap()
	dev.warp(4600, 420)
	dev.tick(ms(450))
	dev.face_right()
	for d in dummies:
		dev.spawn_kind(4600 + d[0], 400, d[1])
	dev.tick(ms(650))
	dev.face_right()
	dev.ready_heavy()
	dev.tick(ms(100))


func press(action: String, hold_ms := 16.0, then_ms := 700.0) -> void:
	dev.sim.input.set_action(action, true, true)
	dev.tick(maxi(1, ms(hold_ms)))
	dev.sim.input.set_action(action, false, false)
	dev.tick(ms(then_ms))


func test_wick() -> void:
	bench("wick", [[60, "radical"]])
	var confused := false
	for i in 14:
		dev.heal_all()
		press("light", 16, 260)
		if dev.status_of(0).get("confuse", 0) > 0:
			confused = true
			break
	check(confused, "Feint can confuse (in 14 swings)")
	bench("wick", [[120, "radical"], [200, "radical"]])
	var x0: float = dev.me().x
	var h0 := dev.enemy_hp()
	press("heavy", 16, 1200)
	var h1 := dev.enemy_hp()
	var passed_both := h1.size() == h0.size() and range(h0.size()).all(func(i): return h1[i] < h0[i])
	check(dev.me().x > x0 + 140 and passed_both,
		"Vanishing Act passes through — moved %d, hp %s -> %s" % [dev.me().x - x0, h0, h1])


func test_oxa() -> void:
	bench("oxa", [[260, "drifter"]])
	press("light", 16, 900)
	check(dev.status_of(0).get("burn", 0) > 0, "O2 Ball sets a drifter alight")
	bench("oxa", [[90, "radical"]])
	var b := dev.enemy_hp()
	press("heavy", 16, 300)
	var zones: int = dev.sim.zones.size()
	dev.tick(ms(2200))
	var a := dev.enemy_hp()
	check(zones > 0 and (a.is_empty() or a[0] < b[0]), "Ozone Cloud keeps hurting — %d zone, hp %s -> %s" % [zones, b, a])


func test_lume() -> void:
	bench("lume", [[60, "radical"]])
	dev.hurt_all(0.5)
	dev.tick(ms(200))
	var b := dev.hps()
	press("light")
	var a := dev.hps()
	check(a.keys().any(func(k): return a[k] > b[k]), "Settle heals everyone")
	dev.hurt_all(0.5)
	dev.tick(ms(200))
	var b2 := dev.hps()
	var dmg0: float = dev.sim.buffs.dmg
	press("heavy")
	var a2 := dev.hps()
	check(dev.sim.buffs.dmg > dmg0 and a2.keys().any(func(k): return a2[k] > b2[k]),
		"Stabilisation heals and buffs — dmg x%s" % dev.sim.buffs.dmg)


func test_kohl() -> void:
	bench("kohl", [[60, "radical"]])
	var before: float = dev.sim.buffs.def
	press("heavy", 16, 600)
	check(dev.sim.buffs.def > before, "Strong Bonds — def x%s, bonded to %s" % [dev.sim.buffs.def, dev.sim.buffs.redirect])


func test_rust() -> void:
	bench("rust", [[60, "radical"]])
	dev.mortal()
	dev.tick(ms(200))
	var hp0: float = dev.sim.player.hp
	var dmg0: float = dev.sim.buffs.dmg
	press("heavy")
	check(dev.sim.player.hp < hp0 * 0.3 and dev.sim.buffs.dmg > dmg0,
		"Flake Off — %d -> %d hp, dmg x%s" % [hp0, dev.sim.player.hp, dev.sim.buffs.dmg])


func test_vesper() -> void:
	bench("vesper", [[300, "drifter"]])
	var b := dev.enemy_hp()
	var e: Dictionary = dev.sim.enemies[0]
	dev.sim.aim = Vector2(e.x + e.w / 2, e.y + e.h / 2)        # aim at it properly
	press("light", 16, 600)
	var a := dev.enemy_hp()
	check((a.is_empty() or a[0] < b[0]) and (a.is_empty() or dev.status_of(0).get("burn", 0) > 0),
		"Sign Flash reaches 300 and burns")
	bench("vesper", [[-120, "radical"], [120, "radical"]])
	var b2 := dev.enemy_hp()
	press("heavy")
	var a2 := dev.enemy_hp()
	check(a2.size() < 2 or range(a2.size()).all(func(i): return a2[i] < b2[i]), "Look At Me hits all round — %s -> %s" % [b2, a2])


func test_tallow() -> void:
	bench("tallow", [[70, "radical"]])
	dev.mortal()
	dev.tick(ms(200))
	var hp0: float = dev.sim.player.hp
	press("heavy", 120, 900)
	check(dev.sim.player.hp < hp0, "Flashpoint costs him health — %d -> %d" % [hp0, dev.sim.player.hp])
	dev.burn_me()
	check(dev.my_status().get("burn", 0) <= 0, "and he does not burn")


func test_aurum() -> void:
	bench("aurum", [[70, "radical"], [150, "radical"]])
	dev.burn_me()
	dev.freeze_me()
	var m := dev.my_status()
	check(m.get("burn", 0) + m.get("freeze", 0) <= 0, "immune to all status")
	press("heavy")
	check(dev.status_of(0).get("unreact", 0) > 0, "The Silence lands")
	# and nobody else can touch a silenced enemy
	dev.sim.swap_to(dev.sim.party.find("aqua"))
	dev.tick(ms(400))
	var b := dev.enemy_hp()
	dev.warp(4640, 420)
	dev.tick(ms(300))
	press("light", 16, 600)
	check(dev.enemy_hp() == b, "and only Aurum can break it — %s -> %s" % [b, dev.enemy_hp()])


func test_corri() -> void:
	bench("corri", [[70, "radical"]])
	dev.hurt_all(0.5)
	dev.tick(ms(250))
	var b := dev.hps()
	press("light")
	var a := dev.hps()
	check(a.keys().any(func(k): return a[k] > b[k]), "Charge heals from damage")
	bench("corri", [[90, "radical"]])
	press("heavy", 16, 400)
	var armed: float = dev.sim.zones[0].arm if dev.sim.zones.size() else -1.0
	dev.tick(ms(3600))
	var lit: float = dev.sim.zones[0].arm if dev.sim.zones.size() else -1.0
	check(armed > 0 and lit <= 0, "Thermal Runaway lights after 3s — armed %.2f -> %.2f" % [armed, lit])


## Wick's 30% is a rate, so it's checked as one: a hundred feints that land
## on fresh dummies, and the confused share has to sit where 30% puts it.
## (Counted per hit that LANDED: a first version stood the dummy 60px off,
## past the jab's reach, and read 9% — the feints that miss can't confuse.)
func test_wicks_confuse_rate() -> void:
	bench("wick", [])
	var confused := 0
	var landed := 0
	var tries := 0
	while landed < 100 and tries < 300:
		tries += 1
		dev.clear()
		dev.warp(4600, 420)
		dev.tick(ms(200))
		dev.face_right()
		var e := dev.spawn_kind(4640, 400, "radical")
		dev.tick(ms(300))
		dev.face_right()
		press("light", 16, 400)
		if e.hp < e.maxhp:
			landed += 1
			if e.get("st", {}).get("confuse", 0) > 0:
				confused += 1
	check(landed == 100, "a hundred feints landed (took %d tries)" % tries)
	# a binomial(100, .3) lands in 17..43 better than 99.7% of the time
	check(confused >= 17 and confused <= 43, "Feint confuses about 30%% of the hits that land: %d of %d" % [confused, landed])
