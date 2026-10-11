extends RefCounted
## The game's tables, read once from res://data/*.json.
##
## Those files are copied from reference/ by tools/build-data.js, so every
## number in them came out of the prototype by script, not by hand.
## JSON numbers arrive as floats — fine, because GDScript floats are 64-bit,
## the same as JavaScript's, so the arithmetic matches the prototype's.

static var _cache := {}


static func load_json(name: String) -> Variant:
	if not _cache.has(name):
		var path := "res://data/%s.json" % name
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed == null:
			push_error("could not read %s" % path)
		_cache[name] = parsed
	return _cache[name]


static func world() -> Dictionary:
	return load_json("world")


static func tables() -> Dictionary:
	return load_json("tables")


static func scenery() -> Dictionary:
	return load_json("scenery")


static func constant(name: String) -> float:
	return float(world().constants[name])


## the prototype's sandbox, as reference/extract.js found it: open, click
## SANDBOX, thirty ticks
static func sandbox() -> Dictionary:
	return load_json("sandbox")



## the story: the beats' labels, every say() as extracted, and `content` —
## the terminals, deposits and people the world is furnished with
static func story() -> Dictionary:
	return load_json("story")
