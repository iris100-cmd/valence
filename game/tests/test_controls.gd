extends "res://tests/lib/case.gd"
## The real game, the real input map: key events go in the front door, the
## same way a keyboard sends them, and the player has to respond. This is
## what tells us the named actions are wired to the simulation — the movement
## tests drive the simulation directly and would pass with the keys unplugged.

const Main := preload("res://main.tscn")


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(code: Key) -> void:
	key(code, true)
	await frames(2)
	key(code, false)
	await frames(2)


func test_keys_reach_the_game() -> void:
	var main := Main.instantiate()
	tree.root.add_child(main)
	await frames(2)
	var sim = main.sim
	var p = sim.player
	await frames(30)                           # land on the works floor
	check(p.grounded, "standing at the start")

	var x0: float = p.x
	key(KEY_D, true)
	await frames(30)
	key(KEY_D, false)
	check(p.x > x0 + 100, "D walks right (moved %.0f)" % (p.x - x0))
	await frames(20)        # stop first: reversing at full speed takes ~14 frames of braking

	x0 = p.x
	key(KEY_LEFT, true)
	await frames(30)
	key(KEY_LEFT, false)
	check(p.x < x0 - 100, "the left arrow walks left (moved %.0f)" % (p.x - x0))

	await frames(20)
	var y0: float = p.y
	key(KEY_SPACE, true)
	await frames(10)
	check(p.y < y0 - 40, "space jumps (rose %.0f)" % (y0 - p.y))
	key(KEY_SPACE, false)
	await frames(60)

	var who: String = sim.party[sim.active]
	await tap(KEY_2)
	check(sim.party[sim.active] != who, "2 swaps to the second of the party")
	await frames(40)                           # a swap has a cooldown
	await tap(KEY_TAB)
	check(sim.active == 2, "tab goes to the next")

	var lineup: Array = sim.party.duplicate()
	await tap(KEY_BRACKETRIGHT)
	check(sim.party != lineup, "] fields the next four (dev)")

	await tap(KEY_B)
	check(sim.bond_open, "B opens the bond menu")
	await tap(KEY_ENTER)
	await frames(20)
	eq(p.form, "water", "and Enter bonds — the first thing it offers is water")
	sim.unbond()

	var before := Vector2(p.x, p.y)
	await tap(KEY_T)
	await frames(60)
	check(Vector2(p.x, p.y).distance_to(before) > 200, "T goes somewhere else (dev)")
	check(p.grounded, "and lands on its feet")

	main.queue_free()
	await frames(2)


## stage 5 drives the phones with a controller, so everything you do in play
## has to be on one — swept over the actions the game reads, not listed by hand.
## (The numbered swaps are keyboard shortcuts for "next", which is on the pad;
## the map editor and mute are desk things.)
func test_everything_you_do_is_on_a_controller() -> void:
	const Controls := preload("res://core/controls.gd")
	Controls.install()
	var desk := ["editor", "mute"]
	var needed: Array = Controls.SIM_ACTIONS.filter(func(a): return (not a.begins_with("swap_") or a == "swap_next") and not desk.has(a)) + ["light", "heavy"]
	var missing: Array = needed.filter(func(a): return not InputMap.action_get_events(a).any(
		func(ev): return ev is InputEventJoypadButton or ev is InputEventJoypadMotion))
	eq(missing, [], "actions with no controller button (of %d)" % needed.size())
