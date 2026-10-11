extends "res://tests/lib/case.gd"
## The world's machinery, against reference/machinery.json: spikes and safe
## ground, the High Road's cutters, the redox puzzle, deposits, nodes and
## dying, terminals and talking, the map. reference/machinery.js played each
## scenario on the prototype; this plays the same list on the port, the same
## way (tests/lib/scenarios.gd), and every snapshot has to agree.

const Ref := preload("res://tests/lib/reference.gd")
const Scenarios := preload("res://tests/lib/scenarios.gd")


func test_every_scenario_works_like_the_prototype() -> void:
	var scenarios: Variant = Ref.json("machinery-scenarios.json")
	var golden: Variant = Ref.json("machinery.json")
	if not check(scenarios != null and golden != null, "reference/machinery-scenarios.json and machinery.json read"):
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
