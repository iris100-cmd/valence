extends "res://tests/lib/case.gd"
## The map editor, against the prototype: reference/editor.js drew with every
## brush, rubbed out and put back a spike and the floor, panned, changed the
## grid, and copied and cleared the map on the frozen prototype; this plays
## the same list on the port (tests/lib/scenarios.gd), in faithful mode.
##
## Then what parity can't cover: the map you drew comes back the next time the
## game starts, and the editor's three deliberate differences are in
## test_amendments.gd.

const Ref := preload("res://tests/lib/reference.gd")
const Scenarios := preload("res://tests/lib/scenarios.gd")
const Sim := preload("res://core/sim/sim.gd")
const Editor := preload("res://core/sim/editor.gd")
const Saves := preload("res://core/sim/saves.gd")


func test_every_scenario_edits_like_the_prototype() -> void:
	var scenarios: Variant = Ref.json("editor-scenarios.json")
	var golden: Variant = Ref.json("editor-runs.json")
	if not check(scenarios != null and golden != null, "reference/editor-scenarios.json and editor-runs.json read"):
		return
	var only := OS.get_environment("SCENARIO")
	for sc in scenarios:
		if only != "" and not sc.name.contains(only):
			continue
		var got: Array = Scenarios.new().run(sc)
		var d: String = Scenarios.diff(got, golden.results[sc.name], sc.name)
		check(d == "", d if d != "" else "%s: %d snapshots match" % [sc.name, got.size()])


## what you draw is kept apart from the save files, and is there the next
## time the game starts — before anything else, as the prototype's
## loadUserMap ran when the page loaded
func test_the_map_you_drew_comes_back() -> void:
	var store := Saves.MemoryStore.new()
	var a := Sim.new()
	a.store = store
	a.setup_sandbox()
	var files := store.read_all()
	var solids := a.all_solids().size()
	var spikes := a.hazards.size()
	a.user_map = [{"t": "rock", "x": 6000.0, "y": -1300.0, "w": 60.0, "h": 40.0},
		{"t": "spike", "x": 6460.0, "y": -1120.0, "w": 100.0, "h": 40.0},
		{"t": "erase", "x": 6140.0, "y": -1080.0, "w": 3640.0, "h": 80.0}]
	Editor.apply_user_map(a)
	Editor.save_user_map(a)
	eq(store.read_all(), files, "the save files are as they were")
	var b := Sim.new()
	b.store = store
	Editor.load_user_map(b)
	b.setup_sandbox()
	Editor.apply_user_map(b)          # (the sandbox setup lays its own world down; the layer goes back over it)
	eq(b.user_map.size(), 3, "the three pieces came back")
	eq(b.all_solids().size(), solids + 1 - 1, "one solid added and the works floor gone")
	eq(b.hazards.size(), spikes + 1, "the spike is a spike")
	check(b.erased({"x": 6140.0, "y": -1080.0, "w": 3640.0, "h": 80.0}), "the floor is still rubbed out")
	# and the file a FileStore writes is the list itself
	var path := "user://test-usermap.json"
	var fs := Saves.FileStore.new("user://test-saves.json", path)
	fs.write_map(a.user_map)
	eq(fs.read_map(), JSON.parse_string(JSON.stringify(a.user_map)), "a FileStore keeps the map as it was")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
