extends "res://tests/lib/case.gd"
## The story, against the prototype: reference/story.js played every scenario
## in reference/story-scenarios.json on the frozen prototype — a full
## playthrough by its own bot, every beat entered, the lesson holds, the
## townspeople, Kess, pulls, the menus, a file saved and loaded, the end — and
## this plays the same list on the port, the same way (tests/lib/scenarios.gd).
##
## Then what parity can't cover: every line of dialogue held to the
## prototype's text, the sandbox button held to the prototype's sandbox, and
## the lesson holds swept — no character, no move, gets out of one.

const Ref := preload("res://tests/lib/reference.gd")
const Scenarios := preload("res://tests/lib/scenarios.gd")
const Dev := preload("res://dev/dev.gd")
const Data := preload("res://core/data.gd")


func test_every_scenario_tells_it_like_the_prototype() -> void:
	var scenarios: Variant = Ref.json("story-scenarios.json")
	var golden: Variant = Ref.json("story-runs.json")
	if not check(scenarios != null and golden != null, "reference/story-scenarios.json and story-runs.json read"):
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
		if sc.name == "playthrough" and not got.is_empty():
			# the XP walk (prototype/tests/xpwalk.js), which set the area
			# levels: a playthrough pays 880 XP over 64 kills and ends on
			# level 6. (The handoff's 884 was the real-time bench's noise;
			# in lockstep the prototype pays 880, every run.)
			var last: Dictionary = got[-1]
			eq(last.get("story", {}).get("state"), "end", "the playthrough reaches the end")
			eq(last.xp, 880, "the XP walk: 880 XP")
			eq(last.kills, 64, "over 64 kills")
			eq(String(last.lvls.aqua).split(":")[0], "6", "and Aqua ends on level 6")


## Every line in story.gd, in order, is the prototype's — the say() calls
## reference/extract.js pulled out of the source, in source order. A typo in
## the port's script fails here.
func test_every_line_is_the_prototypes() -> void:
	var src := FileAccess.get_file_as_string("res://core/sim/story.gd")
	var re := RegEx.new()
	# a line of dialogue starts a source line, or follows say(s, [ — so the
	# forced pulls' ["wick", "oxa"] isn't one
	re.compile("(?m)(?:^\\s*|say\\(s, \\[)\\[\"(\\w+)\", \"((?:[^\"\\\\]|\\\\.)*)\"\\]")
	var ours: Array = []
	for m in re.search_all(src):
		ours.append([m.get_string(1), m.get_string(2).replace("\\\"", "\"")])
	var theirs: Array = []
	for say in Data.story().says:
		if say.get("raw") == null or say.lines.size() > 0:
			for l in say.lines:
				theirs.append(l)
	eq(ours.size(), theirs.size(), "as many lines as the prototype's say() calls hold")
	var first := ""
	for i in mini(ours.size(), theirs.size()):
		if ours[i][0] != theirs[i][0] or ours[i][1] != theirs[i][1]:
			first = "line %d: ours %s, the prototype's %s" % [i, ours[i], theirs[i]]
			break
	check(first == "", "every line matches, in order" + ("" if first == "" else " — " + first))


## The SANDBOX button (start_sandbox, ported) and the prototype's own sandbox
## state (sandbox.json, read out of it 30 ticks after the click) are the same
## world: what tests start from is what the button gives you.
func test_the_sandbox_button_is_the_prototypes_sandbox() -> void:
	var dev := Dev.new(null, true)
	dev.sim.start_sandbox()
	dev.tick(30)
	var s := dev.sim
	var sb: Dictionary = Data.sandbox()
	eq(s.beat, int(sb.beat), "beat")
	eq(s.nodes.map(func(n): return [n.x, n.y, n.lit]), sb.nodes.map(func(n): return [n.x, n.y, n.lit]), "nodes")
	eq(s.deposits.map(func(d): return [d.x, d.y, d.hp]), sb.deposits.map(func(d): return [d.x, d.y, d.hp]), "deposits")
	eq(s.terminals.map(func(t): return [t.id, t.x, t.y, t.read]), sb.terminals.map(func(t): return [t.id, t.x, t.y, t.read]), "terminals")
	eq(s.doors.map(func(d): return d.open), sb.doors.map(func(d): return d.open), "the shutters")
	eq(s.enemies.map(func(e): return [e.kind, e.home.x, e.home.y]), sb.enemies.map(func(e): return [e.kind, e.home.x, e.home.y]),
		"the Underside's six")
	eq([s.has_map, s.works_open, s.works_gate, s.gate_closed, s.electrons, s.hplus],
		[sb.hasMap, sb.worksOpen, sb.worksGate, sb.gateClosed, int(sb.electrons), int(sb.hplus)], "flags and purses")
	eq([s.checkpoint.x, s.checkpoint.y], [float(sb.checkpoint.x), float(sb.checkpoint.y)], "the checkpoint")
	eq(s.explored.size(), sb.explored["$set"].size(), "what's been surveyed")
	eq(s.read_logs.keys(), sb.readLogs["$set"], "what's been read")


