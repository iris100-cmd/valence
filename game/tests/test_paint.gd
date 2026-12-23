extends "res://tests/lib/case.gd"
## Every drawing function runs, everywhere in the world, without a script
## error. It can't say the picture is right — tools/shots.js compares the
## port's frames against the prototype's for that — but it catches a
## function that falls over at one camera position and not another.

const Sim := preload("res://core/sim/sim.gd")
const Canvas2D := preload("res://render/canvas2d.gd")
const View := preload("res://render/view.gd")
const Frame := preload("res://render/frame.gd")

## a spread of places: the cave start, the vent, the boss cave, the road, the
## cliff and the seam, Firstlight, the Spine, the works floor, the top
## gallery, the high road, the Underside, and both ends of the world
const SPOTS := [
	[0, 0], [180, 0], [3300, -300], [5200, 0], [6000, 0], [7000, 0], [7600, 0], [8100, 0], [9100, -600],
	[6300, -1320], [7700, -1320], [9300, -1900], [6400, -1120], [4400, 700], [5900, 600], [12840, 0],
]


func paint_frame(sim: Sim, node: Node2D) -> void:
	var c := Canvas2D.new(node)
	var v := View.new(c, sim)
	v.frame()
	Frame.paint(v, Vector2.ZERO)


func test_every_drawing_function_runs_everywhere() -> void:
	var sim := Sim.new()
	sim.setup_sandbox()
	var node := Node2D.new()
	for spot in SPOTS:
		sim.cam = spot[0]
		sim.cam_y = spot[1]
		sim.player.x = spot[0] + 470.0
		sim.player.y = spot[1] + 300.0
		for t in [0.0, 1.37, 8.5]:
			sim.time = t
			paint_frame(sim, node)
		check(true, "painted at cam %s" % [spot])
	# and as water, mid-climb, with particles in the air
	sim.bond_free("water")
	sim.player.climbing = 1
	sim.burst(sim.player.x, sim.player.y, 30, "#8ff3ff", 300, 4)
	sim.ring(sim.player.x, sim.player.y, "#4fd6e0", 6, 60, 0.4)
	paint_frame(sim, node)
	check(true, "painted water mid-climb with particles")
	node.free()


## and in the middle of a fight, with real state rather than made-up shapes:
## each character's light and heavy against a crowd and a boss, drawn every
## few ticks — bolts, beams, zones, waves, warnings, statuses, drops and all
func test_fights_draw() -> void:
	var Dev := load("res://dev/dev.gd")
	var node := Node2D.new()
	for boss in ["ox", "brine"]:
		var dev = Dev.new()
		dev.sandbox()
		dev.sim.Foes.stock_underside(dev.sim)
		dev.warp(7940 if boss == "brine" else 4940, -1140 if boss == "brine" else 398)
		dev.tick(20)
		dev.summon_boss(boss)
		for id in dev.sim.CHARS:
			dev.become(id)
			dev.god()
			dev.spawn_kind(dev.sim.player.x + 60, dev.sim.player.y - 20, "radical")
			dev.spawn_kind(dev.sim.player.x - 80, dev.sim.player.y - 60, "drifter")
			for a in ["light", "heavy", "light"]:
				dev.ready_heavy()
				dev.sim.aim = Vector2(dev.sim.boss.x, dev.sim.boss.y)
				dev.sim.input.set_action(a, true, true)
				dev.tick(1)
				dev.sim.input.set_action(a, false, false)
				for i in 6:
					dev.tick(5)
					paint_frame(dev.sim, node)
		check(true, "drew every character fighting %s" % boss)
	node.free()


## The ground is drawn once and kept (View.kept): at every place the solids
## layer draws only a few things live - the caps swaying, a gate pulsing, a
## ledge that crumbles: 4 to 38 shapes - where it drew 40 to 614 fresh every
## frame. And keeping it draws nothing into the frame the first time either.
func test_the_ground_is_drawn_once_and_kept() -> void:
	var sim := Sim.new()
	sim.setup_sandbox()
	var node := Node2D.new()
	var c := Canvas2D.new(node)
	var v := View.new(c, sim)
	var total := [0, 0]
	for spot in SPOTS:
		sim.cam = spot[0]
		sim.cam_y = spot[1]
		var counts := []
		for keeping in [false, true, true]:
			Canvas2D.keeping = keeping
			v.frame()
			var n := [0]
			Frame.paint(v, Vector2.ZERO, func(name: String, fn: Callable):
				var before := c.drawn
				fn.call(v)
				if name == "solids":
					n[0] = c.drawn - before)
			counts.append(n[0])
		Canvas2D.keeping = true
		check(counts[2] < counts[0] and counts[1] == counts[2],
			"at %s: %d shapes of ground drawn fresh, %d kept (%d the first time)" % [spot, counts[0], counts[2], counts[1]])
		total[0] += counts[0]
		total[1] += counts[2]
	check(total[1] * 10 < total[0], "across the world, %d shapes fresh, %d kept" % total)
	node.free()


