extends "res://tests/lib/case.gd"
## The dev teleport (T) can put you in every named place, and every spot it
## picks is real ground: you land on it, inside the place it's named for.

const Dev := preload("res://dev/dev.gd")


func test_every_place_has_somewhere_to_stand() -> void:
	var dev := Dev.new()
	dev.sandbox()
	for m in dev.landmarks():
		if not check(not is_nan(m.x), "%s (%d..) has a spot" % [m.name, m.x0]):
			continue
		dev.warp(m.x, m.y)
		dev.tick(90)
		var me := dev.me()
		check(me.g, "%s: standing after landing at %s,%s" % [m.name, m.x, m.y])
		var here: Variant = dev.sim.area_at(me.x + 11, me.y + 13)
		check(here != null and here.key == m.key and here.lvl == m.lvl,
			"%s: landed inside it (got %s)" % [m.name, here.name if here else "nowhere"])