## "Trying to run out of every lesson fails." Every beat that holds you, every
## character, as water too: run at each edge, jumping and swinging the heavy
## as you go, for six seconds a side. The hold has to win every frame.
## (Beat 31 sets one too — over the summit, 3,000px from the Ionworks door
## you're standing at, and lifted the moment that conversation ends. It never
## holds anything, so it isn't swept.)
func test_no_lesson_can_be_walked_out_of() -> void:
	var holds := [8, 9, 13, 14, 17, 18, 22, 23, 25, 27]
	var ids: Array = Data.tables().CHARS.keys()
	for n in holds:
		var escaped := []
		var seen_hold := false
		for who in ids + ["water"]:
			if OS.get_environment("HOLD_TRACE") != "":
				print("hold %d %s %d" % [n, who, Time.get_ticks_msec()])
			var dev := Dev.new()
			var s := dev.sim
			dev.new_game("HOLD")
			dev.tick(2)
			s.roster = ids.duplicate()
			for id in ids:
				s.hp_pool[id] = s.max_hp_of(id)
			s.party = ["aqua", "wick", "oxa"] if who == "water" else ["aqua", who]
			s.active = 1 if who != "water" and who != "aqua" else 0
			s.sync_active()
			s.flare_unlocked = true
			dev.skip_to(n)
			_hold_up(dev, n)
			if s.hold == null:
				continue
			# the lesson stays the lesson: the story stops here, so closing a
			# conversation can't finish the beat and lift the hold mid-sweep
			s.story_on = false
			seen_hold = true
			var h: Dictionary = s.hold.duplicate()
			var mid: float = (h.x0 + h.x1) / 2
			dev.warp(mid, _ground_y(dev, n) - 60)
			dev.tick(40)
			if who == "water":
				s.electrons = 99
				s.Gacha.bond(s, s.CMAP.water)
			for dir in ["right", "left"]:
				for t in 360:
					dev.god()
					if s.dlg_active:
						dev.close_dlg()
					s.input.set_action(dir, true, t == 0)
					if t % 18 == 0:
						s.input.set_action("jump", true, true)
					elif t % 18 == 9:
						s.input.set_action("jump", false, false)
					if t % 40 == 20:
						s.input.set_action("heavy", true, true)
					dev.tick()
					s.input.set_action("heavy", false, false)
					var p = s.player
					if s.hold == null or p.y > s.FLOOR_Y + 80:
						continue
					var out_east: bool = p.x > s.hold.x1 - p.w + 0.01
					var out_west: bool = s.hold.armed and p.x < s.hold.x0 - 0.01
					if out_east or out_west:
						escaped.append("%s going %s at %.0f,%.0f" % [who, dir, p.x, p.y])
						break
				s.input.release_all()
		check(seen_hold, "beat %d holds you" % n)
		check(escaped.is_empty(), "beat %d: nobody gets out — %s" % [n, escaped.slice(0, 3)])


## some holds go up in the beat's check rather than its enter: walk the beat
## on far enough that they do
static func _hold_up(dev: Dev, n: int) -> void:
	var s := dev.sim
	match n:
		17:
			# the two ions and G: it lifts once there are five of you, so be three
			s.roster = s.roster.filter(func(id): return id in ["aqua", "wick", "oxa"] or s.party.has(id)).slice(0, 4)
			dev.tick(80)
		25:
			dev.warp(7700, 150)
			dev.tick(10)
	for i in 30:
		if not s.dlg_active:
			break
		dev.close_dlg()
		dev.tick(1)


static func _ground_y(dev: Dev, n: int) -> float:
	match n:
		25, 27:
			return dev.sim.TOWN_Y
	return dev.sim.FLOOR_Y
