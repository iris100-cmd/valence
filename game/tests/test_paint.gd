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
