extends "res://tests/lib/case.gd"
## The reference data the port is measured against: that it's there, that it
## came from the frozen prototype as it is now, and that it says what the
## working notes say it says.

const Ref := preload("res://tests/lib/reference.gd")


## If prototype/valence.html is ever edited, the reference is stale and every
## parity test after this one is comparing against the wrong game.
func test_reference_is_from_the_frozen_file() -> void:
	var m: Variant = Ref.json("manifest.json")
	if not check(m != null, "reference/manifest.json reads"):
		return
	eq(FileAccess.get_sha256(Ref.prototype_path()), m.source.sha256,
		"prototype/valence.html hash matches the one the reference was extracted from")


func test_reference_counts_add_up() -> void:
	var m: Variant = Ref.json("manifest.json")
	var w: Variant = Ref.json("world.json")
	var t: Variant = Ref.json("tables.json")
	var s: Variant = Ref.json("story.json")
	if not check(m != null and w != null and t != null and s != null, "all four reference files read"):
		return
	eq(w.solids.size(), int(m.counts.solids), "solids")
	eq(w.AREAS.size(), int(m.counts.areas), "areas")
	eq(w.cutters.size(), int(m.counts.cutters), "cutters")
	eq(t.CHARS.size(), int(m.counts.characters), "characters")
	eq(t.COMPOUNDS.size(), int(m.counts.compounds), "compounds")
	eq(s.beats.size(), int(m.counts.beats), "story beats")
	eq(s.beats.size(), 44, "the 44 beats the plan counts")
	check(m.missing.is_empty(), "nothing the extractor asked for was missing: %s" % [m.missing])


## The physics constants and invariants from CLAUDE.md, as the reference holds them.
func test_reference_agrees_with_the_working_notes() -> void:
	var w: Variant = Ref.json("world.json")
	var g: Variant = Ref.json("golden.json")
	if not check(w != null and g != null, "world.json and golden.json read"):
		return
	eq(w.constants.GRAV, 2100.0, "gravity")
	eq(w.constants.JUMP, -672.0, "Aqua's jump impulse")
	eq(w.constants.SPD, 288.0, "Aqua's run speed")
	near(g.movement.aqua.fullJump, 102.0, 0.5, "Aqua's jump is 102px")
	near(g.movement.kohl.fullJump, 80.0, 0.5, "Kohl's jump is 80px")
	check(g.movement.wick.doubleJump > 130.0, "Wick's double jump clears the 130px cast-gate")
	check(g.movement.aqua.fullJump < 130.0, "Aqua's jump does not")
	for id in g.movement:
		if id != "wick":
			check(g.movement[id].fullJump < 130.0, "%s can't clear the cast-gate alone" % id)
