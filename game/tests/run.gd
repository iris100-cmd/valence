extends SceneTree
## The headless test runner.
##
##   godot --headless --path game --fixed-fps 60 -s res://tests/run.gd
##
## (or `npm test` from the repo root, which also fails the run on any script
## error in the log). --fixed-fps 60 makes every frame exactly 1/60s and runs
## them as fast as the machine allows, so a test that plays a minute of game
## takes a second or two and gives the same answer every time.
##
## Runs every method named test_* in every res://tests/test_*.gd. ONLY=<text>
## in the environment runs just the tests whose "file::name" contains it.

const Case := preload("res://tests/lib/case.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	var only := OS.get_environment("ONLY")
	var passed := 0
	var failed := 0
	for path in _test_files("res://tests"):
		var script: Script = load(path)
		# a file with a parse error still loads, as a script with no methods —
		# so a test file that offers no tests is a failure, not a quiet skip
		var names := []
		if script != null and script.can_instantiate():
			for m in script.get_script_method_list():
				if m.name.begins_with("test_"):
					names.append(m.name)
		if names.is_empty():
			if only == "" or path.get_file().contains(only):
				print("FAIL %s — no tests in it (parse error?)" % path.get_file())
				failed += 1
			continue
		for m in script.get_script_method_list():
			var name: String = m.name
			var label := "%s::%s" % [path.get_file().get_basename(), name]
			if not name.begins_with("test_") or (only != "" and not label.contains(only)):
				continue
			var c: Case = script.new()
			c.tree = self
			await c.call(name)
			if c.checks == 0:
				print("FAIL %s — made no checks (did it hit a script error?)" % label)
				failed += 1
			elif c.failures.is_empty():
				print("PASS %s  (%d)" % [label, c.checks])
				passed += 1
			else:
				print("FAIL %s" % label)
				for f in c.failures:
					print("       %s" % f)
				failed += 1
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)


func _test_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir.path_join(f))
	out.sort()
	return out
