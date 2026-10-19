extends "res://tests/lib/case.gd"
## The game's own data is the reference, unchanged, for as long as
## milestone 1 is a faithful port. Rebuild with `npm run data`.

const Ref := preload("res://tests/lib/reference.gd")
const Data := preload("res://core/data.gd")


func test_game_data_is_the_reference() -> void:
	for name in ["world", "tables", "scenery", "sandbox", "story", "glyphs"]:
		var ours: Variant = Data.load_json(name)
		var theirs: Variant = Ref.json(name + ".json")
		if not check(ours != null and theirs != null, "%s.json reads on both sides" % name):
			continue
		check(ours == theirs, "game/data/%s.json is identical to reference/%s.json" % [name, name])