## Nothing kept moves: every kept part of the ground, drawn at two moments of
## the clock, covers the same shapes in the same places. A part that moved -
## a cap swaying, a gate pulsing, a ledge crumbling - would be frozen where
## it was first drawn.
func test_nothing_kept_moves() -> void:
	var sim := Sim.new()
	sim.setup_sandbox()
	var node := Node2D.new()
	var c := Canvas2D.new(node)
	var v := View.new(c, sim)
	v.kept_log = []
	for spot in SPOTS:
		sim.cam = spot[0]
		sim.cam_y = spot[1]
		v.frame()
		Frame.paint(v, Vector2.ZERO)
	var keys := {}
	var moved: Array = []
	for k in v.kept_log:
		if keys.has(k[0]):
			continue
		keys[k[0]] = true
		var traces := []
		for t in [1.0, 2.37]:
			v.time = t
			sim.time = t
			c.trace = []
			v._whole_world(k[1])
			traces.append(c.trace)
		c.trace = null
		if str(traces[0]) != str(traces[1]):
			moved.append(k[0])
	check(keys.size() > 50, "%d kept parts of the ground drawn across the world" % keys.size())
	eq(moved, [], "and none of them moves with the clock")
	v.kept_log = null           # (it holds drawing that holds the view: let them go)
	node.free()


## The painted look (render/look.gd) draws everywhere, as every one of the
## cast, standing, running, in the air and mid-swing - and switching back
## leaves the prototype's look exactly as it was: no recolouring left on the
## canvas, and none of its kept ground shared with the painted look's.
func test_the_painted_look_draws_everywhere() -> void:
	var sim := Sim.new()
	sim.setup_sandbox()
	var node := Node2D.new()
	var c := Canvas2D.new(node)
	var v := View.new(c, sim)
	v.look = "painted"
	var p = sim.player
	var drawn := 0
	for spot in SPOTS:
		sim.cam = spot[0]
		sim.cam_y = spot[1]
		p.x = spot[0] + 470.0
		p.y = spot[1] + 300.0
		for id in sim.roster:
			sim.set_party([id])
			sim.active = 0
			sim.sync_active()
			for pose in [[0.0, 0.0, true, 0.0], [288.0, 0.0, true, 0.0], [100.0, -400.0, false, 0.0],
					[0.0, 300.0, false, 0.0], [0.0, 0.0, true, 0.2]]:
				p.vx = pose[0]
				p.vy = pose[1]
				p.grounded = pose[2]
				p.atk = pose[3]
				v.frame()
				var n := [0]
				Frame.paint(v, Vector2.ZERO, func(name: String, fn: Callable):
					var before := c.drawn
					fn.call(v)
					if name == "player":
						n[0] = c.drawn - before)
				drawn += 1 if n[0] > 20 else 0
	eq(drawn, SPOTS.size() * sim.roster.size() * 5, "every one of the cast drawn as a person, in every pose, everywhere")
	check(not c.recolour.is_empty(), "the painted look recolours the world")
	v.look = "prototype"
	v.frame()
	Frame.paint(v, Vector2.ZERO)
	check(c.recolour.is_empty(), "and back in the prototype's look, nothing is recoloured")
	var keys: Array = c._kept.keys()
	check(keys.any(func(k): return k.begins_with("painted ")) and keys.any(func(k): return k.begins_with("prototype ")),
		"each look keeps its own ground")
	node.free()



## Every tree's trunk reaches into its crown - for every kind, at every size
## the painted look draws them (Firstlight's are a third of the forest's).
## Drawn with the canvas tracing what it fills: the trunk is the fill in the
## bark's colour that stands on the ground; the crown is the fills in the
## leaves' middle tone; the trunk's top must not be below the crown's bottom.
## (Trunks stopped a fixed 30-40px under the crown's top, and small trees'
## crowns sat higher than that.)
func test_every_trunk_reaches_its_crown() -> void:
	const Scenery := preload("res://render/paint/scenery.gd")
	var sim := Sim.new()
	sim.setup_sandbox()
	var node := Node2D.new()
	var c := Canvas2D.new(node)
	var v := View.new(c, sim)
	var leaves: Array = [Scenery.LEAVES[0]]
	var mid := Color(leaves[0][1])
	var ground := 400.0
	var bad: Array = []
	var tried := 0
	for scale in [0.36, 0.5, 0.85, 1.2, 1.6]:
		for seed in 120:
			c.trace = []
			Scenery.tree(v, 500.0, ground, v.seeded(hash(seed * 7 + 1)), leaves, scale)
			var trunk_top := INF
			var crown_bottom := -INF
			for t in c.trace:
				if t[0] != "fill" or not (t[2] is Color):
					continue
				var col: Color = t[2]
				var box: Rect2 = t[1]
				if col.is_equal_approx(mid):
					crown_bottom = maxf(crown_bottom, box.end.y)
				elif absf(box.end.y - ground) < 0.5 and Scenery.BARK.any(func(b): return Color(b).is_equal_approx(col)):
					trunk_top = minf(trunk_top, box.position.y)
			if trunk_top == INF or crown_bottom == -INF:
				continue
			tried += 1
			if trunk_top > crown_bottom:
				bad.append("scale %s seed %d: trunk ends %.0fpx under the crown" % [scale, seed, trunk_top - crown_bottom])
	c.trace = null
	check(tried > 400, "%d trees drawn, of every kind" % tried)
	eq(bad.slice(0, 5), [], "every trunk reaches into its crown")
	node.free()
