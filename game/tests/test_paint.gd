extends "res://tests/lib/case.gd"
## Every drawing function runs, everywhere in the world, without a script
## error. It can't say the picture is right — tools/shots.js compares the
## port's frames against the prototype's for that — but it catches a
## function that falls over at one camera position and not another.

const Sim := preload("res://core/sim/sim.gd")
const Canvas2D := preload("res://render/canvas2d.gd")
const View := preload("res://render/view.gd")
const Backdrop := preload("res://render/paint/backdrop.gd")
const Town := preload("res://render/paint/town.gd")
const Works := preload("res://render/paint/works.gd")
const Ground := preload("res://render/paint/ground.gd")
const Actors := preload("res://render/paint/actors.gd")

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
	c.save()
	Backdrop.draw_background(v)
	c.translate(0, -v.cam_y)
	Ground.draw_solids(v)
	Ground.draw_breakables(v)
	Ground.draw_hazards(v)
	Works.draw_works(v)
	Town.draw_town(v)
	Actors.draw_player(v)
	Actors.draw_parts(v)
	c.restore()
	Backdrop.draw_vignette(v)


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
