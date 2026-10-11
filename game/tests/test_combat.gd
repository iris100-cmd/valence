extends "res://tests/lib/case.gd"
## Combat, against reference/combat.json.
##
## reference/combat.js played every scenario in reference/combat-scenarios.json
## on the prototype, stepping it at exactly 1/60s with every random roll pinned;
## this plays the same list on the port with the same pin, builds the same
## snapshots the same way, and they have to agree. A pinned roll can't depend
## on the order rolls are drawn in, which is the only reason two programs can
## be held to the same fight.

const Ref := preload("res://tests/lib/reference.gd")
const Dev := preload("res://dev/dev.gd")
const Sim := preload("res://core/sim/sim.gd")

const Scenarios := preload("res://tests/lib/scenarios.gd")


func test_every_scenario_fights_like_the_prototype() -> void:
	var scenarios: Variant = Ref.json("combat-scenarios.json")
	var golden: Variant = Ref.json("combat.json")
	if not check(scenarios != null and golden != null, "reference/combat-scenarios.json and combat.json read"):
		return
	var only := OS.get_environment("SCENARIO")
	for sc in scenarios:
		if only != "" and not sc.name.contains(only):
			continue
		if not check(golden.results.has(sc.name), "%s was measured on the prototype" % sc.name):
			continue
		var got: Array = Scenarios.new().run(sc)
		var d: String = Scenarios.diff(got, golden.results[sc.name], sc.name)
		check(d == "", d)
